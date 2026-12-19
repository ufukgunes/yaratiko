# Sanat rehberi: stil, ölçüler, dosya adları (spec §10)

Çizeri (ya da üretken araçla taslak çıkarıp elle temizleyeni) hedefler. Teslim edilecek her dosya, öncelik
sırasıyla: [sanat_listesi.csv](sanat_listesi.csv).

**Kısaca:**

- Oyun bugün her şeyi kendisi çiziyor: Pıtpıt ve dünyalar kodla, simgeler ve kelime resimleri emoji.
- Bir resim doğru adla `art/` altına konunca oyun onu kendi çiziminin yerine gösterir. Resmi olmayan her şey
  bugünkü gibi kalır, bu yüzden resimler tek tek gelebilir.
- Hepsi PNG.
- Listede 424 resim var: 401 temel, 23 isteğe bağlı. Teslim sırası önerisi:
  1. Pıtpıt'ın `idle` pozu
  2. düğme simgeleri ve ödül yıldızı
  3. Çayır arka planı
  4. yemekler
  5. gerisi

## Stil

- **Marka dili:** Fokurdi ile aynı. Yumuşak köşeli, düz renkli vektör çizim; pastel arka planlar, sıcak vurgular.
- **Çocuğun çizimi öne çıksın:** çocukların yaratıkları bu temiz dünyada "el yapımı" ve özel durur.
  - Arka planlar sade olsun, az ayrıntılı, orta ya da açık tonlarda.
  - Yaratıkların çevresinde beyaz bir çıkartma kenarı var. Beyaza çok yakın zeminlerde bu kenar kaybolur.
- **Kontur:** koyu mürekkep `#2E2335`. Kalın ve her yerde aynı kalınlıkta olsun: 256 px'lik bir resimde ~8 px.
- **Yazı yok:** oyun okuma bilmeyen çocuklar için yapıldı ve iki dilli. Resimlerde harf ya da rakam olmaz.
- **Çocuk güvenliği:** korkutucu ifade yok. Dinozor, volkan ve ateş de sevimli çizilir.

### Palet (oyundaki değerler)

| Ad | Renk | Nerede |
|---|---|---|
| Mürekkep | `#2E2335` | kontur, yazı |
| Krem | `#FFF6E3` | paneller, düğmeler |
| Turuncu | `#FF7A3D` | ✏️ düğmesi, seçili öğe |
| Yeşil | `#5CC26B` | onay düğmeleri |
| Gök | `#CDEBF7` | sade ekranlar |
| Pıtpıt'ın tüyü | `#FF9A4D`, gölgesi `#E07428` | Pıtpıt |

## 1. Profesör Pıtpıt: `art/pitpit/`

- Her poz için bir resim: **512×512 px**, saydam zemin.
  - Pıtpıt karenin ortasında ve **alt kenarına basar**.
  - Oyunda 120–200 px boyunda görünür, ince ayrıntı kaybolur.
- 8 poz (spec §10). Oyun hangi pozu kullanacağını cümleye göre kendisi seçer:

| Dosya | Poz | Ne zaman |
|---|---|---|
| `idle.png` | bekler | her zaman, başka pozun resmi yoksa da bu |
| `wave.png` | el sallar | merhaba, hoş geldin |
| `point.png` | bir şeyi gösterir | "elmayı sürükle", "çiz" gibi yönergeler |
| `think.png` | düşünür | soru sorarken |
| `happy.png` | sevinir | iyi bir şey olunca |
| `cheer.png` | kollar havada kutlar | büyüme, kazanma, yıldız |
| `wow.png` | şaşırır | yeni bir şey, kilitli dünya |
| `sleepy.png` | uykulu | gece, uyku saati |

- İlk teslim için yalnızca `idle.png` yeter. Resmi olmayan pozlarda `idle` görünür; kodla çizilmiş Pıtpıt ile
  karışmaz.
- İsteğe bağlı iki kare daha:
  - `<poz>_talk.png`: ağzı açık. Pıtpıt konuşurken oyun bu resimle pozun kendi resmini ritimle değiştirir.
  - `<poz>_blink.png`: gözleri kapalı. Birkaç saniyede bir, bir anlığına gösterilir.
- Zıplama, esneme ve konuşma balonu oyunun işi. Balon Pıtpıt'ın sağına, soluna ya da üstüne gelir.
- Spec §10'daki iskelet animasyonu ileride parça parça teslimle yapılabilir. Bu ilk adım poz resimleriyle.

## 2. Dünya arka planları: `art/backgrounds/`

- Her dünya için bir resim: `meadow` (Çayır), `space` (Uzay), `ocean` (Okyanus), `dino` (Dino Vadisi), `ice`
  (Buz Diyarı), `candy` (Şeker Kasabası), `lava` (Ateş Dağı).
- **1920×1440 px (4:3)**, saydam değil. İki katı da olur (3840×2880).
- **Zemin çizgisi y = 1000 px:** yaratıklar bu çizginin üstünde durur.
  - Oyun resmi ekranı dolduracak kadar büyütür. Zemin çizgisini de o sahnede yaratıkların bastığı yere getirir:
    Dev Ayak İzi'nde ekranın %62'si, Yuva'da %80'i, Lav Zıplama'da %90'ı.
  - Bu yüzden resim çizginin hem üstünde hem altında sürmeli: üstte gökyüzü, altta zemin.
- **Her ekranda görünen alan:** x 220–1700, y 490–1080.
  - Önemli şeyler bu kutunun içinde olsun: güneş, gezegen, dağın tepesi.
  - Kutunun dışı bazı ekranlarda (4:3 tablet, 21:9 telefon) ve sahnelerde kesilir.
- **Zemin çizgisinin çevresi sade kalsın:** yaratıklar, yemekler ve oyun nesneleri orada durur. Çizginin biraz
  altından (y ≈ 1040) aşağısını Yuva'nın düğme çubuğu örter.
- **Gece:** oyun resmin üstüne koyu bir perde çeker. Ayrı bir gece resmi gerekmez.
- **Hareket (isteğe bağlı):** `<dünya>_drift.png`, aynı ölçüde saydam bir resim (bulutlar, yıldızlar, balıklar).
  - Oyun onu yavaşça sola kaydırır ve baştan başlatır.
  - **Sol ve sağ kenarı yan yana gelince dikiş görünmemeli.**
  - Bugünkü kodla çizilmiş arka planlarda bulutlar, balıklar, kar ve kabarcıklar hareket ediyor. Resim gelince
    onlar kalkar; hareketi bu katman verir.
- **Bugünkü görünüm:** `godot --path . --audio-driver Dummy -s tests/bg_bench.gd` her dünyayı
  `tests/out/bg_<dünya>.png` olarak çizer. Renkler ve ögeler için bir çıkış noktası.

## 3. Simgeler: `art/icons/`

- **256×256 px**, saydam zemin.
- Yuvarlak düğmelerin içine konur. Düğmenin kendisini (daire, renk, kenar) oyun çizer, simge yalnızca içindeki
  resimdir.
  - Simge bugünkü emoji kadar görünür: düğme çapının yarısından biraz fazlası.
  - Karenin kenarlarında ~%10 boşluk bırak.
- Liste: [sanat_listesi.csv](sanat_listesi.csv), "Simge" grubu. "Şimdi" sütunu bugünkü emojiyi gösterir.
  - Yuva'nın düğme çubuğu: `draw`, `food`, `wash`, `night`, `toys`, `family`, `games`, `words`, `worlds`.
  - Yuva'nın çadırı `tent`: Yuva dolunca (12'den çok yaratık) sağ üstte çıkar, dinlenenler orada.
  - Geri, ev, tekrar, tamam ve kapat düğmeleri; çizim stüdyosunun araçları.
  - Mini oyunlar (`game_…`) ve dünyalar (`world_…`). Dünya simgeleri haritadaki adalarda, Yuva'daki kilitli
    dünya kapılarının üstünde ve çizim stüdyosunda görünür.
- Emoji kalanlar: çocukların profil simgeleri (hayvanlar), Yuva süsleri, çıkartma sekmeleri.

## 4. Yemekler ve kelime resimleri: `art/words/`

- **256×256 px**, saydam zemin. Nesne kareyi doldursun, kenarlarda ~%10 boşluk kalsın.
- Dosya adı kelimenin anahtarı: `apple.png`, `star_cookie.png`. Liste "Yemek" ve "Kelime" gruplarında.
- Nerede görünür:
  - yemek rafı (64 px; çocuk sürükleyip yaratığa yedirir)
  - kelime defteri
  - Gölge Eşle (170 px'e kadar)
  - yaratığın düşünce balonu (Yuva'da bir kelime söylediğinde, 44 px)
- `star.png` (Uzay'ın "yıldız" kelimesi) oyunun ödül yıldızı da olur: mini oyun kazanılınca beliren büyük yıldız
  (150 px), Yıldız Zıplama'da toplanan yıldızlar, kilitli çıkartmaların küçük yıldızı.
  - hikâye, mağaza önizlemesi, kimlik kartı
- **Gölge Eşle** resmi önce düz bir gölge olarak gösterir. Her şey siluetinden tanınmalı, benzer ikililer
  (kedi / kaplan, elma / domates) siluetten ayırt edilebilmeli.
  - Resmin içi tamamen opak olsun. Yarı saydam bir parlama ya da gölge, siluette açık bir leke olarak görünür.
- Sıra önerisi:
  1. Yemekler (75). Rafta büyük görünürler ve çocuk her gün onlara dokunur.
  2. Çayır'ın kelimeleri.
  3. Ücretli dünyaların kelimeleri.
- Cümle içindeki emojiler emoji kalır: Pıtpıt'ın balonu ya da "🍎 Elma!" gibi yazılar.

## 5. Kodla çizilmeye devam edenler

- **Göz ve ağız çıkartmaları (40):** göz kırpar, bakışını çevirir, çiğner, duyguya göre değişir. Düz bir resimle
  bunlar kaybolur. İstenirse katmanlı bir teslim konuşulabilir: göz akı, göz bebeği, kapak.
- **Çizim stüdyosunun hazır parça çıkartmaları ve sihirli fırçalar:** vektör olarak duruyorlar, çocuk üstlerini
  boyayabiliyor.
- **Uygulama simgesi** `art/icon/` altında, hazır (README).

## Teslim

1. Dosyaları `art/` altındaki klasörlerine koy: `pitpit/`, `backgrounds/`, `icons/`, `words/`.
   - Adlar küçük harfle, listedeki gibi olmalı.
   - Windows `Apple.png` ile `apple.png`'yi ayırmaz, telefon ayırır.
2. Editörü bir kez aç ya da `godot --headless --path . --import` çalıştır. Godot resimleri küçültmeye hazır
   ölçüleriyle içe aktarır.
3. `./run_tests.ps1` çalıştır. `Art` testi şunları söyler:
   - bilinmeyen dosya adı
   - yanlış en-boy oranı ya da çok küçük ölçü
   - saydam olmayan köşe (simge, kelime, Pıtpıt)
   - ya da dikişsiz kaymayan bir hareket katmanı
4. `godot --headless --path . -s res://tools/art_list.gd` listenin "Geldi" sütununu günceller.
5. Tur (`tests/Tour.tscn`, README) ekranların yeni resimlerle görüntülerini `tests/out/` altına yazar.

**Lisans:** her dosyanın nereden geldiği bir yerde kayıtlı olsun: kendi çizim, sipariş sözleşmesi ya da üretken
aracın kullanım şartları. Mağaza ve Families incelemesinde sorulabilir.
