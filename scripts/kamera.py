#!/usr/bin/env python3
"""
GM 5 Plus arka (Sony IMX258) ya da on (Samsung S5K3L2) kamera ile fotograf ceker.

Sensor ham 10 bit Bayer goruntu verir; telefonda kamera isleme yazilimi (ISP)
olmadigi icin pozlama, beyaz dengesi ve renk donusumu bu betikte yapilir.

Kullanim:   sudo python3 kamera.py [cikti.jpg] [--on] [--flas] [--tam] [--bayer=GRBG] [--dondur=0]
  --on      on kamera (S5K3L2, CSIPHY1); yoksa arka kamera
  --flas    arka flasi cekim sirasinda yakar
  --tam     13 MP (4208x3120); yoksa 2104x1560 (daha hizli)
  --bayer=  renkler tuhafsa Bayer sirasini zorla: BGGR RGGB GRBG GBRG
  --dondur= fotografi dondur (derece: 0 90 180 270)
Gereken:   apk add v4l-utils py3-numpy py3-pillow
"""
import os
import re
import subprocess
import sys
import time

import numpy as np
from PIL import Image

MEDIA = "/dev/media0"
FRONT = "--on" in sys.argv
if FRONT:
    SENSOR_NAME, PHY, CSID, ISPIF, RDI, VIDNAME = "s5k3l2", "msm_csiphy1", "msm_csid1", "msm_ispif1", "msm_vfe0_rdi1", "msm_vfe0_video1"
else:
    SENSOR_NAME, PHY, CSID, ISPIF, RDI, VIDNAME = "imx258", "msm_csiphy0", "msm_csid0", "msm_ispif0", "msm_vfe0_rdi0", "msm_vfe0_video0"
SENSOR = None                   # media-ctl'den bulunur, ornek '"imx258 3-001a"'
VIDEO = None
FLASH = ["/sys/class/leds/white:flash_1", "/sys/class/leds/white:flash_2"]


def sh(cmd, check=True):
    r = subprocess.run(cmd, shell=True, capture_output=True, text=True)
    if check and r.returncode != 0:
        raise SystemExit(f"Komut basarisiz:\n  {cmd}\n{r.stderr.strip()}")
    return r.stdout


def find_sensor_subdev():
    global SENSOR, VIDEO
    out = sh(f"media-ctl -d {MEDIA} -p")
    m = re.search(r'entity \d+: (' + SENSOR_NAME + r'[^\n(]*?) \([^\n]*\n[^\n]*\n\s*device node name (\S+)', out)
    if not m:
        raise SystemExit(f"{SENSOR_NAME} sensoru bulunamadi (media-ctl -p ciktisinda yok).\n"
                         f"Kontrol: sudo dmesg | grep -i {SENSOR_NAME}")
    SENSOR = '"' + m.group(1).strip() + '"'
    VIDEO = sh(f"media-ctl -d {MEDIA} -e {VIDNAME}").strip() or "/dev/video0"
    return m.group(2)


def setup_pipeline(w, h):
    code = "SBGGR10_1X10"
    sh(f"media-ctl -d {MEDIA} -r")
    sh(f"media-ctl -d {MEDIA} -l '\"{PHY}\":1->\"{CSID}\":0[1],"
       f"\"{CSID}\":1->\"{ISPIF}\":0[1],\"{ISPIF}\":1->\"{RDI}\":0[1]'")
    # sensor bicimini ayarla; surucu cevirme ayarina gore Bayer sirasini degistirebilir
    sh(f"media-ctl -d {MEDIA} -V '{SENSOR}:0[fmt:{code}/{w}x{h} field:none]'")
    out = sh(f"media-ctl -d {MEDIA} --get-v4l2 '{SENSOR}:0'")
    m = re.search(r"fmt:(\w+)/(\d+)x(\d+)", out)
    code, w, h = m.group(1), int(m.group(2)), int(m.group(3))
    for ent in (f'"{PHY}":0', f'"{CSID}":0', f'"{ISPIF}":0', f'"{RDI}":0'):
        sh(f"media-ctl -d {MEDIA} -V '{ent}[fmt:{code}/{w}x{h} field:none]'")
    order = code[1:5]                      # BGGR / RGGB / GRBG / GBRG
    for a in sys.argv:
        if a.startswith("--bayer="):
            order = a.split("=", 1)[1].upper()
    fourcc = {"BGGR": "pBAA", "RGGB": "pRAA", "GRBG": "pgAA", "GBRG": "pGAA"}[order]
    sh(f"v4l2-ctl -d {VIDEO} --set-fmt-video=width={w},height={h},pixelformat={fourcc}")
    fmt = sh(f"v4l2-ctl -d {VIDEO} --get-fmt-video")
    bpl = int(re.search(r"Bytes per Line\s*:\s*(\d+)", fmt).group(1))
    return w, h, order, bpl


def ctrl_ranges(subdev):
    out = sh(f"v4l2-ctl -d {subdev} -l", check=False)
    rng = {}
    for line in out.splitlines():
        m = re.match(r"\s*(\w+) .*min=(-?\d+) max=(-?\d+).*value=(-?\d+)", line)
        if m:
            rng[m.group(1)] = (int(m.group(2)), int(m.group(3)), int(m.group(4)))
    return rng


def capture(w, h, bpl, skip=4):
    path = f"/tmp/{SENSOR_NAME}.raw"
    sh(f"v4l2-ctl -d {VIDEO} --stream-mmap --stream-skip={skip} --stream-count=1 --stream-to={path}")
    data = np.fromfile(path, dtype=np.uint8)
    need = bpl * h
    if data.size < need:
        raise SystemExit(f"Eksik kare: {data.size} bayt, beklenen {need}")
    return unpack10(data[:need].reshape(h, bpl), w)


def unpack10(rows, w):
    """MIPI CSI-2 paketli 10 bit: her 5 baytta 4 piksel (4 ust bayt + 1 alt bitler)."""
    n = w * 5 // 4
    b = rows[:, :n].reshape(rows.shape[0], -1, 5).astype(np.uint16)
    out = np.empty((rows.shape[0], b.shape[1] * 4), dtype=np.uint16)
    lo = b[:, :, 4]
    for i in range(4):
        out[:, i::4] = (b[:, :, i] << 2) | ((lo >> (2 * i)) & 3)
    return out[:, :w]


def demosaic_half(raw, order):
    """2x2 bloklardan yarim cozunurlukte RGB (hizli ve temiz)."""
    raw = raw.astype(np.float32) - 64.0          # siyah seviye (10 bit)
    raw = np.clip(raw, 0, None) / (1023.0 - 64.0)
    p = {(0, 0): raw[0::2, 0::2], (0, 1): raw[0::2, 1::2], (1, 0): raw[1::2, 0::2], (1, 1): raw[1::2, 1::2]}
    pos = {"BGGR": ("B", "G", "G", "R"), "RGGB": ("R", "G", "G", "B"),
           "GRBG": ("G", "R", "B", "G"), "GBRG": ("G", "B", "R", "G")}[order]
    ch = {"R": [], "G": [], "B": []}
    for c, k in zip(pos, [(0, 0), (0, 1), (1, 0), (1, 1)]):
        ch[c].append(p[k])
    r, g, b = ch["R"][0], (ch["G"][0] + ch["G"][1]) / 2, ch["B"][0]
    return np.dstack([r, g, b])


def develop(rgb):
    # gri dunya beyaz dengesi
    means = rgb.reshape(-1, 3).mean(0) + 1e-6
    rgb = rgb * (means[1] / means)
    # parlak noktalara gore normalize, gamma
    hi = np.percentile(rgb, 99.5)
    rgb = np.clip(rgb / max(hi, 1e-6), 0, 1) ** (1 / 2.2)
    return Image.fromarray((rgb * 255).astype(np.uint8))


def mean_level(raw):
    s = raw[::8, ::8].astype(np.float32)
    return float(np.clip(s - 64, 0, None).mean() / (1023 - 64))


def flash(on):
    for f in FLASH:
        try:
            if on:
                mx = open(f + "/max_brightness").read().strip()
                open(f + "/brightness", "w").write(mx)
            else:
                open(f + "/brightness", "w").write("0")
        except OSError:
            pass


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out = args[0] if args else "/tmp/foto.jpg"
    use_flash = "--flas" in sys.argv and not FRONT
    rot = 0
    for a in sys.argv:
        if a.startswith("--dondur="):
            rot = int(a.split("=", 1)[1])
    full = "--tam" in sys.argv
    w, h = (4208, 3120) if full else (2104, 1560)

    sub = find_sensor_subdev()
    w, h, order, bpl = setup_pipeline(w, h)
    print(f"sensor {sub}  {w}x{h} {order}  satir {bpl} bayt", flush=True)
    rng = ctrl_ranges(sub)
    print("kontroller:", {k: v for k, v in rng.items() if k in
          ("exposure", "analogue_gain", "digital_gain", "vertical_blanking", "horizontal_blanking")}, flush=True)
    # uzun pozlama icin kare suresini uzat (pozlama kare suresinden uzun olamaz)
    if "vertical_blanking" in rng:
        vb_max = rng["vertical_blanking"][1]
        sh(f"v4l2-ctl -d {sub} --set-ctrl vertical_blanking={min(vb_max, 4000)}", check=False)
        rng = ctrl_ranges(sub)
    exp_min, exp_max, exp = rng.get("exposure", (4, 3000, 1000))
    gain_min, gain_max, gain = rng.get("analogue_gain", (0, 480, 0))

    if use_flash:
        flash(True)
        time.sleep(0.2)
    try:
        # basit otomatik pozlama: ortalama parlaklik ~%18 olana kadar
        exp, gain = min(exp_max, max(exp_min, 1200)), gain_min
        raw = None
        for i in range(6):
            r = subprocess.run(f"v4l2-ctl -d {sub} --set-ctrl exposure={exp} --set-ctrl analogue_gain={gain}",
                               shell=True, capture_output=True, text=True)
            if r.returncode:
                print("  uyari:", r.stderr.strip(), flush=True)
            real = sh(f"v4l2-ctl -d {sub} --get-ctrl exposure --get-ctrl analogue_gain", check=False).split()
            raw = capture(w, h, bpl, skip=3 if i else 5)
            lvl = mean_level(raw)
            print(f"  deneme {i + 1}: istenen pozlama={exp} kazanc={gain} | sensorde: {' '.join(real)} | "
                  f"ham min/ort/max={raw.min()}/{raw.mean():.0f}/{raw.max()} parlaklik=%{lvl * 100:.1f}", flush=True)
            if 0.12 < lvl < 0.30:
                break
            factor = 0.18 / max(lvl, 0.003)
            new_exp = int(exp * factor)
            if new_exp > exp_max:          # pozlama yetmezse kazanci artir
                gain = min(gain_max, int(max(gain, 16) * new_exp / exp_max))
                new_exp = exp_max
            elif new_exp < exp_min:
                new_exp, gain = exp_min, gain_min
            exp = max(exp_min, new_exp)
    finally:
        if use_flash:
            flash(False)

    img = develop(demosaic_half(raw, order))
    if rot:
        img = img.rotate(-rot, expand=True)
    img.save(out, quality=90)
    print("kaydedildi:", out, img.size)


if __name__ == "__main__":
    if os.geteuid() != 0:
        raise SystemExit("sudo ile calistir")
    main()
