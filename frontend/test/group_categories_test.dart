// Testy klasyfikacji grup — po jednym teście na każdy plan z przedmiotami
// obieralnymi, na realnych kodach ze snapshotu produkcji.
//
// Zgłoszenia (3×): "można wybrać tylko jeden przedmiot obieralny, przez co plan
// jest niepełny". Grupa projektowa rocznika i cała pula WIET lądowały w jednym
// worku "Inne" z pojedynczym wyborem.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:plan_pm/service/group_categories.dart';

Map<String, List<String>> loadGroupsByPlan() {
  final raw = File('test/fixtures/availability_snapshot.json').readAsStringSync();
  final json = jsonDecode(raw) as Map<String, dynamic>;
  return (json['groups'] as Map<String, dynamic>).map(
    (key, value) => MapEntry(key, (value as List).cast<String>()),
  );
}

void main() {
  final groupsByPlan = loadGroupsByPlan();

  // Plany, w których uczelnia wystawia pulę obieralnych — tylko tam student
  // musi zaznaczyć kilka pozycji naraz.
  final plansWithElectives = groupsByPlan.entries
      .where((e) => e.value.any((g) => classifyGroup(g) == GroupKind.elective))
      .map((e) => e.key)
      .toList()
    ..sort();

  test('snapshot w ogóle zawiera plany z obieralnymi', () {
    expect(plansWithElectives, isNotEmpty);
  });

  group('plan z przedmiotami obieralnymi', () {
    for (final plan in plansWithElectives) {
      test(plan, () {
        final groups = groupsByPlan[plan]!;
        final sections = buildGroupSections(groups);

        // Nic nie ginie po drodze.
        expect(
          sections.expand((s) => s.entries).map((e) => e.full).toSet(),
          groups.toSet(),
        );

        final elective = sections.singleWhere(
          (s) => s.kind == GroupKind.elective,
        );
        expect(elective.entries, isNotEmpty);
        for (final entry in elective.entries) {
          expect(
            entry.pool.toUpperCase(),
            startsWith('WIET'),
            reason: '${entry.code} nie pochodzi z puli obieralnych',
          );
        }

        // Grupy rocznika mają własne sekcje, bez obieralnych w środku — także
        // projektowa, która wcześniej konkurowała o ten sam slot co obieralne.
        for (final section in sections.where((s) => s.kind != GroupKind.elective)) {
          for (final entry in section.entries) {
            expect(entry.pool.toUpperCase(), isNot(startsWith('WIET')));
          }
        }

        // Nic nie zostaje w koszu "Inne" — każdy kod ma rozpoznany typ.
        expect(
          sections.where((s) => s.kind == GroupKind.other),
          isEmpty,
          reason: 'nierozpoznany kod grupy w planie $plan',
        );
      });
    }
  });

  group('plan bez obieralnych', () {
    final plansWithout = groupsByPlan.keys
        .where((k) => !plansWithElectives.contains(k))
        .toList()
      ..sort();

    test('żaden nie dostaje sekcji obieralnych', () {
      expect(plansWithout, isNotEmpty);
      for (final plan in plansWithout) {
        final sections = buildGroupSections(groupsByPlan[plan]!);
        expect(
          sections.where((s) => s.kind == GroupKind.elective),
          isEmpty,
          reason: plan,
        );
      }
    });

    // Uczelnia dzieli zwykłe grupy per przedmiot: AiR 1. rok ma P01–P06 i
    // student jest w kilku projektowych naraz — sekcja musi je wszystkie
    // wystawić do zaznaczenia, nie jeden slot.
    test('AiR 1. rok: sześć grup projektowych w jednej sekcji', () {
      final sections = buildGroupSections(
        groupsByPlan['Automatyka i robotyka|1|S|inż.']!,
      );
      final project = sections.singleWhere((s) => s.kind == GroupKind.project);
      expect(project.entries.map((e) => e.code), [
        'P01',
        'P02',
        'P03',
        'P04',
        'P05',
        'P06',
      ]);
    });
  });

  group('klasyfikacja kodów', () {
    test('rozpoznaje typy grup rocznika', () {
      expect(classifyGroup('A01/LTZ/2024/2025 ZS'), GroupKind.auditorium);
      expect(classifyGroup('C01/LTZ/2024/2025 ZS'), GroupKind.classes);
      expect(classifyGroup('L02/ESO/2024/2025 ZS'), GroupKind.labs);
      expect(classifyGroup('P01/LTZ/2024/2025 ZS'), GroupKind.project);
      expect(classifyGroup('SYM02/ESO/2024/2025 ZS'), GroupKind.simulator);
    });

    test('rozpoznaje obieralne po kodzie i po puli', () {
      expect(classifyGroup('P0A04/WIET/2024/2025 ZS'), GroupKind.elective);
      expect(classifyGroup('P0L04A/WIET/2024/2025 ZS'), GroupKind.elective);
      expect(classifyGroup('P0C03B/WIET/2024/2025 ZS'), GroupKind.elective);
      expect(classifyGroup('A01/WIET MGR/2025/2026 LS'), GroupKind.elective);
    });

    test('grupa projektowa rocznika nie jest obieralną', () {
      // "P01" vs "P0A01" — jedyna różnica to litera typu po numerze puli.
      expect(classifyGroup('P01/LTZ/2024/2025 ZS'), isNot(GroupKind.elective));
      expect(classifyGroup('P02/ESW/2023/2024 ZS'), isNot(GroupKind.elective));
    });

    test('nieznany kod nie wywraca ekranu', () {
      expect(classifyGroup('XYZ9/ABC/2024/2025 ZS'), GroupKind.other);
      expect(classifyGroup('bezukośnika'), GroupKind.other);
    });
  });

  group('budowanie sekcji', () {
    test('kolejność: rocznik najpierw, obieralne na końcu', () {
      final sections = buildGroupSections([
        'P0A04/WIET/2024/2025 ZS',
        'L01/LTZ/2024/2025 ZS',
        'A01/LTZ/2024/2025 ZS',
        'P01/LTZ/2024/2025 ZS',
        'C01/LTZ/2024/2025 ZS',
      ]);
      expect(sections.map((s) => s.kind), [
        GroupKind.auditorium,
        GroupKind.classes,
        GroupKind.labs,
        GroupKind.project,
        GroupKind.elective,
      ]);
    });

    test('sortuje po numerze, nie alfabetycznie', () {
      final sections = buildGroupSections([
        'L10/INF/2025/2026 ZS',
        'L02/INF/2025/2026 ZS',
        'L01/INF/2025/2026 ZS',
      ]);
      expect(
        sections.single.entries.map((e) => e.code),
        ['L01', 'L02', 'L10'],
      );
    });

    test('pomija puste wpisy', () {
      expect(buildGroupSections(['', '   ']), isEmpty);
    });
  });

  // Uczelnia miejscami wpisuje wielką literę O zamiast zera. Kody poniżej są
  // 1:1 ze scrape'u z 24.09.2026. Z literą O grupa laboratoryjna lądowała w
  // "Inne" (zgłoszenie z TestFlight, PSM 4. rok), a rocznik OiZwGM, w którym
  // O mają WSZYSTKIE kody, dostawał jedną sekcję "Inne" z pojedynczym wyborem.
  group('litera O zamiast zera w kodzie', () {
    test('PSM 4. rok: LO2 i LO3 są laboratoriami, obok L01', () {
      final sections = buildGroupSections([
        'A01/PSM/2023/2024 ZS',
        'L01/PSM/2023/2024 ZS',
        'LO2/PSM/2023/2024 ZS',
        'LO3/PSM/2023/2024 ZS',
      ]);
      expect(sections.map((s) => s.kind), [GroupKind.auditorium, GroupKind.labs]);
      expect(
        sections.last.entries.map((e) => e.code),
        ['L01', 'LO2', 'LO3'],
        reason: 'etykieta zostaje taka, jak na stronie uczelni',
      );
    });

    test('OiZwGM: każdy kod z O trafia do swojej sekcji', () {
      final sections = buildGroupSections([
        'AO1/OiZwGM/2024/2025 ZS',
        'CO1/OiZwGM/2024/2025 ZS',
        'LO1/OiZwGM/2024/2025 ZS',
        'PO1/OiZwGM/2024/2025 ZS',
      ]);
      expect(sections.map((s) => s.kind), [
        GroupKind.auditorium,
        GroupKind.classes,
        GroupKind.labs,
        GroupKind.project,
      ]);
    });

    test('wartość z bazy zostaje nietknięta', () {
      // Po niej idzie inFilter("group", …) — poprawiona "L02" nie trafiłaby
      // w żaden wiersz.
      final entry = buildGroupSections(['LO2/PSM/2023/2024 ZS']).single.entries.single;
      expect(entry.full, 'LO2/PSM/2023/2024 ZS');
    });
  });

  group('classTypeOf — typ zajęć na karcie i w kluczu notatki', () {
    test('zwykła grupa: litera kodu', () {
      expect(classTypeOf('L01/WI-S/2024'), GroupKind.labs);
      expect(classTypeOf('A01/LTZ/2025'), GroupKind.auditorium);
      expect(classTypeOf('C02/PSM/2023'), GroupKind.classes);
      expect(classTypeOf('P01/LTZ/2024'), GroupKind.project);
      expect(classTypeOf('LO2/PSM/2023'), GroupKind.labs);
    });

    test('obieralna: litera po numerze puli, nigdy elective', () {
      expect(classTypeOf('P0A04/WIET/2024/2025 ZS'), GroupKind.auditorium);
      expect(classTypeOf('P0C03B/WIET/2024/2025 ZS'), GroupKind.classes);
      expect(classTypeOf('P0L04A/WIET/2024/2025 ZS'), GroupKind.labs);
    });

    test('każda obieralna ze snapshotu produkcji ma typ inny niż „inne"', () {
      final electives = groupsByPlan.values
          .expand((groups) => groups)
          .where((g) => classifyGroup(g) == GroupKind.elective);
      expect(electives, isNotEmpty);
      for (final group in electives) {
        expect(classTypeOf(group), isNot(GroupKind.other), reason: group);
        expect(classTypeOf(group), isNot(GroupKind.elective), reason: group);
      }
    });

    test('scalone grupy wykładowcy: liczy się pierwsza', () {
      expect(classTypeOf('L01,L02'), GroupKind.labs);
    });
  });
}
