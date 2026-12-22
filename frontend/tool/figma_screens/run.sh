#!/usr/bin/env bash
# Robi zrzuty wszystkich ekranów na symulatorze iOS (materiał do Figmy).
#
#   tool/figma_screens/run.sh [student|lecturer|all] [udid]
#
# Wynik: frontend/screenshots/figma/<rola>_<motyw>_<nn>_<ekran>.png
# SHOT_LECTURER="Kowalski" wybiera wykładowcę (domyślnie pierwszy z listy).
set -euo pipefail

ROLES=${1:-all}
UDID=${2:-FFC2AD64-821C-4BDF-8070-0C6CBC7A2293}   # iPhone 17 Pro, iOS 26.5
HERE="$(cd "$(dirname "$0")" && pwd)"
FRONTEND="$(cd "$HERE/../.." && pwd)"
OUT="$FRONTEND/screenshots/figma"
[[ $ROLES == all ]] && ROLES="student lecturer"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" >/dev/null
# Czysty, powtarzalny status bar (9:41, pełna bateria i zasięg).
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged \
  --batteryLevel 100 --cellularMode active --cellularBars 4 --wifiBars 3

python3 "$HERE/shot_server.py" "$UDID" "$OUT" &
SERVER=$!
trap 'kill $SERVER 2>/dev/null; xcrun simctl status_bar "$UDID" clear' EXIT

cd "$FRONTEND"
for role in $ROLES; do
  # Świeża instalacja = czysty SQLite i prefs między rolami.
  xcrun simctl uninstall "$UDID" com.piotrwittig.planpm 2>/dev/null || true
  flutter drive \
    --driver=test_driver/integration_test.dart \
    --target=integration_test/figma_screens_test.dart \
    --dart-define=SHOT_ROLE="$role" \
    --dart-define=SHOT_LECTURER="${SHOT_LECTURER:-}" \
    -d "$UDID"
done

echo "Zrzuty: $OUT"
