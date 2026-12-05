import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ConsentService {
  ConsentService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const String currentPolicyVersion = '2026-11-21';
  static const String _analyticsKey = 'consent_analytics_enabled';

  bool? _pendingAnalytics;

  Future<bool> isAnalyticsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_analyticsKey) ?? false;
  }

  Future<void> applyStoredConsent() async {
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(
      await isAnalyticsEnabled(),
    );
  }

  Future<void> setAnalyticsEnabled(bool enabled, {String? uid}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_analyticsKey, enabled);
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(enabled);

    if (enabled) {
      await syncIdentity(uid);
    } else {
      await clearIdentity();
    }

    if (uid != null) {
      await _firestore.collection('users').doc(uid).set({
        'consent': {
          'analytics': enabled,
          'updatedAt': FieldValue.serverTimestamp(),
        },
      }, SetOptions(merge: true));
    }
  }

  Future<void> syncIdentity(String? uid) async {
    if (uid == null || !await isAnalyticsEnabled()) {
      await clearIdentity();
      return;
    }
    await FirebaseAnalytics.instance.setUserId(id: uid);
  }

  Future<void> clearIdentity() async {
    await FirebaseAnalytics.instance.setUserId(id: null);
    await FirebaseAnalytics.instance.resetAnalyticsData();
  }

  // ---------- Signup flow ----------

  void stagePendingConsent({required bool analytics}) {
    _pendingAnalytics = analytics;
  }

  Future<void> commitPendingConsent(String uid) async {
    final analytics = _pendingAnalytics;

    if (analytics == null) return;

    await recordConsent(uid, analytics: analytics);

    _pendingAnalytics = null;
  }

  // ---------- Existing users / re-consent ----------

  Future<bool> needsConsent(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final consent = doc.data()?['consent'];
      if (consent is! Map) return true;
      return consent['policyVersion'] != currentPolicyVersion ||
          consent['ageConfirmed'] != true;
    } catch (_) {
      // Do not block the app because of a network error.
      return false;
    }
  }

  Future<void> recordConsent(String uid, {required bool analytics}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_analyticsKey, analytics);
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(analytics);

    await _firestore.collection('users').doc(uid).set({
      'consent': {
        'policyVersion': currentPolicyVersion,
        'ageConfirmed': true,
        'analytics': analytics,
        'acceptedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));

    await syncIdentity(uid);
  }
}
