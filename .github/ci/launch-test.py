import subprocess, re, time, os
PFX = os.environ.get('PFX', 'dev'); APK = os.environ.get('APK', '/tmp/test.apk')
OUT = 'shots-' + PFX; os.makedirs(OUT, exist_ok=True); R = []; FAIL = []
def sh(c, t=120):
    p = subprocess.run(c, shell=True, capture_output=True, text=True, timeout=t); return p.stdout + p.stderr
def adb(c, t=120): return sh('adb ' + c, t)
def log(s): R.append(s); print(s, flush=True)
def check(n, ok, d=''):
    log(('PASS ' if ok else 'FAIL ') + n + (' : ' + d if d else ''))
    if not ok: FAIL.append(n)
def shot(n):
    with open(f'{OUT}/{n}.png', 'wb') as f: f.write(subprocess.run('adb exec-out screencap -p', shell=True, capture_output=True).stdout)
def texts():
    adb('shell uiautomator dump /sdcard/u.xml'); x = adb('shell cat /sdcard/u.xml')
    return re.findall(r'text="([^"]+)"', x)
adb('shell settings put global hide_error_dialogs 1'); adb('logcat -c')
log('DEVICE ABIs: ' + adb('shell getprop ro.product.cpu.abilist').strip())
r = adb('install -r ' + APK).strip(); check('install', 'Success' in r, r)
dp = adb('shell dumpsys package com.ctmhod.walletify')
log('version ' + ''.join(re.findall(r'versionName=(\S+)', dp)[:1]) + ', primaryCpuAbi ' + ''.join(re.findall(r'primaryCpuAbi=(\S+)', dp)[:1]))
adb('shell pm grant com.ctmhod.walletify android.permission.POST_NOTIFICATIONS')
adb('shell monkey -p com.ctmhod.walletify -c android.intent.category.LAUNCHER 1'); time.sleep(10)
check('app running', bool(adb('shell pidof com.ctmhod.walletify').strip()))
shot('1-launch'); log('SCREEN: ' + ' | '.join(texts()[:15]))
W, H = [int(x) for x in re.search(r'(\d+)x(\d+)', adb('shell wm size')).groups()]
adb(f'shell input tap {W//2} {int(H*0.5)}'); time.sleep(3); shot('2-after-tap'); log('SCREEN2: ' + ' | '.join(texts()[:15]))
lc = adb('logcat -d'); open(f'{OUT}/logcat.txt', 'w').write(lc)
bad = [l for l in lc.split('\n') if re.search(r'FATAL EXCEPTION|UnsatisfiedLinkError|dlopen failed', l)]
check('no crash or native load error', not bad, '; '.join(bad[:2]))
open(f'report-{PFX}.txt', 'w').write('\n'.join(R))
if FAIL: raise SystemExit('FAILED')
