import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'usage_device_class.dart';
import 'usage_section.dart';

/// Lightweight, privacy-safe aggregate usage logging.
///
/// Writes only counters to Firestore — never spiritual content or user identity.
class UsageAnalyticsService {
  UsageAnalyticsService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static UsageAnalyticsService? _instance;
  static UsageAnalyticsService get instance =>
      _instance ??= UsageAnalyticsService();

  DateTime? _unflushedSince;
  bool _metaInitialized = false;

  /// One flush never counts a long sleep or a hidden tab as screen time.
  static const maxFlushSeconds = 90;

  CollectionReference<Map<String, dynamic>> get _days =>
      _firestore.collection('platformUsage').doc('daily').collection('days');

  DocumentReference<Map<String, dynamic>> get _metaDoc =>
      _firestore.collection('platformUsage').doc('meta');

  /// Starts a timed visit. A later call does nothing until [endSession].
  Future<void> startSession(UsageDeviceClass deviceClass) async {
    if (_unflushedSince != null) return;
    _unflushedSince = DateTime.now();

    if (!await _hasAuthenticatedUser()) {
      _unflushedSince = null;
      debugPrint(
        'UsageAnalyticsService.startSession: skipped — no Firebase Auth user yet.',
      );
      return;
    }

    try {
      await _ensureTrackingMeta();
      final isGuest = _auth.currentUser?.isAnonymous ?? true;
      await _incrementDay({
        'sessionCount': 1,
        deviceClass.sessionsField: 1,
        if (isGuest) 'guestSessions': 1 else 'registeredSessions': 1,
      });
      await _markUserSessionStart();
    } catch (e, st) {
      debugPrint('UsageAnalyticsService.startSession: $e\n$st');
    }
  }

  /// Saves time spent since the last flush and keeps the visit open.
  ///
  /// The website used to wait until the tab closed. That write was cancelled
  /// with the page, so accounts showed a sign-in and 0 screen time.
  Future<void> flushOpenSession() async {
    final seconds = _claimSeconds(close: false);
    if (seconds == null) return;
    await _writeScreenTime(seconds, debugLabel: 'flushOpenSession');
  }

  /// Saves the open slice of time and ends the visit so the next open can start.
  Future<void> endSession() async {
    final seconds = _claimSeconds(close: true);
    if (seconds == null) return;
    await _writeScreenTime(seconds, debugLabel: 'endSession');
  }

  int? _claimSeconds({required bool close}) {
    final started = _unflushedSince;
    if (started == null) return null;
    final now = DateTime.now();
    _unflushedSince = close ? null : now;
    var seconds = now.difference(started).inSeconds;
    if (seconds <= 0) return null;
    if (seconds > maxFlushSeconds) seconds = maxFlushSeconds;
    return seconds;
  }

  Future<void> _writeScreenTime(int seconds, {required String debugLabel}) async {
    try {
      await _incrementDay({'sessionDurationSeconds': seconds});
      await _addUserScreenTime(seconds);
    } catch (e, st) {
      debugPrint('UsageAnalyticsService.$debugLabel: $e\n$st');
    }
  }

  /// Logs a major section view (aggregate counter only).
  Future<void> trackSectionView(UsageSection section) async {
    try {
      await _ensureTrackingMeta();
      await _incrementDay({'sectionViews.${section.id}': 1});
    } catch (e, st) {
      debugPrint('UsageAnalyticsService.trackSectionView: $e\n$st');
    }
  }

  Future<void> _ensureTrackingMeta() async {
    if (_metaInitialized) return;
    _metaInitialized = true;

    final trackingRef = _metaDoc.collection('docs').doc('tracking');
    try {
      await trackingRef.set(
        {
          'trackingStartedAt': FieldValue.serverTimestamp(),
          'version': 1,
          'note':
              'Detailed usage metrics (screen time, section visits, device class, '
              'guest session volume) are recorded from this date forward.',
        },
        SetOptions(merge: true),
      );
    } catch (e, st) {
      debugPrint('UsageAnalyticsService._ensureTrackingMeta: $e\n$st');
    }
  }

  Future<bool> _hasAuthenticatedUser() async {
    if (_auth.currentUser != null) return true;
    try {
      await _auth.authStateChanges().first.timeout(const Duration(seconds: 5));
    } catch (_) {}
    return _auth.currentUser != null;
  }

  DocumentReference<Map<String, dynamic>>? get _userSummary {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('usageSummary')
        .doc('current');
  }

  /// Records that this account opened the app. Does not store questions or Gifts.
  Future<void> _markUserSessionStart() async {
    final summary = _userSummary;
    if (summary == null) return;
    final now = FieldValue.serverTimestamp();
    await summary.set(
      {
        'hasLoggedIn': true,
        'lastLogin': now,
        'lastActive': now,
        'updatedAt': now,
      },
      SetOptions(merge: true),
    );
  }

  /// Adds this visit's seconds to the account total and to today's bucket.
  Future<void> _addUserScreenTime(int seconds) async {
    final uid = _auth.currentUser?.uid;
    final summary = _userSummary;
    if (uid == null || summary == null) return;
    final now = FieldValue.serverTimestamp();
    final dayKey = _dayKey(DateTime.now());
    await summary.set(
      {
        'screenTimeSeconds': FieldValue.increment(seconds),
        'lastActive': now,
        'updatedAt': now,
      },
      SetOptions(merge: true),
    );
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('usageDays')
        .doc(dayKey)
        .set(
      {
        'dateKey': dayKey,
        'screenTimeSeconds': FieldValue.increment(seconds),
        'updatedAt': now,
      },
      SetOptions(merge: true),
    );
  }

  Future<void> _incrementDay(Map<String, int> increments) async {
    if (_auth.currentUser == null) return;

    final dayKey = _dayKey(DateTime.now());
    final updates = <String, dynamic>{
      'dateKey': dayKey,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    for (final entry in increments.entries) {
      updates[entry.key] = FieldValue.increment(entry.value);
    }
    await _days.doc(dayKey).set(updates, SetOptions(merge: true));
  }

  static String _dayKey(DateTime date) {
    final local = DateTime(date.year, date.month, date.day);
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}
