/// Login, screen time, and completed Gifts for one accepted group member.
///
/// This is not a Seeking God's Wisdom record. Question text is never stored here.
class GroupScorecard {
  const GroupScorecard({
    required this.groupName,
    required this.windowLabel,
    required this.members,
  });

  final String groupName;
  final String windowLabel;
  final List<MemberScorecardRow> members;

  int get memberCount => members.length;

  int get loggedInCount => members.where((row) => row.hasLoggedIn).length;

  int get screenTimeSeconds =>
      members.fold(0, (sum, row) => sum + row.screenTimeSeconds);

  int get giftsCompleted =>
      members.fold(0, (sum, row) => sum + row.giftsCompleted);

  bool get hasAnyUsage =>
      loggedInCount > 0 || screenTimeSeconds > 0 || giftsCompleted > 0;
}

class MemberScorecardRow {
  const MemberScorecardRow({
    required this.uid,
    required this.label,
    required this.hasLoggedIn,
    required this.screenTimeSeconds,
    required this.giftsCompleted,
    this.email,
    this.lastActive,
    this.completions = const [],
  });

  final String uid;
  final String label;
  final String? email;
  final DateTime? lastActive;
  final bool hasLoggedIn;
  final int screenTimeSeconds;
  final int giftsCompleted;
  final List<CompletedGiftLine> completions;
}

class CompletedGiftLine {
  const CompletedGiftLine({
    required this.title,
    this.completedOn,
  });

  final String title;
  final DateTime? completedOn;
}

String formatScorecardDuration(int seconds) {
  if (seconds <= 0) return '0 min';
  if (seconds < 60) return '$seconds sec';
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  if (hours == 0) return '$minutes min';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}m';
}
