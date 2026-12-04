# Stick Kung Fu Fight

Godot 4 ile yazılmış, retro tarzda bir 2D stickman kung fu dövüş oyunu. Bölümler yandan kayarak ilerliyor, düşmanlar dalgalar halinde geliyor ve her bölümün sonunda bir boss var.

- **5 bölüm:** Bamboo Forest, River Docks, Mountain Temple, Neon Rooftops, Dragon Palace
- **4 düşman tipi:** Grunt, Brawler, Ninja, Heavy
- **5 boss:** Iron Fist Tao, Viper Lin, Thunder Monk, Shadow Ronin, Grandmaster Kuro. Can %50'nin altına inince boss öfke moduna girer, son boss yanına yardımcı da çağırır.
- **Dövüş:** kombo zincirleri, havaya kaldırma ve havada vurma (juggle), blok, atılma, chi topu, süper hareket, kombo sayacı
- **Dış dosya yok:** grafikler ve sesler kodla üretiliyor, resim ya da ses dosyası gerekmiyor
- **Kontroller:** dokunmatik (sanal çubuk ve tuşlar), klavye ve oyun kolu
- **Kayıt:** açılan bölümler ve en yüksek skor kaydediliyor

## Projeyi açma

1. **Godot 4.7** (veya daha yeni) bir sürüm kur (bilgisayarda godotengine.org'dan, Android'de Play Store'daki *Godot Editor* uygulamasından).
2. Godot'yu aç: **Import**'a bas ve bu klasördeki `project.godot` dosyasını seç (bazı sürümlerde zip dosyasını doğrudan da seçebilirsin).
3. Oyunu başlatmak için **F5** tuşuna ya da ▶ düğmesine bas.

> Not: Proje Godot ile çalıştırılmadan yazıldı ve sadece kod incelemesinden geçti. İlk açılışta bir hata görürsen, hata mesajını kopyalayıp gönder; düzeltirim.

## Kontroller

| Hareket | Klavye | Oyun kolu | Dokunmatik |
|---|---|---|---|
| Yürü / çömel | A, D, S veya ok tuşları | D-pad / sol çubuk | Sol taraf: sanal çubuk |
| Zıpla | W / Space | A | Çubuğu yukarı itmek veya **J** |
| Yumruk | J / Z | X | **P** |
| Tekme | K / X | B | **K** |
| Özel | L / C | Y | **S** |
| Blok | Shift / I / V | LB / RB | **B** |
| Duraklat | Esc / P | Start | Sağ üstteki ❚❚ |

Platformdan aşağı inmek için: **Aşağı + Zıpla**

## Kombolar ve özel hareketler

| Girdi | Hareket |
|---|---|
| P, P, P | Jab → Kroşe → Aparkat (rakibi havaya kaldırır) |
| K, K | Ön tekme → Döner tekme (rakibi uçurur) |
| P, P, K | Jab → Kroşe → Döner tekme |
| P, K, K | Jab → Ön tekme → Döner tekme |
| Aşağı + P | Aparkat |
| Aşağı + K | Süpürme (alçak vuruş, ayakta yapılan bloğu kırar) |
| Havada P / K | Hava yumruğu / Uçan tekme |
| İleri, İleri | Atılma |
| Atılırken P | Avuç darbesi (uzun mesafeli, güçlü) |
| Aşağı, Çapraz, İleri + P | Chi topu (35 enerji) |
| S | Enerji %35 veya fazlaysa chi topu, %100 ise **Yüz Yumruk** süper hareketi |

- Bir saldırının toparlanma anında chi topuna geçebilirsin (özel iptal).
- Vurdukça ve hasar aldıkça enerji dolar.
- Bosslar bir kombodan çok fazla vuruş yerse, etrafa şok dalgası yayıp kurtulur.

## Dosya yapısı

```
project.godot              Proje ayarları (480x270 retro çözünürlük, yatay ekran)
scenes/main.tscn           Ana sahne
scripts/
  game.gd                  Global durum, tuş atamaları, kayıt (autoload "Game")
  sfx.gd                   Kodla üretilen retro sesler (autoload "Sfx")
  main.gd                  Ekran geçişleri
  title.gd                 Ana menü
  level.gd                 Bölüm: kamera, düşman dalgaları, boss, vuruş efektleri
  level_data.gd            Bölüm, düşman ve boss tanımları
  fighter.gd               Ortak dövüşçü: fizik, durum makinesi, saldırılar
  player.gd                Oyuncu girdisi, kombolar, özel hareketler
  enemy.gd                 Düşman ve boss yapay zekası
  poses.gd                 Stickman iskelet pozları ve çizimi
  projectile.gd, fx.gd     Chi topu ve görsel efektler
  background.gd            Paralaks arka planlar
  hud.gd                   Oyun arayüzü ve duraklatma menüsü
  touch_controls.gd        Dokunmatik kontroller
  message_screen.gd        Oyun sonu / kazanma ekranı
```

Yeni bölüm, düşman ya da boss eklemek için `scripts/level_data.gd` dosyasını düzenlemen yeterli.

## Dışa aktarma (çıktı alma)

`export_presets.cfg` içinde **Android, iOS, Web, Windows ve Linux** için hazır ayarlar var. Godot'da *Project → Export* menüsünden çıktı alabilirsin. Godot export şablonlarını kurmanı isterse kur.

- **Android:** Android SDK ve JDK 17 gerekiyor (*Editor Settings → Export → Android*). Test için hata ayıklama (debug) APK'sı yeterli. Play Store için kendi imza anahtarını oluşturman gerekiyor.
- **iOS:** macOS, Xcode ve bir Apple Developer hesabı gerekiyor. `export_presets.cfg` içindeki `app_store_team_id` alanını kendi takım kimliğinle doldurman lazım.
- **Web:** Çıkan `index.html` dosyasını bir web sunucusunda yayınlarsan telefonda tarayıcıdan oynanabilir.

### GitHub ile otomatik derleme

Deponun kökündeki `.github/workflows/stick-kungfu-fight.yml` iş akışı, bu klasörde her değişiklik olduğunda oyunu derler:
- **Android APK, Windows ve Linux** sürümleri Actions sekmesinde, çalışmanın *Artifacts* bölümünden indirilebilir.
- **Web** sürümü `play/` klasörüne yazılır. Değişiklik sitenin dalına (`master`) girince oyun telefonun tarayıcısında şu adresten oynanabilir: https://turgayman.github.io/stick-kungfu-fight/play/

Bu iş akışı henüz denenmedi. Godot sürümü iş akışı dosyasındaki `GODOT_VERSION` satırından değiştirilebilir.
