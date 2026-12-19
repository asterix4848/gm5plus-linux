#!/usr/bin/env python3
"""
Telefon ekraninin (framebuffer /dev/fb0) goruntusunu PNG olarak kaydeder.
Kullanim:  sudo python3 ekran-goruntusu.py [cikti.png]
Gereken:   apk add py3-pillow
"""
import os
import re
import sys

from PIL import Image


def rd(p, default=""):
    try:
        return open(p).read().strip()
    except OSError:
        return default


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/ekran.png"
    base = "/sys/class/graphics/fb0"
    w, h = map(int, rd(base + "/virtual_size").split(","))
    bpp = int(rd(base + "/bits_per_pixel"))
    stride = int(rd(base + "/stride", "0") or 0) or w * bpp // 8
    m = re.search(r"(\d+)x(\d+)", rd(base + "/modes"))
    if m and int(m.group(2)) < h:            # cift tampon: sadece gorunen kisim
        h = int(m.group(2))
    with open("/dev/fb0", "rb") as f:
        data = f.read(stride * h)
    if bpp == 32:
        img = Image.frombuffer("RGB", (w, h), data, "raw", "BGRX", stride, 1)
    elif bpp == 16:
        img = Image.frombuffer("RGB", (w, h), data, "raw", "BGR;16", stride, 1)
    else:
        raise SystemExit(f"Desteklenmeyen renk derinligi: {bpp}")
    img.save(out)
    print("kaydedildi:", out, img.size)


if __name__ == "__main__":
    if os.geteuid() != 0:
        raise SystemExit("sudo ile calistir")
    main()
