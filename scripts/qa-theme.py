import subprocess, sys, re, time, os
import xml.etree.ElementTree as ET

OUT = 'shots'
os.makedirs(OUT, exist_ok=True)
RES = open(f'{OUT}/results.txt', 'w')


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


def find_text(root, txt):
    for n in nodes(root):
        if txt in (n.get('text') or ''):
            return n
    return None


def screen():
    m = re.search(r'(\d+)x(\d+)', sh('shell', 'wm', 'size').decode())
    return (int(m.group(1)), int(m.group(2))) if m else (1080, 1920)


def scroll_down(frac=0.8, frac2=0.3):
    w, h = screen()
    sh('shell', 'input', 'swipe', str(w // 2), str(int(h * frac)), str(w // 2), str(int(h * frac2)), '300')
    time.sleep(1)


def shot(name):
    sh('shell', 'screencap', '-p', '/sdcard/s.png')
    sh('pull', '/sdcard/s.png', f'{OUT}/{name}.png')
    mean = luminance(f'{OUT}/{name}.png')
    log(f'shot {name} mean-luminance={mean}')
    return mean


def luminance(path):
    """Mean luminance 0-255 of the screenshot, via a PPM conversion by ffmpeg if available."""
    try:
        r = subprocess.run(['ffmpeg', '-v', 'quiet', '-i', path, '-vf', 'scale=1:1', '-f', 'rawvideo',
                            '-pix_fmt', 'gray', '-'], capture_output=True, timeout=60)
        if r.stdout:
            return r.stdout[0]
    except Exception:
        pass
    return -1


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
            x, y = center(n.get('bounds'))
            sh('shell', 'input', 'tap', str(x), str(y)); log(f'tapped {txt}'); return True
        if i < scrolls:
            scroll_down()
    log(f'FAIL cannot tap {txt}'); return False


def has(txt, scrolls=0):
    for i in range(scrolls + 1):
        if find_text(dump(), txt) is not None:
            log(f'PASS has {txt}'); return True
        if i < scrolls:
            scroll_down()
    log(f'FAIL missing {txt}'); return False

PKG = 'com.ctmhod.walletify'
APK = sys.argv[1]


def texts():
    return ' '.join(((n.get('text') or '') + ' ' + (n.get('content-desc') or '')) for n in nodes(dump()))


def clickables():
    out = []
    for n in nodes(dump()):
        if n.get('clickable') == 'true':
            x, y = center(n.get('bounds'))
            out.append((x, y, (n.get('text') or n.get('content-desc') or '-')))
    return out


def tap_bottom():
    best = None
    for n in nodes(dump()):
        if n.get('clickable') == 'true' and (n.get('class') or '').endswith('View'):
            x, y = center(n.get('bounds'))
            if best is None or y > best[1]:
                best = (x, y)
    if best:
        sh('shell', 'input', 'tap', str(best[0]), str(best[1])); log(f'tapped bottom {best}'); return True
    log('FAIL no bottom clickable'); return False


def tap_wait(txt, tries=8, wait=3):
    for _ in range(tries):
        root = dump()
        n = find_exact(root, txt) or find_text(root, txt)
        if n is not None:
            x, y = center(n.get('bounds'))
            sh('shell', 'input', 'tap', str(x), str(y)); log(f'tapped {txt}'); return True
        time.sleep(wait)
    log(f'FAIL cannot tap {txt}'); return False


def openmenu():
    for x, y, label in clickables():
        if x > 900 and y < 300:
            sh('shell', 'input', 'tap', str(x), str(y)); log(f'tapped menu {label} at {x},{y}'); time.sleep(3)
            return True
    log('FAIL no top-right menu'); return False


def open_settings():
    if not openmenu():
        return False
    if not tap_wait('Settings', tries=3, wait=2):
        return False
    time.sleep(4)
    return True


def onboard():
    sh('shell', 'monkey', '-p', PKG, '-c', 'android.intent.category.LAUNCHER', '1'); time.sleep(14)
    shot('00-launch')
    log('texts: ' + texts()[:400])
    for _ in range(2):
        sh('shell', 'input', 'swipe', '540', '1800', '540', '600', '300'); time.sleep(1)
    shot('00b-scrolled')
    tap_bottom(); time.sleep(7)
    shot('01-after-agree')
    log('texts: ' + texts()[:400])
    for _ in range(14):
        t = texts()
        if 'Adjust your initial balance' in t or 'No transactions' in t:
            break
        if "What's your name" in t:
            # the step needs a name or the Skip at the top; Next alone does nothing
            tap_wait('Skip'); time.sleep(4)
        elif 'Offline account' in t:
            tap_wait('Offline account'); time.sleep(5)
        elif 'Start fresh' in t:
            tap_wait('Start fresh'); time.sleep(3)
        elif 'Set currency' in t:
            # the Set button sits at the very bottom; tap the lowest clickable instead of the text
            tap_bottom(); time.sleep(4)
        elif 'Add accounts' in t or 'Add categories' in t:
            tap_wait('Skip'); time.sleep(3)
        else:
            time.sleep(3)
        log('step texts: ' + texts()[:300])
    log('onboarding done: ' + ('home reached' if ('No transactions' in texts() or 'Adjust your initial balance' in texts()) else 'NOT confirmed'))


def set_theme(label):
    if not open_settings():
        return False
    if not tap_wait(label, tries=10, wait=2):
        return False
    time.sleep(3)
    return True


def capture(prefix):
    sh('shell', 'input', 'keyevent', '4'); time.sleep(2)
    sh('shell', 'am', 'force-stop', PKG); time.sleep(2)
    sh('shell', 'monkey', '-p', PKG, '-c', 'android.intent.category.LAUNCHER', '1'); time.sleep(12)
    shot(f'{prefix}-1-main')
    open_settings(); time.sleep(2)
    shot(f'{prefix}-2-settings')
    for _ in range(6):
        sh('shell', 'input', 'swipe', '540', '1700', '540', '700', '300'); time.sleep(1)
    shot(f'{prefix}-3-about')


sh('wait-for-device')
sh('shell', 'wm', 'size', '1080x2400')
sh('shell', 'wm', 'density', '420')
out = sh('install', '-r', APK).decode()
log('install: ' + (out.strip().splitlines()[-1] if out.strip() else 'no output'))
onboard()
for label, prefix in (('Light', 'light'), ('Dark', 'dark')):
    log(f'--- setting {label}')
    if set_theme(label):
        capture(prefix)
log('DONE')
