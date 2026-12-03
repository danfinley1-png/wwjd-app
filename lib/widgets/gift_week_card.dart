import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/app_colors.dart';
import '../core/gift_reminder_utils.dart';
import '../core/gift_tracking.dart';
import '../core/mobile_touch.dart';
import '../models/gift_activity.dart';
import 'group_brand_mark.dart';
import 'profile_avatar.dart';

/// Monday–Sunday strip for a daily Gift: today's date, the week range,
/// and a circle for each day with today highlighted.
class GiftWeekStrip extends StatelessWidget {
  const GiftWeekStrip({
    super.key,
    required this.gift,
    this.now,
  });

  final GiftActivity gift;
  final DateTime? now;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static DateTime _day(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static DateTime weekStart(DateTime day) {
    final local = _day(day);
    return local.subtract(Duration(days: local.weekday - 1));
  }

  static String dayHeader(DateTime day) =>
      DateFormat('EEEE, MMM d').format(_day(day));

  static String weekLine(DateTime day) {
    final start = weekStart(day);
    final end = start.add(const Duration(days: 6));
    final fmt = DateFormat('MMM d');
    return 'This week · ${fmt.format(start)}–${fmt.format(end)}';
  }

  @override
  Widget build(BuildContext context) {
    final today = _day(now ?? DateTime.now());
    final start = weekStart(today);
    final completed = gift.completionDates.toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dayHeader(today),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          weekLine(today),
          style: const TextStyle(
            color: AppColors.textSecondary,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: _DayCircle(
                  letter: _letters[i],
                  isToday: start.add(Duration(days: i)) == today,
                  isDone: completed.contains(
                    GiftTracking.dateKey(start.add(Duration(days: i))),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DayCircle extends StatelessWidget {
  const _DayCircle({
    required this.letter,
    required this.isToday,
    required this.isDone,
  });

  final String letter;
  final bool isToday;
  final bool isDone;

  @override
  Widget build(BuildContext context) {
    final Color fill;
    final Color foreground;
    final Border? border;
    if (isToday) {
      fill = AppColors.primaryMaroon;
      foreground = Colors.white;
      border = null;
    } else if (isDone) {
      fill = AppColors.gold.withValues(alpha: 0.22);
      foreground = AppColors.textPrimary;
      border = Border.all(color: AppColors.gold);
    } else {
      fill = Colors.white;
      foreground = AppColors.textSecondary;
      border = Border.all(color: AppColors.textSecondary.withValues(alpha: 0.35));
    }

    return Center(
      child: SizedBox(
        width: 36,
        height: 36,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: border,
          ),
          child: Center(
            child: Text(
              letter,
              style: TextStyle(
                color: foreground,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Schedule-list card for a daily Gift. Same open and complete actions as
/// [GiftsWorkTile], with the week strip under the title.
class GiftWeekCard extends StatelessWidget {
  const GiftWeekCard({
    super.key,
    required this.gift,
    required this.onComplete,
    required this.onOpen,
    this.now,
    this.brandLogoUrl,
    this.userPhotoUrl,
    this.photoCacheBustMs,
    this.loadProfileFromStorage = true,
  });

  final GiftActivity gift;
  final VoidCallback onComplete;
  final VoidCallback onOpen;
  final DateTime? now;
  final String? brandLogoUrl;
  final String? userPhotoUrl;
  final int? photoCacheBustMs;
  final bool loadProfileFromStorage;

  @override
  Widget build(BuildContext context) {
    final dueLabel = GiftTracking.dueStatusLabel(gift, now);
    final meta = [
      if (gift.isGroupGift) gift.brandLabel,
      gift.frequency,
      if (dueLabel.isNotEmpty) dueLabel,
      if (gift.hasReminder && gift.specificTime != null)
        GiftReminderUtils.formatDisplayTime(gift.specificTime),
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  gift.isGroupGift
                      ? GroupBrandMark(
                          groupName: gift.brandLabel,
                          logoUrl: brandLogoUrl ?? gift.groupLogoUrl,
                          orgId: gift.organizationId,
                          size: 40,
                        )
                      : ProfileAvatar(
                          photoUrl: userPhotoUrl,
                          radius: 20,
                          cacheBustMs: photoCacheBustMs,
                          loadFromStorageWhenEmpty: loadProfileFromStorage,
                        ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      gift.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: GiftTracking.completeActionLabel(gift),
                    onPressed: onComplete,
                    icon: const Icon(Icons.check_circle_outline),
                    style: mobileIconButtonStyle(context),
                  ),
                  IconButton(
                    tooltip: 'Open',
                    onPressed: onOpen,
                    icon: const Icon(Icons.chevron_right),
                    style: mobileIconButtonStyle(context),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
                child: GiftWeekStrip(gift: gift, now: now),
              ),
              if (meta.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 8, 0),
                  child: Text(
                    meta,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
