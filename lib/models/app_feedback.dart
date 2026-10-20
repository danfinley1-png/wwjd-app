import 'package:cloud_firestore/cloud_firestore.dart';

/// A short in-app note. Never a Seeking God's Wisdom question or reply.
enum AppFeedbackType {
  bug,
  confusing,
  idea,
  contentConcern,
}

extension AppFeedbackTypeLabels on AppFeedbackType {
  String get label {
    switch (this) {
      case AppFeedbackType.bug:
        return 'Bug';
      case AppFeedbackType.confusing:
        return 'Confusing';
      case AppFeedbackType.idea:
        return 'Idea';
      case AppFeedbackType.contentConcern:
        return 'Content concern';
    }
  }

  String get firestoreValue {
    switch (this) {
      case AppFeedbackType.bug:
        return 'bug';
      case AppFeedbackType.confusing:
        return 'confusing';
      case AppFeedbackType.idea:
        return 'idea';
      case AppFeedbackType.contentConcern:
        return 'content_concern';
    }
  }
}

AppFeedbackType appFeedbackTypeFromFirestore(String? value) {
  switch (value) {
    case 'bug':
      return AppFeedbackType.bug;
    case 'confusing':
      return AppFeedbackType.confusing;
    case 'idea':
      return AppFeedbackType.idea;
    case 'content_concern':
      return AppFeedbackType.contentConcern;
    default:
      return AppFeedbackType.bug;
  }
}

class AppFeedback {
  static const String collectionName = 'feedback';
  static const int maxNoteLength = 500;
  static const int maxScreenLength = 80;

  final String id;
  final String uid;
  final AppFeedbackType type;
  final String note;
  final String? screen;
  final DateTime createdAt;
  final String appVersion;

  const AppFeedback({
    required this.id,
    required this.uid,
    required this.type,
    required this.note,
    required this.createdAt,
    required this.appVersion,
    this.screen,
  });

  factory AppFeedback.fromMap(String id, Map<String, dynamic> map) {
    final screen = map['screen']?.toString().trim();
    return AppFeedback(
      id: id,
      uid: map['uid']?.toString() ?? '',
      type: appFeedbackTypeFromFirestore(map['type']?.toString()),
      note: map['note']?.toString() ?? '',
      screen: (screen == null || screen.isEmpty) ? null : screen,
      createdAt: _readTimestamp(map['createdAt']) ?? DateTime.now(),
      appVersion: map['appVersion']?.toString() ?? '',
    );
  }
}

DateTime? _readTimestamp(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}
