import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Owns everything about user consent:
///  - whether optional usage analytics may run (off by default)
///  - a Firestore record of what the user accepted and when
///  - the user identifier attached to analytics (only if consented)
class ConsentService {
  ConsentService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// Must match the "Last updated" date of the published privacy policy.
  /// Bump this whenever the policy changes materially; users are then asked again.
  static const String currentPolicyVersion = '2026-11-21';

  static const String _analyticsKey = 'consent_analytics_enabled';

  /// Choice made on the signup screen, held until the account exists.
  bool? _pendingAnalytics;

  Future<bool> isAnalyticsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_analyticsKey) ?? false;
  }

  /// Call once at startup, right after Firebase.initializeApp().
  Future<void> applyStoredConsent() async {
    await FirebaseAnalytics.instance
        .setAnalyticsCollectionEnabled(await isAnalyticsEnabled());
  }

  /// Settings toggle: grant or withdraw the optional analytics consent.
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

  /// Attach the user id to analytics, but only if the user consented.
  Future<void> syncIdentity(String? uid) async {
    if (uid == null || !await isAnalyticsEnabled()) {
      await clearIdentity();
      return;
    }
    await FirebaseAnalytics.instance.setUserId(id: uid);
  }

  /// Remove the user id and reset locally stored analytics data.
  Future<void> clearIdentity() async {
    await FirebaseAnalytics.instance.setUserId(id: null);
    await FirebaseAnalytics.instance.resetAnalyticsData();
  }

  // ---------- Signup flow ----------

  void stagePendingConsent({required bool analytics}) {
    _pendingAnalytics = analytics;
  }

  /// Called by the signup screen once the new account is authenticated.
  Future<void> commitPendingConsent(String uid) async {
    final analytics = _pendingAnalytics;
    if (analytics == null) return;
    _pendingAnalytics = null;
    await recordConsent(uid, analytics: analytics);
  }

  // ---------- Existing users / re-consent ----------

  /// True when the user has not accepted the current policy version yet
  /// (accounts created before this release, or after a policy change).
  Future<bool> needsConsent(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final consent = doc.data()?['consent'];
      if (consent is! Map) return true;
      return consent['policyVersion'] != currentPolicyVersion ||
          consent['ageConfirmed'] != true;
    } catch (_) {
      return false; // never block the app because of a network error
    }
  }

  /// Saves the accepted policy version + analytics choice, and applies it.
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