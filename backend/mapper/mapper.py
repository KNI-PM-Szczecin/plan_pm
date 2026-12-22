# Mapper by Piotr Wittig
# Mapper ma na celu znalezienie id, które istnieją, a następnie zapisać je w pliku .json

import requests
from bs4 import BeautifulSoup
from concurrent.futures import ThreadPoolExecutor, as_completed
import time
import os
import json
import logging
import threading
from rich.progress import Progress

from console_setup import force_utf8_output

force_utf8_output()

# Ile razy pytamy o plan, zanim uznamy, że strona nie odpowiada, i ile sekund
# czekamy między próbami.
ATTEMPTS = 3
RETRY_PAUSE = 10


class Mapper:
    def __init__(self, output = "./output/mapper.json"):
        print("Running mapper.")
        self.logger = logging.getLogger(__name__)
        self.logger.setLevel(logging.INFO)
        self.output = output
        logs_dir = "./logs"
        log_file = os.path.join(logs_dir, "mapper.log")

        if not os.path.isdir(logs_dir):
            os.makedirs(logs_dir, exist_ok=True)

        if not os.path.exists(log_file):
            with open(log_file, "a", encoding="utf-8"):
                pass

        # propagate=False keeps this module's logs out of the root logger, so a
        # later pipeline step (json2db's httpx chatter) can't bleed into mapper.log.
        self.logger.propagate = False
        if not self.logger.handlers:
            handler = logging.FileHandler(log_file, mode="w+", encoding="utf-8")
            formatter = logging.Formatter("%(asctime)s [%(levelname)s] %(message)s")
            handler.setFormatter(formatter)
            self.logger.addHandler(handler)

        self.stats = {
            "success": 0,
            "interaction_fail": 0,
            "total": 0
        }
        self.valid_records = {}
        self.stats_lock = threading.Lock()

    def check_page(self, flow_id):
        """(flow_id, nazwa toku) albo (flow_id, None), gdy takiego planu nie ma.

        Gdy strona nie odpowiada, rzuca wyjątek. To nie to samo co brak planu:
        plan pominięty po cichu traciłby zajęcia w bazie do następnego przebiegu.
        """
        url = f"https://plany.am.szczecin.pl/Plany/PlanyTokow/{flow_id}"
        with self.stats_lock:
            self.stats["total"] += 1
        response = requests.get(url, timeout=20)
        response.raise_for_status()
        soup = BeautifulSoup(response.text, "html.parser")
        plan_header = soup.find(string=lambda text: text and "Plan dla toku:" in text)
        if plan_header:
            parent = plan_header.parent
            strong_tag = parent.find_next("strong")
            if strong_tag:
                name = strong_tag.text.strip()
                self.logger.info(f"{flow_id}: ✅ Nazwa toku: {name}")
                with self.stats_lock:
                    self.stats["success"] += 1

                return flow_id, name
        # Strona nieistniejącego planu ma ten sam formularz z zakresem dat, tylko
        # bez nazwy. Wszystko inne to np. przerwa techniczna, a nie brak planu.
        if plan_header or not soup.find("input", type="radio"):
            raise ValueError("strona planu wygląda inaczej niż zwykle")

        self.logger.warning(f"{flow_id}: ❌ Brak planu.")
        with self.stats_lock:
            self.stats["interaction_fail"] += 1
        return flow_id, None

    def run(self, minID: int = 380, maxID: int = 430):
        start_time = time.time()
        total = maxID - minID
        pending = list(range(minID, maxID))
        for attempt in range(ATTEMPTS):
            if attempt:
                print(f"Ponawiam {len(pending)} numerów bez odpowiedzi.")
                time.sleep(RETRY_PAUSE)
            pending = self._check_all(pending)
            if len(pending) > max(20, total / 2):
                raise RuntimeError(f"Strona uczelni nie odpowiada: {len(pending)} z {total} planów z błędem.")
            if not pending:
                break
        # None = nie wiadomo, czy taki plan istnieje. Zostaje na liście, żeby
        # scrapper spróbował go pobrać, a json2db nie skasował mu zajęć.
        self.valid_records.update(dict.fromkeys(pending))
        self._save(start_time, len(pending))

    def _check_all(self, flow_ids):
        """Jedna runda sprawdzania. Zwraca numery, dla których strona nie odpowiedziała."""
        failed = []
        with Progress() as p:
            task = p.add_task("Mapping...", total=len(flow_ids))
            with ThreadPoolExecutor(max_workers=10) as executor:
                futures = {executor.submit(self.check_page, flow_id): flow_id for flow_id in flow_ids}
                for future in as_completed(futures):
                    try:
                        flow_id, result = future.result()
                    except (requests.RequestException, ValueError) as e:
                        flow_id = futures[future]
                        failed.append(flow_id)
                        self.logger.error(f"{flow_id}: ❌ Strona nie odpowiedziała: {e}")
                        p.console.print(f"⚠️  ID {flow_id} — strona nie odpowiedziała.")
                        p.update(task, advance=1)
                        continue
                    if result:
                        self.valid_records[flow_id] = result
                        p.console.print(f"✅ ID found: {flow_id}, Nazwa toku: {result}")
                    else:
                        p.console.print(f"❌ ID {flow_id} — brak planu.")
                    p.update(task, advance=1, description=f"Mapping... {self.stats['success']} found")

        return sorted(failed)

    def _save(self, start_time, unanswered):
        # Zapis do pliku
        output_dir = os.path.dirname(self.output)
        if output_dir:
            os.makedirs(output_dir, exist_ok=True)
        if os.path.exists(self.output):
            print("Znaleziono poprzedni plik mappera. Usuwam.")
            os.remove(self.output)
        with open(self.output, "w", encoding="utf-8") as f:
            json.dump(self.valid_records, f, indent=4, ensure_ascii=False)

        end_time = time.time()
        total_time = end_time - start_time

        # Statystyki
        print("\n📊 Statystyki:")
        print(f" - Przetworzono ID:     {self.stats['total']}")
        print(f" - Poprawne plany:      {self.stats['success']}")
        print(f" - Brak planu:          {self.stats['interaction_fail']}")
        print(f" - Bez odpowiedzi:      {unanswered}")
        print(f" - Czas wykonania:      {total_time:.2f} s")

        self.logger.info("\n==== ZAKOŃCZONO MAPOWANIE ====")
        for k, v in self.stats.items():
            self.logger.info(f"  {k}: {v}")
        self.logger.info(f"  Czas wykonania: {total_time:.2f} s")
