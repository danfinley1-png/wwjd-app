import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../models/saint_video.dart';

/// Civil calendar for saint feasts in America/New_York.
class SaintCalendar {
  SaintCalendar._();

  static bool _initialized = false;

  static void ensureInitialized() {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _initialized = true;
  }

  static tz.Location get _newYork {
    ensureInitialized();
    return tz.getLocation('America/New_York');
  }

  static tz.TZDateTime todayInNewYork([DateTime? reference]) {
    final base = reference ?? DateTime.now();
    final utc = base.toUtc();
    return tz.TZDateTime.from(utc, _newYork);
  }

  static bool hasFeastDate(SaintEntry saint) =>
      saint.feastMonth != null &&
      saint.feastDayOfMonth != null &&
      saint.feastMonth! >= 1 &&
      saint.feastMonth! <= 12 &&
      saint.feastDayOfMonth! >= 1 &&
      saint.feastDayOfMonth! <= 31;

  static bool isFeastToday(SaintEntry saint, [DateTime? reference]) {
    if (!hasFeastDate(saint)) return false;
    final today = todayInNewYork(reference);
    return saint.feastMonth == today.month &&
        saint.feastDayOfMonth == today.day;
  }

  /// Days until next occurrence of this feast (0 if today).
  static int daysUntilFeast(SaintEntry saint, [DateTime? reference]) {
    if (!hasFeastDate(saint)) return 9999;
    final today = todayInNewYork(reference);
    final thisYear = tz.TZDateTime(
      _newYork,
      today.year,
      saint.feastMonth!,
      saint.feastDayOfMonth!,
    );
    var target = thisYear;
    if (target.isBefore(today)) {
      target = tz.TZDateTime(
        _newYork,
        today.year + 1,
        saint.feastMonth!,
        saint.feastDayOfMonth!,
      );
    }
    return target.difference(today).inDays;
  }

  static int compareFeastOrder(SaintEntry a, SaintEntry b) {
    final sortA = a.sortDate?.trim().isNotEmpty == true
        ? a.sortDate!.trim()
        : _sortKeyFromFeast(a);
    final sortB = b.sortDate?.trim().isNotEmpty == true
        ? b.sortDate!.trim()
        : _sortKeyFromFeast(b);
    if (sortA != null && sortB != null) {
      return sortA.compareTo(sortB);
    }
    final daysA = daysUntilFeast(a);
    final daysB = daysUntilFeast(b);
    if (daysA != daysB) return daysA.compareTo(daysB);
    return a.name.compareTo(b.name);
  }

  static String? _sortKeyFromFeast(SaintEntry saint) {
    if (!hasFeastDate(saint)) return null;
    return '${saint.feastMonth!.toString().padLeft(2, '0')}-'
        '${saint.feastDayOfMonth!.toString().padLeft(2, '0')}';
  }

  static List<SaintEntry> publishedFeastFilms(List<SaintEntry> all) {
    return all.where((s) => s.isPublished && s.isFeastFilm).toList()
      ..sort(compareFeastOrder);
  }

  static SaintEntry? saintForToday(
    List<SaintEntry> published, [
    DateTime? reference,
  ]) {
    for (final saint in publishedFeastFilms(published)) {
      if (isFeastToday(saint, reference)) return saint;
    }
    return null;
  }

  /// Latest published feast on or before today.
  ///
  /// In January, before the earliest feast date, this is the latest-dated
  /// saint from the previous calendar year.
  static SaintEntry? mostRecentFeast(
    List<SaintEntry> published, [
    DateTime? reference,
  ]) {
    final today = todayInNewYork(reference);
    final todayKey = today.month * 100 + today.day;
    SaintEntry? onOrBefore;
    var onOrBeforeKey = -1;
    SaintEntry? latest;
    var latestKey = -1;
    for (final saint in publishedFeastFilms(published)) {
      if (!hasFeastDate(saint)) continue;
      final key = saint.feastMonth! * 100 + saint.feastDayOfMonth!;
      if (key > latestKey || (key == latestKey && saint.name.compareTo(latest?.name ?? '') < 0)) {
        latestKey = key;
        latest = saint;
      }
      if (key > todayKey) continue;
      if (key > onOrBeforeKey ||
          (key == onOrBeforeKey && saint.name.compareTo(onOrBefore?.name ?? '') < 0)) {
        onOrBeforeKey = key;
        onOrBefore = saint;
      }
    }
    return onOrBefore ?? latest;
  }

  /// Calendar-day distance to the next occurrence, midnight to midnight in New York.
  static int calendarDaysUntilFeast(SaintEntry saint, [DateTime? reference]) {
    if (!hasFeastDate(saint)) return 9999;
    final today = todayInNewYork(reference);
    final todayMidnight = tz.TZDateTime(_newYork, today.year, today.month, today.day);
    var target = tz.TZDateTime(
      _newYork,
      today.year,
      saint.feastMonth!,
      saint.feastDayOfMonth!,
    );
    if (target.isBefore(todayMidnight)) {
      target = tz.TZDateTime(
        _newYork,
        today.year + 1,
        saint.feastMonth!,
        saint.feastDayOfMonth!,
      );
    }
    return target.difference(todayMidnight).inDays;
  }

  /// Next feast only when it falls within [withinDays]. Far next-year dates are omitted.
  static SaintEntry? nextFeastWithinDays(
    List<SaintEntry> published, {
    int withinDays = 30,
    DateTime? reference,
  }) {
    SaintEntry? best;
    var bestDays = withinDays + 1;
    for (final saint in publishedFeastFilms(published)) {
      if (isFeastToday(saint, reference)) continue;
      final days = calendarDaysUntilFeast(saint, reference);
      if (days < 1 || days > withinDays) continue;
      if (days < bestDays ||
          (days == bestDays && saint.name.compareTo(best?.name ?? '') < 0)) {
        bestDays = days;
        best = saint;
      }
    }
    return best;
  }

  static SaintEntry? nextUpcomingSaint(
    List<SaintEntry> published, [
    DateTime? reference,
  ]) {
    final films = publishedFeastFilms(published);
    SaintEntry? best;
    var bestDays = 9999;
    for (final saint in films) {
      if (isFeastToday(saint, reference)) continue;
      final days = daysUntilFeast(saint, reference);
      if (days < bestDays) {
        bestDays = days;
        best = saint;
      }
    }
    return best;
  }

  static String feastLabel(SaintEntry saint) {
    if (!hasFeastDate(saint)) {
      return saint.feastDayLabel.trim();
    }
    const months = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final month = months[saint.feastMonth!];
    final rank = saint.rank.trim();
    if (rank.isNotEmpty) {
      return '$month ${saint.feastDayOfMonth} · ${rank[0].toUpperCase()}${rank.substring(1)}';
    }
    return '$month ${saint.feastDayOfMonth}';
  }
}
