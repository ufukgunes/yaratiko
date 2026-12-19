# Ses kayıtları — seslendirme rehberi

Yaratiko'da okuma bilmeyen çocuk her şeyi sesten anlar. Kayıt olmayan her satırı şimdilik cihazın konuşma sesi (TTS) okuyor. Bu ses cihazdan cihaza değişiyor, bazı tabletlerde Türkçe ses hiç yok. Kayıtlar gelince oyun onları kendiliğinden çalar, koda dokunmak gerekmez.

## Ne kaydedilecek

Liste: **[ses_kayit_listesi.csv](ses_kayit_listesi.csv)** (Excel'de açılır). Her satır bir kayıt; her kaydın Türkçe ve İngilizce hâli ayrı dosya.

| Grup | Satır | Kim / nasıl |
|---|---|---|
| Pıtpıt | 70 | Rehber karakter Profesör Pıtpıt: sıcak, neşeli, biraz şaşkın bir profesör. Kısa cümleler, gülümseyerek. |
| İskelet adı | 5 | Zıpzıp, İki Ayaklı… Çocuk kartı seçince duyar. Pıtpıt'ın sesiyle. |
| Kelime | 340 | Tek kelime: elma, roket, kardan adam… Net, yavaş, iki-üç yaşındaki birine öğretir gibi. Soru tonu yok, ünlem yok. |

Toplam **419 satır × 2 dil = 838 dosya**. Türkçe ve İngilizce iki ayrı seslendirmen olabilir; aynı dilde tek ses olsun.

Listede olmayanlar her zaman TTS ile okunur, kaydına gerek yok: içine oyun sırasında bir ad, renk ya da sayı giren 7 Pıtpıt cümlesi ("Bebek %s geldi!") ve hikâye sayfaları.

## Yaratık sesleri (isteğe bağlı, dilden bağımsız)

Yaratıklar bugün sentezlenmiş bir "anlamsız dil" konuşuyor. Spec 6.5'teki gibi kısa hece kayıtları gelince onları
kullanırlar. Her yaratık heceleri kendi perdesinde söyler: bebekken ince, büyüdükçe kalın.

- **Heceler:** `audio/creature/syllables/<hece>.ogg`. On iki hece: ba, bo, bi, mu, zi, zu, ka, pi, lo, nu, ti, po.
  - En az ikisi gelince oyun gevezeliği (2–4 hece) ve "merhaba"yı (iki hece, ikincisi daha ince) bunlardan kurar.
  - Her hece kısa (0,15–0,3 sn), neşeli ve düz perdede olsun. Perdeyi oyun değiştirir. Soru ya da ünlem tonu yok.
- **Bütün sesler:** `audio/creature/<ad>.ogg`. Gelen her ses, o anın sentezlenmiş sesinin yerini alır:

| Dosya | Ne zaman |
|---|---|
| `giggle.ogg` | kıkırdama: sevilince, mutlu olunca |
| `hello.ogg` | selam: yeni yaratık, uyanma (yoksa hecelerden kurulur) |
| `babble.ogg` | gevezelik (yoksa hecelerden kurulur) |
| `happy.ogg` | sevinç, yemek bitince |
| `yuck.ogg` | "iyy!": sevmediği yemek |
| `yawn.ogg` | esneme: doğunca, uykusu gelince |
| `sing.ogg` | kısa bir "la la" ezgisi (son evrede şarkı söyler) |
| `jump.ogg` | "hop!" |
| `munch.ogg` | çiğneme |
| `rumble.ogg` | karın guruldaması (acıkınca) |
| `whee.ogg` | "viii!": uçarken (son evre) |

- Biçim aşağıdakiyle aynı: OGG Vorbis, mono. WAV da olur.
- Bu sesler dile bağlı değil, tek takım yeter. Seslendirmenin sonunda aynı kişi oyuncu bir sesle kaydedebilir.
- Testler (`Speech`) kayıtlı hecelerden gevezelik kurulduğunu ve perdenin yaratığa göre değiştiğini denetler.

## Müzik (isteğe bağlı)

Müzik de bugün oyunun içinde sentezleniyor (spec 10): her dünyaya bir döngü, gece için bir ninni, yaratık canlanınca
kısa bir jingle. Bestelenmiş parçalar gelince oyun onları çalar, gelmeyenler sentez kalır.

| Dosya | Ne |
|---|---|
| `audio/music/meadow.ogg` | Çayır: neşeli, hafif, akustik |
| `audio/music/space.ogg` | Uzay: yavaş, rüya gibi, yankılı |
| `audio/music/ocean.ogg` | Okyanus: sakin, dalgalı, tıngırtılı |
| `audio/music/dino.ogg` | Dino Vadisi: tok davullu, iri adımlı ama neşeli |
| `audio/music/ice.ogg` | Buz Diyarı: çanlı, parıltılı |
| `audio/music/candy.ogg` | Şeker Kasabası: hızlı, oyunbaz |
| `audio/music/lava.ogg` | Ateş Dağı: sıcak, ritimli, azıcık gizemli |
| `audio/music/lullaby.ogg` | Gece ve uyku vakti: yavaş bir müzik kutusu ninnisi |
| `audio/music/jingle.ogg` | Canlanma anı: 2–3 sn, parlak bir "ta-daa!" (bir kez çalar, döngü değil) |

- Döngüler 30 sn–2 dk, **dikişsiz**: son ölçü ilk ölçüye kesintisiz bağlansın. Oyun dosyayı baştan sona döndürür,
  başta ya da sonda sessizlik bırakmayın.
- Sözsüz, sakin bir dolgu. Pıtpıt ve kelimeler müziğin üstünde duyulmalı, ani yüksek sesler yok.
- OGG Vorbis; stereo olabilir. Ses seviyesi aşağıdaki konuşma kayıtlarıyla aynı (ortalama ~−16 LUFS). Oyun müziği
  konuşmadan kısık çalar. Jingle çalarken döngü biraz daha kısılır, bitince geri gelir.
- Testler (`Speech`) kayıtlı döngünün döndüğünü, jingle'ın bir kez çaldığını, kaydı olmayan dünyanın sentezle
  sürdüğünü ve dosya adlarını denetler.

## Küçük sesler (isteğe bağlı)

Dokunma, patlama, yıldız gibi kısa sesler de oyunda sentezleniyor. Kayıt gelirse yerini alır:

| Dosya | Ne zaman |
|---|---|
| `audio/sfx/tap.ogg` | düğmeye dokunma: çok kısa, yumuşak bir "bop" |
| `audio/sfx/pop.ogg` | Balon Yakala'da balon yakalanınca |
| `audio/sfx/star.ogg` | oyun kazanılınca yıldız (Yıldız Zıplama'da her yıldızda biraz ince çalar) |
| `audio/sfx/crack.ogg` | yumurta çatlaması (her dokunuşta biraz daha ince) |
| `audio/sfx/blup.ogg` | kova boyayı dökünce |
| `audio/sfx/stick.ogg` | çıkartma yapıştırınca |

- Hepsi 0,05–0,7 sn, başında sessizlik olmadan. Oyun onları konuşmadan kısık, her seferinde perdesini biraz
  değiştirerek çalar; sıkıcı tekrar olmaz.
- Lisanslı bir ses kütüphanesinden de gelebilir: lisans ticari kullanıma izin vermeli.

## Dosya biçimi

- **OGG Vorbis**, mono, 44,1 ya da 48 kHz, kalite 4–5 (Audacity: Dışa aktar → OGG, kalite 5).
- Başta en çok ~50 ms, sonda ~150 ms sessizlik. Uzun sessizlik oyunda gecikme gibi duyulur.
- Ses seviyesi bütün dosyalarda aynı: tepe en çok −1 dBFS, ortalama ~−16 LUFS (Audacity: Efekt → Ses Yüksekliği Normalleştirme).
- Ağız sesi, nefes, oda yankısı temizlenmiş olsun. Müzik ya da efekt yok.

## Dosya adları

Ad tam olarak listedeki **Anahtar** sütunu + `.ogg`, büyük/küçük harf dahil:

```
audio/voice/tr/apple.ogg
audio/voice/en/apple.ogg
audio/voice/tr/PIT_DRAW_body.ogg
audio/voice/en/ice_cream.ogg
```

Windows `Apple.ogg` ile `apple.ogg`'u aynı dosya sayar, telefon saymaz: yanlış harfli dosya bilgisayarda çalışır, telefonda sessizce TTS'e düşer. Testler bunu yakalar (aşağıda).

## İki dilli mod

Ebeveyn "İki dilli" seçince oyun önce İngilizce sonra Türkçe kaydı çalar. Bir satırın iki dosyasından biri eksikse o satır iki dilde de TTS'e düşer. Yani tek dil modunda bir dilin kayıtları yeter, iki dilli mod için iki dil de tamamlanmalı.

## Dosyalar gelince

```bash
python tools/voice_list.py --check     # kaç satır kaydedildi, kaç eksik
godot --headless --path . --import      # Godot dosyaları içe aktarır
./run_tests.ps1                         # "Keys" testi yanlış adlı dosyaları yazar
python tools/voice_list.py              # listeyi yeniden üretir ("TR kayıt" / "EN kayıt" sütunları dolar)
```

Yeni bir kelime ya da Pıtpıt cümlesi eklenince de `python tools/voice_list.py` listeyi günceller.
