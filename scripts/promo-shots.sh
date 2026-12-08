#!/usr/bin/env bash
# Promo screenshots: seed a realistic wallet (income + expenses across categories)
# and capture clean screens for the promo video. No personal data.
set -u
PKG=com.ctmhod.walletify; OUT="${1:-out}"; U=scripts/ui.py; mkdir -p "$OUT"
adb install -r /tmp/promo.apk >/dev/null
adb shell wm size 1080x2400; adb shell wm density 420
n=0
snap() { n=$((n+1)); adb exec-out screencap -p > "$OUT/$(printf %02d $n)-$1.png"; echo "[$n $1] $(python3 $U texts | cut -c1-200)" | tee -a "$OUT/screens.txt"; }
T() { python3 $U tap-text "$1"; sleep ${2:-2}; }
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
# initial balance step if present: type 2500 and confirm
X=$(python3 $U texts)
case "$X" in
  *"Adjust your initial balance"*)
    for d in 2 5 0 0; do T $d 1; done
    T Enter 2; T Save 2; T Done 2; T Next 2;;
esac
sleep 3
python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 2
# seed transactions: income first, then expenses
add_tx() { # $1=ADD INCOME|ADD EXPENSE  $2=digits  $3=category
  adb shell input tap 540 1767; sleep 2
  T "$1" 3
  for d in $2; do T $d 1; done
  T Enter 3; T "$3" 3; T Add 3
}
add_tx "ADD INCOME" "2 5 0 0" "Investments"
add_tx "ADD EXPENSE" "4 5" "Groceries"
add_tx "ADD EXPENSE" "1 2 0" "Bills & Fees"
add_tx "ADD EXPENSE" "3 0" "Transport"
add_tx "ADD EXPENSE" "1 8" "Food & Drinks"
add_tx "ADD EXPENSE" "6 5" "Shopping"
for k in 1 2 3; do python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 2; done
snap home
adb shell input swipe 300 1700 300 900 400; sleep 2; snap home-more
adb shell input swipe 300 900 300 1700 400; sleep 1
# add-expense sheet with keypad
adb shell input tap 540 1767; sleep 2; snap add-sheet
T "ADD EXPENSE" 3; T 5; T 0; snap add-expense-keypad
adb shell input keyevent 4; sleep 1; adb shell input keyevent 4; sleep 1
# menu pages
go_menu() {
  for i in $(seq 1 8); do
    X=$(python3 $U texts)
    case "$X" in
      *"Quick access"*) return 0;;
      *"Hi "*)
        python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 1
        adb shell input tap 975 179; sleep 3; return 0;;
    esac
    adb shell input keyevent 4; sleep 2
  done
  adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 7
  python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 1
  adb shell input tap 975 179; sleep 3
}
adb shell am force-stop $PKG
go_menu; snap menu
go_menu; T Categories 3; snap categories
go_menu; T "Planned Payments" 3; snap planned-payments
go_menu; T Budgets 3; snap budgets
go_menu; T Reports 3; sleep 5; snap reports
adb shell input swipe 540 1700 540 900 400; sleep 2; snap reports-more
go_menu; T Settings 3; snap settings
adb logcat -d | grep -E "FATAL EXCEPTION" -A10 | head -30 > "$OUT/crash.txt"
true
