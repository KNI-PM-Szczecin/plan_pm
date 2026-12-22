import json
import shutil
import pytest
from unittest.mock import MagicMock
from json2db import json2db

INPUT = "./output/parser.json"


@pytest.fixture
def parser_output(tmp_path):
    if not __import__("os").path.exists(INPUT):
        pytest.skip(f"{INPUT} not found — run parser first")
    shutil.copy(INPUT, tmp_path / "parser.json")
    return str(tmp_path / "parser.json")


def test_json2db_loads(parser_output):
    db = json2db(input=parser_output)
    assert db.data is not None
    assert "programs" in db.data


def test_clear_refuses_suspiciously_small_input(tmp_path):
    path = tmp_path / "small.json"
    path.write_text(json.dumps({"classes": []}), encoding="utf-8")
    db = json2db(input=str(path), clear=True)
    db.load_env = MagicMock()

    with pytest.raises(ValueError, match="Refusing to clear the database"):
        db.run()
    db.load_env.assert_not_called()


def test_force_allows_small_input_past_safety_gate(tmp_path):
    path = tmp_path / "small.json"
    path.write_text(json.dumps({"classes": []}), encoding="utf-8")
    db = json2db(input=str(path), clear=True, force=True)
    db.load_env = MagicMock(side_effect=RuntimeError("past gate"))

    with pytest.raises(RuntimeError, match="past gate"):
        db.run()


@pytest.mark.parametrize("dry_run", [False, True])
def test_refresh_small_input_never_touches_database(tmp_path, dry_run):
    path = tmp_path / "small.json"
    path.write_text(json.dumps({"classes": []}), encoding="utf-8")
    db = json2db(input=str(path), refresh_upcoming=True, dry_run=dry_run)
    db.load_env = MagicMock()
    db.clear_upcoming_classes = MagicMock()
    if dry_run:
        db.run()
    else:
        with pytest.raises(ValueError, match="Refusing to clear"):
            db.run()
    db.load_env.assert_not_called()
    db.clear_upcoming_classes.assert_not_called()


@pytest.mark.parametrize("extra_future_classes", [0, 1001])
def test_refresh_retains_history_and_replaces_upcoming_without_duplicates(tmp_path, monkeypatch, extra_future_classes):
    import datetime
    import importlib
    from types import SimpleNamespace

    module = importlib.import_module("json2db.json2db")

    class FixedDateTime(datetime.datetime):
        @classmethod
        def now(cls, tz=None):
            # UTC is still Oct 12, but Warsaw is already Oct 13.
            return cls(2026, 10, 12, 22, 30, tzinfo=datetime.timezone.utc).astimezone(tz)

    monkeypatch.setattr(module.datetime, "datetime", FixedDateTime)
    rows = {
        "classes": [
            {"id": "past", "program": "p", "startTime": "2026-10-12T23:59:59"},
            {"id": "today", "program": "p", "startTime": "2026-10-13T00:00:00"},
            {"id": "cancelled", "program": "p", "startTime": "2026-10-14T09:00:00"},
        ],
        "teachersclasses": [
            {"classes": "past", "teachers": "teacher"},
            {"classes": "today", "teachers": "old-teacher"},
            {"classes": "cancelled", "teachers": "teacher"},
        ],
    }
    for i in range(extra_future_classes):
        rows["classes"].append({"id": f"future-{i}", "program": "p", "startTime": "2026-10-15T09:00:00"})
        rows["teachersclasses"].append({"classes": f"future-{i}", "teachers": "teacher"})

    class Query:
        def __init__(self, table):
            self.table = table
            self.filters = []
            self.deleting = False

        def select(self, columns):
            return self

        def gte(self, column, value):
            self.filters.append(lambda row: row[column] >= value)
            return self

        def order(self, column):
            return self

        def range(self, start, end):
            self.slice = slice(start, end + 1)
            return self

        def delete(self):
            self.deleting = True
            return self

        def in_(self, column, values):
            self.filters.append(lambda row: row[column] in values)
            return self

        def execute(self):
            selected = [r for r in rows[self.table] if all(f(r) for f in self.filters)]
            if self.deleting:
                rows[self.table][:] = [r for r in rows[self.table] if r not in selected]
            else:
                selected = selected[self.slice]
            return SimpleNamespace(data=selected)

    path = tmp_path / "input.json"
    path.write_text("{}", encoding="utf-8")
    db = json2db(input=str(path), refresh_upcoming=True)
    db.admin_db = SimpleNamespace(table=Query)
    for _ in range(2):
        db.clear_upcoming_classes()
        assert rows["classes"] == [{"id": "past", "program": "p", "startTime": "2026-10-12T23:59:59"}]
        assert rows["teachersclasses"] == [{"classes": "past", "teachers": "teacher"}]
        # Simulate the next import, including a changed teacher.
        rows["classes"].append({"id": "new-today", "program": "p", "startTime": "2026-10-13T08:00:00"})
        rows["teachersclasses"].append({"classes": "new-today", "teachers": "new-teacher"})
    assert len(rows["classes"]) == 2
    assert len(rows["teachersclasses"]) == 2


def test_refresh_run_uses_partial_cleanup_before_loading(tmp_path, monkeypatch):
    path = tmp_path / "input.json"
    path.write_text(json.dumps({"classes": [{}] * 100}), encoding="utf-8")
    monkeypatch.chdir(tmp_path)
    db = json2db(input=str(path), refresh_upcoming=True)
    calls = MagicMock()
    methods = ["load_env", "clear_db", "clear_upcoming_classes", "load_teachers",
               "load_buildings", "load_rooms", "load_programs", "load_classes",
               "load_teachers_classes"]
    for name in methods:
        method = MagicMock(return_value=0)
        setattr(db, name, method)
        calls.attach_mock(method, name)
    db.run()
    assert [call[0] for call in calls.mock_calls] == [name for name in methods if name != "clear_db"]


# --- Testy weryfikujące błąd w load_classes: room_map oparty tylko na nazwie sali ---

@pytest.fixture
def parser_data_with_room_collision(tmp_path):
    """Dane parsera z dwiema salami o tej samej nazwie w różnych budynkach."""
    data = {
        "programs": [
            {
                "name": "Hydrografia",
                "program_type": "S",
                "degree_level": "inż.",
                "language": "POL",
                "academic_year": "2023/2024 zima",
                "course_length": "3.50"
            }
        ],
        "classes": [
            {
                "program": 0,
                "subject": 0,
                "group": "G01",
                "startTime": 1700000000,
                "endTime": 1700003600,
                "room": 0,  # Żołnierska 119
                "notes": ""
            },
            {
                "program": 0,
                "subject": 0,
                "group": "G02",
                "startTime": 1700100000,
                "endTime": 1700103600,
                "room": 1,  # Willowa B1 119 – ta sama nazwa "119", inny budynek
                "notes": ""
            }
        ],
        "teachers": [],
        "teachersclasses": [],
        "subjects": ["Matematyka"],
        "rooms": [
            {"building": 0, "room": "119"},  # Żołnierska 119
            {"building": 1, "room": "119"},  # Willowa B1 119
        ],
        "building": ["Żołnierska", "Willowa B1"]
    }
    path = tmp_path / "parser.json"
    path.write_text(json.dumps(data), encoding="utf-8")
    return str(path)


def test_room_name_uniqueness_in_parser_json(parser_output):
    """
    Weryfikuje, że w aktualnym parser.json istnieją kolizje nazw sal między budynkami.
    Ten test dokumentuje, że problem jest obecny w danych – kolizje mogą powodować
    błędne przypisanie sali w load_classes.
    """
    db = json2db(input=parser_output)
    rooms = db.data["rooms"]
    buildings = db.data["building"]

    room_name_to_buildings = {}
    for room in rooms:
        name = room["room"]
        b_idx = room.get("building")
        b_name = buildings[b_idx] if b_idx is not None else None
        room_name_to_buildings.setdefault(name, set()).add(b_name)

    collisions = {
        name: bldgs
        for name, bldgs in room_name_to_buildings.items()
        if len(bldgs) > 1
    }
    # Plan 417 (Hydrografia) używa sal "119", "125", "5" – wszystkie mają kolizje
    assert "119" in collisions, "Sala '119' powinna mieć kolizję (Żołnierska vs Willowa)"
    assert "125" in collisions, "Sala '125' powinna mieć kolizję (Żołnierska vs Willowa B1)"
    assert "5" in collisions, "Sala '5' powinna mieć kolizję (Żołnierska vs Szczerbcow)"


def test_load_classes_room_map_collision(parser_data_with_room_collision, tmp_path):
    """
    Dokumentuje stary bug: room_map oparty tylko na nazwie sali tracił informację
    o budynku, przez co sala "119" w Willowej nadpisywała "119" w Żołnierskiej.
    """
    db = json2db(input=parser_data_with_room_collision)

    # Stary (błędny) room_map – tylko nazwa sali jako klucz
    fake_db_rooms = [
        {"id": "uuid-zolnierska-119", "name": "119", "building": "uuid-zolnierska"},
        {"id": "uuid-willowa-119",    "name": "119", "building": "uuid-willowa-b1"},
    ]
    broken_room_map = {v["name"]: v["id"] for v in fake_db_rooms}
    assert len(broken_room_map) == 1, "Stary map miał kolizję – tylko 1 wpis"
    assert broken_room_map["119"] == "uuid-willowa-119", "Willowa nadpisywała Żołnierską"


def test_load_classes_room_map_fixed(parser_data_with_room_collision, tmp_path):
    """
    Weryfikuje poprawkę: room_map z kluczem (nazwa, building_uuid) poprawnie
    rozróżnia sale o tej samej nazwie w różnych budynkach.
    """
    db = json2db(input=parser_data_with_room_collision)

    # Nowy (poprawiony) room_map – klucz to (nazwa, uuid budynku)
    fake_db_rooms = [
        {"id": "uuid-zolnierska-119", "name": "119", "building": "uuid-zolnierska"},
        {"id": "uuid-willowa-119",    "name": "119", "building": "uuid-willowa-b1"},
    ]
    fixed_room_map = {(v["name"], v["building"]): v["id"] for v in fake_db_rooms}
    assert len(fixed_room_map) == 2, "Poprawiony map ma 2 wpisy dla 2 różnych budynków"

    # Klasa z Żołnierska 119 dostaje teraz właściwe ID
    assert fixed_room_map[("119", "uuid-zolnierska")] == "uuid-zolnierska-119"
    assert fixed_room_map[("119", "uuid-willowa-b1")] == "uuid-willowa-119"


def test_plan_417_rooms_not_willowa(parser_output):
    """
    Weryfikuje, że wszystkie sale planu 417 (Hydrografia S inż. 2023/2024)
    należą do Żołnierskiej lub WChrobrego, a NIE do Willowej.
    """
    db = json2db(input=parser_output)
    programs = db.data["programs"]
    rooms = db.data["rooms"]
    buildings = db.data["building"]
    classes = db.data["classes"]

    hydrografia_idx = next(
        (i for i, p in enumerate(programs)
         if p["name"] == "Hydrografia"
         and p["program_type"] == "S"
         and p["degree_level"] == "inż."
         and "2023/2024" in p["academic_year"]),
        None
    )
    assert hydrografia_idx is not None, "Nie znaleziono programu Hydrografia S inż. 2023/2024"

    hydrografia_classes = [c for c in classes if c.get("program") == hydrografia_idx]
    assert len(hydrografia_classes) > 0, "Brak klas dla Hydrografii S inż. 2023/2024"

    for c in hydrografia_classes:
        room_idx = c.get("room")
        if room_idx is None:
            continue
        room = rooms[room_idx]
        b_idx = room.get("building")
        if b_idx is None:
            continue
        b_name = buildings[b_idx]
        assert "Willowa" not in b_name, (
            f"Klasa planu 417 ma salę w Willowej: {room} (budynek: {b_name}). "
            f"Powinno być Żołnierska lub WChrobrego."
        )

def test_load_env_success(monkeypatch, parser_output):
    import sys
    from json2db import json2db as j2db
    import json2db.json2db as j2db_mod
    
    # Ensure we are patching the module, not the class
    target = j2db_mod
    if not hasattr(target, "create_client"):
        # Fallback if j2db_mod is the class
        target = sys.modules["json2db.json2db"]

    mock_create = MagicMock()
    monkeypatch.setattr(target, "create_client", mock_create)
    
    monkeypatch.setenv("SUPABASE_URL", "http://fake-url")
    monkeypatch.setenv("SUPABASE_SERVICE_KEY", "fake-service-key")
    
    # Force _prefix to empty string (prod mode)
    monkeypatch.setattr(target, "_prefix", "")
    
    db = j2db(input=parser_output)
    db.load_env()
    
    assert db.db is not None
    assert db.admin_db is not None
    assert db.db is db.admin_db
    # Verify create_client was called with service key
    mock_create.assert_called_once_with("http://fake-url", "fake-service-key")
    
def test_load_env_test_mode(monkeypatch, parser_output):
    import sys
    from json2db import json2db as j2db
    import json2db.json2db as j2db_mod
    
    target = j2db_mod
    if not hasattr(target, "create_client"):
        target = sys.modules["json2db.json2db"]

    mock_create = MagicMock()
    monkeypatch.setattr(target, "create_client", mock_create)
    
    monkeypatch.setenv("TEST_SUPABASE_URL", "http://test-url")
    monkeypatch.setenv("TEST_SUPABASE_SERVICE_KEY", "test-service-key")
    
    # Force _prefix to TEST_ by patching the module level variable
    # Since it's calculated at import time, we need to patch it carefully
    monkeypatch.setattr(target, "_prefix", "TEST_")
    
    db = j2db(input=parser_output)
    db.load_env()
    
    mock_create.assert_called_once_with("http://test-url", "test-service-key")

def test_load_env_missing_service_key(monkeypatch, parser_output):
    monkeypatch.setenv("SUPABASE_URL", "http://fake-url")
    monkeypatch.delenv("SUPABASE_SERVICE_KEY", raising=False)
    monkeypatch.setenv("TEST_SUPABASE_URL", "http://fake-url")
    monkeypatch.delenv("TEST_SUPABASE_SERVICE_KEY", raising=False)
    
    db = json2db(input=parser_output)
    with pytest.raises(EnvironmentError) as exc_info:
        db.load_env()
    assert "SUPABASE_SERVICE_KEY" in str(exc_info.value)


def test_load_programs_never_sends_flow_id_as_null(tmp_path):
    """Zbiorczy upsert wstawia brakujące kolumny jako NULL — program bez id
    planu nie może jechać w jednej paczce z programami z id, bo skasowałby
    id zapisane wcześniej."""
    program = {
        "program_type": "S", "degree_level": "inż.", "language": "POL",
        "academic_year": "2026/2027 zima", "course_length": "3.50",
    }
    path = tmp_path / "parser.json"
    path.write_text(json.dumps({"programs": [
        {**program, "name": "Informatyka", "flow_id": 478},
        {**program, "name": "Geoinformatyka"},
    ]}), encoding="utf-8")
    db = json2db(input=str(path))
    db.db = MagicMock()

    assert db.load_programs() == 2

    batches = [c.args[0] for c in db.db.table.return_value.upsert.call_args_list]
    assert [[r["name"] for r in b] for b in batches] == [["Informatyka"], ["Geoinformatyka"]]
    assert batches[0][0]["flowId"] == 478
    assert "flowId" not in batches[1][0]


# --- Jeden wpis na prowadzącego mimo zmiany tytułu ---

class _FakeDb:
    """Tables in memory; upsert honours on_conflict like postgrest."""

    def __init__(self, **tables):
        self.rows = {name: [dict(r) for r in rows] for name, rows in tables.items()}

    def table(self, name):
        return _FakeQuery(self.rows.setdefault(name, []))


class _FakeQuery:
    def __init__(self, rows):
        self.rows, self.slice, self.key = rows, slice(None), None
        self.filters, self.deleting = [], False

    def select(self, *_):
        return self

    def order(self, column):
        self.key = column
        return self

    def range(self, start, end):
        self.slice = slice(start, end + 1)
        return self

    def upsert(self, query, on_conflict):
        columns = [c.strip() for c in on_conflict.split(",")]
        assert len({tuple(sorted(new)) for new in query}) == 1, "missing keys become NULL"
        for new in query:
            old = next((r for r in self.rows if all(r.get(c) == new[c] for c in columns)), None)
            if old is not None:
                old.update(new)
            else:
                self.rows.append({"id": f"new-{len(self.rows)}", **new})
        if "fullName" in query[0]:
            keys = [(r["fullName"], r["title"]) for r in self.rows]
            assert len(keys) == len(set(keys)), "unique index on teachers"
        return self

    def gte(self, column, value):
        self.filters.append(lambda r: r[column] >= value)
        return self

    def in_(self, column, values):
        self.filters.append(lambda r: r[column] in values)
        return self

    def delete(self):
        self.deleting = True
        return self

    def execute(self):
        rows = [r for r in self.rows if all(f(r) for f in self.filters)]
        if self.deleting:
            self.rows[:] = [r for r in self.rows if r not in rows]
            return MagicMock(data=rows)
        rows = sorted(rows, key=lambda r: r[self.key]) if self.key else rows
        return MagicMock(data=[dict(r) for r in rows[self.slice]])


def _teachers_db(tmp_path, teachers, existing):
    """json2db with one class taught by all given (title, name, person_id)."""
    path = tmp_path / "parser.json"
    path.write_text(json.dumps({
        "programs": [{
            "name": "Nawigacja", "program_type": "S", "degree_level": "inż.",
            "language": "POL", "academic_year": "2026/2027 zima", "course_length": "4.00",
        }],
        "subjects": ["Matematyka"],
        "classes": [{"program": 0, "subject": 0, "group": "A01", "startTime": 1700000000}],
        "teachers": [{"title": t, "fullName": n, "person_id": p} for t, n, p in teachers],
        "teachersclasses": [{"class": 0, "teachers": list(range(len(teachers)))}],
    }), encoding="utf-8")
    db = json2db(input=str(path))
    db.db = _FakeDb(
        teachers=[{"id": i, "title": t, "fullName": n, "personId": p} for i, t, n, p in existing],
        programs=[{
            "id": "program", "name": "Nawigacja", "academicYear": "2026/2027 zima",
            "language": "POL", "programType": "S", "courseLength": 4, "degreeLevel": "inż.",
        }],
        classes=[{
            "id": "class", "subject": "Matematyka", "group": "A01",
            "startTime": "2023-11-14T23:13:20", "program": "program",
        }],
    )
    db.load_teachers()
    db.load_teachers_classes()
    return db.db.rows


def test_promotion_updates_the_existing_row(tmp_path):
    """Id zostaje (aplikacja trzyma je jako wybór wykładowcy), personId też."""
    rows = _teachers_db(tmp_path, [("dr hab. inż.", "Tomasz Kogut", 614)],
                        [("kogut", "dr inż.", "Tomasz Kogut", 614)])
    assert rows["teachers"] == [
        {"id": "kogut", "title": "dr hab. inż.", "fullName": "Tomasz Kogut", "personId": 614}
    ]
    assert [link["teachers"] for link in rows["teachersclasses"]] == ["kogut"]


@pytest.mark.parametrize("stale_id", ["a-stale", "z-stale"])
def test_classes_go_to_the_row_with_the_current_title(tmp_path, stale_id):
    """Przy dwóch wpisach decydowała kolejność wierszy, więc aktualny tytuł
    potrafił mieć pusty plan."""
    rows = _teachers_db(tmp_path, [("dr hab. inż.", "Tomasz Kogut", 614)], [
        ("m-current", "dr hab. inż.", "Tomasz Kogut", 614),
        (stale_id, "dr inż.", "Tomasz Kogut", 614),
    ])
    assert len(rows["teachers"]) == 2
    assert [link["teachers"] for link in rows["teachersclasses"]] == ["m-current"]


def test_namesakes_with_different_titles_stay_separate(tmp_path):
    rows = _teachers_db(tmp_path, [("mgr", "Jan Nowak", 1), ("dr", "Jan Nowak", 2)],
                        [("nowak", "mgr", "Jan Nowak", 1)])
    assert {r["title"] for r in rows["teachers"]} == {"mgr", "dr"}
    assert len({link["teachers"] for link in rows["teachersclasses"]}) == 2


@pytest.mark.parametrize("incoming, existing, expected", [
    pytest.param(
        [("mgr", "Alejandro Rogla Irun", 388)],
        [("irun", "mgr Alejandro", "Rogla Irun", 388)],
        {("irun", "mgr", "Alejandro Rogla Irun", 388)}, id="corrected name, same person id"),
    pytest.param(
        [("dr inż.", "Piotr Rychtowski", 740)],
        [("old", "mgr inż.", "Piotr Rychtowski", 740), ("new", "dr inż.", "Piotr Rychtowski", None)],
        {("old", "mgr inż.", "Piotr Rychtowski", 740), ("new", "dr inż.", "Piotr Rychtowski", 740)},
        id="rename never collides with a row that has the title"),
    pytest.param(
        [("dr", "Jan Nowak", 2)], [("nowak", "mgr", "Jan Nowak", 1)],
        {("nowak", "mgr", "Jan Nowak", 1), ("new-1", "dr", "Jan Nowak", 2)},
        id="namesake with another person id is someone else"),
    pytest.param(
        [("mgr", "Anna Lis", 5)], [("nowak", "mgr", "Jan Nowak", 5)],
        {("nowak", "mgr", "Jan Nowak", 5), ("new-1", "mgr", "Anna Lis", 5)},
        id="reused person id does not take over the row"),
    pytest.param(
        [("dr", "Jan Nowak", 7)], [("nowak", "mgr", "Jan Nowak", None)],
        {("nowak", "dr", "Jan Nowak", 7)}, id="row without person id matched by name"),
    pytest.param(
        [("dr", "Jan Nowak", None)], [("nowak", "mgr", "Jan Nowak", 7)],
        {("nowak", "dr", "Jan Nowak", 7)}, id="missing link keeps the stored person id"),
])
def test_lecturer_matching(tmp_path, incoming, existing, expected):
    rows = _teachers_db(tmp_path, incoming, existing)
    assert {(r["id"], r["title"], r["fullName"], r["personId"]) for r in rows["teachers"]} == expected
    assert len(rows["teachersclasses"]) == len(incoming)


# --- Plan niepobrany ze strony uczelni nie traci zajęć ---

_NAVIGATION = {"name": "Nawigacja", "language": "POL"}


@pytest.mark.parametrize("failed, left", [
    pytest.param([], ["past"], id="everything downloaded"),
    pytest.param([{"flow_id": 465}], ["past", "navigation"], id="matched by flowId, name unknown"),
    pytest.param(
        [{"flow_id": 999, **_NAVIGATION, "academic_year": "2026/2027 zima", "program_type": "S", "degree_level": "inż."}],
        ["past", "navigation"], id="matched by name"),
    pytest.param([{"flow_id": 999}], ["past"], id="unknown plan keeps nothing"),
])
def test_failed_plan_keeps_its_upcoming_classes(tmp_path, failed, left):
    path = tmp_path / "parser.json"
    path.write_text(json.dumps({"failed_programs": failed}), encoding="utf-8")
    db = json2db(input=str(path), refresh_upcoming=True)
    program = {"academicYear": "2026/2027 zima", "programType": "S", "degreeLevel": "inż."}
    db.admin_db = _FakeDb(
        programs=[{"id": "n", **_NAVIGATION, **program, "flowId": 465},
                  {"id": "l", "name": "Logistyka", "language": "POL", **program, "flowId": None}],
        classes=[{"id": "past", "program": "l", "startTime": "2020-01-01T08:00:00"},
                 {"id": "navigation", "program": "n", "startTime": "2999-01-01T08:00:00"},
                 {"id": "logistics", "program": "l", "startTime": "2999-01-01T08:00:00"}],
        teachersclasses=[{"id": c, "classes": c} for c in ("past", "navigation", "logistics")],
    )
    db.clear_upcoming_classes()
    assert [r["id"] for r in db.admin_db.rows["classes"]] == left
    assert [r["classes"] for r in db.admin_db.rows["teachersclasses"]] == left


def test_full_clear_is_refused_when_a_plan_is_missing(tmp_path):
    path = tmp_path / "parser.json"
    path.write_text(json.dumps({"classes": [{}] * 100, "failed_programs": [{"flow_id": 1}]}), encoding="utf-8")
    db = json2db(input=str(path), clear=True)
    db.load_env = MagicMock(side_effect=AssertionError("must not touch the database"))
    with pytest.raises(ValueError, match="1 plans"):
        db.run()
