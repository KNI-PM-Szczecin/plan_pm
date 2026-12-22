"""Podsumowanie pipeline'u wysyłane na Discord."""

import json

import pytest

import notifier


@pytest.mark.parametrize("warnings, expected", [
    ([], "🧩 Sparsowane zajęcia: **2**"),
    (["a", "b", "c", "d"],
     "🧩 Sparsowane zajęcia: **2**\n⚠️ Do sprawdzenia: **4**\n• a\n• b\n• c"),
])
def test_warnings_reach_the_summary(tmp_path, monkeypatch, warnings, expected):
    monkeypatch.setattr(notifier, "OUTPUT_DIR", tmp_path)
    (tmp_path / "parser.json").write_text(
        json.dumps({"classes": [1, 2], "warnings": warnings}), encoding="utf-8")
    assert notifier.pipeline_stats_text() == expected
