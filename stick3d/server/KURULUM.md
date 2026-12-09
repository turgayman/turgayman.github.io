# Çevrimiçi sunucu (relay) kurulumu

Oyun iki telefonu kilit adımla (lockstep) çalıştırır. İnternette telefonlar birbirine doğrudan
ulaşamadığı için ikisi de bu küçük sunucuya bağlanır, sunucu mesajları karşı tarafa aktarır.
Ayrıca haftalık Hayatta Kalma sıralamasını tutar. Oyun durumunu hesaplamaz, bu yüzden çok
hafiftir: en küçük sanal makine yüzlerce eşzamanlı maçı taşır.

## Seçenek A: Fly.io (önerilen, kart ister ama küçük makine çok ucuz)

1. https://fly.io hesabı aç, `flyctl` kur.
2. Bu klasörde:
   ```
   fly launch --copy-config --no-deploy   # app adını sor, istediğin adı ver
   fly volumes create relaydata --size 1  # sıralama tablosu kalıcı olsun
   ```
   `fly.toml` dosyasına şunu ekle:
   ```
   [mounts]
     source = "relaydata"
     destination = "/data"
   ```
3. `fly deploy`
4. Adres: `wss://<app-adı>.fly.dev`

## Seçenek B: Render.com (ücretsiz katman, boşta uyur)

New → Web Service → bu depo, kök klasör `stick3d/server`, Docker ortamı. Ücretsiz katman 15 dk
boşta kalınca uyur; ilk bağlanan 30-60 sn bekler. Adres: `wss://<servis-adı>.onrender.com`.
Ücretsiz katmanda disk kalıcı değildir: haftalık tablo yeniden başlatınca sıfırlanır.

## Seçenek C: Herhangi bir Linux sunucu

```
pip install -r requirements.txt
PORT=8080 DATA=/var/lib/stick3d python3 relay.py
```
Önüne TLS veren bir ters vekil (Caddy/nginx) koy: Android ve web sürümü `wss://` ister.

## Oyuna bağlamak

`scripts/net.gd` içindeki `DEFAULT_SERVER` değerine adresi yaz (ör. `wss://stick3d-relay.fly.dev`)
ve yeni APK derle. Denemek için oyun `--server=ws://...` komut satırı argümanını ya da
`user://online.cfg` dosyasını (`[online] server="..."`) da okur.

## Yerelde deneme

```
python3 relay.py                       # 8080'de dinler, /health "ok" döner
godot --path .. -- --server=ws://127.0.0.1:8080
```
