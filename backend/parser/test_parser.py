import json
import os
import shutil
import pytest
from parser import Parser

INPUT = "./output/scrapper.json"


@pytest.fixture
def scrapper_output(tmp_path):
    if not os.path.exists(INPUT):
        pytest.skip(f"{INPUT} not found — run scrapper first")
    shutil.copy(INPUT, tmp_path / "scrapper.json")
    return str(tmp_path)


def test_parser_runs(scrapper_output):
    p = Parser(input="scrapper.json", output=scrapper_output)
    p.run()
    assert os.path.exists(os.path.join(scrapper_output, "parser.json"))


# --- Testy dla sala_idx w normalizeClasses ---

@pytest.fixture
def scrapper_with_duplicate_room(tmp_path):
    """Dane scrapera gdzie sala to ta sama sala dwa razy z \xa0 przed przecinkiem."""
    data = [
        {
            "Plan dla toku": "Programowanie systemów multimedialnych S inż. 3.50 2024/2025 zima",
            "Data zajęć": "2025.01.20 poniedziałek",
            "Czas od": "9:45",
            "Czas do": "10:30",
            "Liczba godzin": "1h00m",
            "Grupy": "L01/PSM/2024/2025 ZS",
            "Przedmiot": "Projektowanie analiz przestrzennych",
            "Forma zajęć": "Labor",
            "Sala": "Żołnierska 5\xa0, Żołnierska 5",
            "Prowadzący": "dr inż. Jan Kowalski",
            "Forma zaliczenia": "Zaliczenie ocena",
            "Uwagi": ""
        }
    ]
    path = tmp_path / "scrapper.json"
    path.write_text(json.dumps(data), encoding="utf-8")
    return str(tmp_path)


def test_duplicate_room_with_nbsp_resolves_to_single_room(scrapper_with_duplicate_room):
    """
    Reprodukuje buga z planem 457: sala 'Żołnierska 5\xa0, Żołnierska 5'
    (ta sama sala dwa razy z non-breaking space) powinna być sparsowana do
    jednej sali 'Żołnierska 5', a nie zwracać None.
    """
    p = Parser(input="scrapper.json", output=scrapper_with_duplicate_room)
    p.getTokAndPlan()

    classes = p.sched.classes
    rooms = p.sched.rooms

    assert len(classes) == 1
    room_idx = classes[0]["Sala"]
    assert room_idx is not None, (
        "Sala powinna być rozpoznana jako 'Żołnierska 5', a nie None. "
        "Bug: normalizeClasses szukało oryginalnego stringa zamiast sparsowanego."
    )
    assert rooms[room_idx]["room"] == "5", f"Numer sali powinien być '5', dostano: {rooms[room_idx]}"


def test_parseRooms_deduplicates_nbsp_duplicates():
    """
    parseRooms powinno stripować \xa0 i deduplikować tę samą salę.
    """
    result = Parser.parseRooms("Żołnierska 5\xa0, Żołnierska 5")
    assert result == ["Żołnierska 5"], f"Oczekiwano ['Żołnierska 5'], dostano: {result}"


# --- Testy dla parseTeachers ---

def test_parseTeachers_single_dr():
    p = Parser.__new__(Parser)
    result = p.parseTeachers("dr inż. Jan Kowalski")
    assert result == ["dr inż. Jan Kowalski"]


def test_parseTeachers_multiple_dr():
    p = Parser.__new__(Parser)
    result = p.parseTeachers("dr inż. Jan Kowalski dr hab. Anna Nowak")
    assert "dr inż. Jan Kowalski" in result
    assert "dr hab. Anna Nowak" in result
    assert len(result) == 2


def test_parseTeachers_prof_branch():
    """Gałąź prof w parseTeachers — kiedy drugi nauczyciel zaczyna od 'prof.'"""
    p = Parser.__new__(Parser)
    # "dr " jest na pozycji 0 więc find("dr ", 7) nie znajdzie go → wchodzi w gałąź prof
    result = p.parseTeachers("dr inż. Jan Kowalski prof. Anna Nowak")
    assert "dr inż. Jan Kowalski" in result
    assert "prof. Anna Nowak" in result
    assert len(result) == 2


def test_parseTeachers_empty():
    p = Parser.__new__(Parser)
    assert p.parseTeachers("") == []


def test_parseTeachers_kpt_compound_title_splits_correctly():
    """Both teachers have 'mgr inż. kpt. ż. w.' — compound title should not split on the first kpt."""
    p = Parser.__new__(Parser)
    result = p.parseTeachers(
        "mgr inż. kpt. ż. w. Tomasz Pluta mgr inż. kpt. ż. w. Barbara Kwiecińska"
    )
    assert len(result) == 2
    assert any("Tomasz Pluta" in r for r in result)
    assert any("Barbara Kwiecińska" in r for r in result)


def test_parseTeachers_kpt_standalone_after_mgr():
    """Second teacher has only 'kpt. ż. w.' title (no mgr/dr), must still split."""
    p = Parser.__new__(Parser)
    result = p.parseTeachers("mgr inż. Jan Kowalski kpt. ż. w. Anna Nowak")
    assert len(result) == 2
    assert any("Jan Kowalski" in r for r in result)
    assert any("Anna Nowak" in r for r in result)


def test_parseTeachers_kpt_single_teacher():
    """Single teacher with kpt. ż. w. title — must NOT split."""
    p = Parser.__new__(Parser)
    result = p.parseTeachers("kpt. ż. w. Jan Kowalski")
    assert result == ["kpt. ż. w. Jan Kowalski"]


def test_parseTeachers_kpt_both_standalone():
    """Both teachers have only 'kpt. ż. w.' — splits on second occurrence."""
    p = Parser.__new__(Parser)
    result = p.parseTeachers("kpt. ż. w. Jan Kowalski kpt. ż. w. Anna Nowak")
    assert len(result) == 2
    assert any("Jan Kowalski" in r for r in result)
    assert any("Anna Nowak" in r for r in result)


def test_parseTeachers_splits_the_part_before_dr_too():
    """Real entry (internship meeting, 12.11.2026): cutting at "dr" left the two
    people before it glued, and the app listed "mgr inż. kpt. ż. w. January
    Szafraniak mgr inż. kpt. ż. w." as Tomasz Pluta's title."""
    p = Parser.__new__(Parser)
    result = p.parseTeachers(
        "mgr inż. kpt. ż. w. January Szafraniak mgr inż. kpt. ż. w. Tomasz Pluta "
        "dr inż. kpt.ż.w. Remigiusz Dzikowski dr inż. kpt.ż.w. Mirosław Wielgosz "
        "mgr inż. kpt. ż. w. Barbara Kwiecińska"
    )
    assert sorted(result) == sorted([
        "mgr inż. kpt. ż. w. January Szafraniak",
        "mgr inż. kpt. ż. w. Tomasz Pluta",
        "dr inż. kpt.ż.w. Remigiusz Dzikowski",
        "dr inż. kpt.ż.w. Mirosław Wielgosz",
        "mgr inż. kpt. ż. w. Barbara Kwiecińska",
    ])


@pytest.mark.parametrize("raw, title, full_name", [
    ("mgr inż. kpt. ż. w. Tomasz Pluta", "mgr inż. kpt. ż. w.", "Tomasz Pluta"),
    ("dr inż. st.of. Wiesław Juszkiewicz", "dr inż. st.of.", "Wiesław Juszkiewicz"),
    ("mgr Alejandro Rogla Irun", "mgr", "Alejandro Rogla Irun"),
    ("Jan Kowalski", "", "Jan Kowalski"),
])
def test_breakDownTeachers_separates_title_from_name(raw, title, full_name):
    assert Parser.breakDownTeachers([{"name": raw, "person_id": 1}]) == [
        {"title": title, "fullName": full_name, "person_id": 1}
    ]


# --- Testy dla tokStringToDic ---

def test_tokStringToDic_standard():
    result = Parser.tokStringToDic("Informatyka S inż. 3.50 2024/2025 zima")
    assert result["name"] == "Informatyka"
    assert result["program_type"] == "S"
    assert result["degree_level"] == "inż."
    assert result["course_length"] == "3.50"
    assert result["academic_year"] == "2024/2025 zima"


def test_tokStringToDic_no_degree_level_is_handled():
    result = Parser.tokStringToDic("Kurs bez stopnia 3.50 2024/2025 zima")
    assert result["name"] == "Kurs bez stopnia 3.50 2024/2025 zima"
    assert result["degree_level"] == ""


def test_tokStringToDic_collapses_doubled_space_in_name():
    """
    Plan 'Inżynieria i Bezpieczeństwo  w Transporcie Drogowym' przyjeżdża ze
    strony z podwójną spacją, a struktura (combobox) z pojedynczą. Aplikacja
    matchuje nazwy przez .eq(), więc bez normalizacji cała specjalizacja jest
    nieosiągalna z poziomu apki.
    """
    result = Parser.tokStringToDic(
        "Inżynieria i Bezpieczeństwo  w Transporcie Drogowym S inż. 3.50 2023/2024 zima"
    )
    assert result["name"] == "Inżynieria i Bezpieczeństwo w Transporcie Drogowym"
    assert result["program_type"] == "S"
    assert result["degree_level"] == "inż."
    assert result["academic_year"] == "2023/2024 zima"


def test_tokStringToDic_collapses_nbsp_in_name():
    result = Parser.tokStringToDic(
        "Transport\xa0 Morski S inż. 4.00 2024/2025 zima"
    )
    assert result["name"] == "Transport Morski"


def test_tokStringToDic_name_with_language_suffix_is_normalized():
    """'Mechanika i Budowa Maszyn  ANG' — podwójna spacja przed znacznikiem języka.

    Znacznik zostaje (patrz test niżej), ale spacje muszą się zwinąć, inaczej
    aplikacja nie dopasuje nazwy do struktury.
    """
    result = Parser.tokStringToDic(
        "Mechanika i Budowa Maszyn  ANG S inż. 4.00 2024/2025 zima"
    )
    assert result["name"] == "Mechanika i Budowa Maszyn ANG"
    assert result["language"] == "ANG"


def test_tokStringToDic_unknown_degree_level_name_is_normalized():
    result = Parser.tokStringToDic("Kurs  bez stopnia 3.50 2024/2025 zima")
    assert result["name"] == "Kurs bez stopnia 3.50 2024/2025 zima"
    assert result["degree_level"] == ""


def test_tokStringToDic_keeps_language_marker_in_name():
    """
    Znacznik języka musi zostać w nazwie — v_unique_groups nie ma kolumny
    language, więc to jedyne, po czym aplikacja odróżni tok angielskojęzyczny
    od polskiego. Wcześniej "ANG" było obcinane, a "ang." nie.
    """
    lower = Parser.tokStringToDic("Transport Morski ang. S inż. 4.00 2026/2027 zima")
    upper = Parser.tokStringToDic("Transport Morski ANG S inż. 4.00 2025/2026 zima")
    assert lower["name"] == "Transport Morski ang."
    assert lower["language"] == "ANG"
    assert upper["name"] == "Transport Morski ANG"
    assert upper["language"] == "ANG"


def test_tokStringToDic_polish_is_default_language():
    result = Parser.tokStringToDic("Nawigacja S inż. 4.00 2026/2027 zima")
    assert result["name"] == "Nawigacja"
    assert result["language"] == "POL"


def test_normalize_name_is_idempotent():
    from parser.parser import normalize_name

    once = normalize_name("  Logistyka   Transportu  Zintegrowanego ")
    assert once == "Logistyka Transportu Zintegrowanego"
    assert normalize_name(once) == once


def test_parseTeachers_whitespace_returns_empty():
    parser = Parser.__new__(Parser)
    assert parser.parseTeachers("   ") == []


# --- Test trybu DEBUG ---

def test_parser_debug_mode_small_data(tmp_path):
    """
    Parser(debug=True) powinien działać poprawnie na małym zbiorze danych.
    Wcześniej crashował z IndexError przez hardcoded self.sched.classes[535].
    """
    data = [
        {
            "Plan dla toku": "Informatyka S inż. 3.50 2024/2025 zima",
            "Data zajęć": "2025.01.20 poniedziałek",
            "Czas od": "9:45",
            "Czas do": "10:30",
            "Liczba godzin": "1h00m",
            "Grupy": "L01",
            "Przedmiot": "Matematyka",
            "Forma zajęć": "Wykład",
            "Sala": "Żołnierska 5",
            "Prowadzący": "dr inż. Jan Kowalski",
            "Forma zaliczenia": "Zaliczenie ocena",
            "Uwagi": ""
        }
    ]
    path = tmp_path / "scrapper.json"
    path.write_text(__import__("json").dumps(data), encoding="utf-8")

    p = Parser(debug=True, input="scrapper.json", output=str(tmp_path))
    p.run()
    assert os.path.exists(os.path.join(str(tmp_path), "parser.json"))


def test_plan_457_duplicate_room_not_none(scrapper_output):
    """
    Weryfikuje na realnych danych że klasy planu 457 z salą
    'Żołnierska 5\\xa0, Żołnierska 5' mają room != None po parsowaniu.
    Klasy z pustą salą (np. WF) są pomijane – None jest dla nich prawidłowe.
    """
    import json as _json

    # Zbieramy timestampy klas które miały niepustą salę w scrapper.json
    plan_name = "Programowanie systemów multimedialnych S inż. 3.50 2024/2025 zima"
    scrapper_path = os.path.join(scrapper_output, "scrapper.json")
    with open(scrapper_path, encoding="utf-8") as f:
        raw = _json.load(f)
    entries_with_sala = {
        (e["Czas od"], e["Data zajęć"])
        for e in raw
        if e.get("Plan dla toku") == plan_name and e.get("Sala", "").strip()
    }
    if not entries_with_sala:
        pytest.skip("Plan 457 nie ma klas z salą w scrapper.json")

    p = Parser(input="scrapper.json", output=scrapper_output)
    p.getTokAndPlan()

    programs = p.sched.programs
    prog_idx = next(
        (i for i, prog in enumerate(programs)
         if isinstance(prog, dict)
         and prog.get("name") == "Programowanie systemów multimedialnych"
         and prog.get("program_type") == "S"
         and "2024/2025" in prog.get("academic_year", "")),
        None
    )
    if prog_idx is None:
        pytest.skip("Plan 457 nie jest w scrapper.json")

    classes_457 = [c for c in p.sched.classes if c.get("Plan dla toku") == prog_idx]
    # Sprawdzamy tylko klasy, które scrapper miał z niepustą salą
    none_with_sala = [
        c for c in classes_457
        if c.get("Sala") is None and (
            # Sala była niepusta – po parsowaniu nie powinna być None
            any(c.get("startTime") == st for st in
                [p.convertDateToTimestamp(d, t, t)[0] for t, d in entries_with_sala
                 if True])
        )
    ]
    # Prostsze sprawdzenie: żadna klasa z sali != '' nie powinna mieć None
    # Korelujemy przez czas startowy
    from datetime import datetime as _dt
    sala_by_time = {}
    for e in raw:
        if e.get("Plan dla toku") != plan_name:
            continue
        sala = e.get("Sala", "").strip()
        if not sala:
            continue
        start, _ = Parser.convertDateToTimestamp(e["Data zajęć"], e["Czas od"], e["Czas do"])
        sala_by_time[start] = sala

    bad = [
        c for c in classes_457
        if c.get("Sala") is None and c.get("startTime") in sala_by_time
    ]
    assert len(bad) == 0, (
        f"{len(bad)} klas planu 457 z niepustą salą ma room=None po parsowaniu.\n"
        f"Przykłady: { [(sala_by_time[c['startTime']], c) for c in bad[:3]] }"
    )


# --- Id planu (flow_id) na plany.am.szczecin.pl ---

def _row(plan, flow_id=None, subject="Matematyka"):
    row = {
        "Plan dla toku": plan,
        "Data zajęć": "2025.01.20 poniedziałek",
        "Czas od": "9:45",
        "Czas do": "10:30",
        "Liczba godzin": "1h00m",
        "Grupy": "L01",
        "Przedmiot": subject,
        "Forma zajęć": "Wykład",
        "Sala": "Żołnierska 5",
        "Prowadzący": "dr inż. Jan Kowalski",
        "Forma zaliczenia": "Zaliczenie ocena",
        "Uwagi": "",
    }
    if flow_id is not None:
        row["flow_id"] = flow_id
    return row


def _parse(tmp_path, rows):
    (tmp_path / "scrapper.json").write_text(json.dumps(rows), encoding="utf-8")
    Parser(input="scrapper.json", output=str(tmp_path)).run()
    return json.loads((tmp_path / "parser.json").read_text(encoding="utf-8"))


def test_program_carries_flow_id_and_classes_do_not(tmp_path):
    """Aplikacja linkuje do /Plany/PlanyTokow/{flow_id} — id musi dojść do
    tabeli programs, a nie zaśmiecać zajęć."""
    out = _parse(tmp_path, [_row("Informatyka S inż. 3.50 2024/2025 zima", 478)])
    assert out["programs"][0]["flow_id"] == 478
    assert all("flow_id" not in c for c in out["classes"])


def test_same_plan_name_under_two_ids_keeps_the_newest(tmp_path):
    plan = "Hydrografia S inż. 3.50 2024/2025 zima"
    out = _parse(tmp_path, [_row(plan, 412), _row(plan, 455, subject="Fizyka")])
    assert out["programs"][0]["flow_id"] == 455


def test_old_scrapper_output_without_flow_id_still_parses(tmp_path):
    out = _parse(tmp_path, [_row("Informatyka S inż. 3.50 2024/2025 zima")])
    assert "flow_id" not in out["programs"][0]


# --- Prowadzący z linków (pole `lecturers` ze scrappera) ---

PLAN = "Transport Morski S inż. 4.00 2024/2025 zima"


def _lecturers_row(*lecturers, subject="Matematyka"):
    row = _row(PLAN, subject=subject)
    row["Prowadzący"] = " ".join(name for _, name in lecturers)
    row["lecturers"] = [{"person_id": p, "name": n} for p, n in lecturers]
    return row


def _people(out):
    return [(t["title"], t["fullName"], t["person_id"]) for t in out["teachers"]]


def test_linked_lecturers_are_never_split_or_glued(tmp_path):
    """Granice osób daje strona uczelni; nic nie zgaduje po tytułach — nawet gdy
    ktoś ma tytuł, którego parser nie zna."""
    out = _parse(tmp_path, [_lecturers_row(
        (411, "mgr inż. kpt. ż. w. January Szafraniak"),
        (407, "mgr inż. kpt. ż. w. Tomasz Pluta"),
        (900, "lek. med. Anna Lis"),
    )])
    assert _people(out) == [
        ("mgr inż. kpt. ż. w.", "January Szafraniak", 411),
        ("mgr inż. kpt. ż. w.", "Tomasz Pluta", 407),
        ("lek. med.", "Anna Lis", 900),
    ]
    assert out["teachersclasses"] == [{"class": 0, "teachers": [0, 1, 2]}]
    assert out["warnings"] == []


def test_one_person_id_is_one_person_and_one_name_too(tmp_path):
    out = _parse(tmp_path, [
        _lecturers_row((614, "dr inż. Tomasz Kogut"), (377, "dr hab. Janusz Chrzanowski")),
        # Tytuł zmieniony w trakcie scrape'u, a druga osoba ma na stronie dwa numery.
        _lecturers_row((614, "dr hab. inż. Tomasz Kogut"), (672, "dr hab. Janusz Chrzanowski"), subject="Fizyka"),
    ])
    assert _people(out) == [("dr inż.", "Tomasz Kogut", 614), ("dr hab.", "Janusz Chrzanowski", 672)]
    assert [tc["teachers"] for tc in out["teachersclasses"]] == [[0, 1], [0, 1]]


def test_lecturers_without_a_link_are_split_from_text_and_reported(tmp_path):
    out = _parse(tmp_path, [_lecturers_row((1, "dr Jan Nowak"), (None, "mgr Anna Lis mgr Ewa Kot"))])
    assert sorted(_people(out), key=lambda t: t[1]) == [
        ("mgr", "Anna Lis", None), ("mgr", "Ewa Kot", None), ("dr", "Jan Nowak", 1),
    ]
    assert len(out["warnings"]) == 1 and "mgr Anna Lis mgr Ewa Kot" in out["warnings"][0]


@pytest.mark.parametrize("name", ["mgr Jan Nowak mgr Anna Lis", "mgr Nowak"])
def test_suspicious_name_is_reported(tmp_path, name):
    out = _parse(tmp_path, [_lecturers_row((1, name))])
    assert len(out["warnings"]) == 1


def test_old_scrapper_output_without_lecturers_still_parses(tmp_path):
    out = _parse(tmp_path, [_row(PLAN)])
    assert _people(out) == [("dr inż.", "Jan Kowalski", None)]
    assert out["warnings"] == []


def test_failed_plan_is_passed_on_and_reported(tmp_path):
    out = _parse(tmp_path, [
        _row("Informatyka S inż. 3.50 2024/2025 zima", 478),
        {"flow_id": 449, "Plan dla toku": PLAN, "failed": True},
        {"flow_id": 500, "Plan dla toku": None, "failed": True},
    ])
    assert [p["name"] for p in out["programs"]] == ["Informatyka"]
    assert out["failed_programs"] == [
        {"name": "Transport Morski", "program_type": "S", "degree_level": "inż.", "language": "POL",
         "academic_year": "2024/2025 zima", "course_length": "4.00", "flow_id": 449},
        {"flow_id": 500},
    ]
    assert len(out["warnings"]) == 2 and "449" in out["warnings"][0]
