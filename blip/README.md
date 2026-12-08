# Blip: Kayıp Kristaller

Hızlı ve zorlayıcı bir hassas platform oyunu (Godot 4.7). Uzay gemisi düşen küçük uzaylı Blip,
4 dünyaya saçılan enerji kristallerini toplayıp eve dönmeye çalışıyor.

- 4 dünya, 32 bölüm: Yeşil Vadi, Altın Çöl, Buzul Tepeleri, Mantar Mağarası
- Duvar kayma ve duvar zıplama, coyote time, zıplama tamponu, köşe toleransı
- Anında yeniden doğma, her ölüm duvarlarda iz bırakır, bölüm sonunda tüm denemelerin tekrarı
- Süre, hedef süreye göre derece (S/A/B/C), her bölümde bir bonus yıldız
- Klavye, gamepad ve dokunmatik kontrol

Kontroller: ok tuşları / WASD ile hareket, Boşluk / Z ile zıplama, R ile yeniden başla, Esc ile duraklat.

## Bölüm düzenleme

Bölümler `tools/world*.py` dosyalarında kodla tanımlanır. `python3 tools/gen_levels.py` komutu
`scripts/levels.gd` dosyasını üretir; `python3 tools/solver.py` her bölümün bitirilebildiğini kontrol eder.

## Lisanslar

- Grafikler: Kenney "New Platformer Pack" (CC0) - kenney.nl
- Boss canavar parçaları: Kenney "Monster Builder Pack" (CC0) - kenney.nl / opengameart.org
- Altın para görselleri: tools/coin_art.py ile oyun için çizildi
- Müzik: Juhani Junkala "Retro Game Music Pack" (CC0)
- Ses efektleri: Juhani Junkala "512 Sound Effects" (CC0), Kenney "Music Jingles" (CC0)
- Yazı tipleri: Lilita One, Fredoka (SIL Open Font License, bkz. assets/fonts)
