#!/usr/bin/env bash
# Promo screenshots v3: verified add flow. Dark theme, seeded wallet, clean shots.
set -u
PKG=com.ctmhod.walletify; OUT="${1:-promo-out}"; U=scripts/ui.py; mkdir -p "$OUT"
adb shell cmd uimode night yes || true
adb install -r /tmp/promo.apk >/dev/null
adb shell wm size 1080x2400; adb shell wm density 420
n=0
snap() { n=$((n+1)); adb exec-out screencap -p > "$OUT/$(printf %02d $n)-$1.png"; echo "== [$n $1] $(python3 $U texts | cut -c1-160)" | tee -a "$OUT/screens.txt"; }
dumpc() { python3 $U clickables | tr '|' '\n' > "$OUT/$(printf %02d $n)-$1.clickables"; }
T() { python3 $U tap-text "$1" 2>&1 | tee -a "$OUT/screens.txt"; local rc=${PIPESTATUS[0]}; sleep ${2:-2}; return $rc; }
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
sleep 3
# if an initial-balance screen is up, just skip it
X=$(python3 $U texts)
case "$X" in *"Adjust your initial balance"*) T Skip 2; T Next 2; T Done 2; T Later 2;; esac
sleep 2
python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 2
snap home-empty
# --- verified add transaction ---
add_tx() { # $1 type, $2 digits, $3 category, $4 label
  tapnear 540 2093
  T "$1" 3
  for d in $2; do T $d 1 || true; done
  snap "dbg-$4-amount"
  T Enter 3 || T Set 3 || tapnear 900 2050
  snap "dbg-$4-details"
  T "Add category" 3 || tapnear 293 675
  snap "dbg-$4-picker"
  T "$3" 3 || true
  sleep 1
  T Add 3 || tapnear 881 2128
  sleep 2
  X=$(python3 $U texts); echo "after-$4: $(echo "$X" | cut -c1-120)" | tee -a "$OUT/screens.txt"
}
add_tx "ADD INCOME" "2 5 0 0" "Investments" income
add_tx "ADD EXPENSE" "4 5" "Groceries" groceries
add_tx "ADD EXPENSE" "1 2 0" "Bills & Fees" bills
add_tx "ADD EXPENSE" "3 0" "Transport" transport
add_tx "ADD EXPENSE" "1 8" "Food & Drinks" food
add_tx "ADD EXPENSE" "6 5" "Shopping" shopping
for k in 1 2 3; do python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 2; done
snap home; dumpc home
adb shell input swipe 300 1700 300 900 400; sleep 2; snap home-more
adb shell input swipe 300 900 300 1700 400; sleep 1
# add-expense sheet + amount keypad
tapnear 540 2093; sleep 2; snap add-sheet
T "ADD EXPENSE" 3; T 5; T 0; snap add-expense-keypad
adb shell input keyevent 4; sleep 1; adb shell input keyevent 4; sleep 2
# quick access pages
go_qa() { tapnear 961 251; sleep 2; }
go_qa; snap quick-access
go_qa; T Categories 3; snap categories; adb shell input keyevent 4; sleep 2
go_qa; T "Planned Payments" 3; snap planned-payments; adb shell input keyevent 4; sleep 2
go_qa; T "Savings goal" 3; snap savings-goal; adb shell input keyevent 4; sleep 2
go_qa; T Reports 3; sleep 4; snap reports; adb shell input keyevent 4; sleep 2
go_qa; T Budgets 3; snap budgets; adb shell input keyevent 4; sleep 2
go_qa; tapnear 970 428; sleep 3; snap settings
adb logcat -d | grep -E "FATAL EXCEPTION" -A10 | head -30 > "$OUT/crash.txt"
true
