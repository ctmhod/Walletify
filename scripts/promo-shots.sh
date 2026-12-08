#!/usr/bin/env bash
# Promo screenshots v4: deterministic add flow. Dark theme, seeded wallet, clean shots.
set -u
PKG=com.ctmhod.walletify; OUT="${1:-promo-out}"; U=scripts/ui.py; mkdir -p "$OUT"
adb shell cmd uimode night yes || true
adb install -r /tmp/promo.apk >/dev/null
adb shell wm size 1080x2400; adb shell wm density 420
n=0
texts() { python3 $U texts; }
snap() { n=$((n+1)); adb exec-out screencap -p > "$OUT/$(printf %02d $n)-$1.png"; echo "== [$n $1] $(texts | cut -c1-160)" | tee -a "$OUT/screens.txt"; }
T() { python3 $U tap-text "$1" 2>&1 | tee -a "$OUT/screens.txt"; local rc=${PIPESTATUS[0]}; sleep ${2:-2}; return $rc; }
relaunch() { adb shell am force-stop $PKG; sleep 1; adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 8; python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 1; }
on_home() { texts | grep -qE 'Hi Alex|No transactions|Income.*Expenses'; }
ensure_home() { for i in 1 2 3 4 5 6; do on_home && return 0; adb shell input keyevent 4; sleep 2; done; relaunch; }
adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 10
# onboarding
python3 $U tap-first CheckBox; sleep 1
for j in 1 2; do adb shell input swipe 540 1800 540 600 300; sleep 1; done
python3 $U tap-bottom; sleep 5
for k in $(seq 1 12); do
  X=$(texts)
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
X=$(texts); case "$X" in *"Adjust your initial balance"*) adb shell input keyevent 4; sleep 2;; esac
python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 2
on_home || relaunch
snap home-empty
# --- deterministic add transaction v5 ---
add_tx() { # $1 type, $2 digits, $3 category, $4 label
  ensure_home
  adb shell input tap 540 2093; sleep 3
  T "$1" 3
  for d in $2; do T $d 1 || true; done
  for try in 1 2; do
    adb shell input tap 870 2170; sleep 4   # green Enter pill on the keypad
    texts | grep -q "Choose category" && break
  done
  [ "$4" = income ] && snap dbg-income-picker
  python3 $U tap-text2 "$3" 2>&1 | tee -a "$OUT/screens.txt"; sleep 3
  for try in 1 2 3; do
    X=$(texts)
    case "$X" in
      *"Add money to"*|*"Pay with"*) python3 $U tap-text2 "Add" 2>&1 | tee -a "$OUT/screens.txt"; sleep 3;;
      *) break;;
    esac
  done
  X=$(texts); echo "after-$4: $(echo "$X" | cut -c1-120)" | tee -a "$OUT/screens.txt"
  on_home || { echo "WARN $4: not home after add" | tee -a "$OUT/screens.txt"; relaunch; }
}
add_tx "ADD INCOME" "2 5 0 0" "Investments" income
add_tx "ADD EXPENSE" "4 5" "Groceries" groceries
add_tx "ADD EXPENSE" "1 2 0" "Bills & Fees" bills
add_tx "ADD EXPENSE" "3 0" "Transport" transport
add_tx "ADD EXPENSE" "1 8" "Food & Drinks" food
add_tx "ADD EXPENSE" "6 5" "Shopping" shopping
ensure_home
for i in 1 2 3 4; do
  X=$(texts)
  case "$X" in *prompt_dismiss*) python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 2;; *) break;; esac
done
snap home
adb shell input swipe 300 1700 300 900 400; sleep 2; snap home-more
adb shell input swipe 300 900 300 1700 400; sleep 1
# add sheet + amount keypad
adb shell input tap 540 2093; sleep 3; snap add-sheet
T "ADD EXPENSE" 3; T 5; T 0; snap add-expense-keypad
relaunch
snap home-relaunch
# quick access pages
go_qa() { ensure_home; adb shell input tap 961 251; sleep 3; }
go_qa; snap quick-access
go_qa; T Categories 3; snap categories
go_qa; T "Planned Payments" 3; snap planned-payments
go_qa; T "Savings goal" 3; snap savings-goal
go_qa; T Reports 3; sleep 4; snap reports-empty
T "Set Filter" 3; sleep 2; snap dbg-filter; python3 $U clickables 2>/dev/null | tee -a "$OUT/screens.txt"
python3 $U tap-text2 Apply 2>&1 | tee -a "$OUT/screens.txt" || true
sleep 4; snap reports
go_qa; T Budgets 3; snap budgets
go_qa; T Settings 3; sleep 3; snap settings
adb logcat -d | grep -E "FATAL EXCEPTION" -A10 | head -30 > "$OUT/crash.txt"
true
