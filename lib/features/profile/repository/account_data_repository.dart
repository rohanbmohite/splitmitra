import 'package:cloud_firestore/cloud_firestore.dart';

/// Handles the data-principal rights that need Firestore work:
///  - erasure (complete account data deletion)
///  - access/portability (export)
///  - retention (purging old notifications)
class AccountDataRepository {
  AccountDataRepository({required FirebaseFirestore firestore})
    : _firestore = firestore;

  final FirebaseFirestore _firestore;

  static const int notificationRetentionDays = 90;

  // ------------------------------------------------------------------
  // Erasure
  // ------------------------------------------------------------------

  /// Deletes everything tied to [uid]. Must run while the user is still
  /// signed in (Security Rules need the session). Delete the Auth account
  /// only after this completes.
  ///
  /// Shared expense records are kept for the other group members so their
  /// balances stay correct; the deleted user then appears as "Deleted user".
  /// This retention is disclosed in the privacy policy.
  Future<void> deleteAllUserData(String uid) async {
    final userRef = _firestore.collection('users').doc(uid);

    await _deleteCollection(userRef.collection('notifications'));

    final groups = await _firestore
        .collection('groups')
        .where('memberIds', arrayContains: uid)
        .get();

    for (final doc in groups.docs) {
      final data = doc.data();
      final members = List<String>.from(data['memberIds'] ?? const []);
      final others = members.where((m) => m != uid).toList();
      final createdBy = data['createdBy'] as String?;

      if (createdBy == uid) {
        if (others.isEmpty) {
          // Sole member: nothing left to keep, delete the group entirely.
          await _deleteCollection(doc.reference.collection('expenses'));
          await doc.reference.delete();
        } else {
          // Hand ownership to another member and leave the group.
          await doc.reference.update({
            'createdBy': others.first,
            'memberIds': others,
          });
        }
      } else {
        await doc.reference.update({
          'memberIds': FieldValue.arrayRemove([uid]),
        });
      }
    }

    await userRef.delete();
  }

  Future<void> _deleteCollection(CollectionReference ref) async {
    while (true) {
      final snapshot = await ref.limit(400).get();
      if (snapshot.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final d in snapshot.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
    }
  }

  // ------------------------------------------------------------------
  // Retention
  // ------------------------------------------------------------------

  /// Deletes notifications older than [notificationRetentionDays].
  /// Runs on app open; failures are ignored (best effort).
  Future<void> purgeOldNotifications(String uid) async {
    try {
      final cutoff = Timestamp.fromDate(
        DateTime.now().subtract(
          const Duration(days: notificationRetentionDays),
        ),
      );
      final snapshot = await _firestore
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .where('createdAt', isLessThan: cutoff)
          .limit(200)
          .get();
      if (snapshot.docs.isEmpty) return;

      final batch = _firestore.batch();
      for (final d in snapshot.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
    } catch (_) {}
  }

  // ------------------------------------------------------------------
  // Access / portability
  // ------------------------------------------------------------------

  /// Builds a JSON-safe copy of the user's own data. Other people's
  /// identifiers are replaced with "another member".
  Future<Map<String, dynamic>> exportUserData(String uid) async {
    final userRef = _firestore.collection('users').doc(uid);

    final profile = Map<String, dynamic>.from(
      (await userRef.get()).data() ?? const <String, dynamic>{},
    );

    final notificationDocs =
        (await userRef.collection('notifications').get()).docs;

    final groupDocs =
        (await _firestore
                .collection('groups')
                .where('memberIds', arrayContains: uid)
                .get())
            .docs;

    final groupsOut = <Map<String, dynamic>>[];
    for (final g in groupDocs) {
      final data = g.data();
      final expenseDocs = (await g.reference.collection('expenses').get()).docs;

      final expenses = <Map<String, dynamic>>[];
      for (final e in expenseDocs) {
        final d = e.data();
        final split = List<String>.from(d['splitBetween'] ?? const []);
        final paidByYou = d['paidBy'] == uid;
        if (!paidByYou && !split.contains(uid)) continue;

        expenses.add({
          'description': d['description'],
          'amount': d['amount'],
          'category': d['category'],
          'paidBy': paidByYou ? 'you' : 'another member',
          'sharedBetweenCount': split.length,
          'youAreInSplit': split.contains(uid),
          'isRecurring': d['isRecurring'] ?? false,
          'createdAt': d['createdAt'],
        });
      }

      groupsOut.add({
        'name': data['name'],
        'icon': data['emoji'],
        'memberCount': (data['memberIds'] as List?)?.length ?? 0,
        'youCreatedThisGroup': data['createdBy'] == uid,
        'createdAt': data['createdAt'],
        'expenses': expenses,
      });
    }

    return _jsonSafe({
          'exportedAt': DateTime.now().toUtc(),
          'profile': profile,
          'groups': groupsOut,
          'notifications': notificationDocs.map((n) => n.data()).toList(),
        })
        as Map<String, dynamic>;
  }

  /// Converts Firestore types (Timestamp, nested maps/lists) to JSON-safe values.
  dynamic _jsonSafe(dynamic value) {
    if (value is Timestamp) return value.toDate().toUtc().toIso8601String();
    if (value is DateTime) return value.toUtc().toIso8601String();
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), _jsonSafe(v)));
    }
    if (value is List) return value.map(_jsonSafe).toList();
    return value;
  }
}
