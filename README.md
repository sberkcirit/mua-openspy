# MUA OpenSpy

**[Download](https://github.com/sberkcirit/mua-openspy/releases)** · [Requirements](#requirements) · [Troubleshooting](#troubleshooting) · **[Türkçe](#türkçe)**

Host your own online server for **Marvel: Ultimate Alliance** (2006, PC) and fix the game for modern Windows.

**No game files included.** You need your own installed copy. The scripts patch your files and back up the originals.

## What it does

| Fix | Description |
|---|---|
| Private online server | OpenSpy runs on your own PC inside WSL. Only people on your Tailscale network can join; no router ports are opened. |
| Borderless window | The game runs at desktop resolution and the refresh rate you choose. |
| 60 FPS online | The game is locked to 30 FPS online; the patch raises it to 60. |
| Controller buttons | Fixes wrongly mapped buttons on XInput controllers. |
| Lighting online (optional) | The game turns Advanced Lighting off when you go online; `-Lighting` prevents that. **Experimental.** |
| Menu logo | Replaces the "gamespy" word with CiritYazılım. Turn it off with `-NoLogo`. |

## Download

Get one file from [Releases](https://github.com/sberkcirit/mua-openspy/releases):

| File | For |
|---|---|
| `MUA-OpenSpy-Setup` (exe) | Everyone. You choose what to install. |
| `MUA-OpenSpy-Host` (zip) | The person hosting the server. Includes the player files, because the host must create the room. |
| `MUA-OpenSpy-Client` (zip) | Friends who only join. |

The setup program is not signed, so Windows may show a warning. The zip files do the same job with scripts you can read.

## Requirements

- 64-bit Windows 10/11 and the PC version of the game
- [Tailscale](https://tailscale.com/download) for everyone, on the same network
- An administrator account; Windows asks for permission during installation

Only the server owner also needs:

- [Python 3.8 or newer](https://www.python.org/downloads/). Tick **Add to PATH** in its installer.
- WSL 2 (steps below). Windows 10 must be version 2004 or newer.
- Virtualization turned on in the BIOS/UEFI. Task Manager > Performance > CPU shows "Virtualization: Enabled".
- About 10 GB of free disk space

You do not need to install Ubuntu or Docker yourself; `INSTALL-SERVER.cmd` sets up both.

### Installing WSL

Open PowerShell as administrator and run:

```powershell
wsl --install --no-distribution
```

Restart the PC. If WSL was already installed, run `wsl --update` instead. Then continue with `INSTALL-SERVER.cmd`.

## Server owner

1. Open Tailscale, sign in and add your friends to your network.
2. Run `INSTALL-SERVER.cmd`. The first installation downloads a few GB. At the end it shows an address that starts with `100.`.
3. To play on this PC too, run `INSTALL-PLAYER.cmd` and enter the same address.
4. Run `START-SERVER.cmd` before each session. Press Enter in that window to stop the server when you finish.

## Players

1. Open Tailscale and join the server owner's network.
2. Close the game, run `INSTALL-PLAYER.cmd` and enter the server address.
3. Start the game with `MUA-Client.exe` in this folder. If it says "Server is running", you can play online.

If the game is in another folder, or to use options, run it from a terminal:

```powershell
.\INSTALL-PLAYER.cmd -Game "D:\Games\MUA" -Server 100.x.y.z -Lighting
```

| Option | Effect |
|---|---|
| `-Fps 30` | Restores the game's original online limit. **Everyone in the room should use the same value.** |
| `-Lighting` | Keeps Advanced Lighting on online |
| `-NoLogo` | Leaves the menu logo alone |

`RESTORE-GAME.cmd` undoes everything: it restores the game files and the hosts entries.

## Removing the server

`RESTORE-GAME.cmd` only restores the game. To remove the server too, run this in PowerShell as administrator. It permanently deletes the server and its data:

```powershell
wsl --unregister MUA-Server
Get-NetFirewallRule -Group "MUA Private" | Remove-NetFirewallRule
```

WSL, Python and Tailscale stay installed.

## Troubleshooting

- **WSL could not be installed:** follow [Installing WSL](#installing-wsl), check that virtualization is on, then run `INSTALL-SERVER.cmd` again.
- **"is not the version these patches were made for":** your `game.exe` or `libIGDisplay.dll` is a different version. No game file is changed.
- **"Unable to join":** the PC running the server must create the room. Joining a room created by someone else is not supported.
- **Server looks off:** check that Tailscale is connected on both sides and that the `START-SERVER.cmd` window is open on the server.
- **The game does not start, `d3dx9_30.dll` is missing:** install the [DirectX End-User Runtime](https://www.microsoft.com/download/details.aspx?id=8109) from Microsoft.
- **Controller icons:** button images from the game are not in this repository. You can install the "Ultimate Controller Support" mod separately.

## Security

The server uses OpenSpy's public default development passwords. The database is not exposed, and the game ports listen only on the Tailscale address. Do not open these ports to the internet.

## Projects used

These are not in the repository. The installer downloads pinned versions from their own addresses:
[OpenSpy core](https://github.com/openspy/openspy-core), [OpenSpy web backend](https://github.com/openspy/openspy-web-backend), [openspy-client](https://github.com/anzz1/openspy-client), [dgVoodoo2](https://github.com/dege-diosg/dgVoodoo2).

Unofficial. Not affiliated with Activision, Marvel or GameSpy.

## License

The scripts and code in this repository are under the [MIT](LICENSE) license. The game and the downloaded projects are not covered by it and have their own terms.

---

## Türkçe

**[İndir](https://github.com/sberkcirit/mua-openspy/releases)** · [Gerekenler](#gerekenler) · [Sorun çıkarsa](#sorun-çıkarsa) · [English](#mua-openspy)

Marvel: Ultimate Alliance (2006, PC) için kendi online sunucunu kurma ve modern Windows düzeltmeleri.

**Oyun dosyası içermez.** Oyunun sende kurulu olması gerekir. Betikler kendi dosyalarını yamalar, orijinalleri yedekler.

### Ne yapıyor

| Düzeltme | Açıklama |
|---|---|
| Özel online sunucu | OpenSpy, kendi bilgisayarında WSL içinde çalışır. Sadece Tailscale ağındakiler girebilir, modemden port açılmaz. |
| Çerçevesiz pencere | Oyun masaüstü çözünürlüğünde ve seçtiğin Hz'de açılır. |
| Online 60 FPS | Oyun online'da 30 FPS'e kilitli, yama bunu 60 yapar. |
| Kol tuşları | XInput kollarında yanlış eşleşen tuşları düzeltir. |
| Online'da ışıklandırma (isteğe bağlı) | Oyun online'a girerken Advanced Lighting'i kapatır, `-Lighting` bunu engeller. **Deneysel.** |
| Menü logosu | "gamespy" yazısı yerine CiritYazılım. `-NoLogo` ile kapatılır. |

### İndirme

[Releases](https://github.com/sberkcirit/mua-openspy/releases) sayfasından tek dosya yeter:

| Dosya | Kim için |
|---|---|
| `MUA-OpenSpy-Setup` (exe) | Herkes. Ne kurulacağını sen seçersin. |
| `MUA-OpenSpy-Host` (zip) | Sunucuyu kuran kişi. Odayı host kurmak zorunda olduğu için oyuncu dosyaları da içinde. |
| `MUA-OpenSpy-Client` (zip) | Sadece katılacak arkadaşlar. |

Kurulum programı imzasız olduğu için Windows uyarı gösterebilir. ZIP'ler aynı işi okuyabileceğin betiklerle yapar.

### Gerekenler

- Windows 10/11 64 bit ve oyunun PC sürümü
- Herkeste [Tailscale](https://tailscale.com/download), birbirini gören aynı ağda
- Yönetici hesabı, kurulum sırasında Windows izin ister

Sadece sunucuyu kuran kişide ayrıca:

- [Python 3.8 veya yenisi](https://www.python.org/downloads/). Kurarken **Add to PATH** kutusunu işaretle.
- WSL 2 (adımlar aşağıda). Windows 10 en az 2004 sürümü olmalı.
- BIOS/UEFI'de sanallaştırma açık olmalı. Görev Yöneticisi > Performans > CPU'da "Sanallaştırma: Etkin" yazar.
- Yaklaşık 10 GB boş disk alanı

Ubuntu ve Docker'ı ayrıca kurman gerekmez, `INSTALL-SERVER.cmd` ikisini de kurar.

#### WSL'i kurma

PowerShell'i yönetici olarak aç ve çalıştır:

```powershell
wsl --install --no-distribution
```

Bilgisayarı yeniden başlat. WSL zaten kuruluysa bunun yerine `wsl --update` çalıştır. Sonra `INSTALL-SERVER.cmd` ile devam et.

### Sunucuyu kuran kişi

1. Tailscale'i aç, giriş yap ve arkadaşlarını ağına ekle.
2. `INSTALL-SERVER.cmd` çalıştır. İlk kurulum birkaç GB indirir. Sonunda sana `100.` ile başlayan bir adres verir.
3. Kendin de oynayacaksan `INSTALL-PLAYER.cmd` çalıştırıp aynı adresi yaz.
4. Her oyundan önce `START-SERVER.cmd`. Oyun bitince o pencerede Enter'a basınca sunucu kapanır.

### Oyuncular

1. Tailscale'i aç, sunucuyu kuranın ağına gir.
2. Oyunu kapat, `INSTALL-PLAYER.cmd` çalıştır ve sunucunun adresini yaz.
3. Oyunu bu klasördeki `MUA-Client.exe` ile aç. Pencerede "Server is running" yazıyorsa online girebilirsin.

Oyun başka klasördeyse ya da seçenek istersen komut satırından:

```powershell
.\INSTALL-PLAYER.cmd -Game "D:\Games\MUA" -Server 100.x.y.z -Lighting
```

| Seçenek | Etkisi |
|---|---|
| `-Fps 30` | Oyunun orijinal online sınırına döner. **Odadaki herkes aynı değeri kullanmalı.** |
| `-Lighting` | Online'da Advanced Lighting açık kalır |
| `-NoLogo` | Menü logosuna dokunmaz |

Geri almak için `RESTORE-GAME.cmd`: dosyaları ve hosts kayıtlarını eski hâline getirir.

### Sunucuyu kaldırma

`RESTORE-GAME.cmd` sadece oyunu eski hâline getirir. Sunucuyu da kaldırmak için yönetici PowerShell'de şunları çalıştır. Sunucu ve verileri kalıcı olarak silinir:

```powershell
wsl --unregister MUA-Server
Get-NetFirewallRule -Group "MUA Private" | Remove-NetFirewallRule
```

WSL, Python ve Tailscale kurulu kalır.

### Sorun çıkarsa

- **WSL kurulamadı:** [WSL'i kurma](#wsli-kurma) adımlarını izle, sanallaştırmanın açık olduğuna bak ve `INSTALL-SERVER.cmd` dosyasını yeniden çalıştır.
- **"is not the version these patches were made for":** `game.exe` ya da `libIGDisplay.dll` farklı bir sürüm. Hiçbir şey değiştirilmez.
- **"Unable to join":** Odayı sunucuyu çalıştıran bilgisayar kurmalı. Başka birinin kurduğu odaya girmek desteklenmiyor.
- **Sunucu kapalı görünüyor:** İki tarafta da Tailscale'in bağlı olduğuna, sunucuda `START-SERVER.cmd` penceresinin açık olduğuna bak.
- **Oyun açılmıyor, `d3dx9_30.dll` eksik:** Microsoft'un [DirectX End-User Runtime](https://www.microsoft.com/download/details.aspx?id=8109) paketini kur.
- **Kol simgeleri:** Oyundaki düğme resimleri depoda yok. "Ultimate Controller Support" modunu ayrıca kurabilirsin.

### Güvenlik

OpenSpy'ın herkese açık varsayılan geliştirme şifreleri kullanılır. Veritabanı dışarı açılmaz, oyun portları da yalnızca Tailscale adresinde dinlenir. Bu portları internete açma.

### Kullanılan projeler

Bunlar depoda yok, kurulumda sabit sürümleriyle kendi adreslerinden indirilir:
[OpenSpy core](https://github.com/openspy/openspy-core), [OpenSpy web backend](https://github.com/openspy/openspy-web-backend), [openspy-client](https://github.com/anzz1/openspy-client), [dgVoodoo2](https://github.com/dege-diosg/dgVoodoo2).

Resmî değildir; Activision, Marvel ya da GameSpy ile ilgisi yoktur.

### Lisans

Bu depodaki betikler ve kod [MIT](LICENSE) lisanslıdır. Oyun ve kurulumda indirilen projeler bunun dışındadır, kendi koşullarına tabidir.
