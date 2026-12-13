#!/usr/bin/env python3
"""Walletify About QA: the six rows in his order, no Error log without developer options,
Share the app opens the system share sheet, Privacy policy opens the policy text,
and no version number anywhere on the Settings screen."""
import subprocess, sys, re, time, os
import xml.etree.ElementTree as ET

OUT = 'shots'
os.makedirs(OUT, exist_ok=True)
RES = open(f'{OUT}/results.txt', 'w')
PKG = 'com.ctmhod.walletify'
APK = sys.argv[1]
ROWS = ['Check for updates', 'Source code', 'Report an issue', 'Contact developer', 'Share the app', 'Privacy policy']


def log(msg):
    print(msg, flush=True); RES.write(msg + '\n'); RES.flush()


def sh(*a, t=120):
    try:
        return subprocess.run(['adb', *a], capture_output=True, timeout=t).stdout
    except Exception:
        return b''


def dump():
    for _ in range(3):
        sh('shell', 'uiautomator', 'dump', '/sdcard/u.xml')
        raw = sh('exec-out', 'cat', '/sdcard/u.xml').decode('utf-8', 'ignore')
        i = raw.find('<?xml')
        if i >= 0:
            try:
                return ET.fromstring(raw[i:])
            except Exception:
                pass
        time.sleep(1)
    return None


def nodes(root):
    return list(root.iter('node')) if root is not None else []


def center(b):
    l, t, r, bo = map(int, re.findall(r'-?\d+', b))
    return (l + r) // 2, (t + bo) // 2


def texts(root):
    out = []
    for n in nodes(root):
        t = n.get('text') or n.get('content-desc')
        if t:
            out.append(t.replace('\n', ' '))
    return out


def find_text(root, txt):
    for n in nodes(root):
        if txt in (n.get('text') or ''):
            return n
    return None


def screen():
    m = re.search(r'(\d+)x(\d+)', sh('shell', 'wm', 'size').decode())
    return (int(m.group(1)), int(m.group(2))) if m else (720, 1560)


def scroll_down(frac=0.75, frac2=0.3):
    w, h = screen()
    sh('shell', 'input', 'swipe', str(w // 2), str(int(h * frac)), str(w // 2), str(int(h * frac2)), '300')
    time.sleep(1)


def shot(name):
    sh('shell', 'screencap', '-p', '/sdcard/s.png')
    sh('pull', '/sdcard/s.png', f'{OUT}/{name}.png')
    log(f'shot {name}')


def tap_node(n):
    x, y = center(n.get('bounds'))
    sh('shell', 'input', 'tap', str(x), str(y))


def find_exact(root, txt):
    for n in nodes(root):
        if (n.get('text') or '').strip() == txt:
            return n
    return None


def tap_text(txt, scrolls=0):
    for i in range(scrolls + 1):
        root = dump()
        n = find_exact(root, txt) or find_text(root, txt)
        if n is not None:
            tap_node(n); log(f'tapped {txt}'); return True
        if i < scrolls:
            scroll_down()
    log(f'FAIL cannot tap {txt}'); return False


def tap_bottom():
    best = None
    for n in nodes(dump()):
        if n.get('clickable') == 'true' and (n.get('class') or '').endswith('View'):
            x, y = center(n.get('bounds'))
            if best is None or y > best[1]:
                best = (x, y)
    if best:
        sh('shell', 'input', 'tap', str(best[0]), str(best[1]))
        log(f'tapped bottom {best}')
        return True
    log('FAIL no bottom clickable')
    return False


def has(txt, scrolls=0):
    for i in range(scrolls + 1):
        if find_text(dump(), txt) is not None:
            log(f'PASS has {txt}'); return True
        if i < scrolls:
            scroll_down()
    log(f'FAIL missing {txt}'); return False


def order(labels):
    root = dump()
    pos = {}
    for n in nodes(root):
        s = n.get('text') or ''
        for L in labels:
            if L in s and L not in pos:
                pos[L] = center(n.get('bounds'))[1]
    for L in labels:
        log(f'  {L}: y={pos.get(L, "MISSING")}')
    ys = [pos[L] for L in labels if L in pos]
    log('ORDER ' + ('PASS' if len(ys) == len(labels) and ys == sorted(ys) else 'FAIL'))


sh('wait-for-device')
sh('shell', 'wm', 'size', '720x1560')
sh('shell', 'wm', 'density', '320')
out = sh('install', '-r', APK).decode()
log('install: ' + (out.strip().splitlines()[-1] if out.strip() else 'no output'))
sh('shell', 'am', 'force-stop', PKG)
time.sleep(2)
sh('shell', 'monkey', '-p', PKG, '-c', 'android.intent.category.LAUNCHER', '1')
time.sleep(13)
shot('01-first-launch')

for _ in range(2):
    scroll_down(0.85, 0.25)
tap_bottom(); time.sleep(6)
tap_text('Offline account'); time.sleep(5)
tap_text('Next'); time.sleep(4)
for _ in range(16):
    t = ' '.join(texts(dump()))
    if 'Adjust your initial balance' in t or 'No transactions' in t:
        break
    if 'Start fresh' in t:
        tap_text('Start fresh'); time.sleep(3)
    elif 'Set currency' in t:
        tap_text('Set'); time.sleep(3)
    elif 'Add accounts' in t or 'Add categories' in t:
        tap_text('Skip'); time.sleep(3)
    else:
        time.sleep(3)
shot('02-home')

sh('shell', 'input', 'tap', '632', '128'); time.sleep(3)
tap_text('Settings'); time.sleep(4)
shot('03-settings-top')

for _ in range(10):
    scroll_down()
shot('04-about')
for row in ROWS:
    has(row, scrolls=3)
order(ROWS)
root = dump()
log('PASS no Error log row' if find_text(root, 'Error log') is None else 'FAIL Error log row present without developer options')
alltext = ' '.join(texts(dump()))
found = re.findall(r'\b\d+\.\d+\.\d+\b', alltext)
log('PASS no version number on Settings' if not found else 'FAIL version number still on Settings: ' + ' '.join(found))

tap_text('Privacy policy')
time.sleep(2)
shot('05-privacy')
has('Walletify collects nothing about you')
tap_text('Close'); time.sleep(1)
tap_text('Share the app')
time.sleep(3)
shot('06-share')
foc = sh('shell', 'dumpsys', 'activity', 'activities').decode()
log('PASS share sheet opened' if re.search(r'ChooserActivity|ResolverActivity|IntentResolver', foc) else 'FAIL share sheet did not open')
log('DONE')
