"""Czytanie tabeli planu ze strony uczelni (HTML jak z plany.am.szczecin.pl)."""

import json
from unittest.mock import MagicMock

import pytest
import requests
from bs4 import BeautifulSoup

from scrapper import http_scrapper
from scrapper.http_scrapper import HttpScrapper, fetch_plan_http, parse_lecturers, parse_schedule

HEADERS = ["", "Czas od", "Czas do", "Liczba godzin", "Grupy", "Zajęcia", "Forma zaj.",
           "Nr uruch.", "Sala", "Prowadzący", "Forma zaliczenia", "Id uruch.", "Uwagi", ""]
CELLS = {
    "Czas od": "17:20", "Czas do": "19:00", "Liczba godzin": "2h00m",
    "Grupy": "L01/TM/2024/2025 ZS&nbsp;, L02/TM/2024/2025 ZS&nbsp;",
    "Zajęcia": "Spotkanie w sprawie praktyk", "Nr uruch.": "1",
    "Sala": '<a class="planLink" href="/Plany/PlanySal/1">WChrobrego 19</a>&nbsp;, '
            '<a class="planLink" href="/Plany/PlanySal/2">WChrobrego 110</a>&nbsp;',
    "Prowadzący": '<a class="planLink" href="/Plany/PlanyProwadzacych/411">mgr inż. kpt. ż. w. January Szafraniak</a>&nbsp;'
                  '<a class="planLink" href="/Plany/PlanyProwadzacych/407">mgr inż. kpt. ż. w. Tomasz Pluta</a>&nbsp;'
                  '<a class="planLink" href="/Plany/PlanyProwadzacych/430">dr hab. inż. st. of.  Jarosław Artyszuk</a>&nbsp;',
    "Id uruch.": "24978", "Uwagi": "Brak",
}


def _html(headers=HEADERS):
    head = "".join(f"<td><table><tr><td>{h}</td></tr></table></td>" for h in headers)
    row = "".join(f"<td>{CELLS.get(h, '&nbsp;')}</td>" for h in headers)
    return (
        f'<table><tr id="gridViewPlanyTokow_DXHeadersRow0">{head}</tr>'
        '<tr class="dxgvGroupRow_iOS"><td>Data Zajęć: 2026.11.12 czwartek</td></tr>'
        f'<tr class="dxgvDataRow_iOS">{row}</tr></table>'
    )


def _cell(html):
    return BeautifulSoup(f"<td>{html}</td>", "html.parser").td


def test_row_with_several_lecturers():
    assert parse_schedule(_html(), "Transport Morski S inż. 4.00 2024/2025 zima", 449) == [{
        "Plan dla toku": "Transport Morski S inż. 4.00 2024/2025 zima", "flow_id": 449,
        "Data zajęć": "2026.11.12 czwartek", "Czas od": "17:20", "Czas do": "19:00",
        "Liczba godzin": "2h00m", "Grupy": "L01/TM/2024/2025 ZS , L02/TM/2024/2025 ZS",
        "Przedmiot": "Spotkanie w sprawie praktyk", "Forma zajęć": "",
        "Sala": "WChrobrego 19,WChrobrego 110",
        "Prowadzący": "mgr inż. kpt. ż. w. January Szafraniak mgr inż. kpt. ż. w. Tomasz Pluta "
                      "dr hab. inż. st. of. Jarosław Artyszuk",
        "Forma zaliczenia": "", "Uwagi": "Brak",
        "lecturers": [
            {"person_id": 411, "name": "mgr inż. kpt. ż. w. January Szafraniak"},
            {"person_id": 407, "name": "mgr inż. kpt. ż. w. Tomasz Pluta"},
            {"person_id": 430, "name": "dr hab. inż. st. of. Jarosław Artyszuk"},
        ],
    }]


def test_columns_are_found_by_header_not_position():
    moved = ["", "Prowadzący", "Nowa kolumna", *[h for h in HEADERS[1:] if h != "Prowadzący"]]
    assert parse_schedule(_html(moved), "Plan", 1) == parse_schedule(_html(), "Plan", 1)


def test_missing_column_fails_instead_of_saving_garbage():
    renamed = ["Wykładowca" if h == "Prowadzący" else h for h in HEADERS]
    with pytest.raises(ValueError, match="Prowadzący"):
        parse_schedule(_html(renamed), "Plan", 1)


def test_plan_without_classes():
    assert parse_schedule('<table><tr class="dxgvEmptyDataRow_iOS"><td>Brak danych</td></tr></table>', "Plan", 1) == []


@pytest.mark.parametrize("html, expected", [
    ("&nbsp;", []),
    ('<a href="/Plany/PlanyProwadzacych/1">dr Jan Nowak</a>, <a href="/Plany/PlanyProwadzacych/2">mgr Anna Lis</a>',
     [{"person_id": 1, "name": "dr Jan Nowak"}, {"person_id": 2, "name": "mgr Anna Lis"}]),
    ('<a href="/Plany/PlanyProwadzacych/1">dr Jan Nowak</a>&nbsp;mgr Anna Lis',
     [{"person_id": 1, "name": "dr Jan Nowak"}, {"person_id": None, "name": "mgr Anna Lis"}]),
    ("<a>dr Jan Nowak</a>", [{"person_id": None, "name": "dr Jan Nowak"}]),
])
def test_parse_lecturers(html, expected):
    assert parse_lecturers(_cell(html)) == expected


# --- Plan, którego nie udało się pobrać ---

def _run(tmp_path, monkeypatch, plans, fetch):
    monkeypatch.chdir(tmp_path)
    monkeypatch.setattr(http_scrapper, "RETRY_PAUSE", 0)
    monkeypatch.setattr(http_scrapper, "fetch_plan_http", fetch)
    (tmp_path / "mapper.json").write_text(json.dumps(plans), encoding="utf-8")
    HttpScrapper(input="mapper.json", output="scrapper.json").run(max_workers=2)
    return json.loads((tmp_path / "scrapper.json").read_text(encoding="utf-8"))


def test_failed_plans_are_retried_then_marked(tmp_path, monkeypatch):
    tries = []

    def fetch(flow_id):
        tries.append(flow_id)
        if flow_id == "3" or (flow_id == "2" and tries.count("2") < 2):
            raise requests.Timeout("wolna strona")
        return [{"flow_id": int(flow_id)}]

    rows = _run(tmp_path, monkeypatch, {"1": "A", "2": "B", "3": "C"}, fetch)
    assert rows == [{"flow_id": 1}, {"flow_id": 2}, {"flow_id": 3, "Plan dla toku": "C", "failed": True}]
    assert (tries.count("1"), tries.count("2"), tries.count("3")) == (1, 2, 3)


def test_dead_site_is_not_hammered_with_retries(tmp_path, monkeypatch):
    fetch = MagicMock(side_effect=requests.ConnectionError)
    rows = _run(tmp_path, monkeypatch, {str(i): "A" for i in range(30)}, fetch)
    assert fetch.call_count == 30
    assert len(rows) == 30 and all(r["failed"] for r in rows)


def _site(monkeypatch, page, status=200):
    response = requests.Response()
    response.status_code, response._content, response.encoding = status, page.encode(), "utf-8"
    monkeypatch.setattr(requests.Session, "get", lambda *a, **k: response)


@pytest.mark.parametrize("page, status", [
    ("<h1>Przerwa techniczna</h1>", 200),
    ("Plan dla toku: <strong>Informatyka</strong>", 200),
    ("Plan dla toku: <strong>Informatyka</strong>", 500),
])
def test_broken_page_is_an_error_not_an_empty_plan(monkeypatch, page, status):
    """Wcześniej brak zakresu dat znaczył "tylko dzisiaj", więc reszta zajęć znikała."""
    _site(monkeypatch, page, status)
    with pytest.raises((ValueError, requests.HTTPError)):
        fetch_plan_http("449")


def test_plan_that_does_not_exist(monkeypatch):
    _site(monkeypatch, '<input type="radio" value="2026,12,22\\2026,12,22\\0">')
    assert fetch_plan_http("5") == []
