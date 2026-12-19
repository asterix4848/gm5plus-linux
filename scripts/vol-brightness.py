#!/usr/bin/env python3
# Ses tuslari -> ekran parlakligi + otomatik ekran kapatma (GM 5 Plus, postmarketOS)
#  - Ses acma: parlaklik +, ses kisma: parlaklik -. Son seviye hatirlanir.
#  - IDLE saniye boyunca tusa/ekrana dokunulmazsa isik kapanir (pil tasarrufu:
#    ekran isigi tek basina ~0.55 A cekiyor).
#  - Isik kapaliyken herhangi bir ses tusu ya da ekrana dokunma isigi geri acar
#    (ilk basis sadece uyandirir, seviyeyi degistirmez).
# Sure: /etc/default/vol-brightness icinde IDLE=120 (0 = hic kapatma)
import evdev, select, glob, time

STEPS = [5, 10, 20, 35, 50, 70, 85, 100]   # yuzde
STATE = '/var/lib/vol-brightness'

IDLE = 120
try:
    for line in open('/etc/default/vol-brightness'):
        if line.strip().startswith('IDLE='):
            IDLE = int(line.split('=', 1)[1])
except (OSError, ValueError):
    pass

bls = [(p, int(open(p + '/max_brightness').read()))
       for p in glob.glob('/sys/class/backlight/*')]


def write_bl(raw_of_max):
    for p, m in bls:
        try:
            open(p + '/brightness', 'w').write(str(raw_of_max(m)))
        except OSError:
            pass


def setp(pct):
    write_bl(lambda m: max(1, round(m * pct / 100)))
    try:
        open(STATE, 'w').write(str(pct))
    except OSError:
        pass


def off():
    write_bl(lambda m: 0)


try:
    idx = STEPS.index(int(open(STATE).read()))
except Exception:
    idx = STEPS.index(50)
setp(STEPS[idx])
lit = True
last = time.monotonic()

E = evdev.ecodes
keys_devs, touch_devs = {}, {}
for path in evdev.list_devices():
    d = evdev.InputDevice(path)
    caps = d.capabilities()
    keys = caps.get(E.EV_KEY, [])
    if E.KEY_VOLUMEUP in keys or E.KEY_VOLUMEDOWN in keys:
        keys_devs[d.fd] = d
    elif E.BTN_TOUCH in keys or E.EV_ABS in caps:
        touch_devs[d.fd] = d
devs = {**keys_devs, **touch_devs}
print("tuslar:", [d.name for d in keys_devs.values()],
      "dokunmatik:", [d.name for d in touch_devs.values()], "kapanma:", IDLE, "sn", flush=True)

while True:
    timeout = None
    if lit and IDLE > 0:
        timeout = max(0.5, IDLE - (time.monotonic() - last))
    r, _, _ = select.select(devs, [], [], timeout)
    if not r:
        if lit and IDLE > 0 and time.monotonic() - last >= IDLE:
            off()
            lit = False
            print("ekran isigi kapandi", flush=True)
        continue
    for fd in r:
        try:
            events = list(devs[fd].read())
        except OSError:
            continue
        for e in events:
            if fd in touch_devs:
                if e.type in (E.EV_ABS, E.EV_KEY):
                    last = time.monotonic()
                    if not lit:
                        setp(STEPS[idx]); lit = True
                        print("dokunma: isik acildi", flush=True)
                continue
            if e.type != E.EV_KEY or e.value not in (1, 2):
                continue
            last = time.monotonic()
            if not lit:                      # ilk basis sadece uyandirir
                setp(STEPS[idx]); lit = True
                print("tus: isik acildi", flush=True)
                continue
            if e.code == E.KEY_VOLUMEUP and idx < len(STEPS) - 1:
                idx += 1
            elif e.code == E.KEY_VOLUMEDOWN and idx > 0:
                idx -= 1
            else:
                continue
            setp(STEPS[idx])
            print("parlaklik %", STEPS[idx], flush=True)
