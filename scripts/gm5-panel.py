#!/usr/bin/env python3
"""
GM 5 Plus durum paneli: telefonun ekranina (framebuffer) dogrudan cizer.
Pil grafigi, sarj, islemci, sicaklik, bellek, disk, Wi-Fi ve Mirag durumu.

Calistirma:  sudo python3 gm5-panel.py            (ekrana ciz)
Onizleme:    python3 gm5-panel.py --preview a.png  (bir kare PNG olarak)
Gereken:     apk add py3-pillow font-dejavu
"""
import glob
import json
import os
import re
import socket
import subprocess
import sys
import time
import urllib.request
from collections import deque

from PIL import Image, ImageDraw, ImageFont

INTERVAL = 3.0                 # ekran yenileme (sn)
HIST_EVERY = 60                # pil gecmisine kayit araligi (sn)
HIST_LEN = 6 * 60              # 6 saatlik pil gecmisi (dakikalik)
STATE = "/var/lib/gm5-panel/history.json"
BAT = "/sys/class/power_supply/qcom-battery"
USB = "/sys/class/power_supply/qcom-smbchg-usb"
WIFI = "wlan0"
MIRAG = "http://127.0.0.1:8080/api/info"

# renkler (koyu tema, Mirag paleti)
BG = (13, 15, 26)
CARD = (24, 27, 43)
TEXT = (241, 242, 248)
DIM = (150, 156, 190)
VIOLET = (142, 92, 255)
PINK = (255, 79, 163)
GREEN = (34, 197, 94)
ORANGE = (255, 138, 0)
RED = (229, 57, 80)
BLUE = (20, 168, 230)


# ======================================================================= okuma
def rd(path, default=None):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return default


def rd_int(path, default=None):
    v = rd(path)
    try:
        return int(v)
    except (TypeError, ValueError):
        return default


class Cpu:
    def __init__(self):
        self.prev = None
        self.hist = deque(maxlen=60)

    def usage(self):
        line = rd("/proc/stat", "cpu 0 0 0 0").splitlines()[0].split()[1:]
        v = list(map(int, line))
        idle, total = v[3] + (v[4] if len(v) > 4 else 0), sum(v)
        pct = 0.0
        if self.prev:
            dt, di = total - self.prev[0], idle - self.prev[1]
            pct = 100.0 * (1 - di / dt) if dt > 0 else 0.0
        self.prev = (total, idle)
        self.hist.append(pct)
        return pct


def cpu_freqs():
    out = []
    for p in sorted(glob.glob("/sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq")):
        f = rd_int(p)
        if f:
            out.append(f // 1000)
    return out


def temperature():
    best = None
    for z in glob.glob("/sys/class/thermal/thermal_zone*"):
        t = rd_int(z + "/temp")
        typ = rd(z + "/type", "")
        if t is None or t <= 0:
            continue
        if "cpu" in typ or "tsens" in typ or best is None:
            best = max(best or 0, t)
    return best / 1000 if best else None


def meminfo():
    m = {}
    for line in (rd("/proc/meminfo", "") or "").splitlines():
        k, _, v = line.partition(":")
        m[k] = int(v.split()[0]) if v.split() else 0
    total = m.get("MemTotal", 0)
    avail = m.get("MemAvailable", 0)
    return total, total - avail


def disk():
    try:
        s = os.statvfs("/")
        total = s.f_blocks * s.f_frsize
        free = s.f_bavail * s.f_frsize
        return total, total - free
    except OSError:
        return 0, 0


def wifi_info():
    info = {"ip": None, "ssid": None, "dbm": None, "rx": 0, "tx": 0}
    try:
        out = subprocess.run(["ip", "-o", "-4", "addr", "show", WIFI], capture_output=True, text=True, timeout=2).stdout
        m = re.search(r"inet (\d+\.\d+\.\d+\.\d+)", out)
        info["ip"] = m.group(1) if m else None
    except Exception:
        pass
    for line in (rd("/proc/net/wireless", "") or "").splitlines()[2:]:
        if line.strip().startswith(WIFI):
            parts = line.split()
            try:
                info["dbm"] = int(float(parts[3].rstrip(".")))
            except (IndexError, ValueError):
                pass
    try:
        out = subprocess.run(["iw", "dev", WIFI, "link"], capture_output=True, text=True, timeout=2).stdout
        m = re.search(r"SSID: (.+)", out)
        info["ssid"] = m.group(1).strip() if m else None
    except Exception:
        pass
    if info["ssid"] is None:
        try:
            out = subprocess.run(["nmcli", "-t", "-f", "active,ssid", "dev", "wifi"],
                                 capture_output=True, text=True, timeout=3).stdout
            for line in out.splitlines():
                if line.startswith("yes:"):
                    info["ssid"] = line[4:]
        except Exception:
            pass
    info["rx"] = rd_int(f"/sys/class/net/{WIFI}/statistics/rx_bytes", 0)
    info["tx"] = rd_int(f"/sys/class/net/{WIFI}/statistics/tx_bytes", 0)
    return info


def internet_ok():
    try:
        socket.create_connection(("1.1.1.1", 53), timeout=1.5).close()
        return True
    except OSError:
        return False


def mirag_info():
    try:
        with urllib.request.urlopen(MIRAG, timeout=1.5) as r:
            return json.loads(r.read())
    except Exception:
        return None


def uptime():
    s = int(float((rd("/proc/uptime", "0") or "0").split()[0]))
    d, s = divmod(s, 86400)
    h, s = divmod(s, 3600)
    m = s // 60
    return (f"{d}g " if d else "") + f"{h}sa {m}dk"


def backlight_on():
    vals = [rd_int(p) for p in glob.glob("/sys/class/backlight/*/brightness")]
    return not vals or any(v for v in vals if v)


# ======================================================================= ekran
class Framebuffer:
    def __init__(self, dev="/dev/fb0"):
        name = os.path.basename(dev)
        base = f"/sys/class/graphics/{name}"
        self.w, self.h = map(int, rd(base + "/virtual_size").split(","))
        self.bpp = int(rd(base + "/bits_per_pixel"))
        self.stride = rd_int(base + "/stride") or self.w * self.bpp // 8
        self.dev = dev
        # bazi panellerde virtual_size iki kat yuksek (cift tampon)
        vis = rd(base + "/modes", "")
        m = re.search(r"(\d+)x(\d+)", vis or "")
        if m and int(m.group(2)) < self.h:
            self.h = int(m.group(2))

    def show(self, img):
        if self.bpp == 32:
            raw = img.convert("RGB").tobytes("raw", "BGRX")
            bpl = self.w * 4
        elif self.bpp == 16:
            raw = img.convert("RGB").tobytes("raw", "BGR;16")
            bpl = self.w * 2
        else:
            raise SystemExit(f"Desteklenmeyen renk derinligi: {self.bpp}")
        if self.stride != bpl:
            pad = b"\0" * (self.stride - bpl)
            raw = b"".join(raw[i:i + bpl] + pad for i in range(0, len(raw), bpl))
        with open(self.dev, "r+b") as f:
            f.write(raw)


def font(size, bold=False):
    names = ["DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"]
    for d in ("/usr/share/fonts/dejavu", "/usr/share/fonts/truetype/dejavu", "/usr/share/fonts/TTF"):
        for n in names:
            p = os.path.join(d, n)
            if os.path.exists(p):
                return ImageFont.truetype(p, size)
    return ImageFont.load_default(size)


class Panel:
    def __init__(self, w, h):
        self.W, self.H = w, h
        u = w / 1080
        self.u = u
        self.f_big = font(int(110 * u), True)
        self.f_title = font(int(44 * u), True)
        self.f_txt = font(int(38 * u))
        self.f_small = font(int(30 * u))
        self.f_val = font(int(56 * u), True)

    def card(self, d, x, y, w, h, title):
        r = int(28 * self.u)
        d.rounded_rectangle((x, y, x + w, y + h), r, fill=CARD)
        d.text((x + int(32 * self.u), y + int(24 * self.u)), title, font=self.f_small, fill=DIM)

    def bar(self, d, x, y, w, h, frac, color):
        r = h // 2
        d.rounded_rectangle((x, y, x + w, y + h), r, fill=(40, 44, 68))
        if frac > 0:
            d.rounded_rectangle((x, y, x + max(h, int(w * min(1, frac))), y + h), r, fill=color)

    def battery_icon(self, d, x, y, w, h, pct, color, charging):
        """Yatay pil simgesi: icindeki dolgu yuzdeye gore uzar, rengi seviyeye gore degisir."""
        u = self.u
        lw = max(3, int(7 * u))                       # cerceve kalinligi
        cap_w, cap_h = int(16 * u), int(h * 0.42)    # artı kutup
        r = int(16 * u)
        d.rounded_rectangle((x, y, x + w, y + h), r, outline=TEXT, width=lw)
        d.rounded_rectangle((x + w, y + (h - cap_h) // 2, x + w + cap_w, y + (h + cap_h) // 2),
                            int(6 * u), fill=TEXT)
        pad = lw + int(6 * u)
        inner_w = w - 2 * pad
        frac = 0 if pct is None else max(0, min(100, pct)) / 100
        if frac > 0:
            d.rounded_rectangle((x + pad, y + pad, x + pad + max(int(10 * u), int(inner_w * frac)), y + h - pad),
                                int(8 * u), fill=color)
        if charging:                                   # simsek isareti
            cx, cy = x + w // 2, y + h // 2
            s_ = h * 0.38
            bolt = [(cx + s_ * 0.15, cy - s_), (cx - s_ * 0.45, cy + s_ * 0.12), (cx - s_ * 0.02, cy + s_ * 0.12),
                    (cx - s_ * 0.15, cy + s_), (cx + s_ * 0.45, cy - s_ * 0.12), (cx + s_ * 0.02, cy - s_ * 0.12)]
            d.polygon(bolt, fill=TEXT, outline=BG)

    def graph(self, d, x, y, w, h, values, vmin, vmax, color, fill=True):
        d.rectangle((x, y, x + w, y + h), fill=(19, 21, 35))
        for i in range(1, 4):   # izgara
            gy = y + h * i // 4
            d.line((x, gy, x + w, gy), fill=(36, 40, 62), width=1)
        vals = [v for v in values if v is not None]
        if len(vals) < 2:
            d.text((x + 12, y + h // 2 - 16), "veri toplaniyor...", font=self.f_small, fill=DIM)
            return
        n = len(values)
        pts = []
        for i, v in enumerate(values):
            if v is None:
                continue
            px = x + int(w * i / max(1, n - 1))
            py = y + h - int(h * (min(vmax, max(vmin, v)) - vmin) / (vmax - vmin))
            pts.append((px, py))
        if fill and len(pts) > 1:
            dim = tuple(int(c * 0.35) for c in color)
            d.polygon(pts + [(pts[-1][0], y + h), (pts[0][0], y + h)], fill=dim)
        d.line(pts, fill=color, width=max(3, int(5 * self.u)), joint="curve")

    def draw(self, s):
        img = Image.new("RGB", (self.W, self.H), BG)
        d = ImageDraw.Draw(img)
        u, W = self.u, self.W
        m = int(36 * u)                     # kenar boslugu
        cw = W - 2 * m
        y = m + int(20 * u)

        # ust baslik: saat ve tarih
        clock = time.strftime("%H:%M")
        d.text((m, y), clock, font=self.f_big, fill=TEXT)
        tx = m + int(d.textlength(clock, font=self.f_big)) + int(36 * u)
        d.text((tx, y + int(18 * u)), "GM 5 Plus", font=self.f_title, fill=VIOLET)
        d.text((tx, y + int(72 * u)), time.strftime("%d.%m.%Y") + "  ·  acik " + s["uptime"],
               font=self.f_small, fill=DIM)
        y += int(160 * u)

        # ---------------------------------------------------------- pil
        ch = int(500 * u)
        self.card(d, m, y, cw, ch, "PIL")
        cap = s["cap"]
        col = GREEN if cap is not None and cap >= 50 else ORANGE if cap is not None and cap >= 20 else RED
        ua = s["cur"]
        charging = s["usb"] and ua is not None and ua > 30000
        if charging:
            state, scol = "sarj oluyor", GREEN
        elif s["usb"] and ua is not None and ua >= -30000:
            state, scol = "kablo takili, dengede", ORANGE      # gelen = harcanan
        elif s["usb"]:
            state, scol = "kablo yetmiyor", RED                # tuketim sarjdan fazla
        else:
            state, scol = "pilden calisiyor", DIM
        # pil simgesi ve yaninda yuzde
        bx, by, bw, bh = m + int(32 * u), y + int(80 * u), int(230 * u), int(110 * u)
        self.battery_icon(d, bx, by, bw, bh, cap, col, charging)
        pct_txt = f"%{cap}" if cap is not None else "%?"
        d.text((bx + bw + int(36 * u), by + bh // 2), pct_txt, font=self.f_val, fill=col, anchor="lm")
        x2 = m + int(470 * u)
        d.text((x2, y + int(78 * u)), state, font=self.f_title, fill=scol)
        info = []
        if s["volt"] is not None:
            info.append(f"{s['volt']:.2f} V")
        if ua is not None:
            info.append(f"{ua / 1000:+.0f} mA")
        if s["btemp"] is not None:
            info.append(f"{s['btemp']:.0f}°C")
        d.text((x2, y + int(136 * u)), "   ".join(info), font=self.f_txt, fill=TEXT)
        if s["usb"]:
            d.text((x2, y + int(186 * u)), f"USB giris sinir: {s['ilim'] / 1000:.0f} mA" if s["ilim"] else "USB bagli",
                   font=self.f_small, fill=DIM)
        gx, gy, gw, gh = m + int(32 * u), y + int(250 * u), cw - int(64 * u), int(200 * u)
        self.graph(d, gx, gy, gw, gh, list(s["bhist"]), 0, 100, col)
        d.text((gx, gy + gh + int(4 * u)), "son 6 saat", font=self.f_small, fill=DIM)
        d.text((gx + gw - int(70 * u), gy - int(36 * u)), "%100", font=self.f_small, fill=DIM)
        y += ch + m // 2

        # ---------------------------------------------------------- islemci
        ch = int(350 * u)
        self.card(d, m, y, cw, ch, "ISLEMCI")
        cpu = s["cpu"]
        ccol = GREEN if cpu < 50 else ORANGE if cpu < 85 else RED
        d.text((m + int(32 * u), y + int(66 * u)), f"%{cpu:.0f}", font=self.f_val, fill=ccol)
        t = s["temp"]
        if t is not None:
            tcol = GREEN if t < 55 else ORANGE if t < 70 else RED
            d.text((m + int(260 * u), y + int(66 * u)), f"{t:.0f}°C", font=self.f_val, fill=tcol)
        fr = s["freqs"]
        if fr:
            d.text((m + int(500 * u), y + int(80 * u)),
                   f"{min(fr)}–{max(fr)} MHz  ·  {len(fr)} cekirdek", font=self.f_small, fill=DIM)
        self.graph(d, m + int(32 * u), y + int(160 * u), cw - int(64 * u), int(160 * u),
                   list(s["chist"]), 0, 100, BLUE)
        y += ch + m // 2

        # ---------------------------------------------------------- bellek & disk
        ch = int(290 * u)
        self.card(d, m, y, cw, ch, "BELLEK VE DEPOLAMA")
        mt, mu = s["mem"]
        dt, du = s["disk"]
        bx, bw = m + int(300 * u), cw - int(330 * u)
        d.text((m + int(32 * u), y + int(80 * u)), "RAM", font=self.f_txt, fill=TEXT)
        self.bar(d, bx, y + int(90 * u), bw, int(30 * u), mu / mt if mt else 0, VIOLET)
        d.text((bx, y + int(126 * u)), f"{mu / 1048576:.1f} / {mt / 1048576:.1f} GB", font=self.f_small, fill=DIM)
        d.text((m + int(32 * u), y + int(170 * u)), "Disk", font=self.f_txt, fill=TEXT)
        self.bar(d, bx, y + int(180 * u), bw, int(30 * u), du / dt if dt else 0, PINK)
        d.text((bx, y + int(216 * u)), f"{du / 1e9:.1f} / {dt / 1e9:.0f} GB", font=self.f_small, fill=DIM)
        y += ch + m // 2

        # ---------------------------------------------------------- ag
        ch = int(260 * u)
        self.card(d, m, y, cw, ch, "AG")
        w = s["wifi"]
        dbm = w["dbm"]
        if w["ip"]:
            bars = 4 if dbm is None or dbm > -55 else 3 if dbm > -65 else 2 if dbm > -75 else 1
            bx0 = m + int(32 * u)
            for i in range(4):
                bh = int((20 + 18 * i) * u)
                d.rounded_rectangle((bx0 + i * int(26 * u), y + int(140 * u) - bh,
                                     bx0 + i * int(26 * u) + int(18 * u), y + int(140 * u)), 4,
                                    fill=GREEN if i < bars else (50, 54, 80))
            d.text((m + int(160 * u), y + int(66 * u)), w["ssid"] or "Wi-Fi", font=self.f_title, fill=TEXT)
            d.text((m + int(160 * u), y + int(120 * u)),
                   f"{w['ip']}" + (f"   ·   {dbm} dBm" if dbm is not None else ""), font=self.f_txt, fill=DIM)
        else:
            d.text((m + int(32 * u), y + int(80 * u)), "Wi-Fi bagli degil", font=self.f_title, fill=RED)
        net = "internet var" if s["inet"] else "internet yok"
        d.text((m + int(32 * u), y + int(185 * u)), net, font=self.f_txt, fill=GREEN if s["inet"] else RED)
        d.text((m + int(330 * u), y + int(190 * u)),
               f"↓ {s['rx_rate'] / 1024:.0f} KB/s    ↑ {s['tx_rate'] / 1024:.0f} KB/s", font=self.f_small, fill=DIM)
        y += ch + m // 2

        # ---------------------------------------------------------- mirag
        ch = int(150 * u)
        if y + ch < self.H - m:
            self.card(d, m, y, cw, ch, "MIRAG SUNUCUSU")
            mi = s["mirag"]
            if mi:
                d.ellipse((m + int(32 * u), y + int(86 * u), m + int(58 * u), y + int(112 * u)), fill=GREEN)
                d.text((m + int(76 * u), y + int(76 * u)), f"calisiyor  ·  surum {mi.get('version', '?')}",
                       font=self.f_txt, fill=TEXT)
            else:
                d.ellipse((m + int(32 * u), y + int(86 * u), m + int(58 * u), y + int(112 * u)), fill=RED)
                d.text((m + int(76 * u), y + int(76 * u)), "yanit vermiyor", font=self.f_txt, fill=RED)
        return img


# ======================================================================= dongu
def load_hist():
    try:
        with open(STATE) as f:
            data = json.load(f)
        return deque(data.get("bat", []), maxlen=HIST_LEN)
    except (OSError, ValueError):
        return deque(maxlen=HIST_LEN)


def save_hist(h):
    try:
        os.makedirs(os.path.dirname(STATE), exist_ok=True)
        with open(STATE + ".tmp", "w") as f:
            json.dump({"bat": list(h)}, f)
        os.replace(STATE + ".tmp", STATE)
    except OSError:
        pass


def main():
    preview = None
    if len(sys.argv) >= 3 and sys.argv[1] == "--preview":
        preview = sys.argv[2]

    if preview:
        fb, W, H = None, 1080, 1920
    else:
        fb = Framebuffer()
        W, H = fb.w, fb.h
        # konsol imlecini ve cekirdek mesajlarini ekrandan uzak tut
        try:
            open("/sys/class/graphics/fbcon/cursor_blink", "w").write("0")
        except OSError:
            pass
        subprocess.run(["dmesg", "-n", "1"], capture_output=True)
    panel = Panel(W, H)
    cpu = Cpu()
    bhist = load_hist()
    last_hist = 0.0
    last_net = (time.monotonic(), None, None)
    slow = {"inet": False, "mirag": None, "wifi": wifi_info(), "t": 0.0}
    cpu.usage()
    time.sleep(0.5 if preview else 0)

    while True:
        now = time.monotonic()
        if now - slow["t"] > 10:        # yavas olanlar 10 sn'de bir
            slow.update(inet=internet_ok(), mirag=mirag_info(), wifi=wifi_info(), t=now)
        w = slow["wifi"]
        rx = rd_int(f"/sys/class/net/{WIFI}/statistics/rx_bytes", 0)
        tx = rd_int(f"/sys/class/net/{WIFI}/statistics/tx_bytes", 0)
        t0, rx0, tx0 = last_net
        dt = max(0.1, now - t0)
        rx_rate = (rx - rx0) / dt if rx0 is not None else 0
        tx_rate = (tx - tx0) / dt if tx0 is not None else 0
        last_net = (now, rx, tx)

        cap = rd_int(BAT + "/capacity")
        if time.time() - last_hist >= HIST_EVERY and cap is not None:
            bhist.append(cap)
            last_hist = time.time()
            save_hist(bhist)

        volt = rd_int(BAT + "/voltage_now")
        bt = rd_int(BAT + "/temp")
        s = {
            "uptime": uptime(),
            "cap": cap,
            "volt": volt / 1e6 if volt else None,
            "cur": rd_int(BAT + "/current_now"),
            "btemp": bt / 10 if bt is not None else None,
            "usb": rd_int(USB + "/online", 0) == 1,
            "ilim": rd_int(USB + "/input_current_limit"),
            "bhist": bhist,
            "cpu": cpu.usage(),
            "chist": cpu.hist,
            "temp": temperature(),
            "freqs": cpu_freqs(),
            "mem": meminfo(),
            "disk": disk(),
            "wifi": w,
            "inet": slow["inet"],
            "mirag": slow["mirag"],
            "rx_rate": rx_rate,
            "tx_rate": tx_rate,
        }
        if preview:
            panel.draw(s).save(preview)
            print("onizleme kaydedildi:", preview)
            return
        if backlight_on():                # isik kapaliyken cizmeye gerek yok
            fb.show(panel.draw(s))
        time.sleep(INTERVAL)


if __name__ == "__main__":
    main()
