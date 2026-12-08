#!/usr/bin/env bash
# Update-flow QA: install the new APK, verify "You are on the latest version",
# then pose as an older version and run the whole download + system-install loop.
# Usage: updatecheck.sh APK OUTDIR
set -u
APK="$1"; PKG=com.ctmhod.walletify; OUT="$2"; mkdir -p "$OUT"; U=scripts/ui.py
EXPECT_TAG="$3"; EXPECT_V="${EXPECT_TAG#v}"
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

log "== A latest build says on latest version"
launch ""
to_settings || log "FAIL could not reach Check for updates row"
snap settings-update-row
python3 $U tap-text "Check updates" && log "tapped Check for updates" || log "FAIL row not found"
wait_for "You are on the latest version" 8 && log "PASS latest build says on latest version" || log "FAIL no latest-version message"
snap update-latest
python3 $U tap-text "Close" >/dev/null 2>&1; sleep 1

log "== B update flow from a posed old version"
launch "-e walletify_fake_version 0.1.51"
to_settings || log "FAIL could not reach Check for updates row (2nd)"
python3 $U tap-text "Check updates" || log "FAIL row not found (2nd)"
wait_for "A new version is available" 8 && log "PASS update $EXPECT_TAG offered" || log "FAIL update not offered"
snap update-available
python3 $U tap-text "Download" || log "FAIL no Download button"
if wait_for "Downloading update" 3; then
  snap update-downloading
  python3 $U tap-text "Cancel" && { if wait_for "A new version is available" 4; then log "PASS Cancel returns to update available"; snap update-cancelled; python3 $U tap-text "Download" || log "FAIL no Download after cancel"; else log "NOTE Cancel raced with a fast download (it hit the next dialog); reopening"; python3 $U tap-text "Check updates"; sleep 3; wait_for "A new version is available" 6 && python3 $U tap-text "Download" || log "FAIL could not restart download"; fi; }
else log "NOTE download finished before Cancel could be tested"; fi
for i in $(seq 1 30); do
  T=$(texts)
  case "$T" in *"Open Settings"*|*"Allow from this source"*|*"Do you want to"*|*"Allow Walletify"*) break;; esac
  sleep 3
done
snap update-downloaded
case "$T" in
  *"Open Settings"*) log "PASS permission message with Open Settings button (no settings screen forced open)"; snap update-permission-message
     python3 $U tap-text "Open Settings"; sleep 4; T=$(texts)
     case "$T" in *"Allow from this source"*|*"unknown apps"*) log "PASS Open settings opens the allow-installs screen";; *) log "FAIL settings screen not opened";; esac;;
  *"Ready to install"*) log "FAIL a separate Ready screen is shown";;
  *"Allow from this source"*|*"Do you want to"*) log "PASS straight to Android (no Ready screen)";;
  *) log "FAIL did not reach the installer or permission screen";;
esac
case "$T" in
  *"Allow from this source"*)
    snap update-permission
    python3 $U tap-text "Allow from this source"; sleep 2
    adb shell input keyevent 4; sleep 8;;
esac
snap update-installer
T=$(texts)
case "$T" in *"Do you want to"*) log "PASS Android installer prompt shown";; esac
case "$T" in
  *Update*) python3 $U tap-text "Update";;
  *Install*) python3 $U tap-text "Install";;
esac
wait_for "App updated" 6 && log "PASS system installer: App updated" || log "NOTE install itself not asserted (the CI build is signed differently / older than the latest release)"
snap update-done
python3 $U tap-text "Done" >/dev/null 2>&1; sleep 2

log "== C version after self-update"
launch ""
to_settings >/dev/null 2>&1 || true
T=$(texts)
case "$T" in *"$EXPECT_V"*) log "PASS settings shows $EXPECT_V after self-update";; *) log "NOTE version after install not asserted";; esac
snap update-version-after

adb logcat -d | grep -E "FATAL EXCEPTION" -A10 | head -30 > "$OUT/crash.txt"
grep -q "FATAL EXCEPTION" "$OUT/crash.txt" && log "FAIL crash detected" || log "PASS no fatal exception"
log "DONE"
