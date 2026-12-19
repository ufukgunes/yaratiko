# Yaratiko — Ürün & Oyun Tasarım Dokümanı (v0.1)

> **Slogan (TR):** Yaratiko – Çiz, Canlandır, Büyüt
> **Slogan (EN):** Yaratiko – Draw It, Watch It Live
> **Yayıncı:** Güneş Labs / idilplay
> **Platform:** Android + iOS (Godot 4, 2D, tamamen çevrimdışı)
> **Hedef yaş:** 4–9 (çekirdek: 5–8)
> **Gelir modeli:** Ücretsiz indirme + tek seferlik içerik paketleri (non-consumable IAP), reklamsız
> **Kardeş uygulama:** Fokurdi (aynı marka dili, aynı ebeveyn deneyimi)
> **Durum:** Konsept / spec — Aralık 2026

---

## 1. Tek Cümlede Yaratiko

**Çocuk kendi yaratığını çizer, yaratık ekranda canlanıp yürümeye, zıplamaya, konuşmaya başlar; çocuk onu besler, oynatır, büyütür ve bu sırada yaratığıyla birlikte yeni kelimeler öğrenir.**

### Neden işe yarar?
| Kim | Ne görür |
|---|---|
| **Çocuk** | "BENİM çizdiğim şey yaşıyor!" — sahiplik, şaşkınlık, bakım içgüdüsü, koleksiyon |
| **Ebeveyn** | Yaratıcılık + ince motor beceri + kelime öğrenimi (TR/EN), reklamsız, suçluluk ve baskı yaratmayan bakım |
| **Sen** | İçerik = habitat + yiyecek + parça çıkartmaları + kelime seti; çizim motoru bir kez yazılır, paketler veriyle büyür |

### Temel tasarım ilkeleri
1. **Her çizim canlanır.** Karalama, yamuk, minicik — fark etmez. "Başarısız çizim" yoktur.
2. **Suçluluk yok.** Yaratık asla ölmez, hastalanmaz, kaçmaz. Uzun süre gelinmezse sadece uyuyor olur ve çocuk gelince sevinir.
3. **Okuma gerekmez.** Her şey ikon, ses ve animasyonla anlaşılır.
4. **Çevrimdışı ve gizli.** Çizimler cihazdan çıkmaz (ebeveyn izin vermedikçe).

---

## 2. Rehber Karakter: Profesör Pıtpıt

Yaratikolar çocuğun eseri olduğu için sabit bir maskota ihtiyaç var: çocuğu yönlendiren, uygulamanın "yüzü" olan bir karakter.

- **Kim:** Yuvarlak gözlüklü, kalem şeklinde kuyruğu olan minik bir "yaratık bilimcisi" (tüylü, turuncu).
- **Görevi:** Onboarding, çizim ipuçları, yeni habitatları tanıtma, ebeveyne gösterilecek ekranlar.
- **Replikleri:** "Vay! Bu kanatlar harika!", "Bence acıktı!", "Yeni bir dünya keşfetmeye hazır mısın?"
- **Fokurdi bağlantısı (ileride):** Pıtpıt'ın laboratuvarında Fokurdi de durur → çapraz tanıtım.

> İsim önerisi taslaktır; Pıtpıt / Pofuduk / Profesör Kalemo alternatifleri değerlendirilebilir.

---

## 3. Çekirdek Döngü

```
   ÇİZ  ──►  CANLANDIR  ──►  BAKIM (besle, yıka, uyut)  ──►  OYNA (mini oyunlar)
    ▲                                                            │
    │                                                            ▼
 Yeni parça / habitat açılır  ◄──  YILDIZ ⭐ + KELİME  ◄──  BÜYÜME (bebek → genç → büyük)
```

### 3.1 Yaratiko oluşturma akışı (≈ 2–4 dakika)

**Adım 1 — Gövde tipi seç (iskelet)**
Büyük resimli kartlar, yazısız:
| Tip | Hareket | Animasyon iskeleti |
|---|---|---|
| 🟢 **Zıpzıp** (tek parça blob) | Zıplar, yayılır, jöle gibi sallanır | Tek parça + jöle shader |
| 🚶 **İki Ayaklı** | Yürür, el sallar | Gövde + kafa + 2 bacak + 2 kol |
| 🐾 **Dört Ayaklı** | Koşar, kuyruk sallar | Gövde + kafa + 4 bacak + kuyruk |
| 🦋 **Uçan** | Süzülür, kanat çırpar | Gövde + kafa + 2 kanat |
| 🐟 **Yüzen** | Dalgalanarak yüzer | Gövde + kuyruk yüzgeci (ücretli: Okyanus) |

> 4–5 yaş için varsayılan **Zıpzıp**: tek çizim, en hızlı ödül.

**Adım 2 — Parçaları çiz**
- Her parça kendi **çizim alanında** çizilir (kesik çizgili hayalet şablon yol gösterir ama zorunlu değildir).
- Araçlar: 3 kalınlıkta fırça, 12 renk paleti, **boya kovası** (kapalı alanı doldurur), silgi, geri al.
- Parça sırası ekranın üstünde ikonlu ilerleme çubuğu: Gövde → Kafa → Bacaklar → (Kuyruk/Kanat).
- Bacaklar/kollar için **"bir tanesini çiz, diğeri kopyalansın"** seçeneği (küçükler için).

**Adım 3 — Göz ve ağız tak**
- Hazır çıkartma gözler (oynak gözler, uykulu, kocaman, tek göz, üç göz…) ve ağızlar.
- Sürükle-bırak ile kafaya yerleştirilir. **Gözler canlılık hissinin %50'sidir**: göz kırpar, parmağı takip eder.

**Adım 4 — CANLANMA ANI** ⚡
- Profesör Pıtpıt sihirli kalemini sallar, parçalar birleşir, yaratık titrer, gözlerini açar, esner ve ilk sesini çıkarır.
- Bu an uygulamanın **en önemli 5 saniyesidir**: müzik, parıltı, kamera yakınlaşması.

**Adım 5 — İsim ver**
- Klavye yok: **İsim zarı** 🎲 — hece kombinasyonları (Bo-bo, Zu-zi, Pi-mo, Ka-ru…) sesli okunur, çocuk beğendiğinde durdurur.
- Ebeveyn kilidiyle isteğe bağlı yazarak isim verme.

### 3.2 Bakım
| Eylem | Mekanik | Öğrenme |
|---|---|---|
| 🍎 **Besle** | Yiyeceği yaratığın ağzına sürükle; yaratık çiğner, sevdiği/sevmediği yemeğe komik tepki verir | Yiyecek adları (TR/EN), sağlıklı-tatlı ayrımı |
| 🛁 **Yıka** | Köpük + su; yaratık gıdıklanır, renkleri parlar | Vücut kelimeleri (kulak, ayak, kuyruk) |
| 😴 **Uyut** | Işığı kapat, ninni; uyurken rüya baloncuğu çıkar | Gece-gündüz, sakinleşme rutini |
| 🤗 **Sev** | Dokununca kıkırdar, gıdıklanır, zıplar | — |

- **Mutluluk göstergesi:** Sayı yok; yaratığın yüz ifadesi ve etrafındaki küçük kalpler.
- **Asla ceza yok:** Aç kalırsa sadece karnı gurulduyor ve yemeği işaret ediyor.

### 3.3 Oyna — mini oyunlar (30–60 sn)
| Mini oyun | Açıklama | Beceri |
|---|---|---|
| 🎈 **Balon Yakala** | Yaratık düşen balonları yakalar (çocuk yönlendirir) | El-göz koordinasyonu, renk/sayı (sesli: "3 kırmızı balon!") |
| 🙈 **Saklambaç** | Yaratık sahnede saklanır, çocuk bulur | Dikkat, mekân (altında/arkasında/içinde — TR/EN) |
| 🎵 **Dans Partisi** | Çocuk ritme dokunur, yaratık dans eder | Ritim |
| 🧩 **Gölge Eşle** | Yaratığın gölgesine uyan eşyayı bul | Görsel eşleştirme |

Her mini oyun ⭐ yıldız verir. Yıldızlar **satılmaz**, sadece oynayarak kazanılır.

### 3.4 Büyüme
- **3 evre:** Bebek → Genç → Büyük. Her evrede yaratık %20 büyür, sesi kalınlaşır, yeni bir hareket öğrenir (takla, uçma, şarkı söyleme).
- Büyüme **etkileşim sayısına** bağlıdır (gerçek zamanlı bekleme yok; sayaç/zamanlayıcı yok).
- Büyük evreye ulaşınca: **"Yaratiko Kimlik Kartı"** (adı, çizildiği tarih, en sevdiği yemek, bildiği kelimeler) — ebeveyn alanından yazdırılabilir/kaydedilebilir.

### 3.5 Kelime öğrenme katmanı
- Yaratık **konuşmayı çocukla birlikte öğrenir**: her yeni yiyecek, eşya, oyun kelimesi yaratığın **Kelime Defteri**'ne eklenir.
- Yaratık öğrendiği kelimeleri rastgele anlarda kendi sesiyle tekrar eder: *"Elma! Apple! Mmm!"*
- **Dil modları** (ebeveyn ayarı): sadece TR · sadece EN · **İki dilli** (önce EN sonra TR).
- Ebeveyn raporunda: "Bobo bu hafta 18 kelime öğrendi" → asıl öğrenen çocuk olduğu için ebeveyne çok güçlü bir mesaj.
- **Enkido bağlantısı:** Kelime sistemi ileride Enkido'nun (çocuk İngilizce uygulaması) içerik altyapısıyla paylaşılabilir.

### 3.6 Koleksiyon: Yaratiko Yuvası
- Çocuğun tüm yaratıkları **Yuva** ekranında birlikte yaşar; birbirleriyle oynar, kucaklaşır, beraber dans eder.
- Yaratık sayısı **sınırsız** (slot satışı yok — çocuğun kendi eserini "yer yok" diye silmesi kötü bir deneyim).
- Yuva'yı mobilya/oyuncak çıkartmalarıyla süsleme (yıldızlarla açılır).

---

## 4. İçerik: Habitatlar

| # | Habitat | Durum | İçerik |
|---|---|---|---|
| 0 | 🌼 **Çayır** | Ücretsiz | Zıpzıp + İki Ayaklı + Dört Ayaklı + Uçan iskeletleri, 15 yiyecek, 4 mini oyun, 40 göz/ağız çıkartması, temel kelime seti (~80 kelime) |
| 1 | 🚀 **Uzay** | Ücretli (MVP) | Uzay yiyecekleri (yıldız kurabiyesi, ay peyniri), yer çekimsiz zıplama mini oyunu, anten/kask parçaları, uzay kelimeleri |
| 2 | 🐙 **Okyanus** | Ücretli | **Yüzen** iskeleti, yüzgeç/dokunaç parçaları, su altı saklambaç, deniz kelimeleri |
| 3 | 🦖 **Dino Vadisi** | Ücretli | Pul, diken, boynuz parçaları, dev ayak izi mini oyunu, dinozor kelimeleri |
| 4 | ❄️ **Buz Diyarı** | Ücretli | Tüylü dokular, kayma mini oyunu, kış kelimeleri |
| 5 | 🍭 **Şeker Kasabası** | Ücretli | Şeker dokuları, pasta yapma mini oyunu, renk/tat kelimeleri |
| 6 | 🌋 **Ateş Dağı** | Ücretli | Parlayan (glow) fırçalar, lav zıplama, sıcak-soğuk kelimeleri |

**Her ücretli habitat içerir:**
- Yeni arka plan + müzik (yaratıklar o dünyaya **ziyarete** gidebilir)
- 10–12 yeni yiyecek
- 1–2 yeni mini oyun
- 15–25 yeni **parça çıkartması** (kanat, boynuz, anten, kuyruk, yüzgeç) — çizime eklenebilir
- 2–3 yeni **özel fırça** (parıltılı, tüylü, pullu, neon)
- 40–60 yeni kelime (TR + EN seslendirmeli)
- (Bazılarında) yeni iskelet tipi

> **Neden satar:** Çocuk kendi yaratığını uzaya götürmek, ona kanat takmak, parlayan fırçayla çizmek ister — bu istek **kendi eserine duyduğu bağlılıktan** gelir, dışarıdan baskıdan değil.

---

## 5. Gelir Modeli

### 5.1 İlkeler (Fokurdi ile ortak)
1. Satın almayı **ebeveyn** yapar; her satın alma ebeveyn kilidi arkasında.
2. Sadece **tek seferlik** paketler. Coin, enerji, bekleme süresi, şans kutusu yok.
3. Reklam yok, üçüncü taraf analiz yok.
4. Yıldızlar, ipuçları, büyüme hızı **satılmaz**.
5. Ücretsiz Çayır kendi başına tam bir oyun.

### 5.2 Ürünler
| Ürün ID | Ürün | Fiyat önerisi* |
|---|---|---|
| `hab_space` | Uzay habitatı | Düşük kademe (~1,99–2,99 USD eşdeğeri) |
| `hab_ocean` | Okyanus habitatı (+ Yüzen iskeleti) | aynı |
| `hab_dino` | Dino Vadisi | aynı |
| `hab_ice` / `hab_candy` / `hab_lava` | Diğer habitatlar | aynı |
| `brush_magic` | Sihirli Fırça Seti (tüm özel fırçalar) | En düşük kademe |
| `yaratiko_all` | **Yaratiko Evreni** — tüm habitatlar + gelecektekiler + tüm fırçalar | ~3 habitat fiyatı (~6,99–9,99 USD eşdeğeri) |

\* Kesin fiyatlar mağaza kademelerine ve Türkiye bölgesel fiyatlandırmasına göre yayın öncesi belirlenir.

**İleride değerlendirilebilir:** `bundle_fokurdi_yaratiko` — iki uygulamanın "her şey dahil" paketleri için çapraz indirim (mağazaların paket/bundle özellikleriyle).

### 5.3 Dürüst ama etkili satın alma kurgusu
| Yap ✅ | Yapma ❌ |
|---|---|
| Yuva'da habitat kapıları görünür; yaratık kapıya gidip merakla içeri bakar | Tam ekran, kapatması zor satış pop-up'ları |
| Her habitattan **1 parça + 1 yiyecek ücretsiz deneme** (örn. uzay anteni + yıldız kurabiyesi) | Yaratığı "üzgün" göstermek, "satın almazsan mutsuz olur" mesajı |
| Çizim ekranında kilitli özel fırçalar küçük bir ⭐ ile görünür; dokununca 5 saniyelik önizleme çizimi | Zaman sınırlı indirimler, geri sayım |
| Profesör Pıtpıt: "Bobo uzayı çok merak ediyor! Bir büyüğüne göstermek ister misin?" → ebeveyn ekranı | Çocuğa doğrudan fiyat göstermek |
| Ebeveyn ekranında: paketin kelime listesi + öğrenme kazanımları + önizleme videosu | İlerlemeyi satın almaya bağlamak |

### 5.4 "Ebeveyne Göster" akışı
1. Çocuk kilitli kapıya/fırçaya dokunur → Pıtpıt: "Bu kapıyı açmak için bir büyüğünü çağır!"
2. **Büyük kart:** çocuğun KENDİ yaratığının o habitatta nasıl görüneceğinin önizlemesi (ör. Bobo kaskla uzayda zıplıyor). → Ebeveyni en çok ikna edecek görsel budur.
3. Ebeveyn kilidi → habitat tek tek / Yaratiko Evreni.
4. Satın alınmazsa: yaratık el sallar, Yuva'ya döner, hiçbir şey kaybolmaz.

---

## 6. Çizim → Canlandırma Tekniği (kritik bölüm)

Bu, uygulamanın kalbi ve en büyük teknik riski. Hedef: **her türlü çocuk çizimini sağlam ve sevimli bir şekilde canlandırmak.**

### 6.1 Çizim verisi
- Çizimler **vektör stroke listesi** olarak saklanır (piksel değil):
```json
{
  "part": "body",
  "strokes": [
    {"brush": "round", "color": "#FF7A3D", "width": 18, "points": [[0.12,0.40],[0.13,0.42], ...]},
    {"brush": "fill",  "color": "#FFD23F", "seed": [0.5,0.5]}
  ]
}
```
- Koordinatlar 0–1 aralığında normalize → farklı ekran boyutlarında aynı sonuç.
- Avantajlar: küçük kayıt dosyası, yeniden render (farklı çözünürlük, büyüme evresi), geri al/ileri al.
- Nokta azaltma: Ramer–Douglas–Peucker ile stroke başına nokta sayısı küçültülür.

### 6.2 Parçayı dokuya (texture) dönüştürme
1. Her parça `SubViewport` içinde `Line2D`/özel çizim ile render edilir.
2. `ViewportTexture` → `Image` → `ImageTexture` (bir kez, canlanma anında).
3. **Otomatik kırpma:** `Image.get_used_rect()` ile boş alan atılır.
4. **Otomatik ölçek:** Minicik veya ekranı taşan çizimler parça için hedef boyuta normalize edilir.
5. **Boya kovası:** `Image` üzerinde flood fill (tolerans + kapalı alan kontrolü; açık şekillerde dolgu taşmasın diye maksimum alan sınırı).
6. **Kontur:** Tüm parçalara otomatik ince beyaz/koyu dış çizgi (shader) → çizim ne olursa olsun "çıkartma" gibi temiz görünür.

### 6.3 Parçaları birleştirme (bağlantı noktaları)
- Her parçanın kırpılmış dokusundan **otomatik bağlantı noktaları** hesaplanır:
  - Gövde: alt kenar (bacaklar), üst-orta (kafa), yanlar (kollar/kanatlar), arka (kuyruk).
  - Opak piksel taraması ile "kenarın gerçekten çizim olduğu" noktalar seçilir (havada kalan bacak olmasın).
- Kafa gövdeye hafifçe **gömülür** (%15 örtüşme) → kopuk görünmez.
- Hiyerarşi: `Node2D` (kök) → Gövde `Sprite2D` → Kafa / Bacaklar / Kollar / Kuyruk `Sprite2D` (her biri pivot noktası bağlantı yerinde).

### 6.4 Animasyon: prosedürel, iskelet tipine göre
Hazır animasyon klipleri yerine **kodla üretilen hareket** (her çizime otomatik uyar):
| Hareket | Uygulama |
|---|---|
| Nefes alma (idle) | Gövdeye sinüs ile hafif ölçek (squash & stretch) |
| Yürüme | Bacaklar ters fazlı rotasyon salınımı + gövde yukarı-aşağı |
| Zıplama | Çömelme (squash) → uzama (stretch) → havada → iniş squash |
| Kanat çırpma | Kanatlarda hızlı rotasyon + gövde yukarı-aşağı süzülme |
| Kuyruk sallama | Kuyruk pivotunda sinüs rotasyonu |
| Jöle (Zıpzıp) | **Vertex shader:** UV'ye bağlı sinüs bozulması; dokununca dalga yayılır |
| Göz takibi | Gözbebeği parmak/hedef yönüne kayar; rastgele göz kırpma |
| Duygular | Ağız çıkartması değişir + gövde rengi hafif ton kayması (mutlu=parlak) |

- **Kişilik parametreleri** (oluşturulurken rastgele): hız, zıplama yüksekliği, ses perdesi, sevdiği yemek. Aynı iskeletten iki yaratık farklı davranır.
- **Jöle shader** örneği (taslak):
```glsl
shader_type canvas_item;
uniform float wobble = 0.03;
uniform float speed = 3.0;
uniform float poke = 0.0; // dokununca 1.0'a çıkıp sönümlenir
void vertex() {
    float w = wobble + poke * 0.06;
    VERTEX.x += sin(TIME * speed + UV.y * 6.28) * w * 100.0 * UV.y;
    VERTEX.y += cos(TIME * speed * 0.8 + UV.x * 6.28) * w * 50.0;
}
```
  > Not: Sprite2D 4 köşeli olduğu için gerçek bozulma için parça, `Polygon2D` (ızgara mesh, örn. 8×8) veya `MeshInstance2D` ile çizilmelidir.

### 6.5 Ses
- **Yaratık sesi:** Prosedürel "anlamsız dil" — kısa hece örneklerinden (ba, bo, zi, mu…) kişilik perdesine göre `pitch_scale` ile üretilir. Her yaratığın kendine has sesi olur.
- Kelime söyleme: Önceden kaydedilmiş TR/EN kelime + yaratığın perdesine hafif kaydırma (anlaşılırlığı bozmadan).

### 6.6 Teknik riskler ve önlemler
| Risk | Önlem |
|---|---|
| Çocuk tek nokta veya çok az çizer | Minimum mürekkep eşiği; altındaysa Pıtpıt "Biraz daha büyük çizelim mi?" + otomatik büyütme |
| Parça çizilmeden geçilir | O parça için sevimli varsayılan (yuvarlak bacak) eklenir |
| Kopuk/dağınık çizim (birçok ayrı leke) | Tek doku olarak kalır; en büyük leke ağırlık merkezi alınır |
| Bacak gövdeden kopuk görünür | Örtüşme + gövde altına otomatik "bağlantı topçuğu" |
| Düşük cihazda çok yaratık (Yuva) | Yuva'da en fazla 8 aktif animasyonlu yaratık; diğerleri basit idle/LOD |
| Doku belleği | Parça dokuları max 512 px; büyüme evresinde vektörden yeniden render |

> **Prototip önceliği:** Hafta 1–2'de sadece bu boru hattı (çiz → doku → birleştir → animasyon) yapılmalı ve 5–10 gerçek çocuk çizimiyle test edilmeli. Bu çalışırsa gerisi içerik işidir.

---

## 7. Ekranlar

| Ekran | İçerik |
|---|---|
| **Açılış** | Pıtpıt bir yumurtadan çıkan karalama yaratığı gösterir: "Hadi kendi yaratığını çiz!" |
| **Yuva (ana ekran)** | Tüm yaratıklar dolaşır; altta: ✏️ Yeni Yaratık · 🍎 Bakım · 🎮 Oyna · 🌍 Dünyalar · 📖 Kelime Defteri |
| **Çizim Atölyesi** | İskelet seçimi → parça alanları → göz/ağız → canlanma |
| **Bakım Odası** | Seçili yaratık + yiyecek rafı + küvet + yatak |
| **Oyun Bahçesi** | Mini oyun seçimi (büyük ikonlar) |
| **Dünyalar (Harita)** | Habitat adaları; kilitliler görünür ama baskısız |
| **Kelime Defteri** | Yaratığın öğrendiği kelimeler; dokununca sesli okunur |
| **Ebeveyn Alanı** 🔒 | Rapor, ayarlar, satın alma, kimlik kartı dışa aktarım |

### İlk 3 dakika (onboarding)
1. Pıtpıt: "Bir yaratık çizelim!" → otomatik **Zıpzıp** seçili, tek büyük çizim alanı, el animasyonu "çiz" der.
2. Çocuk karalar → "Bitti" ✔ → göz seçimi (3 büyük seçenek).
3. **CANLANMA** (< 60 saniyede ilk ödül).
4. İsim zarı → Pıtpıt: "Bence acıktı!" → ilk besleme (elma → "Elma! Apple!").
5. Serbest bırakılır; Yuva'da "Yeni yaratık çiz" butonu parlar.

---

## 8. Ebeveyn Alanı & Uyum

### 8.1 Ebeveyn kilidi
- Basılı tut (2 sn) + yazıyla sorulan basit işlem (sayı tuşlarıyla cevap).

### 8.2 İçerik
- **Haftalık rapor:** "3 yeni yaratık çizildi · 24 yeni kelime · En sevilen mini oyun: Saklambaç"
- **Galeri & dışa aktarım:** Yaratık resmi / kimlik kartı PNG → paylaşım menüsü (yalnızca ebeveyn kilidi arkasında).
- **Yazdırılabilir boyama sayfası:** Çocuğun yaratığının kontur hâli (PDF/PNG) — ekransız etkinlik, ebeveynlerin çok sevdiği bir özellik.
- Süre hatırlatıcı (15/30/45 dk → yaratıklar uyumaya gider)
- Dil modu (TR / EN / İki dilli)
- Ses ayarları, satın alımları geri yükle, ilerlemeyi sıfırla.

### 8.3 Gizlilik ve mağaza kontrol listesi
- [ ] Çizimler yalnızca cihazda (`user://`); bulut, hesap, sunucu yok.
- [ ] Çevrimiçi paylaşım / topluluk galerisi **yok** (kullanıcı üretimi içerik moderasyonu gerektirmez; Kids kategorisi için en güvenli yol).
- [ ] Kamera ve mikrofon izni **istenmez** (MVP).
- [ ] Apple Kids Category: üçüncü taraf reklam/analiz yok, ebeveyn kilidi, dış bağlantılar kilitli.
- [ ] Google Play Families politikası + hedef kitle beyanı; uygunsa "Teacher Approved".
- [ ] COPPA / GDPR-K / KVKK: veri toplanmıyor; gizlilik politikası yine zorunlu.
- [ ] Yaş derecelendirmesi (IARC / App Store).

> Kurallar değişebilir; yayın öncesi güncel Apple App Review Guidelines (Kids) ve Google Play Families politikası yeniden okunmalı.

---

## 9. Teknik Mimari (Godot 4)

### 9.1 Genel
- Godot 4.x, GDScript, 2D, Mobile renderer; hedef 60 FPS (düşük segment tablet dahil).
- Ağ yok (yalnızca mağaza satın alma API'leri).
- Tüm habitat içeriği uygulamaya gömülü; satın alma sadece kilidi açar.
- **Fokurdi ile ortak modüller** (ayrı bir `idilplay-core` Godot eklentisi olarak):
  - `Store.gd` (IAP soyutlama + mock), `ParentGate`, `ParentZone` iskeleti, `SaveManager`, `Audio`, `Settings`, yerelleştirme yardımcıları.

### 9.2 Proje yapısı
```
yaratiko/
├── addons/
│   ├── idilplay_core/          # Fokurdi ile ortak: store, parent gate, save, audio
│   └── (billing eklentileri)
├── data/
│   ├── skeletons.json          # iskelet tipleri, parça listesi, bağlantı kuralları, animasyon parametreleri
│   ├── habitats.csv            # id, pack, background, music
│   ├── foods.csv               # id, habitat, icon, word_key, taste_tag
│   ├── parts_stickers.csv      # id, habitat, type(wing/horn/...), texture, attach_hint
│   ├── eyes_mouths.csv
│   ├── brushes.csv             # id, pack, shader/texture
│   ├── minigames.csv
│   └── translations.csv        # key, tr, en (+ ses dosya yolu)
├── scenes/
│   ├── Home.tscn               # Yuva
│   ├── DrawStudio.tscn
│   │   ├── SkeletonPicker.tscn
│   │   ├── PartCanvas.tscn     # tek parça çizim alanı
│   │   └── FaceEditor.tscn
│   ├── Creature.tscn           # çalışma anında parçalardan kurulan yaratık
│   ├── CareRoom.tscn
│   ├── minigames/ (Balloons.tscn, HideSeek.tscn, Dance.tscn, Shadow.tscn)
│   ├── WorldMap.tscn
│   └── WordBook.tscn
├── scripts/
│   ├── drawing/
│   │   ├── StrokeRecorder.gd   # dokunma → stroke, RDP sadeleştirme
│   │   ├── PartRenderer.gd     # stroke → SubViewport → ImageTexture, kırpma, ölçek, kontur
│   │   └── FloodFill.gd
│   ├── creature/
│   │   ├── CreatureBuilder.gd  # dokular + iskelet → node ağacı, bağlantı noktaları
│   │   ├── CreatureAnimator.gd # prosedürel hareketler, durum makinesi
│   │   ├── CreatureBrain.gd    # ihtiyaçlar (açlık, enerji, neşe), kişilik, büyüme
│   │   └── CreatureVoice.gd
│   └── autoload/ (GameData.gd, Settings.gd …)
├── shaders/ (jelly.gdshader, outline.gdshader, glow_brush.gdshader)
├── art/  audio/
```

### 9.3 Yaratık kayıt modeli
```json
{
  "id": "c_7f3a",
  "name": "Bobo",
  "skeleton": "biped",
  "created": "2026-12-07",
  "parts": {
    "body":  {"strokes": [...]},
    "head":  {"strokes": [...]},
    "leg_l": {"strokes": [...], "mirror_of": null},
    "leg_r": {"mirror_of": "leg_l"}
  },
  "stickers": [{"id": "antenna_space", "attach": "head_top"}],
  "face": {"eyes": "googly_big", "eyes_pos": [0.4, 0.35], "mouth": "smile_open"},
  "personality": {"speed": 0.8, "jump": 1.2, "pitch": 1.15, "fav_food": "banana"},
  "growth": {"stage": 1, "xp": 37},
  "needs": {"hunger": 0.6, "energy": 0.9, "joy": 0.8},
  "words": ["apple", "banana", "ball", "jump"]
}
```
- Her yaratık ayrı dosya: `user://creatures/c_7f3a.json` (bozulmaya karşı izole).
- Doku önbelleği: `user://cache/c_7f3a_body.png` (silinirse vektörden yeniden üretilir).

### 9.4 İhtiyaç sistemi (suçluluksuz)
- İhtiyaçlar sadece **uygulama açıkken** ve yavaş azalır; uygulama kapalıyken zaman işlemez.
- Hiçbir ihtiyaç 0'a düşünce olumsuz sonuç yok; sadece yaratık o ihtiyacı sevimli şekilde işaret eder.

---

## 10. Sanat ve Ses Yönü

- **Arayüz ve habitatlar:** Fokurdi ile aynı marka dili — yumuşak köşeli flat vektör, pastel arka planlar, sıcak vurgular. Çocuk çizimleri bu temiz dünyada "el yapımı" ve özel görünür (kontur shader'ı bunu birleştirir).
- **Profesör Pıtpıt:** İskelet animasyonlu, 6–8 temel poz.
- **Çıkartmalar (göz, ağız, parçalar):** Kalın konturlu, çocuk çizimiyle uyumlu "yarı el çizimi" stil.
- **Müzik:** Habitat başına bir döngü; canlanma anı için özel bir jingle.
- **Seslendirme:** TR + EN kelimeler (~80 ücretsiz + habitat başına 40–60), Pıtpıt replikleri.

---

## 11. MVP Kapsamı (v1.0)

| Dahil ✅ | Sonraya ⏭️ |
|---|---|
| Çayır habitatı | Okyanus (Yüzen iskeleti), Dino, Buz, Şeker, Ateş |
| 3 iskelet: Zıpzıp, İki Ayaklı, Dört Ayaklı | Uçan (v1.1), Yüzen (Okyanus paketiyle) |
| Çizim atölyesi (fırça, renk, kova, silgi, geri al, ayna kopyası) | Özel fırçalar (Sihirli Fırça Seti) |
| Göz/ağız çıkartmaları (30+) | Yaratıklar arası etkileşim animasyonları (Yuva'da kucaklaşma vb.) |
| Bakım: besle, yıka, uyut, sev | Kimlik kartı yazdırma şablonları |
| 2 mini oyun: Balon Yakala, Saklambaç | Dans Partisi, Gölge Eşle |
| Büyüme (3 evre) | Çoklu çocuk profili |
| Kelime Defteri (TR/EN, ~80 kelime) | Ek diller |
| Uzay habitatı (ücretli) + `yaratiko_all` | Fokurdi × Yaratiko çapraz paket |
| Ebeveyn kilidi + rapor + süre hatırlatıcı + PNG dışa aktarım | Boyama sayfası PDF |

### 11.1 Kaba zaman planı (yarı zamanlı, Claude Code destekli)
| Hafta | İş |
|---|---|
| 1 | **Çizim → doku boru hattı prototipi** (StrokeRecorder, PartRenderer, kırpma/ölçek, kova) |
| 2 | **Birleştirme + prosedürel animasyon** (Zıpzıp jöle shader, İki Ayaklı yürüme); 5–10 gerçek çocuk çizimiyle test |
| 3 | Dört Ayaklı, göz/ağız editörü, canlanma anı, isim zarı, kayıt modeli |
| 4 | Yuva, bakım odası, ihtiyaç sistemi, büyüme |
| 5 | Mini oyunlar (2), kelime defteri, yerelleştirme + ses entegrasyonu |
| 6 | `idilplay_core` (Fokurdi'den taşınır/ortaklaştırılır): IAP, ebeveyn kilidi, ebeveyn alanı |
| 7 | Uzay habitatı içeriği, harita, satın alma akışı ("ebeveyne göster" önizlemesi) |
| 8–9 | Görsel/ses cilası, cihaz performans testleri, kapalı test (aile/arkadaş çocukları) |
| 10 | Mağaza sayfaları, gizlilik politikası, Kids/Families başvuruları, yayın |

> **Öneri:** Fokurdi'yi önce yayınla (daha basit, veri odaklı), `idilplay_core` orada olgunlaşsın; Yaratiko onu hazır kullansın.

---

## 12. Başarı Ölçütleri

| Metrik | Hedef (ilk tahmin) |
|---|---|
| İlk canlanmaya kadar süre | < 60 sn |
| İlk oturumda çizilen yaratık | ≥ 2 |
| Kapalı testte "çizimim canlandı" anında olumlu tepki | Neredeyse tüm çocuklar (gözlem) |
| Çizim boru hattının "kırık görünen" sonuç oranı | < %5 (test çizim seti ile) |
| Mağaza puanı | ≥ 4,5 |
| Ücretliye dönüşüm | Kapalı testte ebeveyn anketiyle doğrulanacak |

---

## 13. Sıfır Bütçe Pazarlama

- **En güçlü içerik:** "Çocuğumun çizimi canlandı" videoları. Gerçek karalama → canlanma anı (Reels/TikTok/Shorts). Bu format doğal olarak paylaşılır.
- **ASO anahtar kelimeleri:** "çizim canlandırma", "çocuk yaratık çizme", "sanal evcil hayvan çocuk", "draw and animate kids", "drawing comes to life".
- Ekran görüntüleri: karalama → canlı yaratık yan yana; rozet: **"Reklamsız · İnternetsiz · Güvenli"**.
- Kreş ve ilkokul öğretmenleri: sınıfta "kendi yaratığını çiz" etkinliği + yazdırılabilir şablonlar.
- **Fokurdi çapraz tanıtımı:** Ebeveyn alanında "Güneş Labs'ın diğer uygulamaları" (ebeveyn kilidi arkasında).
- **Fiziksel bağ (ileride):** Çocuğun yaratığının 3D yazıcıyla basılmış figürü — çekiliş, okul etkinliği, sosyal medya içeriği.

---

## 14. Riskler ve Önlemler

| Risk | Önlem |
|---|---|
| Çizimden canlandırma kalitesi tutarsız | Hafta 1–2 sadece boru hattı; gerçek çocuk çizimleriyle test seti; kontur shader + otomatik ölçek |
| "Drawing comes to life" türünde rakipler | Bakım + büyüme + kelime öğrenme birleşimi; suçluluksuz bakım; Fokurdi ile ortak evren |
| 4 yaş için çok adım | Zıpzıp = tek çizim; parça atlanabilir; varsayılan parçalar |
| Bakım döngüsü sıkıcılaşır | Mini oyunlar, büyüme evreleri, yeni habitat ziyaretleri, yaratıklar arası etkileşim |
| Tamagotchi tarzı bağımlılık eleştirisi | Zaman işlememesi, ceza olmaması, süre hatırlatıcı — ebeveyn alanında açıkça belirtilir |
| Görsel içerik yükü | Habitat başına sınırlı ama yüksek etkili içerik; çocuk çizimleri içeriğin büyük kısmını zaten oluşturuyor |

---

## 15. Gelecek Fikirleri (backlog)

- **Fokurdi × Yaratiko:** Fokurdi'de yapılan "Renk İksiri" Yaratiko'da yaratığın rengini değiştirir (aynı cihazda iki uygulama varsa paylaşılan kod/QR ile).
- **Yaratık Hikâyesi:** Yaratık + habitat ile 4 sayfalık resimli mini hikâye oluşturma (sesli).
- **Yaratık Ailesi:** İki yaratık bir araya gelince ikisinin parçalarından karışık bir "bebek" yaratık doğar (çok güçlü bir toplama motoru olabilir).
- **Kalemo bağlantısı:** Kalemo'da öğrenilen çizim teknikleriyle Yaratiko'da "usta fırça" rozeti.
- **Eğitim sürümü:** Sınıf için çoklu profil, öğretmen modu.

---

## 16. Açık Kararlar

- [ ] Rehber karakterin adı: Profesör Pıtpıt mı, başka mı?
- [ ] Yaş bandı: 4–7 mi, 5–9 mu?
- [ ] İlk ücretli habitat: Uzay mı, Okyanus mu (Yüzen iskeletiyle daha "yeni" hissettirir)?
- [ ] Yatay mı dikey mi? (Öneri: **yatay** — çizim alanı ve Yuva için daha geniş)
- [ ] Fokurdi ile hangisi önce yayınlanacak? (Öneri: Fokurdi önce)
- [ ] TÜRKPATENT (sınıf 9 & 41), yaratiko.com / .app alan adı, sosyal medya hesap adları
