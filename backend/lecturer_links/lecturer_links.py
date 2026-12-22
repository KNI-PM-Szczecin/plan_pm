"""Links each lecturer to their own page on the university site.

The app's footer under the schedule opens the official plan. For students it
uses programs."flowId" (the mapper knows every plan's id); lecturers have no
such id in the scraped rows — a class only carries the lecturer's name. The
university does publish one page per lecturer,
https://plany.am.szczecin.pl/Plany/PlanyProwadzacych/{id}, headed
"Plan dla prowadzącego: <b>dr inż. Jan Kowalski</b>". This module walks that id
range, matches the names against the `teachers` table and stores the id in
teachers."personId".

Matching (scrape 12.2026: 294 of 298 exact, the other 4 by name alone):
- exact "{title} {fullName}", whitespace and case normalised;
- otherwise the bare name, when exactly one university page ends with it —
  catches a promotion ("mgr" in an old class row, "dr inż." on the site) and a
  title the parser glued two people into;
- one name under two ids → the larger, newer id (same rule as programs).

It never clears anything and never fails the pipeline: a lecturer without an
id just gets the home page in the app.
"""

import argparse
import json
import logging
import os
import re
import threading
import time
from concurrent.futures import ThreadPoolExecutor

import requests

from console_setup import force_utf8_output
from structure_check.structure_check import client_from_env

force_utf8_output()

PAGE_URL = "https://plany.am.szczecin.pl/Plany/PlanyProwadzacych/{}"
# Ids seen in 12.2026: 327–789. The upper bound leaves room for new hires; the
# run warns when a page shows up near it, so the range can be raised in time.
MIN_ID = 1
MAX_ID = 1200
HEADER = re.compile(r"Plan dla prowadzącego:\s*<b>([^<]*)</b>")

os.makedirs("./logs", exist_ok=True)
logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)
logger.propagate = False
logging.getLogger("httpx").setLevel(logging.WARNING)
if not logger.handlers:
    _handler = logging.FileHandler("./logs/lecturer_links.log", mode="w+", encoding="utf-8")
    _handler.setFormatter(logging.Formatter("%(asctime)s [%(levelname)s] %(message)s"))
    logger.addHandler(_handler)


def normalize(text: str) -> str:
    return " ".join(text.split()).lower()


def parse_lecturer_page(html: str) -> str | None:
    """Lecturer name with title from a lecturer page, or None for an empty id."""
    match = HEADER.search(html)
    if not match:
        return None
    name = " ".join(match.group(1).split())
    return name or None


def scan(min_id: int = MIN_ID, max_id: int = MAX_ID, workers: int = 10) -> dict[int, str]:
    """Walks the university's lecturer pages. Returns {page id: "title name"}."""
    found: dict[int, str] = {}
    lock = threading.Lock()
    session = requests.Session()

    def check(person_id: int) -> None:
        for attempt in range(3):
            try:
                response = session.get(PAGE_URL.format(person_id), timeout=30)
                name = parse_lecturer_page(response.text) if response.ok else None
                if name:
                    with lock:
                        found[person_id] = name
                return
            except requests.RequestException as exc:
                logger.warning(f"{person_id}: attempt {attempt + 1} failed: {exc}")
        logger.error(f"{person_id}: gave up after 3 attempts")

    with ThreadPoolExecutor(max_workers=workers) as executor:
        list(executor.map(check, range(min_id, max_id + 1)))

    if found and max(found) > max_id - 100:
        logger.warning(f"Lecturer page {max(found)} is close to MAX_ID={max_id} — raise it.")
        print(f"⚠️  Strona prowadzącego {max(found)} blisko MAX_ID={max_id} — podnieś zakres.")
    return found


def match_teachers(teachers: list[dict], pages: dict[int, str]) -> dict[str, int]:
    """Maps teacher row id → university page id (see the module docstring)."""
    by_full: dict[str, int] = {}
    for page_id, name in pages.items():
        key = normalize(name)
        by_full[key] = max(page_id, by_full.get(key, page_id))

    matched: dict[str, int] = {}
    for teacher in teachers:
        full_name = normalize(teacher["fullName"] or "")
        if not full_name:
            continue
        exact = by_full.get(normalize(f"{teacher.get('title') or ''} {full_name}"))
        if exact is not None:
            matched[teacher["id"]] = exact
            continue
        candidates = {
            page_id
            for key, page_id in by_full.items()
            if key == full_name or key.endswith(" " + full_name)
        }
        names = {normalize(pages[page_id]) for page_id in candidates}
        if len(names) == 1:
            matched[teacher["id"]] = max(candidates)
    return matched


def update_person_ids(db, pages: dict[int, str], dry_run: bool = False) -> tuple[int, int, int]:
    """Writes teachers."personId". Returns (teachers, matched, changed)."""
    teachers = db.table("teachers").select("id, fullName, title, personId").execute().data
    matched = match_teachers(teachers, pages)
    changed = [
        {"id": t["id"], "fullName": t["fullName"], "title": t["title"], "personId": matched[t["id"]]}
        for t in teachers
        if t["id"] in matched and t.get("personId") != matched[t["id"]]
    ]
    for t in teachers:
        if t["id"] not in matched:
            logger.warning(f"No university page for {t.get('title')} {t['fullName']}")
    if changed and not dry_run:
        # Full rows, so the upsert never turns a column into NULL.
        db.table("teachers").upsert(changed, on_conflict="id").execute()
    return len(teachers), len(matched), len(changed)


def run(dry_run: bool = False, output: str = "./output/lecturer_links.json") -> tuple[int, int, int]:
    start = time.time()
    pages = scan()
    if len(pages) < 50:
        # The site is down or changed its markup — do not touch the table.
        raise RuntimeError(f"Tylko {len(pages)} stron prowadzących — strona uczelni nie działa?")
    os.makedirs(os.path.dirname(output), exist_ok=True)
    with open(output, "w", encoding="utf-8") as f:
        json.dump(pages, f, ensure_ascii=False, indent=1)
    total, matched, changed = update_person_ids(client_from_env(), pages, dry_run=dry_run)
    summary = (
        f"Strony prowadzących: {len(pages)}, prowadzący w bazie: {total}, "
        f"dopasowani: {matched}, zmienieni: {changed}"
        f"{' (dry run)' if dry_run else ''}, {time.time() - start:.1f} s"
    )
    logger.info(summary)
    print(summary)
    return total, matched, changed


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Zapisuje teachers.personId — id planu prowadzącego na stronie uczelni"
    )
    parser.add_argument("--dry-run", action="store_true", help="Policz, ale nie zapisuj do bazy")
    args = parser.parse_args()
    run(dry_run=args.dry_run)


if __name__ == "__main__":
    main()
