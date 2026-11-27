// Klasyfikacja grup zajęciowych na sekcje ekranu wyboru grup.
//
// Kod grupy wygląda tak: "P0A04/WIET/2024/2025 ZS" — kod / pula / rocznik.
// Z kodu czytamy typ zajęć, z puli to, czy grupa należy do rocznika studenta,
// czy do wydziałowej puli przedmiotów obieralnych.
//
// Po co osobna klasyfikacja: ekran grupował po PIERWSZEJ LITERZE kodu i pozwalał
// zaznaczyć jedną pozycję w kategorii. Grupa projektowa ("P01/LTZ") i wszystkie
// obieralne ("P0A04/WIET") lądowały więc w jednym worku "Inne" i student wybierał
// jedną z kilkunastu — stąd trzy zgłoszenia o niepełnym planie.
//
// Każda sekcja jest wielokrotnego wyboru. Początkowo tylko obieralne, ale
// uczelnia dzieli też zwykłe grupy per przedmiot (np. Automatyka i Robotyka:
// P01–P06, student jest w kilku projektowych naraz), więc jeden slot na rodzaj
// zajęć znów dawał niepełny plan.

/// Typ sekcji na ekranie wyboru grup.
enum GroupKind { auditorium, classes, labs, project, simulator, elective, other }

// Obieralne: "P" + numer puli + litera typu (+ numer), np. P0A04, P0L04A, P0C03B.
// Zwykła grupa projektowa ("P01") nie ma litery po numerze, więc tu nie wpada.
final RegExp _electiveCode = RegExp(r'^P\d+[A-Za-z]', caseSensitive: false);

// Wydziałowa pula przedmiotów obieralnych ("WIET", "WIET MGR").
const String _electivePool = "WIET";

/// Jedna grupa gotowa do wyświetlenia.
class GroupEntry {
  const GroupEntry({
    required this.full,
    required this.code,
    required this.pool,
    required this.kind,
  });

  /// Pełna wartość z bazy — to ona trafia do `Student.selectedGroups`.
  final String full;

  /// Część przed pierwszym "/" — etykieta przycisku, np. "P0A04".
  final String code;

  /// Druga część, czyli pula/tok, np. "LTZ" albo "WIET".
  final String pool;

  final GroupKind kind;
}

/// Sekcja ekranu: grupy jednego typu. W każdej wolno zaznaczyć kilka.
class GroupSection {
  const GroupSection({required this.kind, required this.entries});

  final GroupKind kind;
  final List<GroupEntry> entries;
}

String groupCodeOf(String group) => group.split("/").first.trim();

String groupPoolOf(String group) {
  final parts = group.split("/");
  return parts.length > 1 ? parts[1].trim() : "";
}

// Uczelnia miejscami wpisuje wielką literę O zamiast zera: "LO2", "AO1", "PO1"
// (scrape z 24.09.2026, m.in. PSM 2023/24 i cały rocznik OiZwGM). Litera
// typu się wtedy "wydłuża" ("LO" zamiast "L") i grupa wypadała do "Inne".
// O przed cyfrą to w kodzie zawsze zero — żaden typ zajęć ani obieralnych nie
// używa O jako litery. Tylko do KLASYFIKACJI: `full` i etykieta zostają jak w
// bazie, bo po nich idzie inFilter("group", …) i to widzi student na stronie
// uczelni.
String _codeForClassification(String code) =>
    code.replaceAll(RegExp(r'[Oo](?=\d)'), '0');

/// Typ zajęć wyczytany z kodu grupy.
GroupKind classifyGroup(String group) {
  final code = _codeForClassification(groupCodeOf(group));
  final pool = groupPoolOf(group);

  if (_electiveCode.hasMatch(code) ||
      pool.toUpperCase().startsWith(_electivePool)) {
    return GroupKind.elective;
  }

  final letters = RegExp(r'^[A-Za-z]+').firstMatch(code)?.group(0) ?? "";
  return switch (letters.toUpperCase()) {
    "A" => GroupKind.auditorium,
    "C" => GroupKind.classes,
    "L" => GroupKind.labs,
    "P" => GroupKind.project,
    "SYM" => GroupKind.simulator,
    _ => GroupKind.other,
  };
}

/// Typ zajęć grupy na karcie zajęć i w notatkach — jak [classifyGroup], ale
/// grupa obieralna ma typ wyczytany z litery po numerze puli (P0**A**04 to
/// audytorium, P0**L**06 laboratorium). Nigdy nie zwraca [GroupKind.elective].
/// Scalone grupy wykładowcy ("L01,L02") mają jeden typ — liczy się pierwsza.
GroupKind classTypeOf(String group) {
  final code = _codeForClassification(groupCodeOf(group.split(",").first));
  // Typ zależy tylko od kodu, nie od puli: grupa z puli WIET o zwykłym
  // kodzie (L01) to nadal laboratorium. Kod obieralnego niesie typ w literze
  // po numerze puli (P0L06), zwykły — w literach na początku (L01).
  final letters = _electiveCode.hasMatch(code)
      ? RegExp(r'^P\d+([A-Za-z]+)').firstMatch(code)!.group(1)!
      : RegExp(r'^[A-Za-z]+').firstMatch(code)?.group(0) ?? "";
  return switch (letters.toUpperCase()) {
    "A" => GroupKind.auditorium,
    "C" => GroupKind.classes,
    "L" => GroupKind.labs,
    "P" => GroupKind.project,
    "SYM" => GroupKind.simulator,
    _ => GroupKind.other,
  };
}

// Kolejność sekcji na ekranie. Obieralne na końcu, bo są opcjonalne i najdłuższe.
const List<GroupKind> _order = [
  GroupKind.auditorium,
  GroupKind.classes,
  GroupKind.labs,
  GroupKind.project,
  GroupKind.simulator,
  GroupKind.other,
  GroupKind.elective,
];

/// Sortuje grupy po numerze w kodzie, a przy remisie alfabetycznie.
int compareGroupCodes(String a, String b) {
  final numberA = RegExp(r'\d+').firstMatch(a);
  final numberB = RegExp(r'\d+').firstMatch(b);
  if (numberA != null && numberB != null) {
    final byNumber = int.parse(numberA.group(0)!)
        .compareTo(int.parse(numberB.group(0)!));
    if (byNumber != 0) return byNumber;
  }
  return a.compareTo(b);
}

/// Buduje sekcje ekranu z surowej listy grup zwróconej przez backend.
List<GroupSection> buildGroupSections(List<String> groups) {
  final Map<GroupKind, List<GroupEntry>> byKind = {};
  for (final group in groups) {
    if (group.trim().isEmpty) continue;
    final kind = classifyGroup(group);
    byKind.putIfAbsent(kind, () => []).add(
      GroupEntry(
        full: group,
        code: groupCodeOf(group),
        pool: groupPoolOf(group),
        kind: kind,
      ),
    );
  }

  final sections = <GroupSection>[];
  for (final kind in _order) {
    final entries = byKind[kind];
    if (entries == null || entries.isEmpty) continue;
    entries.sort((a, b) => compareGroupCodes(a.code, b.code));
    sections.add(GroupSection(kind: kind, entries: entries));
  }
  return sections;
}
