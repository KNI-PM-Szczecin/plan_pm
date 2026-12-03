// Link pod planem prowadzi na stronę planu studenta na plany.am.szczecin.pl,
// a bez id (wykładowca, stary plan, błąd, brak odpowiedzi) — na stronę główną.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plan_pm/global/widgets/official_schedule_note.dart';

void main() {
  tearDown(() => activePlanFlowId = () async => null);

  test('znane id planu daje adres strony planu', () async {
    activePlanFlowId = () async => 478;
    expect(
      await activeOfficialScheduleUrl(),
      'https://plany.am.szczecin.pl/Plany/PlanyTokow/478',
    );
  });

  test('bez id — strona główna planów', () async {
    activePlanFlowId = () async => null;
    expect(await activeOfficialScheduleUrl(), kOfficialScheduleUrl);
  });

  test('błąd sieci — strona główna planów', () async {
    activePlanFlowId = () async => throw const SocketException('offline');
    expect(await activeOfficialScheduleUrl(), kOfficialScheduleUrl);
  });

  test('brak odpowiedzi — po czasie strona główna planów', () async {
    activePlanFlowId = () => Completer<int?>().future;
    expect(
      await activeOfficialScheduleUrl(
        timeout: const Duration(milliseconds: 10),
      ),
      kOfficialScheduleUrl,
    );
  });
}
