#!/usr/bin/env python3
"""
GM 5 Plus sensorlerini (qcom-smgr: ivmeolcer, jiroskop, pusula, yakinlik) okur.
Bu sensorler degerleri sysfs'te degil, IIO tamponu (/dev/iio:deviceN) uzerinden verir.
Kullanim:  sudo python3 sensor-oku.py [saniye]
"""
import glob, os, re, select, struct, sys, time

SURE = float(sys.argv[1]) if len(sys.argv) > 1 else 3

def rd(p, d=""):
    try:
        return open(p).read().strip()
    except OSError:
        return d

def wr(p, v):
    try:
        open(p, "w").write(str(v)); return True
    except OSError:
        return False

def kanallar(dev):
    out = []
    for en in glob.glob(f"{dev}/scan_elements/*_en"):
        ad = os.path.basename(en)[:-3]
        typ = rd(f"{dev}/scan_elements/{ad}_type")
        idx = int(rd(f"{dev}/scan_elements/{ad}_index", "0"))
        m = re.match(r"(le|be):([su])(\d+)/(\d+)(?:X\d+)?>>(\d+)", typ)
        if not m:
            continue
        e, sg, bits, store, shift = m.groups()
        out.append((idx, ad, en, e, sg, int(bits), int(store), int(shift)))
    return sorted(out)

for dev in sorted(glob.glob("/sys/bus/iio/devices/iio:device*")):
    ad = rd(f"{dev}/name")
    if not ad.startswith("qcom-smgr"):
        continue
    ks = kanallar(dev)
    print(f"\n== {ad}  ({os.path.basename(dev)})")
    if not ks:
        print("   tampon kanali yok:", " ".join(os.listdir(dev)))
        continue
    wr(f"{dev}/buffer/enable", 0)
    for k in ks:
        wr(k[2], 1)
    wr(f"{dev}/buffer/length", 64)
    olcek = rd(glob.glob(f"{dev}/in_*_scale")[0]) if glob.glob(f"{dev}/in_*_scale") else ""
    if not wr(f"{dev}/buffer/enable", 1):
        print("   tampon acilamadi"); continue
    # kayit duzeni (hizalama ile)
    off, duzen = 0, []
    for idx, kad, en, e, sg, bits, store, shift in ks:
        b = store // 8
        off = (off + b - 1) // b * b
        duzen.append((kad, off, e, sg, bits, b, shift)); off += b
    boy = (off + 7) // 8 * 8 if any(d[5] == 8 for d in duzen) else off
    fd = os.open(f"/dev/{os.path.basename(dev)}", os.O_RDONLY | os.O_NONBLOCK)
    son, sayi, bas = None, 0, time.time()
    while time.time() - bas < SURE:
        r, _, _ = select.select([fd], [], [], 0.5)
        if not r:
            continue
        try:
            veri = os.read(fd, boy * 32)
        except BlockingIOError:
            continue
        for i in range(0, len(veri) - boy + 1, boy):
            rec = veri[i:i + boy]; deg = {}
            for kad, o, e, sg, bits, b, shift in duzen:
                f = {1: "b", 2: "h", 4: "i", 8: "q"}[b]
                f = f if sg == "s" else f.upper()
                v = struct.unpack(("<" if e == "le" else ">") + f, rec[o:o + b])[0] >> shift
                deg[kad] = v
            son = deg; sayi += 1
    os.close(fd)
    wr(f"{dev}/buffer/enable", 0)
    if son is None:
        print(f"   {SURE:.0f} sn icinde veri gelmedi")
    else:
        goster = {k: v for k, v in son.items() if "timestamp" not in k}
        print(f"   {sayi} olcum, son deger: {goster}" + (f"  (olcek {olcek})" if olcek else ""))
