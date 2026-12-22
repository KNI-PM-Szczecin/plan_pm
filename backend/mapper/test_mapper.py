import json
from collections import Counter

import pytest
import requests

import mapper.mapper as mapper_module
from mapper import Mapper

PLAN = '<p><i>Plan dla toku:</i> <strong>Nawigacja</strong></p><input type="radio">'
NO_PLAN = '<input type="radio">'


def _run(tmp_path, monkeypatch, answer, count):
    """Mapper na podstawionej stronie: answer(id, która próba) → HTML, kod albo wyjątek."""
    tries = Counter()

    def get(url, timeout):
        flow_id = int(url.rsplit("/", 1)[1])
        tries[flow_id] += 1
        page = answer(flow_id, tries[flow_id])
        if isinstance(page, Exception):
            raise page
        response = requests.Response()
        response.status_code = page if isinstance(page, int) else 200
        response._content, response.encoding = str(page).encode(), "utf-8"
        return response

    monkeypatch.chdir(tmp_path)
    monkeypatch.setattr(mapper_module, "RETRY_PAUSE", 0)
    monkeypatch.setattr(requests, "get", get)
    Mapper(output="mapper.json").run(minID=0, maxID=count)
    return json.loads((tmp_path / "mapper.json").read_text(encoding="utf-8")), tries


def test_silent_page_is_retried_and_never_taken_for_a_missing_plan(tmp_path, monkeypatch):
    """Timeout znaczył "nie ma planu", więc jego zajęcia kasował json2db."""
    def answer(flow_id, attempt):
        return {
            0: PLAN,
            1: NO_PLAN,
            2: requests.Timeout() if attempt == 1 else PLAN,
            3: 503,
            4: "<h1>Przerwa techniczna</h1>",
        }[flow_id]

    plans, tries = _run(tmp_path, monkeypatch, answer, 5)
    assert plans == {"0": "Nawigacja", "2": "Nawigacja", "3": None, "4": None}
    assert tries == {0: 1, 1: 1, 2: 2, 3: 3, 4: 3}


def test_dead_site_stops_the_pipeline(tmp_path, monkeypatch):
    with pytest.raises(RuntimeError, match="nie odpowiada"):
        _run(tmp_path, monkeypatch, lambda *_: requests.ConnectionError(), 30)
    assert not (tmp_path / "mapper.json").exists()


@pytest.mark.slow
def test_check_page_valid():
    # ID 404 is a known valid plan
    mapper = Mapper()
    flow_id, name = mapper.check_page(404)
    assert flow_id == 404
    assert name is not None


@pytest.mark.slow
def test_check_page_invalid():
    # ID 0 should return no plan
    mapper = Mapper()
    flow_id, name = mapper.check_page(0)
    assert flow_id == 0
    assert name is None
