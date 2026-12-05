// Powrót planu na dzisiejszy dzień po tapnięciu zakładki Zajęcia.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/pages/lectures/utils/lectures_date_controller.dart';

void main() {
  // Czwartek.
  final thursday = DateTime(2026, 12, 3, 10);

  setUp(() {
    AppModeManager.current = AppMode.student;
    Student.studyMode = StudyMode.stationary;
  });

  test('goToToday wraca z przyszłego tygodnia i cofa animację', () {
    final dates = LecturesDateController(now: thursday);
    dates.nextWeek();
    dates.nextWeek();
    dates.selectDay(0);

    var notified = 0;
    dates.addListener(() => notified++);
    dates.goToToday(now: thursday);

    expect(DateUtils.isSameDay(dates.currentDate, thursday), isTrue);
    expect(dates.direction, -1);
    expect(notified, 1);
    dates.dispose();
  });

  test('goToToday wraca też z przeszłości', () {
    final dates = LecturesDateController(now: thursday);
    dates.previousWeek();
    dates.goToToday(now: thursday);

    expect(DateUtils.isSameDay(dates.currentDate, thursday), isTrue);
    expect(dates.direction, 1);
    dates.dispose();
  });

  test('goToToday na dzisiejszym dniu nic nie przebudowuje', () {
    final dates = LecturesDateController(now: thursday);
    var notified = 0;
    dates.addListener(() => notified++);
    dates.goToToday(now: thursday.add(const Duration(hours: 3)));

    expect(notified, 0);
    dates.dispose();
  });

  test('w weekend stacjonarne wracają na poniedziałek', () {
    final saturday = DateTime(2026, 12, 5, 12);
    final dates = LecturesDateController(now: saturday);
    dates.nextWeek();
    dates.goToToday(now: saturday);

    expect(
      DateUtils.isSameDay(dates.currentDate, DateTime(2026, 12, 7)),
      isTrue,
    );
    dates.dispose();
  });

  test('zaoczne wracają na najbliższy piątek', () {
    Student.studyMode = StudyMode.notStationary;
    final dates = LecturesDateController(now: thursday);
    dates.nextWeek();
    dates.goToToday(now: thursday);

    expect(
      DateUtils.isSameDay(dates.currentDate, DateTime(2026, 12, 4)),
      isTrue,
    );
    dates.dispose();
  });
}
