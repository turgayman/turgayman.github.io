# Stick Kung Fu Fight 3D — Yol Haritası

Hedef: mobilde "bir bölüm daha" dedirten, sinematik bir kung fu destanı. Yalnız da, arkadaşla
aynı telefonda / aynı Wi-Fi'da da, internetten de oynanır. Her oturum bir ödülle biter.

İşaretler: ✅ bitti · 🔨 yapılıyor · ⏳ sırada

## Ekip yapısı (her özellik bu süzgeçten geçer)

| Masa | Sorumluluk | Her teslimde kontrol |
|---|---|---|
| Oyun tasarımı | Bölüm akışı, düşman dengesi, ödül ekonomisi | Her bölüm otomatik oyuncuyla baştan sona geçilir |
| Dövüş | Saldırı pencereleri, işaretleme (telegraph), vuruş hissi | Her düşman saldırısı önceden okunur, cezalandırılabilir |
| Sanat yönetimi | Bölüm temaları, renk paleti, karakter siluetleri | Karakterler her arka planda okunur (koyu figür, açık dünya) |
| Işık ve VFX | Ay/güneş ışığı, sis, parçacık, vuruş efektleri | Telefonda 60 fps hedefi, efekt ekranı kapatmaz |
| Ses | Müzik katmanları, vuruş sesleri | Her vuruşun altında gövde sesi, bosslarda ayrı tema |
| Ağ | Çok oyunculu altyapı, eşitleme | Gecikmede bile vuruş adil, kopmada oyun çökmez |
| Kalite | Otomatik yakalama turları, piksel testleri | Her APK'dan önce hata taraması |

## FAZ 1 — Destan Haritası ve Ödüller (oyuncuyu geri getiren şeyler)

| # | İş | Neden |
|---|---|---|
| 1.1 ✅ | **Destan haritası**: 5 bölümlük yolculuk. I Gece Bambu Ormanı · II Kızıl Akçaağaç Tapınağı (gün batımı) · III Karlı Zirve Manastırı · IV Yağmurlu Fener Limanı · V Gölge İmparatorun Sarayı (ay tutulması) | Her bölüm yeni bir dünya, yeni bir merak |
| 1.2 ✅ | **Yeni düşmanlar**: Mızrakçı (uzun menzil dürtme), Okçu (uzaktan ok atar, yakına gelince geri kaçar), Gölge Ninja (dumanla kaybolup arkanda belirir, shuriken atar), Zincirli Keşiş (zincirli demir gülle: alçak savuruş + yere çakış) | Her bölümde öğrenilecek yeni bir şey |
| 1.3 ✅ | **Yeni bosslar**: II Kızıl Lotus · III Buz Keşişi (yerden fışkıran buz dikenleri, buz sarkıtı yağmuru, buz kayması) · IV Fırtına Ejderi (yıldırım sütunları, dönen hücum, mızrak dürtüşü, sıçrayıp yere çakılma) · V Gölge İmparator (kılıç kombosu, gölge hilalleri, ışınlanıp tepeden dalış, gölge klonları, ay tutulması) | Her bölümün sonunda unutulmaz bir kavga |
| 1.4 ✅ | **Altın**: yenilen düşmanlardan dönerek fışkıran 3D altın paralar, mıknatısla toplanır | Her vuruş ödül gibi hissettirir |
| 1.5 ✅ | **Üç yıldız**: bitir · ölmeden bitir · hedef sürenin altında bitir; yıldızlar yeni bölümleri ve kostümleri açar | Tekrar oynamak için sebep |
| 1.6 ✅ | **Dojo**: Can, Chi, Güç geliştirmeleri; atkı ve maske renkleri | Toplanan altının gidecek yeri |
| 1.7 ✅ | **Günlük ödül** (7 günlük seri, 7. gün büyük ödül) | Her gün geri gelme alışkanlığı |
| 1.8 ✅ | Yeni hareketler Dojo'da açılır: Shuriken (havada chi), Duvar Koşusu, Kartal Dalışı (havada aşağı + atıl) | Güçlenme hissi |
| 1.9 ✅ | **YOL** ekranı: her gün 3 görev, 17 başarım, 7 kuşak (Beyazdan Siyaha); kuşak kahramanın belinde görünür | Uzun vadeli hedef |
| 1.10 ✅ | **Siluet ninja görünümü**: siyah gölge başlık, parlayan göz yarığı, kırmızı alın bandı, katana; kılıç kesikleri, alçak kılıç gardı, kollar arkada ninja koşusu; kırmızı dikenli dönen bıçak tuzakları | Tek bakışta okunan, karizmatik kahraman |
| 1.11 ✅ | Daha fazla ninja hareketi: havada aşağı kesik, duvarda koşu, shuriken (chi) | Çeviklik hissi |

## FAZ 2 — İki telefonla çok oyunculu (aynı Wi-Fi, internet gerekmez)

Tek telefonda iki kişi oynama iptal edildi: her oyuncu kendi telefonundan oynar.

| # | İş |
|---|---|
| 2.1 ✅ | Ağ altyapısı: aynı Wi-Fi'daki telefonlar birbirini otomatik bulur (ya da IP yazılır), oda kurma / katılma ekranı, kilit adım (lockstep) eşitleme |
| 2.2 ✅ | **Düello**: 1'e 1 dövüş, 3 raunt, 2 arena (Bambu Açıklığı, Akçaağaç Avlusu), bilgisayara karşı antrenman, tekrar dövüş |
| 2.3 ✅ | **Birlikte Hikâye**: oda sahibi açtığı bölümlerden birini seçer, iki ninja yan yana ilerler; düşen yoldaş 8 saniye sonra kalkar, kapılar kapanırken geride kalan yoldaş arenaya çekilir |
| 2.4 ✅ | **Hayatta Kalma**: tek başına (Destan haritasından) ya da Wi-Fi'da iki kişi; dalgalar büyür, her 5. dalgada bir usta (boss) gelir, en iyi dalga rekoru ve altın ödülü |

## FAZ 3 — Online

| # | İş |
|---|---|
| 3.1 ✅ | Oda kodu ile arkadaşla düello / ortak oyun (4 harfli kod, internet üzerinden) |
| 3.2 🔶 | Hızlı eşleşme ✅ · sıralama puanı ve lig (Bronz → Yeşim → Ejderha) ⏳ |
| 3.3 🔶 | Haftalık Hayatta Kalma liderlik tablosu ✅ · düello turnuvası ⏳ |
| 3.4 🔶 | Ping'e göre ayarlanan girdi gecikmesi ✅ · tahmin/geri sarma ⏳ |

Sunucu kodu hazır: `server/relay.py` (oda kodu, hızlı eşleşme, mesaj aktarma, haftalık tablo).
Oyuna girmesi için bir yere kurulması gerekiyor; adımlar `server/KURULUM.md` içinde. Sunucu
adresi oyuna girilene kadar ÇEVRİMİÇİ menüsü "sunucu henüz açılmadı" der, Wi-Fi modları çalışır.

## FAZ 4 — Canlı oyun

- ✅ Haftalık etkinlik: her hafta bir diyarın Hayatta Kalma arenası çift altın verir (haritada "HAFTALIK x2")
- ⏳ Sezonlar, etkinlik bölümleri (Fener Bayramı, Kış Festivali), yeni bölümler ve bosslar, kostüm setleri

## FAZ 5 — Gelir ve yayın (sen isteyince)

Reklam (isteğe bağlı ödüllü), kostüm paketleri, Play Store yayını.
