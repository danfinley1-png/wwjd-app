// lib/core/services/gift_service.dart
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../models/gift_activity.dart';
import '../../models/gift_status.dart';
import '../firestore_auth_retry.dart';
import '../gift_tracking.dart';
import '../catholic_prayers/prayer_gift_link.dart';
import 'history_service.dart';

class GiftService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>>? get _userGifts {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    return _firestore.collection('users').doc(uid).collection('gifts');
  }

  /// Real-time stream of the signed-in user's gifts.
  Stream<List<GiftActivity>> getUserGiftsStream() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(const []);
    return watchGiftsForUid(user.uid);
  }

  Stream<List<GiftActivity>> watchGiftsForUid(String uid) {
    final query = _firestore
        .collection('users')
        .doc(uid)
        .collection('gifts')
        .orderBy('createdAt', descending: true);

    return firestoreSnapshotsRetrying(
      auth: _auth,
      snapshots: () => query.snapshots(),
    ).asyncExpand((snap) {
      final gifts = <GiftActivity>[];
      for (final doc in snap.docs) {
        try {
          gifts.add(_fromDoc(doc));
        } catch (e, st) {
          debugPrint('GiftService: skipped gift ${doc.id}: $e\n$st');
        }
      }
      return _withLiveGroupDefinitions(gifts);
    });
  }

  /// Sharing My Gifts reads the member's copy. Title, description, and order
  /// follow the group Gift the admin edits, as soon as that definition changes.
  Stream<List<GiftActivity>> _withLiveGroupDefinitions(
    List<GiftActivity> gifts,
  ) {
    final groups = <String, ({String orgId, String groupId})>{};
    for (final gift in gifts) {
      if (!gift.isGroupGift) continue;
      final orgId = gift.organizationId?.trim() ?? '';
      final groupId = gift.groupId?.trim() ?? '';
      if (orgId.isEmpty || groupId.isEmpty) continue;
      groups['$orgId/$groupId'] = (orgId: orgId, groupId: groupId);
    }
    if (groups.isEmpty) {
      final sorted = [...gifts]..sort(GiftActivity.compareDisplayOrder);
      return Stream.value(sorted);
    }

    final streams = groups.values.map(_watchGroupGiftDocs).toList();
    return _combineLatest(streams).map((snapshots) {
      final definitions = <String, Map<String, dynamic>>{};
      for (final snap in snapshots) {
        for (final doc in snap) {
          definitions[doc.id] = doc.data();
        }
      }
      final merged = [
        for (final gift in gifts) _overlayGroupDefinition(gift, definitions),
      ]..sort(GiftActivity.compareDisplayOrder);
      return merged;
    });
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _watchGroupGiftDocs(
    ({String orgId, String groupId}) group,
  ) {
    final query = _firestore
        .collection('organizations')
        .doc(group.orgId)
        .collection('groups')
        .doc(group.groupId)
        .collection('gifts');
    return query.snapshots().map((snap) => snap.docs).transform(
      StreamTransformer.fromHandlers(
        handleError: (error, stackTrace, sink) {
          sink.add(const <QueryDocumentSnapshot<Map<String, dynamic>>>[]);
        },
      ),
    );
  }

  GiftActivity _overlayGroupDefinition(
    GiftActivity gift,
    Map<String, Map<String, dynamic>> definitions,
  ) {
    if (!gift.isGroupGift) return gift;
    final definitionId = gift.groupGiftId?.trim().isNotEmpty == true
        ? gift.groupGiftId!.trim()
        : gift.id;
    final data = definitions[definitionId];
    if (data == null) return gift;

    final title = data['title']?.toString().trim();
    final description = data['description']?.toString().trim();
    final frequency = data['frequency']?.toString().trim();
    final prayer = data['linkedPrayerId']?.toString().trim();
    final time = data['specificTime']?.toString().trim();
    final days = data['daysOfWeek'];
    final sortOrder = (data['sortOrder'] as num?)?.toInt();
    final active = data['active'] as bool?;
    GiftStatus? status;
    if (active == false && gift.status != GiftStatus.completed) {
      status = GiftStatus.paused;
    } else if (active == true && gift.status == GiftStatus.paused) {
      status = GiftStatus.active;
    }

    return gift.copyWith(
      title: title != null && title.isNotEmpty ? title : null,
      description:
          description != null && description.isNotEmpty ? description : null,
      frequency: frequency != null && frequency.isNotEmpty ? frequency : null,
      linkedPrayerId: prayer != null && prayer.isNotEmpty ? prayer : null,
      specificTime: time != null && time.isNotEmpty ? time : null,
      daysOfWeek: days is List
          ? days.map((day) => day.toString()).toList()
          : null,
      sortOrder: sortOrder,
      status: status,
      groupName: data['groupName']?.toString(),
      organizationName: data['organizationName']?.toString(),
      groupLogoUrl: data['logoUrl']?.toString(),
    );
  }

  Stream<List<T>> _combineLatest<T>(List<Stream<T>> streams) {
    if (streams.isEmpty) return Stream.value(<T>[]);
    late StreamController<List<T>> controller;
    final subscriptions = <StreamSubscription<T>>[];
    final latest = List<T?>.filled(streams.length, null);
    final seen = List<bool>.filled(streams.length, false);

    controller = StreamController<List<T>>(
      onListen: () {
        for (var i = 0; i < streams.length; i++) {
          final index = i;
          subscriptions.add(streams[index].listen(
            (value) {
              latest[index] = value;
              seen[index] = true;
              if (seen.every((ready) => ready) && !controller.isClosed) {
                controller.add([for (final item in latest) item as T]);
              }
            },
            onError: controller.addError,
          ));
        }
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      },
    );
    return controller.stream;
  }

  /// One-time load
  Future<List<GiftActivity>> getUserGifts() async {
    final col = _userGifts;
    if (col == null) return [];

    final snap = await firestoreGetRetrying(
      auth: _auth,
      get: () => col.orderBy('createdAt', descending: true).get(),
    );
    final gifts = snap.docs.map((doc) => _fromDoc(doc)).toList();
    gifts.sort(GiftActivity.compareDisplayOrder);
    return gifts;
  }

  GiftActivity _fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    data['id'] = doc.id;
    return GiftActivity.fromMap(data);
  }

  List<GiftActivity> getActiveGifts(List<GiftActivity> gifts) {
    return GiftTracking.activeGifts(gifts);
  }

  List<GiftActivity> getTodayGifts(List<GiftActivity> gifts, [DateTime? now]) {
    return GiftTracking.todayGifts(gifts, now);
  }

  List<GiftActivity> getTodaySectionGifts(List<GiftActivity> gifts, [DateTime? now]) {
    return GiftTracking.todaySectionGifts(gifts, now);
  }

  GiftAggregateStats getAggregateStats(List<GiftActivity> gifts) {
    return GiftTracking.aggregateStats(gifts);
  }

  /// True when [candidate] matches an existing gift by title or description.
  bool isDuplicateGift(GiftActivity candidate, GiftActivity existing) {
    final titleA = candidate.title.trim().toLowerCase();
    final titleB = existing.title.trim().toLowerCase();
    if (titleA.isNotEmpty && titleA == titleB) return true;

    final descA = candidate.description.trim().toLowerCase();
    final descB = existing.description.trim().toLowerCase();
    if (descA.length >= 20 && descA == descB) return true;

    return false;
  }

  GiftActivity? findDuplicate(
    GiftActivity candidate,
    List<GiftActivity> existing,
  ) {
    for (final gift in existing) {
      if (isDuplicateGift(candidate, gift)) return gift;
    }
    return null;
  }

  /// Saves gifts, skipping duplicates. Returns counts of added vs skipped items.
  Future<({int added, int skipped})> saveGiftsSkippingDuplicates(
    List<GiftActivity> activities,
  ) async {
    if (activities.isEmpty) return (added: 0, skipped: 0);

    final existing = await getUserGifts();
    var added = 0;
    var skipped = 0;

    for (final activity in activities) {
      if (findDuplicate(activity, existing) != null) {
        skipped++;
        continue;
      }
      await saveGift(activity);
      existing.add(activity);
      added++;
    }

    return (added: added, skipped: skipped);
  }

  Future<void> saveGift(GiftActivity activity) async {
    final col = _userGifts;
    if (col == null) return;

    final enriched = PrayerGiftLink.enrich(activity);
    final data = enriched.toMap();
    data['updatedAt'] = FieldValue.serverTimestamp();
    if (data['createdAt'] == null) {
      data['createdAt'] = FieldValue.serverTimestamp();
    }

    await col.doc(activity.id).set(data, SetOptions(merge: true));
  }

  /// Marks a gift complete for its frequency period (day / week / month).
  /// Returns the updated gift, or null if already completed in that period.
  Future<GiftActivity?> completeGiftForToday(GiftActivity activity) async {
    if (GiftTracking.isCompletedInPeriod(activity)) {
      return null;
    }

    final updated = GiftTracking.applyCompletion(activity);
    await saveGift(updated);
    return updated;
  }

  Future<void> setGiftStatus(GiftActivity activity, GiftStatus status) async {
    final updated = activity.copyWith(
      status: status,
      isCompleted: status == GiftStatus.completed,
    );
    await saveGift(updated);
  }

  Future<void> deleteGift(String activityId) async {
    final col = _userGifts;
    if (col == null) return;
    await col.doc(activityId).delete();
  }

  /// Removes the gift and restores its source conversation to My History when missing.
  /// Returns true when new history entries were written.
  Future<bool> moveToHistory(
    GiftActivity activity,
    HistoryService historyService,
  ) async {
    final question = _historyQuestionFor(activity);
    final response = _historyResponseFor(activity);
    final added = await historyService.restoreGiftToHistory(
      question: question,
      response: response,
    );
    await deleteGift(activity.id);
    return added;
  }

  String _historyQuestionFor(GiftActivity activity) {
    final linked = activity.linkedQuestionText?.trim();
    if (linked != null && linked.isNotEmpty) return linked;
    return 'Gift activity: ${activity.title}';
  }

  String _historyResponseFor(GiftActivity activity) {
    final linked = activity.linkedResponseText?.trim();
    if (linked != null && linked.isNotEmpty) {
      return _appendGiftNote(linked, activity);
    }

    final buffer = StringBuffer(activity.description.trim());
    if (activity.note != null && activity.note!.trim().isNotEmpty) {
      buffer.writeln('\n\n**Note:** ${activity.note!.trim()}');
    }
    buffer.writeln('\n\n*Moved from Sharing My Gifts*');
    return buffer.toString();
  }

  String _appendGiftNote(String response, GiftActivity activity) {
    if (activity.note == null || activity.note!.trim().isEmpty) return response;
    return '$response\n\n**Gift note:** ${activity.note!.trim()}';
  }

  /// Copy gifts from a guest/anonymous UID into the current signed-in user.
  Future<int> migrateGuestGifts(String fromUid) async {
    final toUid = _auth.currentUser?.uid;
    if (toUid == null || fromUid.isEmpty || fromUid == toUid) return 0;

    try {
      final fromCol =
          _firestore.collection('users').doc(fromUid).collection('gifts');
      final snap = await fromCol.get();
      if (snap.docs.isEmpty) return 0;

      final toCol = _firestore.collection('users').doc(toUid).collection('gifts');
      var count = 0;

      for (final doc in snap.docs) {
        final data = Map<String, dynamic>.from(doc.data());
        data['userId'] = toUid;
        data['updatedAt'] = FieldValue.serverTimestamp();
        await toCol.doc(doc.id).set(data, SetOptions(merge: true));
        count++;
      }
      return count;
    } on FirebaseException catch (e) {
      // Guest gift docs belong to the previous anonymous uid; after sign-in
      // they are unreadable. Do not fail the new session.
      print('GiftService.migrateGuestGifts skipped: ${e.code} ${e.message}');
      return 0;
    } catch (e) {
      print('GiftService.migrateGuestGifts error: $e');
      return 0;
    }
  }

  /// Legacy toggle — for one-time gifts toggles completed status;
  /// for recurring gifts delegates to [completeGiftForToday].
  Future<void> toggleComplete(GiftActivity activity) async {
    if (GiftTracking.isOneTime(activity)) {
      final nextStatus = activity.status == GiftStatus.completed
          ? GiftStatus.active
          : GiftStatus.completed;
      if (nextStatus == GiftStatus.completed) {
        await completeGiftForToday(activity);
      } else {
        await saveGift(
          activity.copyWith(
            status: GiftStatus.active,
            isCompleted: false,
            completionDates: [],
            totalCompletions: 0,
            currentStreak: 0,
            lastCompleted: null,
            completedAt: null,
          ),
        );
      }
      return;
    }

    if (GiftTracking.isCompletedInPeriod(activity)) {
      return;
    }
    await completeGiftForToday(activity);
  }
}
