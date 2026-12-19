# Mağaza sayfası metinleri (TASLAK)

Karakter sınırları: başlık 30, kısa açıklama 80 (Play), uzun açıklama 4000; App Store'da alt başlık 30, anahtar kelimeler 100 (virgülle, boşluksuz). `python tools/store_content.py` denetler; yükleme betikleri (`tools/store_play.py`) metni buradan okur.

## Türkçe

**Başlık:** Yaratiko: Çiz ve Canlandır

**Kısa açıklama:** Kendi yaratığını çiz, canlansın! Besle, oyna, birlikte kelime öğren.

**Alt başlık (App Store):** Çiz, canlansın, kelime öğren

**Anahtar kelimeler (App Store):** çizim,boyama,yaratık,canavar,çocuk,okul öncesi,kelime,ingilizce,evcil hayvan,bakım,eğitici

**Uzun açıklama:**

Çocuğunuzun çizdiği yaratık ekranda canlanıyor!

Yaratiko'da çocuklar kendi yaratıklarını parça parça çiziyor: gövde, kafa, bacaklar, kanatlar, kuyruk… Göz ve ağız seçiyor, sonra yaratık zıplayarak hayata geliyor. Her çizgi çocuğun kendi elinden.

🎨 **Çiz ve canlandır.** Fırçalar, 12 renk, boya kovası, silgi, sihirli fırçalar (sim, tüy, neon, pul) ve hazır çıkartmalar. Zıpzıp, İki Ayaklı, Dört Ayaklı, Uçan ve Yüzen yaratıklar.

🍎 **Bakım.** Besle, yıka, uyut, sev. Yaratıklar büyür ve yeni numaralar öğrenir. İhtiyaçlar suçluluk yaratmaz: hiçbir yaratık üzülmez ya da kaybolmaz.

🗣 **Kelime öğren.** Her yemek, oyun ve dünya yeni kelimeler öğretir. Türkçe, İngilizce ya da iki dilli mod. Yaratıklar öğrendiklerini kendi sesleriyle tekrar eder.

🎲 **Mini oyunlar.** Balon Yakala, Saklambaç, Gölge Eşle, Dans Partisi ve her dünyanın kendi oyunu. Kaybetmek yok, ceza yok.

🥚 **Yaratık Ailesi.** İki yaratık bir araya gelince yumurtadan iki çizimin karışımı bir bebek doğar.

📚 **Yaratık Hikâyesi.** Çocuğun kendi yaratığının başrolde olduğu, sesli okunan resimli mini hikâyeler.

🌍 **7 dünya.** Çayır ücretsiz. Uzay, Okyanus, Dino Vadisi, Buz Diyarı, Şeker Kasabası ve Ateş Dağı ek dünyalar olarak açılabilir.

👪 **Ebeveynler için.** Reklam yok. Veri toplanmaz, her şey cihazda kalır. Ebeveyn kilidi, son 7 günün raporu, süre hatırlatıcı (süre dolunca yaratıklar uyumaya gider), kardeşler için ayrı profiller, yazdırılabilir boyama sayfası (PDF) ve yaratık kimlik kartı.

## English

**Title:** Yaratiko: Draw, Bring to Life

**Short description:** Draw your own creature and watch it come alive! Feed, play and learn words.

**Subtitle (App Store):** Draw it, watch it come alive

**Keywords (App Store):** drawing,coloring,creature,monster,kids,preschool,words,turkish,pet,care,educational,doodle

**Long description:**

The creature your child draws comes alive on screen!

In Yaratiko, children draw their own creature part by part: body, head, legs, wings, tail… They pick eyes and a mouth, and the creature jumps to life. Every line is their own.

🎨 **Draw and bring to life.** Brushes, 12 colours, paint bucket, eraser, magic brushes (glitter, fur, neon, scales) and ready-made stickers. Bouncy, two-legged, four-legged, flying and swimming creatures.

🍎 **Care.** Feed, wash, put to bed, cuddle. Creatures grow and learn new tricks. Needs never cause guilt: no creature ever gets sad or goes away.

🗣 **Learn words.** Every food, game and world teaches new words. English, Turkish or bilingual mode. Creatures repeat what they learned in their own little voice.

🎲 **Mini-games.** Balloon Catch, Hide and Seek, Shadow Match, Dance Party and a special game in every world. No losing, no penalties.

🥚 **Creature Family.** When two creatures get together, an egg hatches into a baby that mixes both drawings.

📚 **Creature Story.** Narrated picture stories starring your child's own creature.

🌍 **7 worlds.** The Meadow is free. Space, Ocean, Dino Valley, Ice Land, Candy Town and Fire Mountain can be added.

👪 **For parents.** No ads. No data collected; everything stays on the device. Parent gate, last-7-days report, time reminder (creatures go to sleep when time is up), separate profiles for siblings, printable colouring page (PDF) and creature ID card.

## Simge

Play Console'daki "Uygulama simgesi": `docs/magaza/icon_512.png` (512×512, tam kare, saydam köşe yok; köşeleri Play kendisi yuvarlar). Kaynağı `art/icon/icon_store.svg`; değişirse Godot'nun `Image.load_svg_from_string` çağrısıyla yeniden 512 px'e çizilir. Cihazdaki simge aynı yaratık: `art/icon/` altındaki uyarlanabilir katmanlar (`export_presets.cfg` içindeki `launcher_icons/*`).

## Ekran görüntüleri

`tests/StoreShots.tscn`, turun ekranlarından Google Play'e hazır 8 görsel üretir (1920×1080, 16:9), bir de Play'in her mağaza sayfası için zorunlu tuttuğu **öne çıkan görseli** (`one_cikan_1024x500.png`, 1024×500: solda "Yaratiko" ve "Çiz, canlansın!", sağda karalama ✨➜ canlı yaratık; kenarlara yakın bir şey yok). Her görselde mağaza dilinde kısa bir başlık ve tablet çerçevesi var. İlki karalama ile canlanan yaratığı yan yana koyar (spec 13). İlk ve son görselde "Reklamsız · İnternetsiz · Güvenli" rozeti var. Yazı tipi ve emojiler oyununkiyle aynı:

```bash
godot --path . --resolution 1920x1080 res://tests/Tour.tscn -- --test
godot --path . --resolution 1920x1080 res://tests/Tour.tscn -- --test --lang=en
godot --path . res://tests/StoreShots.tscn
```

Çıktı `build/magaza/tr/` ve `build/magaza/en/` altına yazılır (git dışında; İngilizce dosyaların adları da İngilizce: `01_draw_alive.png` … `08_parents.png`, `feature_1024x500.png`). Görseller şimdilik yer tutucu sanatla çekiliyor; gerçek sanat gelince aynı üç komutla yeniden üretilir. Başlıklar ve hangi ekranın kullanılacağı `StoreShots.gd` içindeki `SLIDES` listesinde.

App Store aynı 8 görseli iPhone 6,9" (2868×1320) ve iPad 13" (2752×2064) boyunda ister. Tur o boyutta çalışır
(ekranlar o cihazdaki gibi yerleşir; pencere ekrandan büyük olabilir), sonra aynı araç `--set` ile çağrılır:

```bash
godot --path . --resolution 2868x1320 res://tests/Tour.tscn -- --test
godot --path . --resolution 2868x1320 res://tests/Tour.tscn -- --test --lang=en
godot --path . res://tests/StoreShots.tscn -- --set=iphone69     # build/magaza/iphone69_tr, iphone69_en
# iPad için aynı üç komut --resolution 1720x1290 ve --set=ipad13 ile (Windows pencereyi ~1325 px'ten yükseğe
# açmıyor; 1720x1290 aynı 4:3 düzen, araç görseli 2752x2064'e büyütür)
python tools/store_content.py --apple
```

iPhone takımıyla birlikte Apple'ın ürün incelemesi için İngilizce mağaza paneli de yazılır
(`build/magaza/review_store_en.png`). Görsellerde saydamlık yok (Apple saydam görseli reddeder).

Seçilen ekranlar (başlık TR / EN):

1. Çizim ekranı + canlanan yaratık yan yana (`tour_02s_store_draw`, `tour_05s_store_alive`: tur bu iki ekranı Pıtpıt gizliyken çeker ve tuvalin / yaratığın yerini `tests/out/tour_rects.json` dosyasına yazar, görsel o bölgeye yakınlaşır): "Çiz, canlandır, büyüt!" / "Draw it, watch it live!"
2. Yuva'da birlikte yaşayan yaratıklar (`tour_23h_social`)
3. Besleme ve öğrenilen kelime (`tour_08_feed_word`)
4. Dans Partisi (`tour_18d_dance`)
5. Yaratık Ailesi yumurtası (`tour_27_family_egg`)
6. Hikâye sayfası (`tour_28_story_2`)
7. Dünya haritası, 7 dünya (`tour_23k_worlds_all`)
8. Ebeveyn Alanı (`tour_14_parent_zone`)

Kimlik kartı ve boyama sayfası (`tests/out/export_*.png`) ayrı birer görsel olarak da eklenebilir.

## Tanıtım videosu

Google Play'deki "Tanıtım videosu" bir YouTube bağlantısıdır; spec 13'ün en güçlü içeriği de "çizimim canlandı" videoları. `tools/make_promo.ps1` oyunun kendisinden yaklaşık 40 saniyelik bir video kaydeder, Türkçe ve İngilizce:

1. "Yaratiko" ve "Çiz, canlansın!" kartı, önünde zıplayan karalama bir yaratık
2. Bir karalama çizgi çizgi çizilir (parmak her dokunuşu gösterir), kova ile boyanır; kafa, bacak, kol; oynak gözler. Alt yazı: "Kendi yaratığını çiz..." / "Draw your own creature..."
3. Canlanma anı: parçalar birleşir, gözlerini açar, esner, merhaba der; isim zarı. "...ve canlansın!" / "...and watch it come alive!"
4. Yuva: ilk elmasını yer, "Elma" kelimesi, Pıtpıt "Sağlıklı! Güç verir!" der. "Besle, sev, kelimeleri birlikte öğrenin" / "Feed it, love it, learn words together"
5. Balon Yakala: Pıtpıt'ın istediği renkteki balonlar, 1, 2, 3. "Birlikte oynayın" / "Play together"
6. Uzay: herkes çok yükseğe zıplar. "Yeni dünyalara git" / "Visit new worlds"
7. Kapanış: ad, slogan, "Reklamsız · İnternetsiz · Güvenli" rozeti ve videodaki yaratıklar

```powershell
$env:GODOT = "C:\yol\Godot_v4.x_win64_console.exe"
./tools/make_promo.ps1
```

Çıktı: `build/promo/yaratiko_tanitim_tr.avi` ve `yaratiko_promo_en.avi` (1920×1080, 30 fps, oyunun müziği ve sesleriyle; YouTube .avi'yi olduğu gibi kabul eder). Kayıt Godot'nun Movie Maker kipiyle kare kare yapılır, yavaş bir bilgisayarda da akıcı çıkar (bu bilgisayarda iki video ~2 dakika). Pıtpıt'ın sözleri cihazın metin okuma sesiyle söylendiği için videoya girmez; balonları ve alt yazılar var. Gerçek seslendirme (`audio/voice/`) eklenince videoda o da duyulur. Sahne sırası, süreler ve alt yazılar `tests/PromoDriver.gd` içinde. Gerçek sanat gelince aynı komutla yeniden çekilir. Gerçek bir çocuğun çizimiyle çekilmiş bir telefon videosu yine de en iyisi; bu video onun yerini değil, mağaza sayfasının boşluğunu doldurur.
