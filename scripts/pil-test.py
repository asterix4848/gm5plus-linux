#!/usr/bin/env python3
"""
GM 5 Plus pil sagligi testi.

  python3 pil-test.py ir      ic direnc olcumu (kablo takili baslat, soyleyince cikar)
  python3 pil-test.py kapasite  sarj sirasinda giren mAh'i sayar (dusuk pilde baslat,
                              "Full" olana kadar acik kalsin; Ctrl+C ile durdurulabilir)

Kayit: ~/pil-test-TARIH.csv
"""
import sys
import time

B = "/sys/class/power_supply/qcom-battery/"


def rd(f, default=0):
    try:
        return int(open(B + f).read().strip())
    except (OSError, ValueError):
        try:
            return open(B + f).read().strip()
        except OSError:
            return default


def ornek(n=5, ara=0.4):
    v = i = 0
    for _ in range(n):
        v += rd("voltage_now")
        i += rd("current_now")
        time.sleep(ara)
    return v / n / 1e6, i / n / 1e3          # V, mA (+ = pile giris)


def ic_direnc():
    print("Kablo TAKILI olmali. Sarj olculuyor...")
    v1, i1 = ornek(10)
    print(f"  sarjda:    {v1:.3f} V  {i1:+.0f} mA")
    input("Simdi kabloyu CIKAR ve Enter'a bas: ")
    time.sleep(3)
    v2, i2 = ornek(10)
    print(f"  kablosuz:  {v2:.3f} V  {i2:+.0f} mA")
    di = (i1 - i2) / 1000
    if abs(di) < 0.2:
        print("Akim farki cok az, olcum guvenilir degil (kablo cikti mi?).")
        return
    r = (v1 - v2) / di * 1000
    print(f"\nIc direnc (pil + baglanti): ~{r:.0f} mOhm")
    if r < 150:
        yorum = "iyi (yeni pile yakin)"
    elif r < 250:
        yorum = "normal yaslanma, kullanilabilir"
    elif r < 400:
        yorum = "yorgun: yuk altinda gerilim cok dusuyor, kapasite azalmis olabilir"
    else:
        yorum = "kotu: degisim dusunulmeli"
    print("Yorum:", yorum)
    print("Kabloyu geri takmayi unutma.")


def kapasite():
    ad = time.strftime("pil-test-%Y%m%d-%H%M.csv")
    path = f"{__import__('os').path.expanduser('~')}/{ad}"
    f = open(path, "w")
    f.write("zaman,V,mA,yuzde,durum,toplam_mAh\n")
    mah, son = 0.0, time.time()
    bas_yuzde = rd("capacity")
    print(f"Basladi: %{bas_yuzde}. Kayit: {path}  (Ctrl+C ile dur)")
    try:
        while True:
            v, i = ornek(3, 0.3)
            now = time.time()
            if i > 0:
                mah += i * (now - son) / 3600
            son = now
            durum = rd("status")
            yuzde = rd("capacity")
            f.write(f"{time.strftime('%H:%M:%S')},{v:.3f},{i:.0f},{yuzde},{durum},{mah:.0f}\n")
            f.flush()
            print(f"\r{time.strftime('%H:%M:%S')}  {v:.3f} V  {i:+5.0f} mA  %{yuzde}  {durum:<12} giren {mah:5.0f} mAh",
                  end="", flush=True)
            if durum == "Full":
                break
            time.sleep(10)
    except KeyboardInterrupt:
        pass
    son_yuzde = rd("capacity")
    print(f"\n\nPile giren: {mah:.0f} mAh  (%{bas_yuzde} -> %{son_yuzde})")
    fark = son_yuzde - bas_yuzde
    if fark >= 30:
        tahmin = mah / (fark / 100)
        print(f"Tahmini tam kapasite: ~{tahmin:.0f} mAh  (etiket 5900 mAh, saglik ~%{tahmin / 59:.0f})")
        print("Not: yuzde gerilimden hesaplandigi icin tahmin +-%10 kadar sapabilir;")
        print("     en dogru sonuc %10'un altindan 'Full'e kadar tam bir sarjla alinir.")
    else:
        print("Kapasite tahmini icin en az %30'luk bir sarj gerekli.")


if __name__ == "__main__":
    {"ir": ic_direnc, "kapasite": kapasite}.get(sys.argv[1] if len(sys.argv) > 1 else "",
                                                lambda: print(__doc__))()
