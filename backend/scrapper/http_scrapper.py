"""
HTTP Scrapper - pobieranie planów bez przeglądarki.
~2s per plan vs ~15-20s z Selenium.

Odkrycia:
- Dane zwracane przez /*DXHTML*/ część odpowiedzi DevExpress
- Serwer czyta 'parametry' z POST body (format: 'YYYY-M-D;YYYY-M-D;zazButton;flow_id')
- Grid state (customOperationState + callbackState) pobierany z GET /PlanyTokowGrid/{id}
- Nie wymaga klikania, cookie banners, JS execution
"""
import json
import logging
import os
import re
import threading
import time
from concurrent.futures import ThreadPoolExecutor, as_completed

import requests
from bs4 import BeautifulSoup
from rich.progress import Progress

from console_setup import force_utf8_output

force_utf8_output()

BASE_URL = "https://plany.am.szczecin.pl"
# Stałe stany okien (niezmienne w DevExpress)
WINDOW_STATE_HTML = '{"windowsState":"0:0:-1:0:0:0:-10000:-10000:1:0:0:0"}'.replace('"', '&quot;')
DX_CALLBACK_ARG = "c0:KV|2;[];GB|35;14|CUSTOMCALLBACK15|[object Object];"

# Nagłówek kolumny na stronie uczelni → klucz we wpisie. Kolumny szukamy po
# nagłówku, nie po numerze: dołożona albo przestawiona kolumna wpisałaby po cichu
# np. sale w miejsce prowadzących.
COLUMNS = {
    "Czas od": "Czas od",
    "Czas do": "Czas do",
    "Liczba godzin": "Liczba godzin",
    "Grupy": "Grupy",
    "Zajęcia": "Przedmiot",
    "Forma zaj.": "Forma zajęć",
    "Sala": "Sala",
    "Prowadzący": "Prowadzący",
    "Forma zaliczenia": "Forma zaliczenia",
    "Uwagi": "Uwagi",
}
# Te pola składają się z kilku elementów (linki, grupy) — bez spacji między nimi
# sklejałyby się w jeden wyraz.
SPACED = {"Grupy", "Prowadzący"}
# Ile razy próbujemy pobrać plan i ile sekund czekamy między rundami.
ATTEMPTS = 3
RETRY_PAUSE = 10
LECTURER_LINK = re.compile(r"/PlanyProwadzacych/(\d+)")


def _text(node):
    return " ".join(node.get_text(separator=" ", strip=True).split())


def parse_lecturers(cell):
    """Prowadzący z komórki tabeli: [{"person_id": 411, "name": "mgr Jan Kowalski"}].

    Uczelnia daje każdą osobę jako osobny link do jej planu, z numerem, który nie
    zmienia się razem ze stopniem. Sam tekst komórki nie ma między osobami żadnego
    separatora, więc zgadywanie granic po tytułach potrafiło skleić dwie osoby
    w jedną ("mgr … January Szafraniak mgr … Tomasz Pluta", 12.2026).

    Tekst poza linkami nie ginie: trafia na listę z `person_id: None`, a parser
    dzieli go po staremu i zgłasza ostrzeżenie.
    """
    lecturers = []
    for link in cell.find_all("a"):
        name = _text(link)
        if name:
            match = LECTURER_LINK.search(link.get("href") or "")
            lecturers.append({"person_id": int(match.group(1)) if match else None, "name": name})
    outside = " ".join(t for t in cell.find_all(string=True) if not t.find_parent("a"))
    outside = " ".join(outside.split()).strip(" ,;/")
    if outside:
        lecturers.append({"person_id": None, "name": outside})
    return lecturers


def _column_indexes(soup):
    """Klucz wpisu → numer komórki w wierszu, na podstawie nagłówka tabeli."""
    header = soup.find("tr", id=re.compile(r"_DXHeadersRow\d+$"))
    names = [_text(td) for td in header.find_all("td", recursive=False)] if header else []
    missing = [name for name in COLUMNS if names.count(name) != 1]
    if missing:
        raise ValueError(f"Tabela uczelni zmieniła układ — brak kolumn {missing}, są: {names}")
    return {key: names.index(name) for name, key in COLUMNS.items()}


def parse_schedule(html, tok, flow_id):
    """Wiersze zajęć z HTML-a tabeli planu."""
    soup = BeautifulSoup(html, "html.parser")
    schedule_data = []
    current_date = ""
    columns = None

    all_rows = soup.find_all("tr", class_=True)
    for row in all_rows:
        classes = row.get("class", [])
        class_str = " ".join(classes)

        if "dxgvGroupRow_iOS" in class_str:
            tds = row.find_all("td")
            for td in tds:
                text = td.get_text(strip=True)
                if "Data Zajęć:" in text:
                    current_date = text.replace("Data Zajęć:", "").strip()
                    break
                elif any(str(y) in text for y in range(2020, 2032)) and "." in text:
                    current_date = text.strip()
                    break

        elif "dxgvDataRow_iOS" in class_str:
            columns = columns or _column_indexes(soup)
            cells = row.find_all("td", recursive=False)
            entry = {
                "Plan dla toku": tok,
                # Id planu na plany.am.szczecin.pl (/Plany/PlanyTokow/{id})
                # — aplikacja linkuje pod nim do oficjalnego planu.
                "flow_id": flow_id,
                "Data zajęć": current_date,
            }
            for key, index in columns.items():
                cell = cells[index]
                entry[key] = _text(cell) if key in SPACED else cell.get_text(strip=True)
            entry["lecturers"] = parse_lecturers(cells[columns["Prowadzący"]])
            schedule_data.append(entry)

    return schedule_data


def fetch_plan_http(flow_id, zaz_button=2):
    """
    Pobierz plan zajęć bez przeglądarki.

    zaz_button: 0=Dzisiaj, 1=Ten tydzień/zjazd, 2=Najbliższe zajęcia (domyślnie)

    Returns: lista wpisów (dict) zgodna z formatem scrapper.py
    """
    plan_url = f"{BASE_URL}/Plany/PlanyTokow/{flow_id}"
    grid_url = f"{BASE_URL}/Plany/PlanyTokowGrid/{flow_id}"
    custom_url = f"{BASE_URL}/Plany/PlanyTokowGridCustom/{flow_id}"

    session = requests.Session()
    session.headers.update({
        "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/146.0.0.0 Safari/537.36",
        "Accept-Language": "pl-PL,pl;q=0.9",
        "Accept": "*/*",
    })

    # Krok 1: Ustaw język PL + inicjalizuj sesję
    session.get(f"{BASE_URL}/ZmienJezyk?lang=pl", timeout=15)
    r_main = session.get(plan_url, timeout=30)
    r_main.raise_for_status()

    # Krok 2: Wyciągnij daty z radio buttonów
    soup_main = BeautifulSoup(r_main.text, "html.parser")
    radios = soup_main.find_all("input", type="radio")
    if radios and not soup_main.find(string=lambda text: text and "Plan dla toku:" in text):
        return []  # nie ma planu o tym numerze
    tok_name = soup_main.find("strong")
    tok = tok_name.text.strip() if tok_name else ""

    date_od, date_do = None, None
    if len(radios) > zaz_button:
        radio_val = radios[zaz_button].get("value", "")
        # Format: "2026,3,16\2026,4,15\2"
        parts_val = radio_val.split("\\")
        if len(parts_val) >= 2:
            od = parts_val[0].split(",")
            do = parts_val[1].split(",")
            if len(od) >= 3 and len(do) >= 3:
                date_od = f"{od[0]}-{od[1]}-{od[2]}"
                date_do = f"{do[0]}-{do[1]}-{do[2]}"

    # Bez nazwy albo zakresu dat to nie jest strona planu (błąd, przerwa
    # techniczna). Domyślanie się "tylko dzisiaj" skasowałoby resztę zajęć.
    if not tok or not date_od:
        raise ValueError(f"[{flow_id}] Strona planu bez nazwy albo zakresu dat")

    # Krok 3: Pobierz stan gridu
    r_grid = session.get(grid_url, timeout=30)
    r_grid.raise_for_status()
    co_match = re.search(r"'customOperationState':'([^']+)'", r_grid.text)
    cb_match = re.search(r"'callbackState':'([^']+)'", r_grid.text)
    if not co_match or not cb_match:
        raise ValueError(f"[{flow_id}] Brak stanu gridu w odpowiedzi")

    co_state = co_match.group(1)
    cb_state = cb_match.group(1)

    state_html = json.dumps({
        "customOperationState": co_state,
        "callbackState": cb_state,
        "selection": "",
        "keys": []
    }, ensure_ascii=False).replace('"', '&quot;')

    # Krok 4: POST - wywołaj FiltrujDane server-side
    parametr = f"{date_od};{date_do};{zaz_button};{flow_id}"

    post_data = {
        "DXCallbackName": "gridViewPlanyTokow",
        "__DXCallbackArgument": DX_CALLBACK_ARG,
        "gridViewPlanyTokow": state_html,
        "gridViewPlanyTokow$custwindowState": WINDOW_STATE_HTML,
        "gridViewPlanyTokow$DXHFPState": WINDOW_STATE_HTML,
        "gridViewPlanyTokow$DXHFP$TPCFCm1$O": "Ustaw",
        "gridViewPlanyTokow$DXHFP$TPCFCm1$C": "Zaniechaj",
        "DXMVCEditorsValues": "{}",
        "parametry": parametr,
        "id": str(flow_id),
    }

    r = session.post(custom_url, data=post_data,
                     headers={"Content-Type": "application/x-www-form-urlencoded; charset=UTF-8",
                              "X-Requested-With": "XMLHttpRequest",
                              "Referer": plan_url,
                              "Origin": BASE_URL},
                     timeout=30)
    r.raise_for_status()

    # Krok 5: Parsuj odpowiedź DevExpress (format: /*DX*/({...})/*DXHTML*/<HTML>)
    response_parts = r.text.split("/*DXHTML*/")
    if len(response_parts) < 2:
        raise ValueError(f"[{flow_id}] Brak /*DXHTML*/ w odpowiedzi (len={len(r.text)})")

    return parse_schedule(response_parts[1], tok, int(flow_id))


class HttpScrapper:
    def __init__(self, output="./output/scrapper.json", input="./output/mapper.json"):
        self.logger = logging.getLogger(__name__)
        self.logger.setLevel(logging.INFO)
        self.logger.propagate = False  # keep other modules' logs out of scrapper.log
        self.output = output
        self.input = input
        print("Running HTTP scrapper")

        output_dir = os.path.dirname(self.output)
        if output_dir:
            os.makedirs(output_dir, exist_ok=True)

        if os.path.exists(self.output):
            print("Znaleziono poprzedni plik scrappera. Usuwam.")
            os.remove(self.output)

        if not self.logger.handlers:
            os.makedirs("./logs", exist_ok=True)
            handler = logging.FileHandler("./logs/scrapper.log", mode="w+", encoding="utf-8")
            formatter = logging.Formatter("%(asctime)s [%(levelname)s] %(message)s")
            handler.setFormatter(formatter)
            self.logger.addHandler(handler)

        self.output_lock = threading.Lock()

        self.results = []
        self.stats = {
            "success": 0,
            "download_fail": 0,
            "parse_fail": 0,
            "total": 0,
        }
        self.failed_flows = []

    def scrapper(self, flow_id, progress=None):
        log_print = progress.console.print if progress else print
        log_print(f"📥 Scraping plan {flow_id}... ")
        self.logger.info(f"[{flow_id}] Scraping plan")

        start_time = time.time()

        try:
            schedule_data = fetch_plan_http(str(flow_id))
        except requests.RequestException as e:
            log_print(f"❌ {flow_id}: Błąd pobierania.")
            self.logger.error(f"{flow_id}: Pobieranie nie powiodło się: {e}")
            with self.output_lock:
                self.failed_flows.append(flow_id)
                self.stats["total"] += 1
                self.stats["download_fail"] += 1
            return
        except Exception as e:
            log_print(f"❌ {flow_id}: Błąd parsowania.")
            self.logger.error(f"{flow_id}: Parsowanie nie powiodło się: {e}")
            with self.output_lock:
                self.failed_flows.append(flow_id)
                self.stats["total"] += 1
                self.stats["parse_fail"] += 1
            return

        with self.output_lock:
            self.results.extend(schedule_data)
            self.stats["total"] += 1
            self.stats["success"] += 1

        self.logger.info(f"{flow_id}: Pobrano i sparsowano poprawnie — {len(schedule_data)} rekordów.")
        log_print(f"✅ Gotowe ({time.time() - start_time:.2f} s)")

    def run(self, max_workers=10, flow_id=-1):
        if flow_id == -1:
            with open(self.input, "r", encoding="utf-8") as f:
                names = json.load(f)
        else:
            names = {flow_id: None}

        pending = sorted(names)
        for attempt in range(ATTEMPTS):
            if attempt:
                print(f"Ponawiam {len(pending)} niepobranych planów.")
                time.sleep(RETRY_PAUSE)
            pending = self._scrape_all(pending, max_workers)
            # Ponad połowa z błędem to awaria strony, nie pech — nie ma co czekać.
            if not pending or len(pending) > max(20, len(names) / 2):
                break

        # Niepobrany plan zostawia ślad, bo dla json2db "brak wierszy" znaczy
        # "uczelnia odwołała zajęcia" — i rocznik zostawał z pustym planem.
        for fid in pending:
            self.logger.error(f"{fid}: Plan niepobrany po {ATTEMPTS} próbach: {names[fid]}")
            self.results.append({"flow_id": int(fid), "Plan dla toku": names[fid], "failed": True})

        # Zapis wyników do pliku
        with open(self.output, "w+", encoding="utf-8") as f:
            json.dump(self.results, f, ensure_ascii=False, indent=2)

        # Statystyki
        total = self.stats["total"]
        print("\n📊 Statystyki:")
        print(f" - Łącznie prób:        {total}")
        print(f" - Sukcesów:           {self.stats['success']}")
        print(f" - Błędy pobierania:   {self.stats['download_fail']}")
        print(f" - Błędy parsowania:   {self.stats['parse_fail']}")
        print(f" - Plany niepobrane:   {len(pending)}")

        self.logger.info("Zakończono. Statystyki:")
        for k, v in self.stats.items():
            self.logger.info(f"  {k}: {v}")

    def _scrape_all(self, flow_ids, max_workers):
        """Jedna runda pobierania. Zwraca numery planów, których nie udało się pobrać."""
        self.failed_flows = []
        with Progress() as p:
            task = p.add_task("Scraping...", total=len(flow_ids))
            with ThreadPoolExecutor(max_workers=max_workers) as executor:
                futures = [executor.submit(self.scrapper, fid, p) for fid in flow_ids]
                for future in as_completed(futures):
                    future.result()
                    p.update(task, advance=1, description=f"Scraping... {self.stats['success']} done")
        return sorted(self.failed_flows)


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description="HTTP Scrapper planów toków (bez przeglądarki)")
    parser.add_argument("--id", type=str, default=None, help="Scrape tylko jeden tok o podanym ID")
    parser.add_argument("--workers", type=int, default=10, help="Liczba równoległych wątków (domyślnie 10)")
    parser.add_argument("--output", type=str, default="./output/scrapper.json", help="Plik wyjściowy JSON")
    parser.add_argument("--input", type=str, default="./output/mapper.json", help="Plik wejściowy (mapper)")
    args = parser.parse_args()

    s = HttpScrapper(output=args.output, input=args.input)
    s.run(max_workers=args.workers, flow_id=args.id if args.id else -1)
