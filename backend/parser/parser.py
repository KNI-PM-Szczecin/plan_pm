from datetime import datetime
from zoneinfo import ZoneInfo
from os import path
from json import loads as loadJSON, dumps as dumpJSON
from dataclasses import dataclass, field
from rich.progress import Progress

# University times are Warsaw local; pin the zone so timestamps are identical
# regardless of the host machine's timezone (json2db reads them back in the
# same zone). Avoids cross-machine drift in the stored start/end times.
WARSAW_TZ = ZoneInfo("Europe/Warsaw")

from console_setup import force_utf8_output

force_utf8_output()

PROGRAM_TYPE = ["S", "N"]
DEGREE_LEVEL = ["lic", "mgr", "inż."]
LANGUAGE = ["POL", "ANG"]
ACADEMIC_YEAR = ["zima", "lato"]

BUILDINGS = ["WChrobrego", "HPobożnego", "Willowa", "Szczerbcow", "Żołnierska"]

MAP = {"Plan dla toku" : "program", "Przedmiot" : "subject", "Grupy" : "group", "Sala" : "room", "Prowadzący" : "teacher", "Uwagi" : "notes"}

DEBUG = False


def normalize_name(name: str) -> str:
    """Collapse whitespace in a program name.

    The schedule site occasionally serves names with a doubled or non-breaking
    space ("Inżynieria i Bezpieczeństwo  w Transporcie Drogowym"), while the
    structure combobox serves the same name with single spaces. The app matches
    the two with an exact `.eq()`, so anything but identical strings hides a
    whole specialisation from students. Normalize here, at the single point
    where a program name is produced.
    """
    return " ".join(name.replace("\xa0", " ").split())

### DEBUG TOOL
def printTok(tok):
    if not DEBUG:
        return
    print("========================================")
    print(f"Plan dla toku: {tok['Plan dla toku']}")
    print(f"Przedmiot: {tok['Przedmiot']}")
    print(f"Grupy: {tok['Grupy']}")
    print(f"Sala: {tok['Sala']}")
    print(f"Prowadzący: {tok['Prowadzący']}")
    print(f"Data zajęć: {tok['Data zajęć']}")
    print(f"Od: {tok['Czas od']}")
    print(f"Do: {tok['Czas do']}")
    print("========================================\n")

def printConvertedTok(tok):
    if not DEBUG:
        return
    print("========================================")
    print(f"Plan dla toku: {tok['Plan dla toku']}")
    print(f"Przedmiot: {tok['Przedmiot']}")
    print(f"Grupy: {tok['Grupy']}")
    print(f"Sala: {tok['Sala']}")
    print(f"Prowadzący: {tok['Prowadzący']}")
    print(f"Od: {datetime.fromtimestamp(tok['startTime']).strftime('%Y-%m-%d %H:%M')} ({tok["startTime"]})")
    print(f"Do: {datetime.fromtimestamp(tok['endTime']).strftime('%Y-%m-%d %H:%M')} ({tok["endTime"]})")
    print("========================================\n")

@dataclass
class ScheduleData:
    programs: list
    classes: list
    teachers: list
    subjects: list
    rooms: list
    buildings: list

    _programs_set: set = field(default_factory=set, init=False, repr=False)
    # Nazwa toku → id planu na plany.am.szczecin.pl. Kilka id pod jedną nazwą
    # (4 z 374, 09.2026) — bierzemy najwyższe, czyli najnowszy plan.
    _program_flow_ids: dict = field(default_factory=dict, init=False, repr=False)
    # Numer osoby na stronie uczelni i "tytuł nazwisko" → indeks w `teachers`.
    _teacher_index: dict = field(default_factory=dict, init=False, repr=False)
    # Plany, których scrapper nie pobrał — json2db zostawia im dotychczasowe zajęcia.
    failed_programs: list = field(default_factory=list, init=False, repr=False)
    # Rzeczy do sprawdzenia przez człowieka (bez powtórzeń, w kolejności).
    warnings: dict = field(default_factory=dict, init=False, repr=False)
    _subjects_set: set = field(default_factory=set, init=False, repr=False)
    _rooms_set: set = field(default_factory=set, init=False, repr=False)

def _with_progress(items, label):
    """Yield items while showing a rich progress bar (matches mapper/scrapper)."""
    items = list(items)
    with Progress() as p:
        task = p.add_task(label, total=len(items))
        for item in items:
            yield item
            p.update(task, advance=1)

class Parser:
    def __init__(self, debug=False, input = "scrapper.json", output = "./output", outputFile="parser.json"):
        self.DEBUG = debug
        self.input = input
        self.output = output
        self.inputFile = output+'/'+input
        self.outputFile = output+'/'+outputFile
        
        print(f'\n\nZaczynam parsowanie danych w pliku {path.abspath(self.inputFile)}\n')
        self.sched = ScheduleData([], [], [], [], [], [])
        self.tok = self.readJson()


    def readJson(self):
        with open(self.inputFile, "r", encoding="utf-8") as file:
            return loadJSON(file.read())


    def getTokAndPlan(self):
        print("Loading the JSON")
        for i in _with_progress(self.tok, "Wczytywanie toków..."):
            if i.get("failed"):
                self.failedPlan(i)
            else:
                self.breakDownTok(i)

        print("Cleaning up tok strings")
        self.sched.programs = [
            self.programDic(tok)
            for tok in _with_progress(self.sched.programs, "Czyszczenie toków...")
        ]
    
        print("Normalizing classes")
        self.sched.classes = self.normalizeClasses(self.sched.classes, self.sched.rooms)
    
        print("Normalizing teachers")
        self.sched.teachers = self.breakDownTeachers(self.sched.teachers)
        for teacher in self.sched.teachers:
            if self.looksGlued(teacher["fullName"]):
                self.warn(f"Dziwne nazwisko: {teacher['title']} | {teacher['fullName']}")
    
        print("Normalizing buildings and rooms")
        self.sched.rooms, self.sched.buildings = self.breakDownBuildings(self.sched.rooms)




    def failedPlan(self, tok):
        """Plan niepobrany mimo ponowień. Nazwy nie ma, gdy nie odpowiedział też mapper."""
        name = tok["Plan dla toku"]
        program = self.tokStringToDic(name) if name else {}
        self.sched.failed_programs.append(program | {"flow_id": tok["flow_id"]})
        self.warn(f"Plan niepobrany, zostają dotychczasowe zajęcia: {name or 'nieznany'} (nr {tok['flow_id']})")

    def programDic(self, tokString):
        """Tok jak w [tokStringToDic] + `flow_id`, jeśli scrapper go podał
        (stary scrapper.json go nie ma — wtedy klucza nie ma też tu)."""
        program = self.tokStringToDic(tokString)
        flow_id = self.sched._program_flow_ids.get(tokString)
        if flow_id is not None:
            program["flow_id"] = flow_id
        return program

    @staticmethod
    def tokStringToDic(tokString):
        tok = {
            "name": "",
            "program_type": "",
            "degree_level": "",
            "language": LANGUAGE[0],
            "academic_year": "",
            "course_length": 0
        }
        
        original = tokString
        

        for degree_level in DEGREE_LEVEL:
            if f'{degree_level} ' in original:
                tok["degree_level"] = degree_level
                break

        if not tok["degree_level"]:
            print(f"Error processing course (unknown degree level): {original}")
            tok["name"] = normalize_name(original)
            return tok

        temp = original.split(tok['degree_level'], 1)

        for program_type in PROGRAM_TYPE:
            if f'{program_type} ' in temp[0][-2:]:
                tok["program_type"] = program_type
                temp[0] = temp[0][:-3]
                break


        # The language marker stays in the name on purpose. v_unique_groups has
        # no `language` column, so the suffix is the only thing that lets the app
        # tell an English-taught cohort from the Polish one ("Transport Morski
        # ang." vs "Transport Morski"). Until now the detection was
        # case-insensitive but the stripping was not, so "ANG" was cut off the
        # name while "ang." stayed — the same specialisation was a separate
        # entry one year and silently merged the next.
        for language in LANGUAGE:
            if language in temp[0][-6:].upper():
                tok["language"] = language
                break

        try:
            parts = temp
            tok["name"] = normalize_name(parts[0])
            length_season = parts[1].strip().split(' ')
            tok["course_length"] = length_season[0]
            tok["academic_year"] = ' '.join(length_season[1:])
        except:
            print(f"Error processing course: {original}")
    
        return tok



    def breakDownTok(self, tok):
        flow_id = tok.pop("flow_id", None)
        if flow_id is not None:
            known = self.sched._program_flow_ids.get(tok["Plan dla toku"])
            self.sched._program_flow_ids[tok["Plan dla toku"]] = (
                flow_id if known is None else max(known, flow_id)
            )
        if tok["Plan dla toku"] not in self.sched._programs_set:
            self.sched.programs.append(tok["Plan dla toku"])
            self.sched._programs_set.add(tok["Plan dla toku"])
        tok["Prowadzący"] = self.teacherIndexes(tok)
        if tok["Sala"]:
            for s in self.parseRooms(tok["Sala"]):
                if s not in self.sched.rooms:
                    self.sched.rooms.append(s)
                    self.sched._rooms_set.add(s)
        if tok["Przedmiot"] not in self.sched._subjects_set:
            self.sched.subjects.append(tok["Przedmiot"])
            self.sched._subjects_set.add(tok["Przedmiot"])

        tok["Plan dla toku"] = self.sched.programs.index(tok["Plan dla toku"])
        tok["Przedmiot"] = self.sched.subjects.index(tok["Przedmiot"])
        tok["startTime"], tok["endTime"] = self.convertDateToTimestamp(tok.pop("Data zajęć"), tok.pop("Czas od"), tok.pop("Czas do"))

        if "," in tok["Grupy"]:
            groups = tok["Grupy"].split(",")
            for i in groups:
                t = tok.copy()
                t["Grupy"] = i.strip()
                self.sched.classes.append(t)
        else:
            self.sched.classes.append(tok)


    def warn(self, message):
        if message not in self.sched.warnings:
            self.sched.warnings[message] = True
            print(f"⚠️  {message}")

    def teacherIndexes(self, tok):
        """Indeksy prowadzących danych zajęć w `sched.teachers`.

        Scrapper podaje każdą osobę osobno, z numerem z linku. Zgadywanie granic
        z tekstu (`parseTeachers`) zostaje dla wpisów bez linku i dla starego
        scrapper.json, który nie ma jeszcze pola `lecturers`.
        """
        linked = tok.pop("lecturers", None)
        if linked is None:
            people = [(None, name) for name in self.parseTeachers(tok["Prowadzący"])]
        else:
            people = []
            for lecturer in linked:
                if lecturer["person_id"] is not None:
                    people.append((lecturer["person_id"], lecturer["name"]))
                    continue
                self.warn(f"Prowadzący bez linku: {lecturer['name']!r} ({tok['Plan dla toku']})")
                people += [(None, name) for name in self.parseTeachers(lecturer["name"])]
        return list(dict.fromkeys(self.teacherIndex(*person) for person in people))

    def teacherIndex(self, person_id, name):
        """Indeks osoby, dopisanej przy pierwszym spotkaniu.

        Ten sam numer to ta sama osoba, choćby stopień zmienił się w trakcie
        scrape'u. Ten sam "tytuł nazwisko" pod dwoma numerami (4 osoby, 12.2026)
        to też jeden wpis — z większym, nowszym numerem, jak w `lecturer_links`.
        """
        index = self.sched._teacher_index
        i = index.get(person_id) if person_id is not None else None
        if i is None:
            i = index.get(name)
        if i is None:
            i = len(self.sched.teachers)
            self.sched.teachers.append({"name": name, "person_id": person_id})
        index.setdefault(name, i)
        if person_id is not None:
            index[person_id] = i
            teacher = self.sched.teachers[i]
            teacher["person_id"] = max(person_id, teacher["person_id"] or 0)
        return i

    @staticmethod
    def looksGlued(full_name):
        """Czy w nazwisku siedzi kawałek tytułu ("Jan Nowak mgr Anna Lis") albo
        brakuje imienia. Nic nie poprawia — to sygnał dla człowieka."""
        words = full_name.split()
        return len(words) < 2 or any(w.islower() or w.endswith(".") for w in words)

    def parseTeachers(self, teacher):
        teacher = teacher.strip()
        if not teacher:
            return []
        prof = teacher.find("prof. ", 1)
        dr = teacher.find("dr ", 7)
        mgr = teacher.find("mgr ", 1)

        # "kpt. ż. w." is a maritime title that can appear both as part of a compound
        # academic title (e.g. "mgr inż. kpt. ż. w.") and as a standalone title for
        # a second teacher. Distinguish by checking what precedes it:
        # - preceded by '.' → part of compound title → find second occurrence
        # - preceded by a name word (no dot) → starts a new teacher
        first_kpt = teacher.find("kpt. ")
        if first_kpt == -1:
            kpt = -1
        elif first_kpt == 0:
            kpt = teacher.find("kpt. ", 5)
        else:
            before = teacher[:first_kpt].rstrip()
            kpt = teacher.find("kpt. ", first_kpt + 5) if before.endswith('.') else first_kpt

        cut = next((i for i in (prof, dr, mgr, kpt) if i != -1), -1)
        if cut == -1:
            return [teacher]
        # Both sides may still hold several people: "mgr A mgr B dr C" is cut at
        # "dr", so the left part needs splitting too — otherwise A ends up glued
        # into B's title.
        return self.parseTeachers(teacher[cut:]) + self.parseTeachers(teacher[:cut])

    @staticmethod
    def parseRooms(room):
        if not room:
            return []
    
        parsed_rooms = []
        for r in room.split(", "):
            r = r.strip()
            if r not in parsed_rooms:
                parsed_rooms.append(r)
        return parsed_rooms


    @staticmethod
    def convertDateToTimestamp(date, start, end):
        date = date.split(".")
        date = datetime(int(date[0]), int(date[1]), int(date[2].split(" ")[0]), tzinfo=WARSAW_TZ)
        start = start.split(":")
        end = end.split(":")

        start = date.replace(hour=int(start[0]), minute=int(start[1]), second=0).timestamp()
        end = date.replace(hour=int(end[0]), minute=int(end[1]), second=0).timestamp()

        return start, end


    def normalizeClasses(self, classes, rooms):
        room_to_idx = {room: i for i, room in enumerate(rooms)}

        def sala_idx(sala_str):
            parsed = self.parseRooms(sala_str)
            return room_to_idx.get(parsed[0]) if parsed else None

        return [{k: v for k, v in c.items() if k not in {"Liczba godzin", "Forma zajęć", "Forma zaliczenia"}} | {"Sala": sala_idx(c["Sala"])} for c in _with_progress(classes, "Normalizacja zajęć...")]
    

    @staticmethod
    def breakDownTeachers(teachers):
        result = []
        for teacher in _with_progress(teachers, "Przetwarzanie prowadzących..."):
            parts = teacher["name"].split()
            # Title words are lowercase or abbreviated ("mgr", "inż.", "st.of.");
            # the name starts at the first other word and may have more than two
            # ("Alejandro Rogla Irun"). The last two words are always the name.
            split = 0
            while split < len(parts) - 2 and (parts[split][0].islower() or parts[split].endswith(".")):
                split += 1
            result.append({
                "title": " ".join(parts[:split]),
                "fullName": " ".join(parts[split:]),
                "person_id": teacher["person_id"],
            })
        return result

    def breakDownBuildings(self, rooms):
        buildings = []
        for i, room in enumerate(_with_progress(rooms, "Przetwarzanie budynków...")):
            r, b = self.breakDownRoom(room)
            t = {"building" : b, "room" : r}
            if not b:
                rooms[i] = t
                continue
            if b not in buildings:
                buildings.append(b)
            t["building"] = buildings.index(b)
            rooms[i] = t
        return rooms, buildings
    
    @staticmethod
    def breakDownRoom(room):
        b = None
        room = room.split(" ")
        if room[0] in BUILDINGS:
            if room[1][0] == 'B' and room[1][1].isdigit():
                b = " ".join(room[:2])
                room = room[2:]
            else:
                b = room[0]
                room = room[1:]
            room = " ".join(room)
        else:
            room = " ".join(room)
        return room, b
    
    def run(self):
        self.getTokAndPlan()
        for i, cl in enumerate(self.sched.classes):
            for old in MAP:
                if MAP[old]:
                    self.sched.classes[i][MAP[old]] = self.sched.classes[i].pop(old)
                else:
                    self.sched.classes[i].pop(old)

        teachersclasses = []

        for i, cl in enumerate(self.sched.classes):
            teachersclasses.append({"class": i, "teachers": self.sched.classes[i].pop("teacher")})

        if self.DEBUG:
            print()
            if self.sched.programs:
                print(self.sched.programs[0])
            if self.sched.classes:
                print(self.sched.classes[0])
            if self.sched.teachers:
                print(self.sched.teachers[0])

        print(f'Zapisuję dane do {path.abspath(self.outputFile)}')
        with open (self.outputFile, "w", encoding="utf-8") as file:
            file.write(dumpJSON({
                "programs": self.sched.programs,
                "classes": self.sched.classes,
                "teachers": self.sched.teachers,
                "teachersclasses": teachersclasses,
                "subjects": self.sched.subjects,
                "rooms": self.sched.rooms,
                "building": self.sched.buildings,
                "failed_programs": self.sched.failed_programs,
                "warnings": list(self.sched.warnings),
            }, indent=4, ensure_ascii=False).replace("    ", "\t"))
            print(f'Dane zostały zapisane pomyślnie do {path.abspath(self.outputFile)}')
