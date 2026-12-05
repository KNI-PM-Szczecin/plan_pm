// Link pod planem prowadzi na plan aktywnej roli na plany.am.szczecin.pl
// (student — tok, wykładowca — plan prowadzącego), a bez id (stary wpis,
// błąd, brak odpowiedzi) — na stronę główną.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plan_pm/global/widgets/official_schedule_note.dart';

void main() {
  tearDown(() => activeOfficialPlanPath = () async => null);

  test('student — adres strony planu toku', () async {
    activeOfficialPlanPath = () async => '/Plany/PlanyTokow/478';
    expect(
      await activeOfficialScheduleUrl(),
      'https://plany.am.szczecin.pl/Plany/PlanyTokow/478',
    );
  });

  test('wykładowca — adres planu prowadzącego', () async {
    activeOfficialPlanPath = () async => '/Plany/PlanyProwadzacych/773';
    expect(
      await activeOfficialScheduleUrl(),
      'https://plany.am.szczecin.pl/Plany/PlanyProwadzacych/773',
    );
  });

  test('bez id — strona główna planów', () async {
    activeOfficialPlanPath = () async => null;
    expect(await activeOfficialScheduleUrl(), kOfficialScheduleUrl);
  });

  test('błąd sieci — strona główna planów', () async {
    activeOfficialPlanPath = () async => throw const SocketException('offline');
    expect(await activeOfficialScheduleUrl(), kOfficialScheduleUrl);
  });

  test('brak odpowiedzi — po czasie strona główna planów', () async {
    activeOfficialPlanPath = () => Completer<String?>().future;
    expect(
      await activeOfficialScheduleUrl(
        timeout: const Duration(milliseconds: 10),
      ),
      kOfficialScheduleUrl,
    );
  });
}
