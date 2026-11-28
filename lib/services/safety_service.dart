import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/message.dart';

/// Report messages and block users. Same Firestore data as the website:
///  - reports/{id}                 (anyone can file; nobody can read in-app)
///  - users/{me}.blockedUsers      (list of uids I blocked)
class SafetyService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _uid => _auth.currentUser?.uid;

  Future<void> reportMessage({
    required Message message,
    required String where, // "public" | "club" | "personal"
    required String roomOrChatId,
    required String reason,
  }) async {
    final uid = _uid;
    if (uid == null) throw Exception('User not logged in');
    final trimmed = reason.trim();
    await _firestore.collection('reports').add({
      'type': where == 'personal' ? 'personal_message' : 'community_message',
      'roomId': roomOrChatId,
      'messageId': message.id,
      'messageContent': message.content,
      'reportedUserId': message.senderId,
      'reporterId': uid,
      'reason': trimmed.length > 500 ? trimmed.substring(0, 500) : trimmed,
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> blockUser(String otherUid) async {
    final uid = _uid;
    if (uid == null) throw Exception('User not logged in');
    await _firestore.collection('users').doc(uid).update({
      'blockedUsers': FieldValue.arrayUnion([otherUid]),
    });
  }

  Future<void> unblockUser(String otherUid) async {
    final uid = _uid;
    if (uid == null) throw Exception('User not logged in');
    await _firestore.collection('users').doc(uid).update({
      'blockedUsers': FieldValue.arrayRemove([otherUid]),
    });
  }

  /// Live list of people I blocked.
  Stream<Set<String>> blockedUsersStream() {
    final uid = _uid;
    if (uid == null) return Stream.value(<String>{});
    return _firestore.collection('users').doc(uid).snapshots().map((snap) {
      final list = snap.data()?['blockedUsers'];
      return list is List ? list.map((e) => e.toString()).toSet() : <String>{};
    });
  }

  /// Has [otherUid] blocked me? (Their profile is readable by any signed-in user.)
  Stream<bool> isBlockedByStream(String otherUid) {
    final uid = _uid;
    if (uid == null) return Stream.value(false);
    return _firestore.collection('users').doc(otherUid).snapshots().map((snap) {
      final list = snap.data()?['blockedUsers'];
      return list is List && list.contains(uid);
    });
  }
}
