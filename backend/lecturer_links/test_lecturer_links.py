"""Linking lecturers to their page on the university site (teachers.personId).

Names are real cases from the 12.2026 scrape.
"""

from unittest.mock import MagicMock

from lecturer_links.lecturer_links import match_teachers, parse_lecturer_page, update_person_ids

PAGES = {
    773: "dr inż. Adrian Smagło",
    614: "dr hab. inż. Tomasz Kogut",
    407: "mgr inż. kpt. ż. w. Tomasz Pluta",
    564: "dr inż. Olga Kopczyńska",
    696: "dr inż. Olga Kopczyńska",
    500: "dr hab. Mariusz Jedliński",
}


def _teacher(id_, full_name, title, person_id=None):
    return {"id": id_, "fullName": full_name, "title": title, "personId": person_id}


def test_page_header_gives_name_with_title():
    html = '<span>Plan dla prowadzącego: <b>dr inż.  Adrian Smagło</b></span>'
    assert parse_lecturer_page(html) == "dr inż. Adrian Smagło"
    assert parse_lecturer_page("<html>Brak planu</html>") is None


def test_exact_title_and_name():
    assert match_teachers([_teacher("a", "Adrian Smagło", "dr inż.")], PAGES) == {"a": 773}


def test_promotion_falls_back_to_the_only_page_with_that_name():
    # Class rows still say "mgr", the site already says "dr inż.".
    teachers = [_teacher("old", "Adrian Smagło", "mgr"), _teacher("k", "Tomasz Kogut", "dr inż.")]
    assert match_teachers(teachers, PAGES) == {"old": 773, "k": 614}


def test_title_with_another_lecturer_glued_in_still_matches_by_name():
    teachers = [_teacher("p", "Tomasz Pluta", "mgr inż. kpt. ż. w. January Szafraniak mgr inż. kpt. ż. w.")]
    assert match_teachers(teachers, PAGES) == {"p": 407}


def test_same_name_under_two_ids_takes_the_newer():
    assert match_teachers([_teacher("o", "Olga Kopczyńska", "dr inż.")], PAGES) == {"o": 696}


def test_unknown_lecturer_is_left_without_id():
    assert match_teachers([_teacher("x", "Jan Nieznany", "dr")], PAGES) == {}


def test_two_different_people_with_one_name_are_not_guessed():
    pages = {1: "dr Jan Nowak", 2: "mgr inż. Jan Nowak"}
    assert match_teachers([_teacher("n", "Jan Nowak", "prof.")], pages) == {}


def test_update_sends_full_rows_only_for_changed_ids():
    db = MagicMock()
    table = db.table.return_value
    table.select.return_value.execute.return_value.data = [
        _teacher("a", "Adrian Smagło", "dr inż.", person_id=773),  # unchanged
        _teacher("k", "Tomasz Kogut", "dr hab. inż.", person_id=None),
        _teacher("x", "Jan Nieznany", "dr"),
    ]
    assert update_person_ids(db, PAGES) == (3, 2, 1)
    table.upsert.assert_called_once_with(
        [{"id": "k", "fullName": "Tomasz Kogut", "title": "dr hab. inż.", "personId": 614}],
        on_conflict="id",
    )


def test_dry_run_writes_nothing():
    db = MagicMock()
    table = db.table.return_value
    table.select.return_value.execute.return_value.data = [_teacher("a", "Adrian Smagło", "dr inż.")]
    assert update_person_ids(db, PAGES, dry_run=True) == (1, 1, 1)
    table.upsert.assert_not_called()
