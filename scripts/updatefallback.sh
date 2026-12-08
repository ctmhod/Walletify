#!/usr/bin/env bash
# Update-flow QA: install the new APK, verify "You are on the latest version",
# then pose as an older version and run the whole download + system-install loop.
# Usage: updatecheck.sh APK OUTDIR
set -u
APK="$1"; PKG=com.ctmhod.walletify; OUT="$2"; mkdir -p "$OUT"; U=scripts/ui.py

R="$OUT/report.txt"; : > "$R"
log(){ echo "$*" | tee -a "$R"; }
adb logcat -c
adb install -r "$APK" | tee "$OUT/install.txt"
grep -q Success "$OUT/install.txt" || { log "INSTALL FAILED"; exit 1; }
adb shell wm size 1080x2400; adb shell wm density 420
SZ=$(adb shell wm size | grep -o "[0-9]*x[0-9]*" | tail -1); W=${SZ%x*}; H=${SZ#*x}; echo "screen $SZ" >> "$R"

n=0
snap() { n=$((n+1)); adb exec-out screencap -p > "$OUT/$(printf %02d $n)-$1.png"; echo "[$n $1]" >> "$OUT/screens.txt"; }
texts() { python3 $U texts; }

launch() { # $1 = extra args
  adb shell am force-stop $PKG; sleep 1
  # applicationId is com.ctmhod.walletify but the activity class lives in the
  # com.ivy.wallet namespace, so the component must name the class in full.
  adb shell am start -n $PKG/com.ivy.wallet.RootActivity $1; sleep 12
}

to_settings() { # from a fresh launch: finish onboarding if needed, open Settings
  sleep 4
  T0=$(texts)
  case "$T0" in *"Adjust your initial balance"*|*"No transactions"*|*"Hi "*)
    # onboarding already done: never tap-bottom here, it opens the Add Expense sheet
    python3 $U tap-text close >/dev/null 2>&1; sleep 2
    python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 2
    # top-right more menu, then Settings
    python3 $U centers > /tmp/c0.txt
    set -- $(awk -v W=$W -v H=$H '$1>W*3/4 && $2<H/6 {print $1, $2; exit}' /tmp/c0.txt)
    [ $# -ge 2 ] && adb shell input tap $1 $2; sleep 3
    python3 $U tap-text "Settings"; sleep 3
    for k in $(seq 1 14); do
      T=$(texts)
      case "$T" in *"Check updates"*) adb shell input swipe $((W/2)) $((H*7/10)) $((W/2)) $((H*55/100)) 300; sleep 1; return 0;; esac
      adb shell input swipe $((W/2)) $((H*7/10)) $((W/2)) $((H*37/100)) 350; sleep 1
    done
    return 1;;
  esac
  python3 $U tap-first CheckBox >/dev/null 2>&1; sleep 1
  for j in 1 2; do adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/4)) 300; sleep 1; done
  python3 $U tap-bottom >/dev/null 2>&1; sleep 5
  for k in $(seq 1 16); do
    T=$(texts)
    echo "[onboard $k] $(echo "$T" | cut -c1-250)" >> "$OUT/screens.txt"
    case "$T" in *"Adjust your initial balance"*|*"No transactions"*|*"Hi "*) break;; esac
    case "$T" in
      *"Offline account"*) python3 $U tap-text "Offline account"; sleep 4;;
      *"your name"*|*"What is your name"*) adb shell input text Demo; sleep 1; python3 $U tap-text Next || python3 $U tap-text Skip; sleep 3;;
      *"Import backup file"*|*"Import CSV file"*) for q in 1 2 3 4 5; do python3 $U tap-text "Start fresh" && break; adb shell input swipe $((W/2)) $((H*3/4)) $((W/2)) $((H/4)) 300; sleep 1; done; sleep 3;;
      *"Start fresh"*) python3 $U tap-text "Start fresh"; sleep 3;;
      *"currency"*) python3 $U tap-text "Set" || python3 $U tap-bottom; sleep 3;;
      *"Add accounts"*|*"Add categories"*) python3 $U tap-text "Skip"; sleep 3;;
      *) sleep 3;;
    esac
  done
  python3 $U tap-text prompt_dismiss >/dev/null 2>&1; sleep 2
  # top-right more menu, then Settings
  python3 $U centers > /tmp/c0.txt
  set -- $(awk -v W=$W -v H=$H '$1>W*3/4 && $2<H/6 {print $1, $2; exit}' /tmp/c0.txt)
  [ $# -ge 2 ] && adb shell input tap $1 $2; sleep 3
  python3 $U tap-text "Settings"; sleep 3
  # scroll until "Check updates" is visible
  for k in $(seq 1 14); do
    T=$(texts)
    case "$T" in *"Check updates"*) adb shell input swipe $((W/2)) $((H*7/10)) $((W/2)) $((H*55/100)) 300; sleep 1; return 0;; esac
    adb shell input swipe $((W/2)) $((H*7/10)) $((W/2)) $((H*37/100)) 350; sleep 1
  done
  return 1
}

wait_for() { # $1 = wanted substring, $2 = tries (5s each)
  for i in $(seq 1 $2); do
    T=$(texts)
    case "$T" in *"$1"*) return 0;; esac
    sleep 5
  done
  return 1
}

log "== Failed update check offers the download page"
launch ""
to_settings || log "FAIL could not reach Check updates row"
# no network at all: the check must fail
adb shell svc wifi disable; adb shell svc data disable; adb shell cmd connectivity airplane-mode enable >/dev/null 2>&1; sleep 4
python3 $U tap-text "Check updates" && log "tapped Check updates" || log "FAIL row not found"
wait_for "Could not check for updates" 8 && log "PASS failed check says so" || log "FAIL no failure message"
snap failed-check
T=$(texts)
case "$T" in *"Open download page"*) log "PASS dialog offers Open download page";; *) log "FAIL no Open download page button";; esac
adb logcat -c
python3 $U tap-text "Open download page" && log "tapped Open download page" || log "FAIL could not tap it"
sleep 5
snap after-open-page
adb logcat -d | grep -E "START u0|VIEW" | grep -i "ctmhod.github.io/Walletify" | head -3 > "$OUT/intent.txt"
[ -s "$OUT/intent.txt" ] && log "PASS the releases page was opened: $(head -c 200 $OUT/intent.txt)" || log "FAIL no VIEW intent for the releases page seen"
adb shell cmd connectivity airplane-mode disable >/dev/null 2>&1; adb shell svc wifi enable
adb logcat -d | grep -E "FATAL EXCEPTION" -A10 | head -30 > "$OUT/crash.txt"
grep -q "FATAL EXCEPTION" "$OUT/crash.txt" && log "FAIL crash detected" || log "PASS no fatal exception"
log "DONE"
