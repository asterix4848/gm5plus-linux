# GM 5 Plus (shamrock) üzerinde postmarketOS — mainline Linux

General Mobile GM 5 Plus (Snapdragon 617 / MSM8952) telefonunu **mainline Linux 7.3.8** çalıştıran,
7/24 açık küçük bir ev sunucusuna çevirme notları, betikleri ve düzeltmeleri.

> **English summary:** Notes, fixes and helper scripts for running postmarketOS with a
> mainline 7.3.8 kernel (lk2nd + extlinux) on the General Mobile GM 5 Plus (`shamrock`, MSM8952).
> Display needed `CONFIG_REGULATOR_QCOM_LABIBB=y`; on 7.1.3 the modem crash-looped unless `ipa` was
> blacklisted (on 7.3.8 with the new `ipa2_lite` driver it runs without crashes); Bluetooth and the
> SSC sensors (accelerometer, gyroscope, magnetometer, proximity) work; Wi-Fi is stable when locked to 2.4 GHz. Charging and the fuel gauge are patched for a
> 5900 mAh LiHV replacement battery and a worn USB port. Both cameras work: rear IMX258 and
> front Samsung S5K3L2 with a new V4L2 driver written for this phone. The msm89x7 / shamrock tree
> was ported from 7.1.3 to Linux 7.3.8. See the status table below.

<p align="center">
  <img src="docs/ekran/panel-onizleme.png" width="300" alt="Ekran paneli">
  &nbsp;
  <img src="docs/ekran/pil-simgesi.png" width="300" alt="Pil simgesi">
</p>

## Donanım özellikleri (Hardware specifications)

| Parça | Model | Linux sürücüsü / durum |
|---|---|---|
| Cihaz | General Mobile **GM 5 Plus** (GM5 Plus, GM5+, GM 5+), kod adı **`shamrock`**, Android One, 2016 | `generalmobile-shamrock` |
| Yonga seti (SoC) | Qualcomm **Snapdragon 617**, **MSM8952**, 28 nm | mainline `msm8952.dtsi` |
| İşlemci (CPU) | 8 çekirdek ARM Cortex-A53, 64 bit: 4 × 1,5 GHz + 4 × 1,2 GHz | ✅ `schedutil` |
| Grafik (GPU) | Adreno 405 | – (konsol kullanılıyor) |
| Bellek (RAM) | 3 GB LPDDR3 | ✅ |
| Depolama | 32 GB eMMC + microSD (128 GB'a kadar) | ✅ `sdhci-msm` |
| Ekran | 5,5" IPS, 1080 × 1920, Dijing **OTM1901A** paneli (MIPI DSI), Gorilla Glass 4 | ✅ `panel-dijing-otm1901a` + `CONFIG_REGULATOR_QCOM_LABIBB` |
| Arka ışık | PMI8950 WLED + panel DCS | ✅ `qcom-wled` |
| Dokunmatik | Goodix **GT970** (I2C) | ✅ `goodix` |
| Güç yönetimi (PMIC) | Qualcomm **PM8950** + **PMI8950** | ✅ `qcom-spmi-pmic`, `qcom_rpm-regulator` |
| Şarj | PMI8950 SMBCHG, USB Type-C, Quick Charge 3.0 | ✅ `qcom-smbchg` (yamalı) |
| Pil ölçer | PMI8950 fuel gauge | ✅ `pmi8994_fg` (yamalı) |
| Pil | Orijinal 3100 mAh Li-Po → yerine Xiaomi **BN62** 5900 mAh LiHV (4,45 V) | ✅ DTS pil düğümü |
| Wi-Fi / Bluetooth | Qualcomm WCN36xx (802.11 a/b/g/n/ac) | ✅ `wcn36xx` (Wi-Fi), ✅ Bluetooth (`bluez`) |
| Modem | Qualcomm LTE (MPSS) | ✅ 7.3.8'de çalışıyor (`ipa2_lite`, çökme yok); mobil veri denenmedi |
| Arka kamera | Sony **IMX258** 13 MP, DW9800W odak motoru, GT24C64 EEPROM, çift LED flaş | ✅ `imx258` + `qcom-camss` (CSIPHY0) |
| Ön kamera | Samsung **S5K3L2** 13 MP (OLQBA28 modülü), BU64297 odak motoru, GT24C16 EEPROM | ✅ yeni `s5k3l2` sürücüsü (CSIPHY1) |
| Kamera arayüzü | Qualcomm CAMSS: CSIPHY, CSID, ISPIF, VFE; CCI I2C | ✅ `qcom-camss`, `i2c-qcom-cci` |
| Ses | WCD (PM8950 analog kodek) + AW8738 hoparlör amplifikatörü | ⚠️ kart var, ses yok |
| Tuşlar | Güç, ses açma/kısma | ✅ `gpio-keys`, `pm8941-pwrkey` |
| Sensörler | İvmeölçer, jiroskop, manyetometre, yakınlık (Snapdragon Sensor Core, SMGR) | ✅ `qcom-smgr-*` IIO, ~200/sn |
| Konum | GPS/GLONASS | ❔ denenmedi |
| LED ve titreşim | RGB bildirim LED'i, titreşim motoru | ✅ `red/green/blue:status`, input titreşim |
| Bağlantı noktası | USB Type-C (USB 2.0, gadget ile USB ağ) | ✅ `ci_hdrc` / configfs |
| Açılış | Stok aboot (kilidi açık) → **lk2nd** → extlinux | ✅ |

## Donanım durumu

| Bileşen | Durum | Not |
|---|---|---|
| Açılış (lk2nd + extlinux) | ✅ Çalışıyor | Stok bootloader kilidi açık; lk2nd `boot` bölümünde |
| İşlemci (8 çekirdek) | ✅ Çalışıyor | 4 × 1,52 GHz + 4 × 1,21 GHz, `schedutil` |
| eMMC | ✅ Çalışıyor | ~70 MB/sn yazma, ~250 MB/sn okuma |
| USB ağ (SSH) | ✅ Çalışıyor | `172.16.42.1` |
| Wi-Fi (wcn36xx) | ✅ Çalışıyor | 2,4 GHz'e kilitleyince kararlı (aşağıya bakın) |
| Ekran (Dijing OTM1901A) | ✅ Çalışıyor | `CONFIG_REGULATOR_QCOM_LABIBB=y` gerekli |
| Arka ışık | ✅ Çalışıyor | İki kontrol var: panel (DCS, max 225) + WLED (max 4095) |
| Ses tuşları | ✅ Çalışıyor | `gpio-keys` + `pm8941_resin` |
| Ses kartı | ⚠️ Kısmen | Kart ve DAPM yolu açılıyor, hoparlörden henüz ses yok |
| Şarj (smbchg) | ✅ Çalışıyor | Yama ile: tanınmayan portta AICL, 1,8 A girişe kadar (+1 A pile) |
| Pil ölçer | ✅ Çalışıyor | Yama ile: 5900 mAh LiHV pil, yüzde gerilimden hesaplanıyor |
| Modem | ✅ Çalışıyor (7.3.8) | 7.1.3'te IPA assert ile çöküyordu; 7.3.8'deki `ipa2_lite` ile çökme yok |
| Bluetooth | ✅ Çalışıyor | `bluez` ile denetleyici görünüyor |
| Sensörler | ✅ Çalışıyor | İvmeölçer, jiroskop, manyetometre, yakınlık → [`scripts/sensor-oku.py`](scripts/sensor-oku.py) |
| LED, titreşim, flaş | ✅ Çalışıyor | RGB durum LED'i, titreşim, iki beyaz flaş |
| microSD | ❔ Denenmedi | Kart takılı değildi |
| Dokunmatik (Goodix GT970) | ✅ Çalışıyor | `event3`; ekran ışığını uyandırıyor |
| Arka kamera (Sony IMX258) | ✅ Çalışıyor | Ham Bayer; [`scripts/kamera.py`](scripts/kamera.py) ile fotoğraf |
| Ön kamera (Samsung S5K3L2) | ✅ Çalışıyor | Yeni sürücü (bu depoda); kimlik 0x30C2, 2104×1560 ham Bayer → [docs/on-kamera.md](docs/on-kamera.md) |
| Ekran paneli | ✅ Çalışıyor | Pil grafiği, işlemci, ağ ([`scripts/gm5-panel.py`](scripts/gm5-panel.py)) |

## Kullanılan yazılım

- **Çekirdek:** Linux **7.3.8** + MSM8952/shamrock değişiklikleri.
  - Temel: Muzaffer Kadir'in (kadir1243) msm89x7 mainline ağacı.
  - GM 5 Plus düzeltmeleri (WCNSS, ses, cihaz tanımı): bukkitcraft/linux `shamrock-fixes` dalı
    (kadir1243 ağacının üzerine kurulu).
  - Bu depodaki eklemeler: 7.1.3 → 7.3.8 taşıma (13 çakışma çözüldü), pil/şarj yaması, S5K3L2 ön
    kamera sürücüsü → [`kernel/7.3/`](kernel/7.3/)
  - Önceki 7.1.3 yamaları: [`kernel/0001`](kernel/0001-gm5plus-5000mah-pil-ve-sarj.patch),
    [`kernel/0002`](kernel/0002-gm5plus-on-kamera-s5k3l2.patch)
- **Kurulu paket (19 Aralık 2026):** `linux-generalmobile-shamrock-7.3.8-r0`, çekirdek `7.3.8-msm89x7`.
  Ekran, Wi-Fi, pil/şarj, dokunmatik ve iki kamera bu sürümde doğrulandı.
- **Dağıtım:** postmarketOS (edge, systemd), konsol arayüzü.
- **Açılış:** `lk2nd-msm8952` + extlinux.

## Yapılan düzeltmeler

### 1. Ekran: LAB/IBB regülatörü

Panel, PMI8950'deki LAB/IBB regülatöründen güç bekliyor. Bu sürücü çekirdekte kapalıyken panel
hiç başlamıyor (`deferred probe pending: wait for supplier .../labibb/ibb`).

```
CONFIG_REGULATOR_QCOM_LABIBB=y
```

→ [`config/kernel-config.fragment`](config/kernel-config.fragment)

### 2. Modem çökme döngüsü (7.1.3)

> **7.3.8'de gerek kalmadı:** yeni `ipa2_lite` sürücüsüyle modem çalışıyor ve çökmüyor.
> Aşağıdaki engelleme sadece 7.1.3 için.

Modem (MPSS) yaklaşık her 60 saniyede şu hatayla çöküp yeniden başlıyor:

```
qcom-q6v5-mss: fatal error received: ipa_bam.c:726:IPA Assert
```

Bu, Wi-Fi kopmalarına da yol açıyor. `ipa` sürücüsü engellenince modem hiç başlamıyor ve sistem
kararlı hale geliyor. **`qcom_q6v5_mss` yüklü kalmalı**, çünkü o olmadan ses kartı oluşmuyor.

→ [`config/no-modem.conf`](config/no-modem.conf)

### 3. Wi-Fi kararlılığı

- Modemin 2,4 GHz ve 5 GHz yayınları arasında gidip gelirken bağlantı kopuyor
  (`CTRL-EVENT-DISCONNECTED reason=4`). **2,4 GHz'e kilitlemek** sorunu çözdü.
- Güç tasarrufu kapatıldı.
- MAC adresi her açılışta değiştiği için yerel bir adres sabitlendi.

→ [`scripts/wifi-setup.sh`](scripts/wifi-setup.sh)

### 4. Düşük pil koruması

Voltaj **3 dakika üst üste** 3,40 V'un altında kalırsa telefon düzgünce kapanır. Tek seferlik
düşüşlerde kapanmıyor, çünkü video oynarken anlık voltaj düşüşleri ilk sürümde yanlışlıkla
kapanmaya yol açmıştı.

→ [`scripts/lowbat.sh`](scripts/lowbat.sh), [`systemd/lowbat.timer`](systemd/lowbat.timer)

### 5. Ses tuşlarıyla parlaklık ve otomatik ekran kapanması

Ses açma ve kısma tuşları parlaklığı %5–100 arasında 8 kademede değiştirir. Son seviye hatırlanır.
120 saniye dokunulmazsa ekran ışığı kapanır (yalnız ışık ~570 mA çekiyor). Ekrana dokunmak ya da
bir ses tuşu ışığı geri açar; ilk basış sadece uyandırır. Süre `/etc/default/vol-brightness`
dosyasındaki `IDLE=` satırından değiştirilir (0 = hiç kapatma).

→ [`scripts/vol-brightness.py`](scripts/vol-brightness.py)

### 6. Şarj aleti gelince açılma

Bootloader'da şarj ekranı kapatıldı. Telefon kapalıyken güç verilince doğrudan açılıyor:

```
fastboot oem disable-charger-screen   # telefonun kendi fastboot'unda, lk2nd'de değil
```

### 7. Şarj ve pil ölçer (çekirdek yaması)

→ [`kernel/0001-gm5plus-5000mah-pil-ve-sarj.patch`](kernel/0001-gm5plus-5000mah-pil-ve-sarj.patch)
(kurulum: [`kernel/kur/pil-sarj-kur.sh`](kernel/kur/pil-sarj-kur.sh))

Telefonda orijinal pil yerine Xiaomi **BN62** var: 5900 mAh, 3,87 V, en fazla 4,45 V (LiHV).
Yamanın yaptıkları:

- **Pil düğümü (DTS):** 5900 mAh, dolum gerilimi 4,4 V (sınırın biraz altında), en fazla 2 A,
  bitiş akımı 150 mA, iç direnç 150 mΩ ve LiHV açık devre gerilimi tablosu.
- **Yüzde hesabı:** `pmi8994_fg` sürücüsüne `qcom,soc-from-voltage` seçeneği eklendi. Yüzde, iç
  dirence göre düzeltilmiş gerilimden tablo ile hesaplanıyor. Böylece TP4056 ile dışarıdan şarjda da
  doğru çıkıyor.
- **Tanınmayan port:** Aşınmış USB soketi yüzünden port tanınamıyor ya da yanlışlıkla SDP
  görünüyordu ve akım 100 mA'da kalıyordu. Artık bu durumda AICL ile 1 A'ya kadar çekiliyor
  (`qcom,unknown-port-current-microamp`).
- **USB gadget:** USB ağ sürücüsü 100 mA bildirerek sınırı geri düşürüyordu; bu durumda AICL açık
  tutuluyor.

Sonuç (yeni kabloyla): giriş sınırı 1,8 A, pile +1,04 A.

### 8. Ekran paneli

Framebuffer üzerine doğrudan çizen Python paneli: renkli pil simgesi ve yüzde, 6 saatlik pil
grafiği, şarj durumu, işlemci yükü ve sıcaklığı, bellek, Wi-Fi ve IP. Ekran ışığı kapalıyken çizmiyor.

→ [`scripts/gm5-panel.py`](scripts/gm5-panel.py), [`systemd/gm5-panel.service`](systemd/gm5-panel.service)

Telefon ekranının görüntüsünü almak için:

```sh
sudo python3 scripts/ekran-goruntusu.py /tmp/ekran.png
```

### 9. Kameralar

- **Arka kamera (IMX258):** CSIPHY0 → CSID0 → ISPIF0 → VFE0 RDI0 hattı. Telefonda ISP olmadığı için
  [`scripts/kamera.py`](scripts/kamera.py) basit otomatik pozlama, beyaz dengesi ve gamma yapıyor;
  isteğe bağlı flaş (`--flas`) ve 13 MP (`--tam`).
- **Ön kamera (S5K3L2):** yeni sürücü ve ayrıntılar için [docs/on-kamera.md](docs/on-kamera.md).
  Test: `sudo python3 kamera.py /tmp/on.jpg --on`.

## Bilinen sorunlar ve devam eden işler

### Açılış ve kapanış

- Açılış sırasında AICL bazen 700 mA'da kalıyor; kablo çıkarılıp takılınca 1,8 A'ya çıkıyor.
- Bir kapanış yaklaşık 4 dakika sürdü; hangi servisin beklettiği araştırılıyor.

### Ses

Ses kartı (`gm-shamrock`) oluşuyor ve çalma sırasında bütün DAPM yolu açılıyor
(`PRI_MI2S_RX → RDAC2 → HPHR → Speaker Amp (AW8738) → Speaker`), ama hoparlörden ses gelmiyor.
Cihaz tanımında amplifikatör girişi `HPH_R` olarak tanımlı. Gerçek kablolama farklı olabilir
(`SPK_OUT` ya da `EAR`). İnceleniyor.

Denenen ayarlar:

```sh
amixer -c0 cset name="PRI_MI2S_RX Audio Mixer MultiMedia1" 1
amixer -c0 cset name="RX1 MIX1 INP1" RX1
amixer -c0 cset name="RX2 MIX1 INP1" RX2
amixer -c0 cset name="RDAC2 MUX" RX2
amixer -c0 cset name="HPHL" Switch
amixer -c0 cset name="HPHR" Switch
amixer -c0 cset name="Speaker Switch" on
```

## Çekirdeği derleme (RTX / güçlü bilgisayar)

Dell gibi zayıf bir dizüstünde tam çekirdek derlemesi 1,5–2 saat sürüyor. Ryzen 5 3600'de 15–25 dakika.

| Betik | Ne yapar |
|---|---|
| [`tools/rtx-cekirdek-derle.sh`](tools/rtx-cekirdek-derle.sh) | Ubuntu'da 7.3.8 + yamayı GCC ile derler (Image.gz, dtb, modüller) |
| [`tools/yeni-cekirdek-dene.sh`](tools/yeni-cekirdek-dene.sh) | Yeni çekirdeği telefona yazmadan `fastboot boot` ile bir kez dener |
| [`tools/cekirdek-7.3-kalici.sh`](tools/cekirdek-7.3-kalici.sh) | pmaports paketini 7.3.8'e geçirir ve kurar (`--geri` ile 7.1.3'e döner) |
| [`tools/rtx-pmbootstrap.sh`](tools/rtx-pmbootstrap.sh) | pmbootstrap ortamını RTX'e taşır, paketi orada derleyip kurar (tmux) |

RTX'te pmbootstrap için Ubuntu 22.04'te ayrıca `python3-tomli` ve `kpartx` gerekiyor. RTX'in imza
anahtarı (`~/pmbootstrap-gm5/config_abuild/*.rsa.pub`) **aynı dosya adıyla** telefonun
`/etc/apk/keys/` klasörüne kopyalanmalı, yoksa `apk` paketi "UNTRUSTED signature" diye reddeder.

## Kurulum

1. Bootloader kilidini aç, bölümleri yedekle (özellikle `modem`, `persist`, `modemst1/2`, `fsg`).
2. pmbootstrap ile cihaz paketini kur; `linux-generalmobile-shamrock` çekirdeğine
   `config/kernel-config.fragment` içindeki ayarı ekle.
3. Telefonun kendi fastboot'unda:
   ```
   fastboot flash boot lk2nd.img
   fastboot flash userdata generalmobile-shamrock.img
   fastboot reboot
   ```
4. Telefona SSH ile bağlanıp bu depodaki betikleri kur:
   ```sh
   sudo sh scripts/install.sh
   sudo sh scripts/wifi-setup.sh "AG_ADI"
   ```

> Firmware dosyaları (Wi-Fi, ses, modem) telif kapsamında olduğu için bu depoda yok.
> postmarketOS bunları telefonun kendi `modem` ve `persist` bölümlerinden yükler.

## Ekran görüntüleri

Telefondan alınan görüntüler [`docs/ekran/`](docs/ekran/) klasöründe.

<img src="docs/ekran/arka-kamera-ornek.jpg" width="300" alt="Arka kamera ornek">

<img src="docs/ekran/telefon-panel.png" width="300" alt="Telefonda panel">

## Ölçümler

| Test | Sonuç |
|---|---|
| sysbench cpu, 1 iş parçacığı | 706 olay/sn |
| sysbench cpu, 8 iş parçacığı | 4.941 olay/sn (~7×) |
| Bellek | 3,3 GB/sn |
| eMMC yazma / okuma | 70 / 250 MB/sn |
| Sıcaklık (tam yük) | 49 °C → 65 °C |
| Boşta tüketim (ekran kapalı) | ~420 mA |
| Ekran ışığı | ~570 mA |
| Şarj (yeni kablo) | giriş 1,8 A, pile +1,04 A |
| Wi-Fi (7.3.8) | −50 dBm, 90 Mbit/s (802.11n, 40 MHz) |
| Sensör hızları | ivmeölçer ~200/sn, jiroskop ~195/sn, manyetometre ~50/sn, yakınlık ~12/sn |

Tüm donanımı tek komutla kontrol etmek için: [`scripts/donanim-test.sh`](scripts/donanim-test.sh)
(`sudo apk add bash` gerekir).

## Anahtar kelimeler (Keywords)

**Türkçe:** General Mobile GM 5 Plus Linux, GM5 Plus Linux kurulumu, GM 5 Plus postmarketOS,
GM5 Plus özel ROM, GM 5 Plus root, eski Android telefona Linux kurma, eski telefonu sunucu yapma,
telefondan ev sunucusu, telefonu 7/24 sunucu olarak kullanma, Android One telefona Linux,
Snapdragon 617 Linux, GM 5 Plus şarj olmuyor, GM 5 Plus pil değişimi, 5900 mAh pil takma,
yüksek voltajlı pil (LiHV) sürücüsü, aşınmış USB soketi şarj sorunu, TP4056 ile telefon pili şarj,
GM 5 Plus kamera sürücüsü, ön kamera sürücüsü, arka kamera Linux, çerçeve tamponuna (framebuffer)
çizim, Python ekran paneli, pil grafiği, ses tuşu ile parlaklık, Türkçe Linux telefon projesi.

**English:** General Mobile GM 5 Plus mainline Linux, GM5 Plus postmarketOS, shamrock postmarketOS,
MSM8952 mainline kernel, Snapdragon 617 mainline, Qualcomm MSM8952 device tree, lk2nd msm8952,
old phone as home server, headless phone server, OTM1901A panel, LAB/IBB regulator, PMI8950 charger,
qcom-smbchg AICL unknown USB port, PMI8950 fuel gauge voltage-based SoC, LiHV battery OCV table,
Xiaomi BN62 battery, wcn36xx Wi-Fi, IPA assert modem crash, Goodix GT970 touchscreen,
Sony IMX258 mainline camera, Samsung S5K3L2 Linux driver, S5K3L2 V4L2 driver, qcom-camss CSIPHY,
libmmcamera register table extraction, raw Bayer capture with v4l2-ctl, Android One Linux port.

## Teşekkürler

- Muzaffer Kadir (kadir1243): msm89x7 / MSM8952 mainline çekirdek ağacı
- bukkitcraft: `shamrock-fixes` dalı — GM 5 Plus için WCNSS, ses ve cihaz tanımı düzeltmeleri
- Linaro (Vladimir Zapolskiy): S5K3L2 sürücüsünün temel aldığı S5K3M5 sürücüsü
- postmarketOS ve msm8916-mainline toplulukları (lk2nd, wcn36xx, qcom sürücüleri)
