# Vestel Venus 5.5 X (VSP355s / S55) üzerinde postmarketOS — mainline Linux

Vestel Venus 5.5 X telefonunu **mainline Linux** ve postmarketOS ile 7/24 çalışan küçük bir ev
sunucusuna çevirme notları, aygıt ağacı (dts) ve betikleri. Evde iki telefon kullanılıyor: biri
AdGuard Home ile reklam engelleyen DNS sunucusu (`vestel`), diğeri masa üstü bilgi ekranı (`vestel2`).

> **English summary:** Notes, device tree and scripts for running postmarketOS with a mainline
> kernel on the Vestel Venus 5.5 X (VSP355s, codename S55, Qualcomm MSM8926 / msm8226 family).
> The device tree is based on samsung-ms013g. lk2nd needed S55-specific QCDT entries to boot from
> the boot partition. Display (BOYI NT35521 720p video-mode DSI) needs `clk_ignore_unused`;
> Synaptics RMI4 touchscreen, Wi-Fi and USB networking work.

## Donanım özellikleri (Hardware specifications)

| Parça | Model | Durum |
|---|---|---|
| Cihaz | Vestel **Venus 5.5 X**, model **VSP355s**, iç kod adı **S55** | postmarketOS cihaz paketi `device-vestel-s55` |
| Yonga seti | Qualcomm **Snapdragon 400**, **MSM8926** (msm8226 ailesi), kart sürümü PVT | ✅ mainline |
| Stok yazılım | Android 4.4.2 (V0.64 / V0.66) | Bootloader kilidi açık (`secure:no`) |
| Ekran | **BOYI NT35521**, 720 × 1280, video kipinde MIPI DSI (`qcom,mdss_dsi_boyi_nt35521_720p_video`) | ✅ `clk_ignore_unused` ile |
| Dokunmatik | **Synaptics** (RMI4) | ✅ `rmi4` |
| Wi-Fi | Qualcomm WCNSS (wcn36xx) | ✅ |
| USB | USB ağ (gadget) + SSH | ✅ |
| Modem | Qualcomm | Kullanılmıyor; `modem`, `persist` ve IMEI bölümlerine dokunulmadı |
| Açılış | Stok aboot → **lk2nd** (S55 QCDT girdileriyle) → extlinux | ✅ kendi kendine açılıyor |

## Durum

- **Çekirdek:** mainline 6.16.x, S55 için yazılmış aygıt ağacıyla (samsung-ms013g temel alındı).
- **lk2nd:** genel `lk2nd-msm8226` imajı boot bölümünden açılırken takılıyordu. S55'e uyan QCDT
  girdileri eklenince telefon kendi kendine açılmaya başladı.
- **İlk denemeler:** çekirdek önce telefona hiçbir şey yazmadan, `fastboot boot` ile bellekten
  açılarak denendi. Ekran konsolu ve USB üzerinden telnet hata ayıklama kabuğu böyle doğrulandı.
- **postmarketOS:** edge, systemd. Otomatik giriş, durum paneli, ses tuşlarıyla geçilen iki ekran
  (tty1 durum paneli, tty2 ekran klavyeli terminal).
- **Kullanım:**
  - `vestel` (192.168.1.24): ev ağının **AdGuard Home** DNS reklam engelleyicisi. Modemin DHCP
    ayarı bu adresi dağıtıyor.
  - `vestel2`: aynı donanım; masa üstü bilgi ekranı olarak kuruluyor (hava durumu, saat, haber
    bandı, internet radyosu).

## Kurtarma (stok Android'e dönüş)

Telefon açılmazsa Qualcomm EDL kipinden (`05c6:9008`) stok yazılım yüklenebiliyor: `qdl` ile
`rawprogram0_unsparse.xml` kullanılarak boot, system, cache ve userdata bölümleri yazılır.
**`modem`, `persist` ve IMEI bölümlerine dokunmayın.**

## Klasörler

| Klasör | İçerik |
|---|---|
| `pmaports/` | postmarketOS cihaz ve çekirdek paket tarifleri (APKBUILD, deviceinfo, ayarlar) |
| `dts/` | S55 aygıt ağacı ve yamalar |
| `lk2nd/` | lk2nd için S55 QCDT değişiklikleri (varsa) |
| `docs/` | port notları |
| `scripts/` | yardımcı betikler; `scripts/telefon/` telefondaki betikler |

Firmware dosyaları, derlenmiş imajlar (`.img`) ve ağ/şifre ayarları telif ve güvenlik nedeniyle
bu depoda yok.

## İlgili proje

- [gm5plus-linux](https://github.com/asterix4848/gm5plus-linux): aynı yaklaşımla General Mobile
  GM 5 Plus (MSM8952) üzerinde mainline Linux 7.3.8.

## Anahtar kelimeler (Keywords)

**Türkçe:** Vestel Venus 5.5 X Linux, VSP355s postmarketOS, Vestel telefona Linux kurma, eski Vestel
telefonu sunucu yapma, Vestel Venus root, Vestel özel ROM, telefondan AdGuard Home DNS sunucusu,
telefondan reklam engelleyici, eski Android telefonu ev sunucusu yapma, Snapdragon 400 Linux,
MSM8926 Linux, lk2nd Vestel, Türk telefonuna mainline Linux.

**English:** Vestel Venus 5.5 X mainline Linux, VSP355s postmarketOS, Vestel S55 device tree,
MSM8926 mainline, msm8226 postmarketOS port, Snapdragon 400 mainline kernel, lk2nd QCDT, NT35521
720p DSI panel, Synaptics RMI4 touchscreen, old phone as AdGuard Home DNS server, headless phone
server, Qualcomm EDL qdl restore.

## Teşekkürler

- postmarketOS ve msm8226 / msm8916-mainline toplulukları (lk2nd, wcn36xx, qcom sürücüleri)
- samsung-ms013g aygıt ağacı yazarları (S55 aygıt ağacının temeli)
