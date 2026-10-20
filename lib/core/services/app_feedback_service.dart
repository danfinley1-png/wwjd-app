import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/app_feedback.dart';
import '../config.dart';

/// Writes `feedback/{id}`. The note is only what the person typed.
class AppFeedbackService {
  AppFeedbackService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const confirmationMessage = 'Sent. Thank you.';

  Future<void> submit({
    required AppFeedbackType type,
    required String note,
    String? screen,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw ArgumentError('Sign in to send feedback.');
    }

    final trimmed = note.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Enter a short note.');
    }
    if (trimmed.length > AppFeedback.maxNoteLength) {
      throw ArgumentError(
        'Keep the note to ${AppFeedback.maxNoteLength} characters.',
      );
    }

    final screenName = screen?.trim();
    final storedScreen = (screenName == null || screenName.isEmpty)
        ? null
        : screenName.length > AppFeedback.maxScreenLength
            ? screenName.substring(0, AppFeedback.maxScreenLength)
            : screenName;

    final payload = <String, dynamic>{
      'uid': uid,
      'type': type.firestoreValue,
      'note': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
      'appVersion': AppConfig.appVersion,
    };
    if (storedScreen != null) payload['screen'] = storedScreen;
    await _firestore.collection(AppFeedback.collectionName).add(payload);
  }

  Stream<List<AppFeedback>> watchAll({int limit = 200}) {
    return _firestore
        .collection(AppFeedback.collectionName)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => AppFeedback.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }
}
