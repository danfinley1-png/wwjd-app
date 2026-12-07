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

  test('Dec 2 keeps St. Andrew on the Next feast line', () {
    final ref = DateTime.utc(2026, 12, 2, 16);
    final andrew = _feast(id: 'andrew-the-apostle', month: 11, day: 30);
    final faustina = _feast(id: 'faustina', month: 10, day: 5);
    final claver = _feast(id: 'peter-claver', month: 9, day: 9);
    expect(
      SaintCalendar.feastForNextLine([claver, faustina, andrew], ref)?.slug,
      'andrew-the-apostle',
    );
    expect(SaintCalendar.nextFeastSubtitle(andrew, ref), 'November 30');
  });

  test('A saint added later this year replaces the Next feast line', () {
    final ref = DateTime.utc(2026, 12, 2, 16);
    final andrew = _feast(id: 'andrew-the-apostle', month: 11, day: 30);
    final guadalupe = _feast(id: 'our-lady-of-guadalupe', month: 12, day: 12);
    expect(
      SaintCalendar.feastForNextLine([andrew, guadalupe], ref)?.slug,
      'our-lady-of-guadalupe',
    );
    expect(SaintCalendar.nextFeastSubtitle(guadalupe, ref), contains('December 12'));
    expect(SaintCalendar.nextFeastSubtitle(guadalupe, ref), startsWith('Feast in '));
  });

  test('Before November 30 Andrew is the next feast', () {
    final ref = DateTime.utc(2026, 11, 20, 16);
    final andrew = _feast(id: 'andrew-the-apostle', month: 11, day: 30);
    final faustina = _feast(id: 'faustina', month: 10, day: 5);
    expect(
      SaintCalendar.feastForNextLine([faustina, andrew], ref)?.slug,
      'andrew-the-apostle',
    );
  });

  test('In January the Next feast line moves to the earliest feast', () {
    final ref = DateTime.utc(2027, 1, 5, 16);
    final andrew = _feast(id: 'andrew-the-apostle', month: 11, day: 30);
    final claver = _feast(id: 'peter-claver', month: 9, day: 9);
    expect(
      SaintCalendar.feastForNextLine([andrew, claver], ref)?.slug,
      'peter-claver',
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
