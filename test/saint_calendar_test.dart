import 'package:flutter_test/flutter_test.dart';
import 'package:wwjd_app/core/saints/saint_calendar.dart';
import 'package:wwjd_app/models/saint_video.dart';

SaintEntry _feast({
  required String id,
  required int month,
  required int day,
  String sortDate = '',
}) {
  return SaintEntry(
    id: id,
    name: id,
    feastDay: '',
    summary: '',
    segments: SaintEntry.emptySegments(),
    status: SaintPublishStatus.draft,
    feastMonth: month,
    feastDayOfMonth: day,
    publishedFlag: true,
    videoPortraitUrl: 'https://example.com/v.mp4',
    sortDate: sortDate.isEmpty ? '2026-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}' : sortDate,
  );
}

void main() {
  setUpAll(SaintCalendar.ensureInitialized);

  test('Sep 23 selects Pio as today', () {
    final ref = DateTime.utc(2026, 9, 23, 16);
    final pio = _feast(id: 'pio-pietrelcina', month: 9, day: 23);
    final claver = _feast(id: 'peter-claver', month: 9, day: 9);
    expect(SaintCalendar.isFeastToday(pio, ref), isTrue);
    expect(SaintCalendar.isFeastToday(claver, ref), isFalse);
    expect(SaintCalendar.saintForToday([pio, claver], ref)?.slug, 'pio-pietrelcina');
  });

  test('Before Sep 23 Claver is past; Pio is upcoming', () {
    final ref = DateTime.utc(2026, 9, 10, 16);
    final pio = _feast(id: 'pio-pietrelcina', month: 9, day: 23);
    final claver = _feast(id: 'peter-claver', month: 9, day: 9);
    expect(SaintCalendar.saintForToday([pio, claver], ref), isNull);
    expect(SaintCalendar.nextUpcomingSaint([pio, claver], ref)?.slug, 'pio-pietrelcina');
    expect(SaintCalendar.daysUntilFeast(pio, ref), 12);
  });

  test('Dec 9 features Ambrose and hides a next-year feast', () {
    final ref = DateTime.utc(2026, 12, 9, 16);
    final ambrose = _feast(id: 'ambrose', month: 12, day: 7);
    final andrew = _feast(id: 'andrew-the-apostle', month: 11, day: 30);
    final claver = _feast(id: 'peter-claver', month: 9, day: 9);
    expect(SaintCalendar.saintForToday([ambrose, claver], ref), isNull);
    expect(
      SaintCalendar.mostRecentFeast([claver, andrew, ambrose], ref)?.slug,
      'ambrose',
    );
    expect(
      SaintCalendar.nextFeastWithinDays([claver, andrew, ambrose], reference: ref),
      isNull,
    );
    expect(SaintCalendar.calendarDaysUntilFeast(claver, ref) > 30, isTrue);
  });

  test('Dec 8 and 9 still treat Ambrose as the most recent feast', () {
    final ambrose = _feast(id: 'ambrose', month: 12, day: 7);
    final claver = _feast(id: 'peter-claver', month: 9, day: 9);
    for (final day in [8, 9]) {
      final ref = DateTime.utc(2026, 12, day, 16);
      expect(
        SaintCalendar.mostRecentFeast([claver, ambrose], ref)?.slug,
        'ambrose',
      );
    }
  });

  test('January before the first feast uses last year’s latest saint', () {
    final ref = DateTime.utc(2027, 1, 5, 16);
    final ambrose = _feast(id: 'ambrose', month: 12, day: 7);
    final claver = _feast(id: 'peter-claver', month: 9, day: 9);
    expect(SaintCalendar.mostRecentFeast([claver, ambrose], ref)?.slug, 'ambrose');
    expect(
      SaintCalendar.nextFeastWithinDays([claver, ambrose], reference: ref),
      isNull,
    );
  });

  test('a feast within 30 days is the next feast line', () {
    final ref = DateTime.utc(2026, 11, 20, 16);
    final faustina = _feast(id: 'faustina', month: 10, day: 5);
    final andrew = _feast(id: 'andrew-the-apostle', month: 11, day: 30);
    expect(SaintCalendar.mostRecentFeast([faustina, andrew], ref)?.slug, 'faustina');
    expect(
      SaintCalendar.nextFeastWithinDays([faustina, andrew], reference: ref)?.slug,
      'andrew-the-apostle',
    );
  });

  test('Sep 29 selects Holy Archangels as today', () {
    final ref = DateTime.utc(2026, 9, 29, 16);
    final archangels = _feast(id: 'holy-archangels', month: 9, day: 29);
    final pio = _feast(id: 'pio-pietrelcina', month: 9, day: 23);
    expect(SaintCalendar.isFeastToday(archangels, ref), isTrue);
    expect(SaintCalendar.saintForToday([pio, archangels], ref)?.slug, 'holy-archangels');
  });
}
