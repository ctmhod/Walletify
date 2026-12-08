#!/usr/bin/env bash
# Promo screenshots v2: dump-driven navigation. Dark theme, seeded wallet, clean shots.
set -u
PKG=com.ctmhod.walletify; OUT="${1:-promo-out}"; U=scripts/ui.py; mkdir -p "$OUT"
adb shell cmd uimode night yes || true
adb install -r /tmp/promo.apk >/dev/null
adb shell wm size 1080x2400; adb shell wm density 420
n=0
snap() { n=$((n+1)); adb exec-out screencap -p > "$OUT/$(printf %02d $n)-$1.png"; echo "== [$n $1] $(python3 $U texts | cut -c1-160)" | tee -a "$OUT/screens.txt"; }
dumpc() { python3 $U clickables | tr '|' '\n' > "$OUT/$(printf %02d $n)-$1.clickables"; }
T() { python3 $U tap-text "$1" 2>&1 | tee -a "$OUT/screens.txt"; sleep ${2:-2}; }
# tap the clickable node nearest to (X,Y): tapnear X Y
tapnear() { python3 - "$1" "$2" <<'PYEOF'
import subprocess, re, sys
tx, ty = int(sys.argv[1]), int(sys.argv[2])
out = subprocess.run(['python3','scripts/ui.py','clickables'],capture_output=True,text=True).stdout
best=None
for m in re.finditer(r'([^|@]*)@\[(\d+),(\d+)\]\[(\d+),(\d+)\]', out):
    x1,y1,x2,y2=map(int,m.groups()[1:])
    cx,cy=(x1+x2)//2,(y1+y2)//2
    d=(cx-tx)**2+(cy-ty)**2
    if best is None or d<best[0]: best=(d,cx,cy)
if best:
    subprocess.run(['adb','shell','input','tap',str(best[1]),str(best[2])])
    print('tapnear tapped',best[1],best[2])
else:
    print('tapnear none')
PYEOF
sleep 2; }
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 10
# onboarding
python3 $U tap-first CheckBox; sleep 1
for j in 1 2; do adb shell input swipe 540 1800 540 600 300; sleep 1; done
python3 $U tap-bottom; sleep 5
for k in $(seq 1 12); do
  X=$(python3 $U texts)
  case "$X" in *"Adjust your initial balance"*|*"No transactions"*) break;; esac
  case "$X" in
    *"Offline account"*) python3 $U tap-text "Offline account"; sleep 4;;
    *"your name"*|*"What's your name"*) adb shell input text Alex; sleep 1; T Next 3;;
    *"Start fresh"*) python3 $U tap-text "Start fresh"; sleep 3;;
    *"Set currency"*) python3 $U tap-text "Set"; sleep 3;;
    *"Add accounts"*|*"Add categories"*) python3 $U tap-text "Skip"; sleep 3;;
    *) sleep 3;;
  esac
done
sleep 2
X=$(python3 $U texts)
case "$X" in
  *"Adjust your initial balance"*)
    for d in 2 5 0 0; do T $d 1; done
    T Enter 2; T Save 2; T Done 2; T Next 2;;
esac
sleep 3
python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 2
snap home-empty; dumpc home-empty
# --- add transactions, FAB located dynamically ---
add_tx() { # $1=ADD INCOME|ADD EXPENSE  $2=digits  $3=category
  tapnear 540 2125; sleep 2
  T "$1" 3
  for d in $2; do T $d 1; done
  T Enter 3
  T "$3" 3
  X=$(python3 $U texts); case "$X" in *"$3"*) T "$3" 2;; esac
  T Add 3
}
add_tx "ADD INCOME" "2 5 0 0" "Investments"
add_tx "ADD EXPENSE" "4 5" "Groceries"
add_tx "ADD EXPENSE" "1 2 0" "Bills & Fees"
add_tx "ADD EXPENSE" "3 0" "Transport"
add_tx "ADD EXPENSE" "1 8" "Food & Drinks"
add_tx "ADD EXPENSE" "6 5" "Shopping"
for k in 1 2 3; do python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 2; done
snap home; dumpc home
adb shell input swipe 300 1700 300 900 400; sleep 2; snap home-more
adb shell input swipe 300 900 300 1700 400; sleep 1
# add-expense sheet with keypad
tapnear 540 2125; sleep 2; snap add-sheet; dumpc add-sheet
T "ADD EXPENSE" 3; T 5; T 0; snap add-expense-keypad; dumpc keypad
adb shell input keyevent 4; sleep 1; adb shell input keyevent 4; sleep 1
# --- explore navigation: bottom-right wallet icon, month chevron, gear ---
tapnear 846 2187; sleep 3; snap nav1; dumpc nav1
adb shell input keyevent 4; sleep 2
tapnear 961 251; sleep 3; snap nav2; dumpc nav2
adb shell input keyevent 4; sleep 2
# try to reach known pages by text from wherever we are
for page in Categories "Planned Payments" Budgets Reports Settings; do
  adb shell input keyevent 4; sleep 1
  python3 $U tap-text "$page" >/dev/null 2>&1; sleep 3
  snap "page-$(echo "$page" | tr ' ' '-')"; dumpc "page-$(echo "$page" | tr ' ' '-')"
done
adb logcat -d | grep -E "FATAL EXCEPTION" -A10 | head -30 > "$OUT/crash.txt"
true
