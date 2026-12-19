# Yayın yol haritası: yalnızca senin yapabileceklerin

Kod tarafında spec §11'deki MVP ve ötesi hazır, testler geçiyor.

- Bu belge yayına kadar **benim yapamayacağım** işleri sırasıyla toplar: kararlar, hesaplar, para, hukuk,
  insanlarla yapılan işler, cihazlar.
- Ayrıntılar başka belgelerde; burada sıra ve bağlantı var.
- İşaretler:
  - ✅ kod ya da belge hazır
  - ⏳ sende
  - 🔁 sonuca göre bende küçük bir iş çıkar

## 1. Kararlar (spec §16 açık kararlar)

- [ ] ⏳ **Rehber karakterin adı:** Profesör Pıtpıt mı kalsın?
  - Ad oyunda, çevirilerde (`data/translations.csv`) ve kayıt listesinde geçiyor.
  - Değişirse hepsini birlikte güncellerim 🔁. Seslendirme başlamadan karar vermek iyi olur.
- [x] ✅ **Yaş bandı:** 4–9. Play'de hedef yaş grupları 5 ve altı + 6–8 + 9–12; Apple Kids bandı 6–8 (tek bant
  seçtirir; bant yalnızca Kids rafını belirler, yaş derecelendirmesi 4+). Gizlilik politikası 4–9 diyor.
  - ⏳ Seslendirme oyuna girince Apple bandını "5 ve altı"ya çevirmeyi yeniden düşün 🔁 (yazılar okumadan
    takip edilebilir olur).
- [ ] ⏳ **İlk ücretli dünya:** Uzay mı, Okyanus mu?
  - Kodda altı dünyanın her biri ayrı ürün, bir de hepsini açan `yaratiko_all` paketi var.
  - Mağaza görüntüleri ve tanıtım videosu Uzay'ı gösteriyor. Okyanus seçilirse ikisini yeniden üretirim 🔁.
- [ ] ⏳ **Ekran yönü:** oyun yatay (spec'in önerisi). Dikey istenirse büyük bir iş.
- [ ] ⏳ **Hangisi önce yayınlanacak:** spec'in önerisi Fokurdi önce.
  - Fokurdi yayınlanınca mağaza adresini ver 🔁. Ebeveyn Alanı'ndaki "Güneş Labs'ın diğer uygulamaları"
    satırı (`data/other_apps.json`) şimdi "Yakında" diyor.
- [ ] ⏳ **İngilizce yazım:** Yaratiko'nun İngilizce metinleri İngiliz yazımında (colour, favourite, metre).
  - Fokurdi Amerikan yazımını seçti (color, favorite).
  - İki uygulama aynı olsun istersen oyunu ve mağaza metinlerini çeviririm 🔁.
- [ ] ⏳ **Marka ve adlar:** TÜRKPATENT araştırması ve başvurusu (Nice sınıf 9 ve 41), yaratiko.com / yaratiko.app,
  sosyal medya hesap adları.
- [ ] ⏳ **Küçük sesler:** spec'te yoktu, ben ekledim. Düğmeye dokununca yumuşak bir "bop", balon, yıldız,
  yumurta, kova ve çıkartma sesleri çıkıyor.
  - Ses kapalıyken çalmazlar.
  - Hepsini ya da yalnızca düğme sesini istemezsen kaldırırım; Ebeveyn Alanı'na ayrı bir aç/kapa da eklenebilir 🔁.
- [ ] ⏳ **Yuva'da en çok 12 yaratık:** spec "hepsi Yuva'da birlikte" diyor. Yüz yaratıkta Yuva hem yavaşlıyor hem
  dokunulamayan bir yığına dönüyordu (README, sapma 12).
  - Şimdi en son ilgilenilen 12'si dışarıda, gerisi ⛺ çadırda dinleniyor; çadırdan biri çağrılınca en uzun süredir
    ilgilenilmeyen çadıra giriyor. Hiçbiri silinmiyor.
  - Ölçüm, masaüstünde 100 yaratıkla: açılış ~3 sn → ~0,3 sn, kare ~23 ms → ~3 ms, resim belleği ~200 MB → ~30 MB.
  - Sayıyı değiştirebilir ya da çadırı kaldırabilirim 🔁. Kapalı testte 12'yi geçen çocuk çıkarsa tepkisine bak.

## 2. Kapalı test (mağazadan önce, 5–10 çocuk)

- [ ] ⏳ Debug APK'yı bir Android tablete kur. Komutlar README'nin "Derleme" bölümünde ✅.
- [ ] ⏳ Ailelere önceden söyle ve iznini al: çocuklarının çizimleri test için bilgisayarına alınacak
  (`pull_drawings.ps1`), depoya girmeyecek (kırık görünen birinin yalnızca elle kurulmuş bir benzeri teste girer),
  test bitince silinecek. Uygulama hiçbir şeyi kendisi göndermez.
- [ ] ⏳ Çocuklar oynasın.
  - Her çocuğa Ebeveyn Alanı'ndan ayrı bir profil aç ✅.
    Her yeni çocuk kendi açılışıyla başlar: yumurta, rehberli ilk çizim, çayırda ilk besleme ✅.
    Önceden bunu yalnızca ilk çocuk görüyordu; diğerlerinin 60 sn ölçümü rehbersiz çizimle alınırdı.
    En çok 6 profil var: 6'dan çok çocuk tek tabletteyse, sırası biten bir çocuğun profilini sil
    (iki dokunuş), yerine yenisini ekle. Ölçümleri cihazda kalır, çizimlerini önce `pull_drawings.ps1` ile al.
  - "Çizimim canlandı" anındaki tepkilerini not al (spec §12).
- [ ] ⏳ Tablet USB ile bağlıyken `./tools/pull_drawings.ps1` çalıştır ✅. Araç şunları getirir:
  - çocukların çizimleri; `tests/real_drawings/` altına iner ve git'e girmez
  - cihazdaki süreler: kova, yaratık kurulumu, kare süreleri, bellek
  - spec §12 ölçütleri: ilk canlanma 60 sn'den kısa mı, ilk oturumda 2 ya da daha çok yaratık var mı, kırık
    görünen çizim %5'in altında mı
- [ ] ⏳ Sonuçları bana ver 🔁. Bunlar değişebilir:
  - yavaş adımlar; ucuz tabletlerde gerekirse çizim çözünürlüğü ya da OpenGL'e geçiş (README'de tek satır)
  - kırık görünen çizimler; her birinin elle kurulmuş bir benzeri (çizimin kendisi değil) `tests/EdgeCases.gd` içine
    sabit örnek olur
  - zorlanılan adımlar
- [ ] ⏳ Sonuçlar alınınca, ailelere verilen söz: bilgisayardaki `tests/real_drawings/` klasörünü ve
  `tests/out/broken_real.png` resmini sil, tablette de test profillerini Ebeveyn Alanı'ndan sil (ya da uygulamayı
  kaldır).

## 3. Hesaplar, hukuk, para

- [x] ✅ **Google Play geliştirici hesabı:** GunesLabs kişisel hesabı (Fokurdi, Treadfire, Enkido ile aynı).
  - Kişisel hesaplarda üretim yayınından önce bir **kapalı test** şartı var. Bilinen kural: en az 12 test
    kullanıcısı, 14 gün. Güncel kuralı konsolda kontrol et.
  - Kapalı testi 2. adımdaki ailelerle birleştirmek zamanı kısaltır.
- [ ] ⏳ **Apple Developer Program:** yıllık ücretli. Fokurdi'yle aynı hesap olur.
  - iOS ön ayarı hazır ✅: `com.guneslabs.yaratiko`, StoreKit 2 eklentisi, 1024 px simge.
  - Derleme ve imza için bir **Mac** gerekir (Xcode). Team ID derleme sırasında verilir, depoya girmez.
  - Mac yoksa: GitHub Actions'ın macOS makinesi. Bunun için kodun özel bir GitHub deposuna gitmesi gerekir; ⏳ onayın.
- [ ] ⏳ **Gizlilik politikası:** taslak `docs/gizlilik_politikasi.md` ✅.
  - Yer tutucuları doldur: `[tarih]`, `[şirket adı]`, `[iletişim e-postası]`.
  - Hukuki gözden geçirmeden geçir. Uygulama veri toplamıyor, ama politika yine zorunlu (COPPA, GDPR-K, KVKK).
  - Kalıcı bir adreste yayımla. Bu adres iki mağaza kaydına da girer.
- [ ] ⏳ **Ödeme ve vergi:**
  - Play Console'da ödeme profili.
  - App Store Connect'te Paid Apps sözleşmesi, banka ve vergi formları. Bunlar olmadan uygulama içi ürün satılamaz.

## 4. Varlıklar

- [ ] ⏳ **Seslendirme:** rehber `docs/ses_kayitlari.md` ✅, liste `docs/ses_kayit_listesi.csv` ✅.
  - 419 satır, Türkçe ve İngilizce: 74 Pıtpıt cümlesi, 5 iskelet adı, 340 kelime.
  - Dosyalar `audio/voice/<dil>/<anahtar>.ogg` adıyla konur. Oyun onları kendiliğinden çalar, olmayanlar için TTS
    devam eder ✅.
  - `Keys` testi yanlış adlı ya da yanlış biçimli dosyaları yakalar ✅.
  - İsteğe bağlı: yaratıkların "anlamsız dili" için 12 kısa hece ve birkaç yaratık sesi (kıkırdama, esneme…), dilden
    bağımsız. Rehberin "Yaratık sesleri" bölümünde ✅. Gelince yaratıklar onları kendi perdelerinde söyler ✅.
- [ ] ⏳ **Çizimler (spec §10):** kim çizecek (kendin, sipariş, üretken araç + elle temizlik)?
  - Stil, ölçüler, dosya adları: `docs/sanat_rehberi.md` ✅. Teslim listesi öncelik sırasıyla:
    `docs/sanat_listesi.csv` ✅ (Pıtpıt, düğme simgeleri, 7 dünya, 75 yemek, kelimeler).
  - Dosyalar `art/` altına konunca oyun onları kendiliğinden kullanır, olmayanlar bugünkü gibi kalır ✅. `Art`
    testi adları ve ölçüleri denetler ✅.
  - 424 resmin hepsi gelmiş gibi sade yer tutucularla (`tests/fake_art.gd`) bütün oyun turdan ve maymun
    testinden geçti ✅; tur 4:3 ve 1600×720 ekranda da denendi. Gösterilmeyen resim bellekten bırakılıyor, büyük
    arka planlar telefonda birikmez ✅.
  - Göz ve ağız çıkartmaları kodla çizilmeye devam ediyor (göz kırpar, bakar, çiğner). Katmanlı teslim istenirse
    konuşuruz 🔁.
- [ ] ⏳ **Müzik:** her dünyanın döngüsü, ninni ve canlanma jingle'ı şimdi oyunda sentezleniyor. Bunlar yeterliyse
  bu adım atlanabilir.
  - Bestelenmiş parça gelirse `audio/music/<dünya>.ogg` adıyla konur, oyun kendiliğinden çalar ✅. Dosya adları ve
    ölçüler `docs/ses_kayitlari.md` içindeki "Müzik" bölümünde ✅.
  - Dokunma, balon, yıldız, yumurta gibi küçük sesler de sentezleniyor ✅. Kayıt istenirse aynı rehberde
    "Küçük sesler" ✅.
  - Lisans, ticari kullanıma ve çocuk uygulamasına izin vermeli.

## 5. Mağaza kaydı

Sıra Google Play'de şöyle (API ile açılamayan adımlar senin, gerisini yükleme betiği yapar):

1. ✅ **Uygulamayı oluştur** (Play Console): "Yaratiko: Çiz ve Canlandır", com.guneslabs.yaratiko, Türkçe, Oyun, Ücretsiz. Uygulama kimliği 4974094059413179868.
2. ✅ **İlk AAB:** API ile dahili test kanalına taslak olarak yüklendi (sürüm kodu 1). Elle yükleme gerekmedi.
3. ✅ **Hizmet hesabı:** `yaratiko-play@enkido-play.iam.gserviceaccount.com` (enkido-play projesinde; proje kotası dolu
   olduğu için yeni proje açılmadı). Play Console'da yalnız Yaratiko için yönetici. Anahtar
   `%USERPROFILE%\Tools\yaratiko-play-service-account.json` (repoda değil). Yapılanlar ✅: `--details`, `--listing --images`,
   `--bundle` (internal, draft), `--products` (8 ürün etkin; Türkiye 184 / 124 / 619 TRY). Komutlar 🔁:
   `python tools/store_play.py --key=C:/Users/ugunes/Tools/yaratiko-play-service-account.json ...`
4. ✅ **Konsol formları** (19.12.2026, web arayüzünde; hazır yanıtlar `docs/konsol_formlari.md`). "Uygulama içeriği"
   sayfasında bekleyen beyan kalmadı.
   - Gizlilik politikası, reklam yok, reklam kimliği yok, devlet/finans/sağlık özelliği yok.
   - Uygulama erişimi: inceleme ekibine yaratiko_all promosyon kodu. 5 kod
     `%USERPROFILE%\Tools\yaratiko-play-review-promo-codes.csv` (repoda değil, 18 Ara 2027'ye kadar).
   - IARC: PEGI 3, ESRB E, USK 0, IARC 3+ (Brezilya satın alma yüzünden 14).
   - Hedef kitle: 5 yaş ve altı, 6–8, 9–12; Families programı; **Teacher Approved'a başvuruldu**.
   - Veri güvenliği: veri toplanmaz, paylaşılmaz; mağazada "Play Families politikasına bağlı" rozeti.
   - Tacir statüsü: hesaptan geliyor, bu uygulamaya da uygulanır. Kullanım koşulları adresi boş (isteğe bağlı).
   - Not: Türkçe arayüzde hedef kitle formunun 2. adımında "İleri" çalışmıyor; adrese `?hl=en` ekleyince geçiyor.
5. ✅ **Ödeme profili** hesapta zaten var. **Lisans testi** hesap genelinde "Enkido test" listesiyle açık (tüm
   uygulamaları etkilediği için değiştirilmedi).
6. ✅ **Mağaza ayarları:** kategori Oyun › Eğitici (Educational); iletişim API ile girilmişti.
7. ✅ **Dahili test** (19.12.2026): liste "GooglePlayTestListem" (5 kişi), sürüm 1 (1.0.0) yayında, incelemesiz.
8. 🔶 **Kapalı test (Alpha)** (19.12.2026): 178 ülke, liste "GooglePlayTestListem", geri bildirim
   guneslabs.dev@gmail.com, sürüm 1 (1.0.0). 18 değişiklik (beyanlar, mağaza sayfası dahil) **Google incelemesinde**
   (genelde 7 güne kadar).
   - 🔑 Senin: kapalı test için **12 kişi** (şu an listede 5). E-postaları ver, listeye ben eklerim 🔁. 12 kişi 14 gün
     katıldıktan sonra üretime başvuru 🔁.

App Store'da sıra şöyle:

1. ✅ **Uygulama kaydı** açıldı (18.12.2026, Apple kimliği 6849313687): Bundle ID `com.guneslabs.yaratiko`, birincil
   dil Türkçe, SKU `yaratiko`. Mağaza metinleri ve gizlilik/destek adresi, yaş derecelendirmesi (Kids 6–8) ve sekiz ürün
   (Aile Paylaşımı açık) API ile yüklendi. 32 ekran görüntüsü (iPhone 6.9" + iPad 13", TR + EN) yüklendi. Web arayüzünden:
   App Privacy "Data Not Collected" yayımlandı; fiyat ücretsiz; 174 ülke (Çin anakarası hariç: oyun lisansı ve AIGC
   belgeleri ister). Paid Apps sözleşmesi, banka ve vergi zaten aktif.
   - ✅ 19.12.2026: içerik hakları "üçüncü taraf içerik var, haklar tamam" (açık lisanslı emoji yazı tipi,
     `--content-rights`); telif satırı "2026 GunesLabs" (`--listing --copyright=...`).
   - ⏳ Senin: hesap genelinde AB trader (DSA) beyanı (Business sayfasındaki kırmızı uyarı).
   - ⏳ Senin: App Review iletişimi için ad, soyad, telefon (yalnız inceleme ekibi görür). Gelince 🔁
     `store_appstore.py --review --first=… --last=… --phone=+90…` (e-posta ve not hazır).
   - 🔶 iOS derlemesi: `.github/workflows/ios.yml` (GitHub'ın macOS makinesinde Godot → Xcode → bulut imza → TestFlight).
     Herkese açık `ufukgunes/yaratiko` deposunda çalışıyor (açık depoda Mac dakikası ücretsiz, fatura engeli yok); senin
     onayınla 19.12.2026'da açıldı. Depoya geçmiş değil, tek commit'lik anlık görüntü gider (yazar ufukgunes@msn.com,
     iş e-postası görünmez): `git commit-tree HEAD^{tree}` → `git push … <sha>:refs/heads/main`. Dört gizli değer girildi
     (`APPLE_TEAM_ID` = ND5K8R44TW). Derleme: `gh workflow run ios.yml -R ufukgunes/yaratiko`. İş bitince depo gizlenebilir.
2. ✅ **API anahtarı:** ekip anahtarı (Admin) `%USERPROFILE%\Tools\AuthKey_3KJPUTT9S2.p8`, Issuer ID
   `aa8fb269-ec5b-4aa8-9853-7ee59a736320`. Anahtar çalışıyor (18.12.2026). Bundle ID `com.guneslabs.yaratiko` API ile kaydedildi (18.12.2026).
   - Sonra ben yüklerim 🔁: mağaza metinleri, gizlilik ve destek adresi (`python tools/store_appstore.py --listing
     --site=https://ufukgunes.github.io/yaratiko-site/`), ekran görüntüleri
     (`--screenshots`), yaş derecelendirmesi (`--age-rating --kids-band=SIX_TO_EIGHT`), sekiz ürün Aile Paylaşımı açık (`--products --family-sharing`).
3. ⏳ **Paid Apps sözleşmesi**, banka ve vergi formları. Bunlar olmadan uygulama içi ürün satılamaz.
4. ⏳ **App Privacy** (web arayüzünde): "Veri toplanmaz" (`docs/konsol_formlari.md` ✅).
5. 🔶 **iOS derlemesi:** Mac yok; yukarıdaki GitHub Actions yolu (Godot'nun Xcode projesi → TestFlight).
6. **Görseller:** App Store'un istediği iPhone 6,9" (2868×1320) ve iPad 13" (2752×2064) takımları
   `tests/StoreShots.tscn -- --set=iphone69` / `--set=ipad13` ile üretilir ✅ (önce tur o boyutta çalışır, komutlar
   `docs/magaza_metinleri.md`'de). Ürün inceleme görüntüsü de aynı adımda çıkar.

- [ ] ⏳ **Ürünler:** iki mağazada da aynı kimliklerle, **tek seferlik (non-consumable)** ürün olarak açılır.
  - Dünyalar: `hab_space`, `hab_ocean`, `hab_dino`, `hab_ice`, `hab_candy`, `hab_lava`.
  - Sihirli fırça seti `brush_magic`, hepsini açan paket `yaratiko_all`.
  - Adlar, açıklamalar (Apple sınırlarında) ve fiyatlar `docs/konsol_formlari.md` ✅: dünya 2,99, fırça seti
    1,99, Evren 9,99 USD (karar verildi). Değişirse yalnız o tablo değişir. Oyundaki fiyatı mağaza verir.
- [ ] ⏳ **Metinler:** başlık, kısa ve uzun açıklama, App Store alt başlığı ve anahtar kelimeler, TR ve EN, karakter
  sınırları içinde: `docs/magaza_metinleri.md` ✅. `python tools/store_content.py` denetler ✅.
- [ ] ⏳ **Görseller:**
  - 8 ekran görüntüsü ve Play'in 1024×500 öne çıkan görseli: `tests/StoreShots.tscn` üretir, `build/magaza/` ✅.
  - Simge: `docs/magaza/icon_512.png` ✅.
- [ ] ⏳ **Tanıtım videosu:** `./tools/make_promo.ps1` 40 sn'lik TR ve EN videoyu `build/promo/` altına kaydeder ✅.
  - Play Console video için bir YouTube adresi ister. Videoyu YouTube'a yükle ("liste dışı" da olur), adresini
    konsola gir.
  - App Store önizleme videosu 15–30 sn olmalı ve cihaz çözünürlüğünde kaydedilmeli. iOS'a geçince kısa
    sürümünü üretirim 🔁.
- [x] ✅ **Politika beyanları:** Google Play Families ve hedef kitle beyanı ("Teacher Approved" başvurusu dahil), Apple Kids
  Category, IARC ve App Store yaş derecelendirmesi anketleri.
  - Cevapların dayanakları `docs/yayin_kontrol_listesi.md` içinde ✅: veri yok, reklam yok, izin yok, dış
    bağlantılar ve satın alma ebeveyn kilidinin arkasında.

## 6. Derleme ve cihaz testi

- [x] ✅ **Satın alma eklentileri:** Fokurdi'dekiler kuruldu. Google Play Billing 3.3 ve iOS için StoreKit 2. Yayın
  derlemesi sahte mağazayı asla seçmez.
  - ⏳ Gerçek hesapla denenmedi: dahili test sürümünü Play'den kur (lisans test hesabıyla). Bir dünya al, sonra
    "Satın alımları geri yükle"yi dene. Mümkünse bekleyen bir ödemeyi (yavaş test kartı) ve iadeyi de dene. Bir şey
    tutmazsa bana getir 🔁.
- [x] ✅ **Paylaşım eklentisi (Android):** Ebeveyn Alanı'ndan kaydedilen kart ve resim galeriye (Resimler/Yaratiko),
  yazdırılacak sayfa PDF olarak İndirilenler/Yaratiko'ya gider ve telefonun paylaşım menüsü açılır. Ek izin istemez.
  Kaynağı `android_plugins/YaratikoShare/`.
  - ⏳ Gerçek tablette dene: bir kimlik kartı ve bir boyama sayfası kaydet, galeride görün, WhatsApp'a gönder.
  - ⏳ iOS'ta paylaşım için ayrıca bir eklenti gerekir (Mac'te derlenir) 🔁. O gelene kadar iOS'ta dosya yalnızca
    uygulamanın içinde kalır.
- [x] ✅ **Release imzası:** yükleme anahtarı `%USERPROFILE%\Tools\yaratiko-upload.jks`, parolası yanındaki
  `yaratiko-upload-password.txt` (depoda değil). `./tools/release_android.ps1` imzalı AAB'yi üretir.
  - ⏳ **İkisinin yedeğini al** (şifre yöneticisi + çevrimdışı bir kopya). Play App Signing açılacağı için anahtar
    kaybolursa konsoldan sıfırlatılabilir, ama bu günler sürer.
  - Her Play yüklemesinden önce `export_presets.cfg` içindeki Android `version/code` bir artar 🔁.
- [ ] ⏳ **Son cihaz turu:** release yapıyı gerçek tablette baştan sona oyna.
  - İzinleri `aapt dump permissions` ile yeniden kontrol et (`docs/yayin_kontrol_listesi.md`).
  - Kamera delikli bir Android 15+ telefonda da aç. Oyunun iki yanında siyah bir şerit olmalı, delik birinin içinde
    kalmalı; telefonu ters çevirince oyun yerinde kalır. Delik oyunun üstündeyse ya da şerit fazla geniş geliyorsa
    `pull_drawings.ps1`'in yazdığı "çentik payı" ile bana getir 🔁.

## 7. Yayın ve sonrası

- [ ] ⏳ Kapalı test kanalı → üretim. Yayından hemen önce güncel Apple App Review Guidelines (Kids) ve Google Play
  Families politikasını yeniden oku (spec §8.3'ün uyarısı).
- [ ] ⏳ İlk yorumları ve puanı izle (spec §12 hedefi: 4,5 ve üstü). Tekrarlayan bir şikâyet olursa bana getir 🔁.
- [ ] ⏳ Pazarlama (spec §13): "çocuğumun çizimi canlandı" videoları, kreş ve ilkokul öğretmenleri.
  - Yazdırılabilir etkinlik sayfası Ebeveyn Alanı'nda ✅.
