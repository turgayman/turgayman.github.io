extends RefCounted
## Everything that can be owned, bought or earned: cosmetics, daily rewards, missions,
## achievements, ship parts and the wheel. Pure data; meta.gd keeps the player's progress.

## Cosmetics. cat: skin, hat, trail, death. price: gold (0 = free / starter).
## stars: unlocks for free at that many bonus stars (skins and the first trails).
const ITEMS := [
	{"id": "green", "cat": "skin", "name": "Yeşil", "price": 0},
	{"id": "beige", "cat": "skin", "name": "Kum", "price": 300, "stars": 3},
	{"id": "pink", "cat": "skin", "name": "Pembe", "price": 450, "stars": 6},
	{"id": "purple", "cat": "skin", "name": "Mor", "price": 600, "stars": 10},
	{"id": "yellow", "cat": "skin", "name": "Altın", "price": 900, "stars": 15},

	{"id": "hat_none", "cat": "hat", "name": "Şapka yok", "price": 0},
	{"id": "hat_flower", "cat": "hat", "name": "Papatya", "price": 120},
	{"id": "hat_party", "cat": "hat", "name": "Parti Külahı", "price": 150},
	{"id": "hat_cap", "cat": "hat", "name": "Kep", "price": 200},
	{"id": "hat_horns", "cat": "hat", "name": "Boynuzlar", "price": 250},
	{"id": "hat_phones", "cat": "hat", "name": "Kulaklık", "price": 350},
	{"id": "hat_crown", "cat": "hat", "name": "Taç", "price": 500},
	{"id": "hat_top", "cat": "hat", "name": "Silindir", "price": 450},
	{"id": "hat_pirate", "cat": "hat", "name": "Korsan", "price": 550},
	{"id": "hat_wizard", "cat": "hat", "name": "Büyücü", "price": 650},
	{"id": "hat_halo", "cat": "hat", "name": "Hale", "price": 800},

	{"id": "trail_none", "cat": "trail", "name": "İz yok", "price": 0},
	{"id": "trail_bubbles", "cat": "trail", "name": "Baloncuk", "price": 200},
	{"id": "trail_hearts", "cat": "trail", "name": "Kalpler", "price": 350},
	{"id": "trail_fire", "cat": "trail", "name": "Ateş", "price": 450},
	{"id": "trail_sparkle", "cat": "trail", "name": "Yıldız Tozu", "price": 600, "stars": 20},
	{"id": "trail_rainbow", "cat": "trail", "name": "Gökkuşağı", "price": 1200, "stars": 28},

	{"id": "death_goo", "cat": "death", "name": "Sümük", "price": 0},
	{"id": "death_confetti", "cat": "death", "name": "Konfeti", "price": 250},
	{"id": "death_stars", "cat": "death", "name": "Yıldız Patlaması", "price": 400},
	{"id": "death_hearts", "cat": "death", "name": "Kalp Yağmuru", "price": 400},
	{"id": "death_coins", "cat": "death", "name": "Altın Saçma", "price": 700},
]

const CATS := [
	{"id": "skin", "name": "Renk", "default": "green"},
	{"id": "hat", "name": "Şapka", "default": "hat_none"},
	{"id": "trail", "name": "İz", "default": "trail_none"},
	{"id": "death", "name": "Efekt", "default": "death_goo"},
]

## 7-day login calendar; day 7 also gives a chest.
const DAILY := [50, 75, 100, 125, 150, 200, 300]

## Daily mission templates. kind is the event counted; n options; reward per option.
const MISSIONS := [
	{"kind": "clear", "n": [3, 5], "reward": [40, 70], "text": "%d bölüm bitir"},
	{"kind": "coins", "n": [60, 120], "reward": [40, 80], "text": "%d altın topla"},
	{"kind": "nodeath", "n": [1, 2], "reward": [50, 90], "text": "%d bölümü hiç ölmeden bitir"},
	{"kind": "star", "n": [1, 2], "reward": [50, 90], "text": "%d bonus yıldız al"},
	{"kind": "rank_s", "n": [1, 2], "reward": [60, 100], "text": "%d bölümde S derecesi al"},
	{"kind": "flag", "n": [5, 10], "reward": [30, 60], "text": "%d kontrol noktası geç"},
	{"kind": "spend", "n": [100, 300], "reward": [30, 60], "text": "Mağazada %d altın harca"},
	{"kind": "daily", "n": [1, 1], "reward": [60, 80], "text": "Günün Bölümü'nü %d kez bitir"},
	{"kind": "endless_m", "n": [150, 300], "reward": [50, 90], "text": "Sonsuz Koşu'da toplam %d metre koş"},
	{"kind": "boss", "n": [1, 2], "reward": [80, 140], "text": "%d boss yen"},
	{"kind": "stomp", "n": [5, 12], "reward": [40, 80], "text": "%d düşmanın üstüne zıpla"},
	{"kind": "gift", "n": [2, 4], "reward": [40, 80], "text": "%d hediye kutusu aç"},
	{"kind": "gem", "n": [3, 6], "reward": [40, 80], "text": "%d değerli taş topla"},
]
const MISSION_BONUS := "chest"  # finishing all three of the day

## Achievements: stat counter thresholds with gold rewards.
const ACHIEVEMENTS := [
	{"id": "clear1", "stat": "clears", "n": 1, "gold": 30, "name": "İlk Kristal", "desc": "Bir bölüm bitir"},
	{"id": "clear10", "stat": "clears", "n": 10, "gold": 80, "name": "Yolcu", "desc": "10 bölüm bitir"},
	{"id": "clear32", "stat": "clears", "n": 32, "gold": 200, "name": "Gezgin", "desc": "32 bölüm bitir"},
	{"id": "clear100", "stat": "clears", "n": 100, "gold": 500, "name": "Usta Gezgin", "desc": "100 bölüm bitir"},
	{"id": "daily1", "stat": "dailies", "n": 1, "gold": 50, "name": "Günaydın", "desc": "Günün Bölümü'nü bitir"},
	{"id": "daily7", "stat": "dailies", "n": 7, "gold": 200, "name": "Her Gün Buradayım", "desc": "7 farklı günün bölümünü bitir"},
	{"id": "run100", "stat": "endless_best", "n": 100, "gold": 60, "name": "Koşucu", "desc": "Sonsuz Koşu'da 100 metre"},
	{"id": "run300", "stat": "endless_best", "n": 300, "gold": 150, "name": "Fırtınadan Hızlı", "desc": "Sonsuz Koşu'da 300 metre"},
	{"id": "run600", "stat": "endless_best", "n": 600, "gold": 400, "name": "Durdurulamaz", "desc": "Sonsuz Koşu'da 600 metre"},
	{"id": "world1", "stat": "worlds", "n": 1, "gold": 150, "name": "Vadi Kurtarıldı", "desc": "Zehir Kütlesi'ni yen"},
	{"id": "world2", "stat": "worlds", "n": 2, "gold": 200, "name": "Çölün Efendisi", "desc": "Kum Yutan'ı yen"},
	{"id": "world3", "stat": "worlds", "n": 3, "gold": 250, "name": "Buz Kıran", "desc": "Buz İğnesi'ni yen"},
	{"id": "world4", "stat": "worlds", "n": 4, "gold": 400, "name": "Son Kristal", "desc": "Magma Lordu'nu yen"},
	{"id": "star1", "stat": "stars", "n": 1, "gold": 30, "name": "Parıltı", "desc": "Bir bonus yıldız al"},
	{"id": "star10", "stat": "stars", "n": 10, "gold": 120, "name": "Yıldız Avcısı", "desc": "10 bonus yıldız al"},
	{"id": "star32", "stat": "stars", "n": 32, "gold": 400, "name": "Gökyüzü", "desc": "32 yıldızın hepsini al"},
	{"id": "s1", "stat": "s_ranks", "n": 1, "gold": 40, "name": "Hızlı", "desc": "Bir S derecesi al"},
	{"id": "s10", "stat": "s_ranks", "n": 10, "gold": 150, "name": "Şimşek", "desc": "10 S derecesi al"},
	{"id": "s32", "stat": "s_ranks", "n": 32, "gold": 500, "name": "Işık Hızı", "desc": "32 S derecesi al"},
	{"id": "nd1", "stat": "nodeath", "n": 1, "gold": 40, "name": "Dikkatli", "desc": "Bir bölümü ölmeden bitir"},
	{"id": "nd10", "stat": "nodeath", "n": 10, "gold": 150, "name": "Ölümsüz", "desc": "10 bölümü ölmeden bitir"},
	{"id": "coin100", "stat": "coins", "n": 100, "gold": 30, "name": "Cebinde Para", "desc": "100 altın topla"},
	{"id": "coin1000", "stat": "coins", "n": 1000, "gold": 150, "name": "Hazine", "desc": "1.000 altın topla"},
	{"id": "coin5000", "stat": "coins", "n": 5000, "gold": 400, "name": "Altın Dağı", "desc": "5.000 altın topla"},
	{"id": "death10", "stat": "deaths", "n": 10, "gold": 20, "name": "Sümüklü", "desc": "10 kez öl"},
	{"id": "death100", "stat": "deaths", "n": 100, "gold": 80, "name": "Pes Etmez", "desc": "100 kez öl"},
	{"id": "death500", "stat": "deaths", "n": 500, "gold": 250, "name": "Kahraman Sümük", "desc": "500 kez öl"},
	{"id": "flag25", "stat": "flags", "n": 25, "gold": 50, "name": "Bayraktar", "desc": "25 kontrol noktası geç"},
	{"id": "buy1", "stat": "bought", "n": 1, "gold": 30, "name": "Alışverişçi", "desc": "Mağazadan bir şey al"},
	{"id": "buy10", "stat": "bought", "n": 10, "gold": 200, "name": "Moda İkonu", "desc": "10 eşya al"},
	{"id": "ship1", "stat": "ship", "n": 1, "gold": 50, "name": "Tamirci", "desc": "Gemide bir parçayı onar"},
	{"id": "ship9", "stat": "ship", "n": 9, "gold": 200, "name": "Mühendis", "desc": "Gemiyi 9 kez geliştir"},
	{"id": "ship18", "stat": "ship", "n": 18, "gold": 600, "name": "Uçuşa Hazır", "desc": "Gemiyi tamamen geliştir"},
	{"id": "streak7", "stat": "streak", "n": 7, "gold": 150, "name": "Sadık Dost", "desc": "7 gün üst üste gel"},
	{"id": "chest5", "stat": "chests", "n": 5, "gold": 100, "name": "Sandık Avcısı", "desc": "5 sandık aç"},
	{"id": "spin10", "stat": "spins", "n": 10, "gold": 100, "name": "Şanslı", "desc": "Çarkı 10 kez çevir"},
	{"id": "mission10", "stat": "missions", "n": 10, "gold": 150, "name": "Görev Adamı", "desc": "10 günlük görev bitir"},
	{"id": "boss1", "stat": "bosses", "n": 1, "gold": 60, "name": "İlk Zafer", "desc": "Bir boss yen"},
	{"id": "boss16", "stat": "bosses", "n": 16, "gold": 400, "name": "Boss Avcısı", "desc": "16 boss yen"},
	{"id": "tower8", "stat": "tower", "n": 8, "gold": 250, "name": "Kule Tırmanıcısı", "desc": "Boss Kulesi'nde 8 kat çık"},
	{"id": "tower32", "stat": "tower", "n": 32, "gold": 1500, "name": "Kule Fatihi", "desc": "Boss Kulesi'nin 32 katını bitir"},
	{"id": "stomp50", "stat": "stomps", "n": 50, "gold": 150, "name": "Ezici", "desc": "50 düşmanın üstüne zıpla"},
	{"id": "gift10", "stat": "gifts", "n": 10, "gold": 120, "name": "Hediye Avcısı", "desc": "10 hediye kutusu aç"},
]

## The crashed ship: six parts, three upgrades each. bonus: what each level gives.
const SHIP := [
	{"id": "hull", "name": "Gövde", "cost": [150, 450, 1000], "bonus": "Gemi parlıyor"},
	{"id": "engine", "name": "Motor", "cost": [250, 600, 1300], "bonus": "Bölüm sonu altın +%d%%", "per": 10},
	{"id": "antenna", "name": "Anten", "cost": [200, 500, 1100], "bonus": "Altın mıknatısı +%d", "per": 1},
	{"id": "cockpit", "name": "Kokpit", "cost": [200, 550, 1200], "bonus": "Günlük ödül +%d%%", "per": 25},
	{"id": "wings", "name": "Kanatlar", "cost": [300, 700, 1500], "bonus": "Gemi uçabilir"},
	{"id": "garden", "name": "Bahçe", "cost": [120, 350, 800], "bonus": "Çiçekler açıyor"},
]

## Wheel slices: gold amounts, "chest" gives a chest.
const WHEEL := [25, 60, 40, 150, 30, "chest", 80, 250]


static func item(id: String) -> Dictionary:
	for it in ITEMS:
		if it["id"] == id:
			return it
	return {}


static func items_in(cat: String) -> Array:
	var out: Array = []
	for it in ITEMS:
		if it["cat"] == cat:
			out.append(it)
	return out
