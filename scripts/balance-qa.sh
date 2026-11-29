#!/usr/bin/env bash
set -u
PKG=com.ctmhod.walletify; OUT=out; mkdir -p "$OUT"; U=scripts/ui.py
n=0
snap() { n=$((n+1)); adb exec-out screencap -p > "$OUT/$(printf %02d $n)-$1.png"; }
run_one() { # apk label
  adb shell am force-stop $PKG; adb uninstall $PKG >/dev/null 2>&1; adb install -r "$1" >/dev/null
  adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 10
  python3 $U tap-first CheckBox; sleep 1
  for j in 1 2; do adb shell input swipe 360 1300 360 400 300; sleep 1; done
  python3 $U tap-bottom; sleep 5
  for k in $(seq 1 12); do
    T=$(python3 $U texts)
    case "$T" in *"Adjust your initial balance"*|*"No transactions"*) break;; esac
    case "$T" in
      *"Offline account"*) python3 $U tap-text "Offline account"; sleep 4;;
      *"Start fresh"*) python3 $U tap-text "Start fresh"; sleep 3;;
      *"Set currency"*) python3 $U tap-text "Set"; sleep 3;;
      *"Add accounts"*|*"Add categories"*) python3 $U tap-text "Skip"; sleep 3;;
      *) sleep 3;;
    esac
  done
  python3 $U tap-text prompt_dismiss; sleep 2
}
shots() { # label
  adb shell am force-stop $PKG; adb shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 8
  snap "$1-top"
  W=$(adb shell wm size | grep -o '[0-9]*x[0-9]*' | tail -1); X=$(( ${W%x*} / 2 )); H=${W#*x}
  adb shell input swipe $X $((H*6/10)) $X $((H*3/10)) 200; sleep 1
  adb shell input swipe $X $((H*6/10)) $X $((H*3/10)) 200; sleep 3
  snap "$1-scrolled"
}
for variant in old new; do
  [ $variant = old ] && APK=old.apk || APK=new.apk
  adb shell wm size reset; adb shell wm density reset; adb shell settings put system font_scale 1.0
  run_one $APK
  for cfg in "720x1560 320 1.0" "720x1560 320 1.5" "1080x2400 420 1.3" "1080x1920 420 1.0" "540x960 240 1.0"; do
    set -- $cfg
    adb shell wm size $1; adb shell wm density $2; adb shell settings put system font_scale $3; sleep 2
    shots "$variant-$1-fs$3"
  done
done
adb logcat -d | grep -E "FATAL EXCEPTION" -A10 | head -30 > "$OUT/crash.txt"
true
