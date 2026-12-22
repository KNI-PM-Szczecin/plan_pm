// Wybrany dzień planu zajęć. Wspólny dla trzech miejsc, które leżą w różnych
// częściach drzewa: strzałek tygodnia w pasku tytułu ([AppLargeTitleBar] w
// powłoce), daty i pigułki dni nad listą ([DaySelection]) oraz samej listy
// ([LecturesPage]). Tworzy go powłoka i podaje obu stronom.
import 'package:flutter/material.dart';
import 'package:plan_pm/global/models/app_mode.dart';
import 'package:plan_pm/global/models/student.dart';
import 'package:plan_pm/global/notifiers/notifiers.dart';
import 'package:plan_pm/pages/lectures/utils/lecture_utils.dart' as utils;

class LecturesDateController extends ChangeNotifier {
  LecturesDateController({DateTime? now})
    : currentDate = utils.adjustInitialDate(_studyMode, now ?? DateTime.now()) {
    sevenDayModeNotifier.addListener(_fitVisibleDays);
  }

  /// Wykładowca nie ma trybu zaocznego — logika stacjonarna (pomijamy tylko
  /// weekend).
  static StudyMode? get _studyMode => AppModeManager.current == AppMode.lecturer
      ? StudyMode.stationary
      : Student.studyMode;

  DateTime currentDate;

  /// Kierunek ostatniej zmiany daty (1 = później, -1 = wcześniej) — w tę
  /// stronę przesuwają się dni w pigułce i lista zajęć.
  int direction = 1;

  /// Indeks wybranego dnia tygodnia (0 = poniedziałek).
  int get selectedDay => currentDate.weekday - 1;

  /// Dni widoczne w pigułce dla bieżącego trybu.
  List<int> get visibleDays =>
      utils.visibleDayIndices(Student.studyMode, sevenDayModeNotifier.value);

  DateTime dateOfDay(int index) {
    final weekStart = currentDate.subtract(
      Duration(days: currentDate.weekday - 1),
    );
    return weekStart.add(Duration(days: index));
  }

  void selectDay(int index) {
    final date = dateOfDay(index);
    if (DateUtils.isSameDay(date, currentDate)) return;
    direction = date.isAfter(currentDate) ? 1 : -1;
    currentDate = date;
    notifyListeners();
  }

  /// Wraca na dzień, od którego plan startuje (dziś; w weekend poniedziałek,
  /// w trybie zaocznym najbliższy piątek) — tapnięcie zakładki Zajęcia w
  /// dolnym pasku. Tryb liczony od nowa, bo rola mogła się zmienić.
  void goToToday({DateTime? now}) {
    final today = utils.adjustInitialDate(_studyMode, now ?? DateTime.now());
    if (DateUtils.isSameDay(today, currentDate)) return;
    direction = today.isAfter(currentDate) ? 1 : -1;
    currentDate = today;
    notifyListeners();
  }

  void nextWeek() => _shiftWeek(utils.nextWeek, 1);

  void previousWeek() => _shiftWeek(utils.previousWeek, -1);

  void _shiftWeek(DateTime Function(DateTime) shift, int newDirection) {
    direction = newDirection;
    currentDate = shift(currentDate);
    notifyListeners();
  }

  // Po zmianie trybu 7-dniowego wybrany dzień może zniknąć z pigułki (np.
  // sobota po wyłączeniu) — przeskakujemy do najbliższego widocznego.
  void _fitVisibleDays() {
    final indices = visibleDays;
    if (indices.contains(selectedDay)) return;
    final nearest = indices.reduce(
      (a, b) => (a - selectedDay).abs() <= (b - selectedDay).abs() ? a : b,
    );
    selectDay(nearest);
  }

  @override
  void dispose() {
    sevenDayModeNotifier.removeListener(_fitVisibleDays);
    super.dispose();
  }
}
