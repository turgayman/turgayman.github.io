# Play Console "Veri güvenliği" formu için cevaplar (Stick Kung Fu Fight 3D)

Güncel gizlilik politikası taslağı: `privacy-stick-kung-fu-fight-3d.html` (sitedeki
`privacy/stick-kung-fu-fight-3d.html` yerine konacak).

- Uygulama kullanıcı verisi topluyor veya paylaşıyor mu? **Evet** (yalnızca çevrimiçi sıralama).
- Toplanan veri türü: **Uygulama etkinliği → Diğer kullanıcı tarafından oluşturulan içerik / Oyun içi skor**
  (rastgele takma ad + Hayatta Kalma dalga sayısı). Kişisel bilgi (ad, e-posta, konum, kimlik) **yok**.
- Amaç: **Uygulama işlevselliği** (haftalık sıralama tablosu).
- Paylaşılıyor mu (üçüncü taraflara)? **Hayır.** (Tablo oyunda herkese gösterilir; reklam/analiz yok.)
- İsteğe bağlı mı? **Evet**: yalnızca çevrimiçiyken Hayatta Kalma bitince gönderilir.
- Aktarımda şifreleniyor mu? **Evet** (sunucu `wss://` ile çalıştırılmalı).
- Silme talebi: **Evet**, e-posta ile; sunucuda `python3 relay.py --delete <takma ad>`.
  Kayıtlar 4 hafta sonra kendiliğinden silinir.
- Reklam kimliği: **kullanılmıyor**. Hedef kitle: 13+ önerilir (çevrimiçi eşleşme yabancılarla).
