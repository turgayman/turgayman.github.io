# Stick Kung Fu Fight 3D

2.5D kung fu aksiyon-platform oyunu (Godot 4.7). Yandan görünüşlü oynanır ama sahneler gerçek 3D:
derinlikte bambu ormanları, sis katmanları, ay ışığı ve gölgeler. Kahraman mürekkep siyahı, beyaz
maskeli, kırmızı atkılı bir çöp adam.

## Oynanış
- Koş, değişken zıplama, havada takla atarak çift zıplama, duvarda kayma ve duvardan zıplama, atılma (dash)
- Üç vuruşluk kombo, yukarı avuç, havada tekme, aşağı dalış tekmesi (düşmanlardan ve dikenlerden seker)
- Chi: vuruşlar chi doldurur. Kısa bas: chi avuç dalgası (3 chi). Basılı tut (9 chi): meditasyonla iyileş
- Kapıları kapanan arenalar, fener tapınakları (kontrol noktası + can yenileme)

## Destan
- **Destan Haritası**: beş bölümlük yolculuk. Şu an açık olanlar:
  - I Gece Bambu Ormanı, boss Demir Yumruk Tao
  - II Kızıl Akçaağaç Tapınağı (gün batımı), boss Kızıl Lotus: kılıçla atılır, yelpaze bıçak fırlatır, havadan dalar, ikinci evrede yaprak fırtınası
  - III–V yolda
- **Yeni düşmanlar**: Mızrakçı (uzun dürtme, üstünden zıplanması gereken alçak süpürme) ve Okçu (uzaktan nişan alır, yaklaşınca geri kaçar; oklar havada vurularak kesilebilir)
- **Altın**: yenilen düşmanlardan 3D altın paralar fışkırır ve kahramana çekilir
- **Üç yıldız** her bölümde: bitir · hiç ölmeden bitir · hedef sürenin altında bitir. İlk kez kazanılan her yıldız 40 altın getirir
- **Dojo**:
  - Eğitimler: Demir Beden (+can), İç Ateş (başlangıç chi), Kaplan Pençesi (+%20 güç), Altın Nefes (mıknatıs)
  - Atkı ve maske renkleri: bazıları yıldızla açılır, satın almadan önce 3D önizlemede denenebilir
- **Günlük ödül**: 7 günlük seri, 7. gün büyük kese

## Kontroller
- Klavye: ok tuşları / WASD hareket, Z / Boşluk zıpla, X / J vur, C / L / Shift atıl, V / F chi, Esc duraklat
- Gamepad: A zıpla, X vur, B / RB atıl, Y / LB chi, Start duraklat
- Telefon: solda kayan kol, sağ altta ZIPLA / VUR / ATIL / CHİ düğmeleri

## Telefona kurulum
APK: https://github.com/turgayman/turgayman.github.io/releases/download/stick3d-apk/StickKungFu3D.apk

## Katkılar
- Karakterler, sahneler ve efektler kodla üretilmiştir (hazır model yok).
- Yazı tipleri: Cinzel ve Marcellus (SIL Open Font License, `assets/fonts/OFL-*.txt`).
- Sesler ve müzikler: OpenGameArt.org'daki CC0 eserler, ayrıntılar `assets/AUDIO_CREDITS.md`.
- Hareket yakalama (mocap): karakter hareketleri CMU Graphics Lab Motion Capture Database'den
  (mocap.cs.cmu.edu) alınıp `tools/mocap_build.py` ile oyunun gövdesine uyarlandı. Ayrıntılar
  `assets/mocap/CREDITS.md`.
