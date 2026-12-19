# Mağaza konsolu formları: hazır yanıtlar (taslak)

Bu belge Play Console "Uygulama içeriği" ve App Store Connect sorularına önerilen yanıtları verir. Yanıtlar kodun
kendisinden (izinler, ağ kullanımı) ve `docs/yayin_kontrol_listesi.md`'den çıkarıldı. Doğruluklarının sorumluluğu
geliştiricide. Formu doldururken soruların güncel metnini oku. Bir şey bu belgeyle çelişirse formu esas al ve bu
belgeyi düzelt.

Yanıtların dayandığı gerçekler:
- Hesap, giriş, reklam, analiz ya da çökme SDK'sı yok. Oyun kodu ağa hiç çıkmaz.
- Çizimler ve kayıt yalnız cihazda (`user://`).
  - Android'in buluta yedeklemesi kapalı (`user_data_backup/allow=false`): "hiçbir veri bu cihazdan çıkmaz" sözü
    için.
  - Fokurdi'de yedek açık; iki uygulama bu noktada bilerek ayrı.
- Satın alma Android'de Google Play Billing, iOS'ta StoreKit 2 ile yapılır.
  - Ödeme ekranını ve ödeme bilgisini mağaza yürütür.
  - Oyun yalnız "hangi ürünler alınmış" listesini cihazda okur, hiçbir yere göndermez.
- İzinler: Play AAB'si `BILLING` ister; Billing kütüphanesi `INTERNET` ve `ACCESS_NETWORK_STATE` de ekler. Oyunun
  kendisi izin istemez. Kamera, mikrofon, konum ve `AD_ID` yok.
- Dışa aktarılan resimler (kimlik kartı, boyama sayfası) yalnız ebeveyn kilidinin arkasında, cihaza dosya olarak
  kaydedilir.

---

## Google Play Console → Uygulama içeriği

| Bölüm | Önerilen yanıt |
|---|---|
| Gizlilik politikası | https://ufukgunes.github.io/yaratiko-site/privacy.html (GitHub Pages, depo `ufukgunes/yaratiko-site`; güncellemek için `tools/make_site.py --email=guneslabs.dev@gmail.com` çıktısını oraya it). Destek: https://ufukgunes.github.io/yaratiko-site/support.html. İletişim e-postası: guneslabs.dev@gmail.com |
| Reklamlar | Uygulamada reklam **yok** |
| Uygulama erişimi | "Tüm işlevler özel erişim olmadan kullanılabilir". Ebeveyn Alanı bir giriş değil, bir ebeveyn kapısıdır. Yine de inceleme notu ekle: *"Parent area: press and hold the lock button (bottom right corner of the nest) for 2 seconds, then answer the addition question, which is written in words."* |
| İçerik derecelendirmesi | Aşağıdaki IARC anketi |
| Hedef kitle ve içerik | Yaş aralığı 4–9 (karar verildi). Hedef yaş grupları: **5 ve altı** + **6–8** + **9–12**. Çocuklara hitap ediyor: evet. Aileler politikasına uyar. |
| Haber, devlet, finans, sağlık uygulaması | Hayır |
| Reklam kimliği | Hayır (manifestte `AD_ID` izni yok) |
| Veri güvenliği | Aşağıda |

### Veri güvenliği formu

Google'ın tanımında "toplama", verinin **uygulamadan cihaz dışına gönderilmesi**dir. Yalnız cihazda işlenen veri
beyan edilmez.

Önerilen yanıt: **"Uygulamanız gerekli kullanıcı veri türlerinden herhangi birini topluyor veya paylaşıyor mu?" →
Hayır.**
- Oyun kodu ağ isteği yapmaz. Çizimler ve kayıt cihazda kalır, buluta yedeklenmez.
- Billing kütüphanesi cihazdaki Play Store uygulamasıyla konuşur. Ödemeyi Google Play yürütür.
- Formda "satın alma geçmişi" için ayrıca bir uyarı çıkarsa ihtiyatlı seçenek şu:
  - *Finansal bilgi → Satın alma geçmişi: toplanıyor, paylaşılmıyor, isteğe bağlı değil*;
  - amaç *Uygulama işlevselliği*, şifreli aktarılıyor.
  - Fokurdi'de de aynı not var; iki uygulamada aynı yanıtı seç.

### IARC içerik derecelendirmesi anketi

Kategori: **Oyun**. Beklenen sonuç: PEGI 3, ESRB Everyone, USK 0, IARC 3+.

| Konu | Yanıt | Not |
|---|---|---|
| Şiddet | Hayır | Ateş Dağı'nda lav taşlarından atlanır, kimse zarar görmez; dinozorlar sevimli |
| Korku | Hayır | Gece Yuva'da ışık kısılır, ninni çalar; korkutucu sahne yok |
| Cinsellik, çıplaklık | Hayır | |
| Küfür, kaba dil | Hayır | Çocuğun çizdiği yaratığa ad zarla verilir, serbest yazı yok |
| Uyuşturucu, alkol, tütün | Hayır | |
| Kumar, şans oyunu | Hayır | Şans kutusu, sanal para yok; isim zarı yalnız ad seçer |
| Kullanıcılar arası etkileşim, sohbet | Hayır | |
| Kullanıcının ürettiği içerik paylaşımı | Hayır | Çizimler cihazda kalır; ebeveyn resmi dosya olarak kaydedebilir |
| Konum, kişisel bilgi paylaşımı | Hayır | |
| Dijital ürün satın alma | **Evet** | Tek seferlik ürünler, ebeveyn kapısının arkasında |
| Kısıtlamasız internet erişimi | Hayır | |

---

## App Store Connect

| Bölüm | Önerilen yanıt |
|---|---|
| Kategori | Birincil: Eğitim; **Kids**: Apple tek yaş bandı seçtirir: **6–8** (karar verildi; betikte `--kids-band=SIX_TO_EIGHT`). Seslendirme oyuna girince **5 ve altı**na geçmek yeniden düşünülür. |
| Uygulama gizliliği | **Veri toplanmıyor** ("Data Not Collected"). StoreKit satın almasını Apple yürütür; oyun bir şey göndermez. |
| Gizlilik manifesti | `PrivacyInfo.xcprivacy` iOS dışa aktarımında üretilir; izleme yok |
| Yaş derecelendirmesi | Tüm içerik soruları "Yok"; uygulama içi satın alma: **Evet**; kısıtlamasız web erişimi: Hayır. Beklenen: 4+ |
| Made for Kids | Evet. Dış bağlantı yok; satın alma ve "diğer uygulamalar" satırı ebeveyn kapısının arkasında. |
| İhracat uyumluluğu (şifreleme) | Muaf: oyun kendisi şifreleme kullanmaz, yalnız Apple'ın StoreKit'i. Soru gelirse "Hayır, muaf". |
| İnceleme notu | *"No account needed. Parent area (purchases, settings, report): press and hold the lock button in the bottom right corner of the nest for 2 seconds, then answer the addition question written in words. Worlds can be tested with sandbox accounts."* |

## Uygulama içi ürünler (iki konsolda aynı)

Sekiz ürün var, hepsi **tek seferlik**. Play'de tek seferlik ürün olur: oyun satın almayı onaylar, hiç tüketmez.
App Store'da **Non-Consumable** olur.
- Kimlikler koddakiyle birebir aynı olmalı (`addons/idilplay_core/Store.gd`, `PRODUCTS`).
- Metinler Apple sınırına göre yazıldı: ad en çok 30, açıklama en çok 45 karakter. Play'in alanları daha geniş, aynı
  metin kullanılabilir.

| Ürün kimliği | Ad (TR) | Açıklama (TR) | Name (EN) | Description (EN) | Fiyat |
|---|---|---|---|---|---|
| `hab_space` | Uzay Dünyası | Yıldız zıplama oyunu ve yeni kelimeler | Space World | A star-jumping game and new words | 2,99 USD |
| `hab_ocean` | Okyanus Dünyası | Yüzen yaratıklar ve yeni kelimeler | Ocean World | Swimming creatures and new words | 2,99 USD |
| `hab_dino` | Dino Vadisi | Dinozor izi oyunu ve yeni kelimeler | Dino Valley | A dino tracks game and new words | 2,99 USD |
| `hab_ice` | Buz Diyarı | Kızak oyunu, kutup yiyecekleri, kelimeler | Ice Land | A sledding game, polar foods and words | 2,99 USD |
| `hab_candy` | Şeker Kasabası | Pasta yapma oyunu ve yeni kelimeler | Candy Town | A cake-making game and new words | 2,99 USD |
| `hab_lava` | Ateş Dağı | Lav atlama oyunu ve yeni kelimeler | Fire Mountain | A lava-jumping game and new words | 2,99 USD |
| `brush_magic` | Sihirli Fırça Seti | Bütün özel fırçalar, gelecektekiler de | Magic Brush Set | Every special brush, future ones too | 1,99 USD |
| `yaratiko_all` | Yaratiko Evreni | Bütün dünyalar ve fırçalar, gelecektekiler de | Yaratiko Universe | All worlds and brushes, future ones too | 9,99 USD |

- ✅ **Fiyat (karar verildi):** dünya 2,99, fırça seti 1,99, Evren 9,99 USD. Tek tek hepsi 19,93 USD; Evren yarı
  fiyatına, 10 USD'nin altında. Benzer reklamsız çocuk oyunları 2,99–4,99 USD aralığında.
  - Türkiye ve diğer ülkelerde konsolun önerdiği yerel fiyatı kullan; doğrudan kur çevirisi genelde pahalı kalır.
  - Oyundaki fiyatı mağaza verir, ayrıca bir yere yazılmaz.
- ✅ **Aile Paylaşımı (karar verildi): açık.** Apple'da her ürünün "Family Sharing" kutusu işaretlenir (betikte
  `--family-sharing`). Açıldıktan sonra kapatılamaz. Google Play tek seferlik uygulama içi ürünleri aile kitaplığında
  paylaştırmaz; orada aynı Google hesabıyla girilen her cihazda "Satın alımları geri yükle" çalışır.
- **Apple inceleme görüntüsü:** her ürün için ürünün uygulamada göründüğü bir görüntü istenir. Turun
  `tour_21_parent_store.png` ve `tour_31_brush_store.png` çıktıları olur (`tests/out/`).
- **Apple ürün inceleme notu:** *"Bought in the Parent area: press and hold the lock button in the bottom right corner of the nest for 2 seconds, then
  answer the addition question. Unlocks this world for good; Yaratiko Universe unlocks every world and brush,
  including future ones."*
- ⏳ **Aile Paylaşımı (App Store):** senin kararın. Açarsan paylaşılan satın almanın "Satın alımları geri yükle" ile
  geldiğini cihazda dene.

Kaynaklar:
- Google Play Veri güvenliği: https://support.google.com/googleplay/android-developer/answer/10787469
- Apple şifreleme uyumu: https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations
