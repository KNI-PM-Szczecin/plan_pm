import argparse
import logging
import os
import json
from typing import Any
from dotenv import load_dotenv
from supabase import create_client
import datetime
import time
from zoneinfo import ZoneInfo

from console_setup import force_utf8_output

force_utf8_output()

# Read epoch timestamps back in the same zone the parser wrote them (Warsaw),
# so the formatted start/end strings — which are also the upsert/join keys —
# are deterministic regardless of the host machine's timezone.
WARSAW_TZ = ZoneInfo("Europe/Warsaw")

# Database structure:
# Building
# Classes
# Programs
# Rooms
# Teachers
# Teachersclasses

load_dotenv()

os.makedirs("./logs", exist_ok=True)
logger = logging.getLogger("json2db")
logger.setLevel(logging.INFO)
logger.propagate = False  # keep these logs out of root (and out of mapper.log)
# Supabase's httpx client logs every REST request at INFO — too noisy for our logs.
logging.getLogger("httpx").setLevel(logging.WARNING)
if not logger.handlers:
    _handler = logging.FileHandler("./logs/json2db.log", mode="w+", encoding="utf-8")
    _handler.setFormatter(logging.Formatter("%(asctime)s [%(levelname)s] %(message)s"))
    logger.addHandler(_handler)


def _resolve_env_mode() -> str:
    # PLANPM_ENV (set by callers like the MCP server) wins over the global
    # .env_mode file, so a single run can target test/prod without flipping it.
    override = os.environ.get("PLANPM_ENV")
    if override in ("prod", "test"):
        return override
    path = os.path.join(os.path.dirname(__file__), "..", ".env_mode")
    try:
        return open(path).read().strip()
    except OSError:
        return "prod"


_prefix = "TEST_" if _resolve_env_mode() == "test" else ""

_PAGE_SIZE = 1000
MIN_CLASSES_TO_CLEAR = 100

def _fetch_all(query_builder, page_size: int = _PAGE_SIZE) -> list:
    """Fetch all rows from a Supabase query by paginating in chunks of page_size."""
    rows = []
    offset = 0
    while True:
        batch = query_builder.range(offset, offset + page_size - 1).execute()
        rows.extend(batch.data)
        if len(batch.data) < page_size:
            break
        offset += page_size
    return rows

class json2db:
    db: Any
    data: dict
    
    def __init__(self, input, dry_run=False, clear=False, force=False, refresh_upcoming=False):
        if clear and refresh_upcoming:
            raise ValueError("Choose either clear or refresh_upcoming, not both")
        self.dry_run = dry_run
        self.clear = clear
        self.force = force
        self.refresh_upcoming = refresh_upcoming
        self.log("Json2DB loaded.")
        with open(input, encoding="utf8") as file:
            self.data = json.loads(file.read())

    def log(self, *args):
        """Print to stdout (live panel terminal) and persist to json2db.log (history tab)."""
        print(*args)
        logger.info(" ".join(str(a) for a in args))

    def load_env(self):
        # Load environment variables and create a db connection.
        # The backend is trusted server-side and uses the service-role key for
        # everything (reads, upserts, deletes) — it must bypass RLS.
        url = os.environ.get(f"{_prefix}SUPABASE_URL")
        service_key = os.environ.get(f"{_prefix}SUPABASE_SERVICE_KEY")

        if not url or not service_key:
            raise EnvironmentError(
                f"{_prefix}SUPABASE_URL and {_prefix}SUPABASE_SERVICE_KEY are required. "
                "Add them to your .env file."
            )

        self.log("Got url: ", url)

        self.admin_db = create_client(url, service_key)
        self.db = self.admin_db  # alias — all writes go through the service key
        
    def clear_db(self):
        self.admin_db.table("teachersclasses").delete().neq("id", "00000000-0000-0000-0000-000000000000").execute()
        self.admin_db.table("classes").delete().neq("id", "00000000-0000-0000-0000-000000000000").execute()
        self.admin_db.table("programs").delete().neq("id", "00000000-0000-0000-0000-000000000000").execute()
        self.admin_db.table("rooms").delete().neq("id", "00000000-0000-0000-0000-000000000000").execute()
        self.admin_db.table("teachers").delete().neq("id", "00000000-0000-0000-0000-000000000000").execute()
        self.admin_db.table("building").delete().neq("id", "00000000-0000-0000-0000-000000000000").execute()

    def clear_upcoming_classes(self):
        """Replace today's/future schedule while retaining past classes and their links.

        Plans the scrapper could not download keep their current classes: they are
        missing from the input, not cancelled by the university.
        """
        cutoff = datetime.datetime.now(WARSAW_TZ).strftime("%Y-%m-%dT00:00:00")
        kept_programs = self._failed_program_ids()
        classes = [
            row for row in _fetch_all(
                self.admin_db.table("classes").select("id, program")
                .gte("startTime", cutoff).order("id")
            )
            if row["program"] not in kept_programs
        ]
        # Delete links explicitly: do not depend on an ON DELETE CASCADE policy.
        for offset in range(0, len(classes), 100):
            ids = [row["id"] for row in classes[offset:offset + 100]]
            self.admin_db.table("teachersclasses").delete().in_("classes", ids).execute()
            self.admin_db.table("classes").delete().in_("id", ids).execute()
        self.log(f"Usunięto {len(classes)} zajęć od {cutoff}; historia pozostaje.")

    def _failed_program_ids(self):
        """Ids of programs whose plan could not be downloaded, by flowId or by name."""
        failed = self.data.get("failed_programs", [])
        if not failed:
            return set()
        flow_ids = {plan["flow_id"] for plan in failed}
        # Same columns as the unique index on programs.
        keys = {
            (p["name"], p["academic_year"], p["language"], p["program_type"], p["degree_level"])
            for p in failed if "name" in p
        }
        kept = [
            p for p in _fetch_all(
                self.admin_db.table("programs")
                .select("id, name, academicYear, language, programType, degreeLevel, flowId").order("id")
            )
            if p["flowId"] in flow_ids
            or (p["name"], p["academicYear"], p["language"], p["programType"], p["degreeLevel"]) in keys
        ]
        self.log(f"Niepobrane plany: {len(failed)}. Zachowuję zajęcia programów: {[p['name'] for p in kept]}")
        return {p["id"] for p in kept}

    def load_teachers(self):
        """Upserts lecturers, one row per person.

        A person is recognised by the university's own id (`personId`, taken from
        the link to their page), so a promotion or a corrected name updates their
        row instead of adding a second one that splits the plan in two. The row id
        never changes: the app stores it as the lecturer's choice.

        Only the current title is kept. The university does the same — classes from
        October already show a title granted in December.
        """
        self.log("Loading teachers.")
        # One entry per (fullName, title): that is the table's unique key.
        incoming = {}
        for teacher in self.data["teachers"]:
            key = (teacher["fullName"], teacher["title"])
            person_id = teacher.get("person_id")
            incoming[key] = max(incoming.get(key) or 0, person_id or 0) or None

        existing = _fetch_all(self.db.table("teachers").select("id, fullName, title, personId").order("id"))
        rows = self._match_teachers(incoming, existing)

        known, new = [], []
        for (full_name, title), person_id in incoming.items():
            row = rows.get((full_name, title))
            record = {"fullName": full_name, "title": title, "personId": person_id}
            if row is None:
                new.append(record)
                continue
            record["id"] = row["id"]
            record["personId"] = person_id or row["personId"]
            if (row["fullName"], row["title"]) != (full_name, title):
                self.log(f"Zmiana danych prowadzącego: {row['title']} {row['fullName']} → {title} {full_name}")
            known.append(record)
        # Separate batches: a bulk upsert takes the union of keys and would send
        # a NULL id for the new rows.
        if known:
            self.db.table("teachers").upsert(known, on_conflict="id").execute()
        if new:
            self.db.table("teachers").upsert(new, on_conflict="fullName, title").execute()
        self.log(f"Wpisano {len(incoming)} prowadzących do bazy.")
        return len(incoming)

    @staticmethod
    def _match_teachers(incoming, existing):
        """Maps (fullName, title) → the existing row of that person.

        Tried in order, each row used at most once:
        1. the same name and title — first, so that a rename can never collide
           with a row that already has them (the unique key would fail the load
           after the upcoming classes were cleared);
        2. the same personId, if the names share a word — a reused id must not
           hand one lecturer's row to someone else;
        3. the same name, when only one person has it on both sides and one side
           has no personId to compare.
        """
        by_key = {(row["fullName"], row["title"]): row for row in existing}
        matched = {key: by_key[key] for key in incoming if key in by_key}
        used = {row["id"] for row in matched.values()}
        names = [full_name for full_name, _ in incoming]

        def same_person(row, full_name, person_id):
            if person_id and row["personId"]:
                return row["personId"] == person_id and set(row["fullName"].split()) & set(full_name.split())
            return (
                row["fullName"] == full_name
                and names.count(full_name) == 1
                and sum(other["fullName"] == full_name for other in existing) == 1
            )

        for key, person_id in incoming.items():
            if key in matched:
                continue
            row = next((r for r in existing if r["id"] not in used and same_person(r, key[0], person_id)), None)
            if row:
                matched[key] = row
                used.add(row["id"])
        return matched

    def load_buildings(self):
        self.log("Loading buildings.")
        query = []
        for building in self.data["building"]:
            query.append({
                "name": building
            })

        _ = self.db.table("building").upsert(query, on_conflict="name").execute()
        self.log(f"Wpisano {len(query)} budynków do bazy.")
        return len(query)
    
    def load_rooms(self):
        self.log("Loading rooms")
        
        response = self.db.table("building").select("id, name").execute()
        buildings = {v['name']: v['id'] for v in response.data}
        
        existing_rooms = _fetch_all(self.db.table("rooms").select("name, building"))
        existing_keys = {(room["name"], room["building"]) for room in existing_rooms}
        query = []
        for room in self.data["rooms"]:
            if room["building"] != None:
                building_name = self.data["building"][room["building"]]
                id = buildings.get(building_name)
                
                row = {
                    "name": room["room"],
                    "building": id
                }
            else:
                row = {
                    "name": room["room"],
                    "building": None
                }
            # PostgreSQL treats NULL values as distinct in a regular UNIQUE
            # constraint, so upsert alone would duplicate unassigned rooms.
            key = (row["name"], row["building"])
            if key not in existing_keys:
                query.append(row)
                existing_keys.add(key)
                
        if query:
            _ = self.db.table("rooms").upsert(query, on_conflict="name, building").execute()

        self.log(f"Wpisano {len(query)} sal do bazy.")
        return len(query)
    
    def load_programs(self):
        self.log("Loading programs")
        
        current_year: int = datetime.datetime.now().year
        current_month: int = datetime.datetime.now().month
        
        # September counts as winter: the university publishes the October
        # schedule weeks before term starts, so a run on e.g. 15 Sep must
        # already resolve to the upcoming academic year, or every cohort comes
        # out one year too low. September is the earliest the new schedule is
        # ever propagated, so the wall clock is a safe signal here.
        is_winter_semester: bool = True if current_month >= 9 else False
         
        query: list = []
        for program in self.data["programs"]:
            # Calculate shitty academic year to current year
            programs_year: int = int(program["academic_year"].split(" ")[0].split("/")[0])

            current_academic_start_year = current_year if is_winter_semester else current_year - 1
            
            if programs_year > current_academic_start_year:
                final_year = 0

            else:
                final_year = current_academic_start_year - programs_year + 1
            
            row = {
                "name": program["name"],
                "programType": program["program_type"],
                "degreeLevel": program["degree_level"],
                "language": program["language"],
                "academicYear": program["academic_year"],
                "courseLength": float(program["course_length"]),
                "year": final_year
            }
            # Id planu na plany.am.szczecin.pl — link do oficjalnego planu w
            # aplikacji. Tylko gdy parser go podał (stary parser.json nie ma).
            if program.get("flow_id") is not None:
                row["flowId"] = program["flow_id"]
            query.append(row)
        # Osobno wiersze z id i bez: zbiorczy upsert wstawia brakujące kolumny
        # jako NULL, więc wspólna paczka kasowałaby znane już id planu.
        on_conflict = "name, programType, degreeLevel, language, academicYear"
        for batch in (
            [row for row in query if "flowId" in row],
            [row for row in query if "flowId" not in row],
        ):
            if batch:
                _ = self.db.table("programs").upsert(batch, on_conflict=on_conflict).execute()
        self.log(f"Wpisano {len(query)} toków do bazy.")
        return len(query)
        
    
    def load_classes(self):
        self.log("Loading classes")

        query = []
        programs_data = _fetch_all(self.db.table("programs").select("id, name, academicYear, language, programType, courseLength, degreeLevel"))
        programs_map = {v["id"] : [v["name"], v["academicYear"], v["language"], v["programType"], v["courseLength"], v["degreeLevel"]] for v in programs_data}

        buildings_data = _fetch_all(self.db.table("building").select("id, name"))
        buildings_map = {v["name"]: v["id"] for v in buildings_data}

        rooms_data = _fetch_all(self.db.table("rooms").select("id, name, building"))
        room_map = {(v["name"], v["building"]): v["id"] for v in rooms_data}

        processed_class_keys = set()

        for sclass in self.data["classes"]:
            found_program = self.data["programs"][sclass["program"]]
            program_name = found_program["name"]
            program_type = found_program["program_type"]
            degree_level = found_program["degree_level"]
            academic_year = found_program["academic_year"]
            course_length = float(found_program["course_length"])
            language = found_program["language"]

            found_program_id = None
            program = [program_name, academic_year, language, program_type, course_length, degree_level]
            for program_id, program_value in programs_map.items():
                if (program_value == program):
                    found_program_id = program_id

            if (found_program_id == None):
                self.log("Nie znaleziono ID dla programu - niedobrze")
                continue

            room = sclass["room"]
            room_id = None
            if (room != None):
                room_data = self.data["rooms"][sclass["room"]]
                room_name = room_data["room"]
                b_idx = room_data.get("building")
                building_uuid = buildings_map.get(self.data["building"][b_idx]) if b_idx is not None else None
                room_id = room_map.get((room_name, building_uuid))

            subject = sclass["subject"]
            subject_name = self.data["subjects"][subject]

            start_time_formatted = datetime.datetime.fromtimestamp(int(sclass["startTime"]), WARSAW_TZ).strftime("%Y-%m-%dT%H:%M:%S")
            end_time_formatted = datetime.datetime.fromtimestamp(int(sclass["endTime"]), WARSAW_TZ).strftime("%Y-%m-%dT%H:%M:%S")

            current_class_key = (subject_name, start_time_formatted, sclass["group"], found_program_id)

            if current_class_key in processed_class_keys:
                # print(f"Pominięto duplikat klasy w JSON: {current_class_key}")
                continue
            processed_class_keys.add(current_class_key)

            query.append({
                "startTime": start_time_formatted,
                "endTime": end_time_formatted,
                "program": found_program_id,
                "subject": subject_name,
                "group": sclass["group"],
                "room": room_id,
                "notes": sclass["notes"]
            })

        _ = self.db.table("classes").upsert(query, on_conflict="subject, startTime, group, program").execute()
        self.log(f"Wpisano {len(query)} zajęć do bazy.")
        return len(query)

    def load_teachers_classes(self):
        self.log("Loading teachers/classes")

        classes_data = _fetch_all(self.db.table("classes").select("id, subject, group, startTime, program"))
        programs_data = _fetch_all(self.db.table("programs").select("id, name, academicYear, language, programType, courseLength, degreeLevel"))
        teachers_data = _fetch_all(self.db.table("teachers").select("id, fullName, title").order("id"))

        classes_map = {
            (v["subject"], v["group"], v["startTime"], v["program"]): v["id"]
            for v in classes_data
        }

        programs_map = {
            (v["name"], v["academicYear"], v["language"], v["programType"],
             float(v["courseLength"]), v["degreeLevel"]): v["id"]
            for v in programs_data
        }

        # By name AND title: the name alone picked a random row whenever a
        # lecturer had two, leaving the other one with an empty plan.
        teachers_map = {(v["fullName"], v["title"]): v["id"] for v in teachers_data}

        query = []
        added_links = set() 

        for tc in self.data["teachersclasses"]:
            found_class_json = self.data["classes"][tc["class"]]

            subject = self.data["subjects"][found_class_json["subject"]]
            group = found_class_json["group"]
            start_time = datetime.datetime.fromtimestamp(int(found_class_json["startTime"]), WARSAW_TZ).strftime("%Y-%m-%dT%H:%M:%S")
            found_program = self.data["programs"][found_class_json["program"]]
            program_key = (
                found_program["name"], found_program["academic_year"],
                found_program["language"], found_program["program_type"],
                float(found_program["course_length"]), found_program["degree_level"],
            )
            program_id = programs_map.get(program_key)

            unique_class_key = (subject, group, start_time, program_id)

            found_class_id = classes_map.get(unique_class_key)

            if (found_class_id == None):
                self.log(f"Nie znaleziono ID dla klasy: {unique_class_key}")
                continue

            for teacher_index in set(tc["teachers"]): 
                teacher = self.data["teachers"][teacher_index]
                teacher_id = teachers_map.get((teacher["fullName"], teacher["title"]))

                if teacher_id:
                    link_key = (teacher_id, found_class_id)
                    if link_key not in added_links: 
                        query.append({
                            "teachers": teacher_id,
                            "classes": found_class_id
                        })
                        added_links.add(link_key)

        if query:
            _ = self.db.table("teachersclasses").upsert(query, on_conflict="teachers, classes").execute()
        self.log(f"Wpisano {len(query)} powiązań prowadzący–zajęcia do bazy.")
        return len(query)
            
    def run(self):
        self.log("Executing json2db.py")

        if self.dry_run:
            self.log("Tryb dry-run — pominięto zapis do bazy danych")
            print(json.dumps(self.data, ensure_ascii=False, indent=2))
            return

        if (self.clear or self.refresh_upcoming) and not self.force:
            class_count = len(self.data.get("classes", []))
            if class_count < MIN_CLASSES_TO_CLEAR:
                raise ValueError(
                    f"Refusing to clear the database: input contains only {class_count} "
                    f"classes (minimum: {MIN_CLASSES_TO_CLEAR}). Use force=True/--force "
                    "only after manually verifying the input."
                )
            failed = self.data.get("failed_programs", [])
            if self.clear and failed:
                raise ValueError(
                    f"Refusing to clear the database: {len(failed)} plans could not be "
                    "downloaded and would lose all their classes. Use --refresh-upcoming."
                )

        start_time = time.time()
        self.load_env()
        if self.clear:
            self.clear_db()
        elif self.refresh_upcoming:
            self.clear_upcoming_classes()
        written = {
            "teachers": self.load_teachers(),
            "building": self.load_buildings(),
            "rooms": self.load_rooms(),
            "programs": self.load_programs(),
            "classes": self.load_classes(),
            "teachersclasses": self.load_teachers_classes(),
        }
        # Persist the actual written counts so the Discord notifier can report
        # how many records reached the DB (post-dedup, may differ from parser.json).
        try:
            with open("./output/json2db_stats.json", "w", encoding="utf-8") as f:
                json.dump(written, f)
        except OSError:
            pass
        end_time = time.time()
        self.log(f"Done. Total execution time: {end_time - start_time:.2f} seconds")
            
        


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Wczytaj dane z parser.json do bazy danych")
    parser.add_argument(
        "--input", default="./output/parser.json",
        help="Ścieżka do pliku wejściowego parser.json (domyślnie: ./output/parser.json)",
    )
    parser.add_argument(
        "--dry-run", action="store_true",
        help="Wyświetl dane bez zapisywania do bazy danych",
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        "--clear", action="store_true",
        help="Wyczyść bazę danych przed zapisem (domyślnie: wyłączone)",
    )
    mode.add_argument(
        "--refresh-upcoming", action="store_true",
        help="Odśwież zajęcia od dzisiaj, zachowując historię i słowniki",
    )
    parser.add_argument(
        "--force", action="store_true",
        help="Pomiń bramkę minimalnej liczby zajęć przed usuwaniem (niebezpieczne)",
    )
    args = parser.parse_args()

    App = json2db(input=args.input, dry_run=args.dry_run, clear=args.clear,
                  force=args.force, refresh_upcoming=args.refresh_upcoming)

    # A dry run touches nothing, so it is not worth an embed. Otherwise report
    # to Discord unless an outer caller (admin, MCP) already notifies for us.
    if args.dry_run:
        App.run()
    else:
        from notifier import (caller_handles_notification, notify_discord,
                              pipeline_stats_text)
        ok = True
        try:
            App.run()
        except Exception:
            ok = False
            raise
        finally:
            if not caller_handles_notification():
                notify_discord("Pipeline: json2db", success=ok,
                               detail="źródło: CLI", env=_resolve_env_mode(),
                               stats=pipeline_stats_text())
