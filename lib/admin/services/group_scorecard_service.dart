import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/group_scorecard.dart';
import '../models/organization_membership.dart';
import '../models/user_directory.dart';
import 'user_directory_service.dart';

/// Loads the group scorecard from membership, per-user usage, and Gift completions.
///
/// Reads titles and completion dates from `users/{uid}/gifts`. It does not read
/// My History, reflections, or question text into the scorecard model.
class GroupScorecardService {
  GroupScorecardService({
    FirebaseFirestore? firestore,
    UserDirectoryService? directory,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _directory = directory ?? UserDirectoryService();

  final FirebaseFirestore _firestore;
  final UserDirectoryService _directory;

  static const windowLabel = 'Last 7 days';

  Future<GroupScorecard> load({
    required String orgId,
    required String groupId,
    required String groupName,
  }) async {
    final memberSnap = await _firestore
        .collection('organizations')
        .doc(orgId)
        .collection('members')
        .orderBy('joinedAt')
        .get();

    final members = memberSnap.docs
        .map((doc) => OrganizationMembership.fromMap(doc.id, doc.data()))
        .where((member) => member.groupIds.contains(groupId))
        .toList();

    final knownSignIns = await _knownSignIns();
    final rows = <MemberScorecardRow>[];
    for (final member in members) {
      rows.add(await _rowFor(member, knownSignIns));
    }
    rows.sort(_oldestActiveFirst);

    return GroupScorecard(
      groupName: groupName,
      windowLabel: windowLabel,
      members: rows,
    );
  }

  /// Auth last sign-in and the account's lastActive. No question text.
  Future<_KnownSignIns> _knownSignIns() async {
    try {
      final directory = await _directory.fetchDirectory();
      return _KnownSignIns.fromUsers(directory.users);
    } catch (_) {
      return const _KnownSignIns();
    }
  }

  Future<MemberScorecardRow> _rowFor(
    OrganizationMembership member,
    _KnownSignIns knownSignIns,
  ) async {
    final userRef = _firestore.collection('users').doc(member.uid);
    final summarySnap =
        await userRef.collection('usageSummary').doc('current').get();
    final summary = summarySnap.data();
    final summaryActive = _readTimestamp(summary?['lastActive']) ??
        _readTimestamp(summary?['lastLogin']);

    final screenTime = await _screenTimeLast7Days(userRef);
    final gifts = await _giftActivity(userRef);
    final email = member.email?.trim() ?? '';
    final directoryActive = knownSignIns.forMember(member.uid, email);
    final lastActive = _latest([
      summaryActive,
      directoryActive,
      gifts.lastTouch,
    ]);
    final hasLoggedIn = summary?['hasLoggedIn'] == true ||
        lastActive != null ||
        gifts.hasAnyGift;

    final name = member.displayName?.trim() ?? '';
    final label = name.isNotEmpty
        ? name
        : email.isNotEmpty
            ? email
            : 'Member';

    return MemberScorecardRow(
      uid: member.uid,
      label: label,
      email: email.isEmpty || label == email ? null : email,
      lastActive: lastActive,
      hasLoggedIn: hasLoggedIn,
      screenTimeSeconds: screenTime,
      giftsCompleted: gifts.completions.fold(0, (total, line) => total + line.count),
      completions: [
        for (final line in gifts.completions.take(5))
          CompletedGiftLine(title: line.title, completedOn: line.completedOn),
      ],
    );
  }

  Future<int> _screenTimeLast7Days(
    DocumentReference<Map<String, dynamic>> userRef,
  ) async {
    final start = DateTime.now().subtract(const Duration(days: 6));
    final startKey = _dayKey(DateTime(start.year, start.month, start.day));
    final snap = await userRef.collection('usageDays').get();
    var total = 0;
    for (final doc in snap.docs) {
      final data = doc.data();
      final key = data['dateKey']?.toString() ?? doc.id;
      if (key.compareTo(startKey) < 0) continue;
      total += _asInt(data['screenTimeSeconds']);
    }
    return total;
  }

  Future<_GiftActivity> _giftActivity(
    DocumentReference<Map<String, dynamic>> userRef,
  ) async {
    final snap = await userRef.collection('gifts').get();
    final lines = <_GiftCompletion>[];
    DateTime? lastTouch;
    for (final doc in snap.docs) {
      final data = doc.data();
      lastTouch = _latest([
        lastTouch,
        _readTimestamp(data['updatedAt']),
        _readTimestamp(data['createdAt']),
        _readTimestamp(data['lastCompleted']),
      ]);
      final title = (data['title']?.toString() ?? '').trim();
      final dates = _completionDates(data['completionDates']);
      final lastCompleted = _readTimestamp(data['lastCompleted']);
      final total = _asInt(data['totalCompletions']);
      final status = data['status']?.toString().toLowerCase();
      final completedFlag = data['isCompleted'] == true || status == 'completed';

      var count = dates.length;
      if (total > count) count = total;
      if (count == 0 && completedFlag) count = 1;
      if (count == 0) continue;

      DateTime? when = dates.isEmpty ? null : dates.last;
      when ??= lastCompleted;
      lastTouch = _latest([lastTouch, when]);
      lines.add(
        _GiftCompletion(
          title: title.isEmpty ? 'Gift' : title,
          completedOn: when,
          count: count,
        ),
      );
    }
    lines.sort((a, b) {
      final aTime = a.completedOn ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.completedOn ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    });
    return _GiftActivity(
      hasAnyGift: snap.docs.isNotEmpty,
      lastTouch: lastTouch,
      completions: lines,
    );
  }

  static DateTime? _latest(List<DateTime?> times) {
    DateTime? latest;
    for (final time in times) {
      if (time == null) continue;
      if (latest == null || time.isAfter(latest)) latest = time;
    }
    return latest;
  }

  static int _oldestActiveFirst(MemberScorecardRow a, MemberScorecardRow b) {
    final aTime = a.lastActive;
    final bTime = b.lastActive;
    if (aTime == null && bTime == null) {
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    }
    if (aTime == null) return -1;
    if (bTime == null) return 1;
    final byTime = aTime.compareTo(bTime);
    if (byTime != 0) return byTime;
    return a.label.toLowerCase().compareTo(b.label.toLowerCase());
  }

  static List<DateTime> _completionDates(dynamic value) {
    if (value is! List) return const [];
    final dates = <DateTime>[];
    for (final item in value) {
      final parsed = DateTime.tryParse(item.toString());
      if (parsed != null) dates.add(parsed);
    }
    dates.sort();
    return dates;
  }

  static DateTime? _readTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  static int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    return 0;
  }

  static String _dayKey(DateTime date) {
    final local = DateTime(date.year, date.month, date.day);
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}

class _KnownSignIns {
  const _KnownSignIns({
    this.byUid = const {},
    this.byEmail = const {},
  });

  final Map<String, DateTime> byUid;
  final Map<String, DateTime> byEmail;

  factory _KnownSignIns.fromUsers(List<DirectoryUser> users) {
    final byUid = <String, DateTime>{};
    final byEmail = <String, DateTime>{};
    for (final user in users) {
      final active = user.lastActive;
      if (active == null) continue;
      if (user.uid.isNotEmpty) byUid[user.uid] = active;
      final email = user.email.trim().toLowerCase();
      if (email.isNotEmpty) byEmail[email] = active;
    }
    return _KnownSignIns(byUid: byUid, byEmail: byEmail);
  }

  DateTime? forMember(String uid, String email) {
    return byUid[uid] ?? byEmail[email.trim().toLowerCase()];
  }
}

class _GiftActivity {
  const _GiftActivity({
    required this.hasAnyGift,
    required this.completions,
    this.lastTouch,
  });

  final bool hasAnyGift;
  final DateTime? lastTouch;
  final List<_GiftCompletion> completions;
}

class _GiftCompletion {
  const _GiftCompletion({
    required this.title,
    required this.count,
    this.completedOn,
  });

  final String title;
  final DateTime? completedOn;
  final int count;
}
