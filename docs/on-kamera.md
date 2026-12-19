# Ön kamera: Samsung S5K3L2 sürücüsü

GM 5 Plus'ın ön kamerası Samsung **S5K3L2** (13 MP, 4208×3120). Mainline çekirdekte bu sensör
için sürücü yok. [`kernel/0002-gm5plus-on-kamera-s5k3l2.patch`](../kernel/0002-gm5plus-on-kamera-s5k3l2.patch)
yeni bir `s5k3l2` V4L2 sürücüsü ve gerekli DTS eklerini getiriyor.

> ✅ **Durum (19 Aralık 2026):** Linux 7.3.8'de çalışıyor. `S5K3L2 found, chip id 0x30c2`;
> 2104×1560 RAW10 akış, otomatik pozlama ile %18 parlaklıkta fotoğraf alındı.
> İlk denemede MCLK1 19,2 MHz geliyordu; sürücü ve DTS artık 24 MHz'e ayarlıyor.

## Bilgiler nereden geldi

| Kaynak | Çıkan bilgi |
|---|---|
| Android DTS (`qcom,camera@1`) | CCI1, CSIPHY1/CSID1, MCLK1 = gpio27 (24 MHz), reset = gpio40, AVDD = gpio133 (arka kamerayla ortak), vdig = L23 (1,2 V), vio = L6 (1,8 V), montaj açısı 270° |
| `libmmcamera_s5k3l2_olqba28.so` | I2C adresi 0x20 (7 bit: 0x10), kimlik yazmacı 0x0000 = **0x30C2**, açılış tabloları, 3 çözünürlük tablosu |

Kütüphanedeki yazmaç tabloları `{u16 adres, u16 veri, u32 gecikme}` dizileri halinde. Samsung'un
dolaylı yazma yöntemi kullanılıyor: `0x6028` sayfa, `0x602A` adres, `0x6F12` veri.
[`tools/s5k3l2-tablolari.py`](../tools/s5k3l2-tablolari.py) bu tabloları çekirdek başlık
dosyasına dönüştürüyor. Vendor `.so` dosyası telif nedeniyle bu depoda yok.

## Modlar (vendor tablolarından)

| Mod | Kırpma | line_length | frame_length | MIPI | fps |
|---|---|---|---|---|---|
| 2104×1560 (varsayılan) | tam alan, 2×2 binning | 6024 | 2390 | 4 şerit, 600 Mbps | ~30 |
| 4208×3120 | tam alan | 4563 | 3180 | 4 şerit, 1080 Mbps | ~30 |
| 1920×1080 | ortadan kırpma + binning | 6024 | 2390 | 4 şerit, 600 Mbps | ~30 |

PLL ayarları: harici saat 24 MHz, ön bölücü 6, çarpan 216 (VT saati 432 MHz). Çıkış biçimi RAW10.

## Sürücü

- Çekirdekteki **S5K3M5** sürücüsü (Linaro) temel alındı: CCI regmap, runtime PM, V4L2 kontrolleri.
- Açılışta sırasıyla yazılımla sıfırlama, 5 ms bekleme, vendor açılış tabloları, 50 ms bekleme ve mod tablosu.
- Kontroller: pozlama (`0x0202`), analog kazanç (`0x0204`, 0x20 = 1×, 0x200 = 16×),
  dikey boşluk (`0x0340`), test deseni (`0x0600`), yatay ve dikey çevirme.
- Bayer sırası tahmin edildi (GRBG). Renkler yanlış çıkarsa modül parametresiyle zorlanabilir:
  ```
  echo 3 | sudo tee /sys/module/s5k3l2/parameters/bayer_order   # 0=GRBG 1=RGGB 2=BGGR 3=GBRG
  ```

## Kurulum ve test

```sh
# Dell'de (pmbootstrap):
bash kernel/kur/on-kamera-kur.sh
ssh -t kamil@192.168.1.34 sudo reboot

# Telefonda:
sudo dmesg | grep -i s5k3l2          # "S5K3L2 found, chip id 0x30c2" beklenir
sudo python3 kamera.py /tmp/on.jpg --on
sudo python3 kamera.py /tmp/on.jpg --on --bayer=GBRG --dondur=90   # renk/yön denemesi
```

## Benzer çalışmalar

- S5K3M5 (mainline, Linaro): sürücünün iskeleti
- S5K3L6 (Librem 5 RFC), S5K3T2 (POCO F3, Qualcomm CAMSS ile): yöntem karşılaştırması
