"""Mağaza içeriği, tek yerden: yükleme betikleri (store_play.py) bunu okur. Fokurdi'deki aracın Yaratiko uyarlaması.

    python tools/store_content.py            # Play içeriğini denetler (karakter sınırları, ürünler, görseller)
    python tools/store_content.py --apple    # App Store görüntüleri ve inceleme notu da

Kaynaklar (elle yazılan, insan okuyan belgeler; burası yalnız ayrıştırır):
    docs/magaza_metinleri.md   başlık, kısa/uzun açıklama, App Store alt başlığı ve anahtar kelimeler (Türkçe, English)
    docs/konsol_formlari.md    "Uygulama içi ürünler" tablosu (kimlik, TR/EN ad ve açıklama, USD fiyat)
    build/magaza/<dil>/        Play görüntüleri ve öne çıkan görsel (tests/StoreShots.tscn)
    build/magaza/<takım>_<dil> App Store görüntüleri: iphone69 (2868x1320), ipad13 (2752x2064)
    docs/magaza/icon_512.png   Play simgesi
"""
import glob
import io
import os
import re
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LISTING_MD = os.path.join(ROOT, "docs", "magaza_metinleri.md")
FORMS_MD = os.path.join(ROOT, "docs", "konsol_formlari.md")
STORE_GD = os.path.join(ROOT, "addons", "idilplay_core", "Store.gd")
SHOTS_DIR = os.path.join(ROOT, "build", "magaza")
ICON = os.path.join(ROOT, "docs", "magaza", "icon_512.png")
PACKAGE = "com.guneslabs.yaratiko"
LANGS = ("tr", "en")

# Play Console ve App Store Connect sınırları
LIMITS = {
    "name": 30,       # Play başlığı ve App Store adı
    "subtitle": 30,   # App Store
    "short": 80,      # Play kısa açıklama
    "full": 4000,     # Play uzun açıklama ve App Store açıklaması
    "keywords": 100,  # App Store
    "iap_name": 30,   # App Store ürün adı (Play 55)
    "iap_desc": 45,   # App Store ürün açıklaması (Play 200)
}
PLAY_SHOT = (1920, 1080)
FEATURE = (1024, 500)
# App Store takımları: cihaz -> (build/magaza altındaki ad, boyut). Apple en çok 10 görüntü alır.
APPLE_SETS = {"iphone": ("iphone69", (2868, 1320)), "ipad": ("ipad13", (2752, 2064))}


def _read(path):
    return io.open(path, encoding="utf-8").read()


def _field(block, label):
    m = re.search(r"^\*\*%s[^*]*:\*\*[ \t]*(.+)$" % re.escape(label), block, re.M)
    if not m:
        raise ValueError("magaza_metinleri.md: '%s' bulunamadı" % label)
    return m.group(1).strip()


def listing(lang):
    """{'name', 'subtitle', 'short', 'full', 'keywords'}: magaza_metinleri.md'nin Türkçe ya da English bölümü."""
    head = "## Türkçe" if lang == "tr" else "## English"
    m = re.search(r"^%s\s*$(.*?)(?=^## |\Z)" % re.escape(head), _read(LISTING_MD), re.S | re.M)
    if not m:
        raise ValueError("magaza_metinleri.md: '%s' bölümü yok" % head)
    block = m.group(1)
    tr = lang == "tr"
    full = re.search(r"^\*\*%s:\*\*\s*$(.*)" % ("Uzun açıklama" if tr else "Long description"), block, re.S | re.M)
    if not full:
        raise ValueError("magaza_metinleri.md: uzun açıklama bulunamadı (%s)" % lang)
    return {
        "name": _field(block, "Başlık" if tr else "Title"),
        "subtitle": _field(block, "Alt başlık" if tr else "Subtitle"),
        "short": _field(block, "Kısa açıklama" if tr else "Short description"),
        "full": full.group(1).strip().replace("**", ""),   # (mağazalar Markdown göstermez)
        "keywords": _field(block, "Anahtar kelimeler" if tr else "Keywords"),
    }


def products():
    """konsol_formlari.md tablosu: [{'id', 'name': {tr, en}, 'desc': {tr, en}, 'usd': '1.99'}], tablodaki sırayla."""
    sec = re.search(r"^## Uygulama içi ürünler.*?$(.*?)(?=^## |\Z)", _read(FORMS_MD), re.S | re.M)
    if not sec:
        raise ValueError("konsol_formlari.md: 'Uygulama içi ürünler' bölümü yok")
    out = []
    for row in re.finditer(r"^\| `([a-z0-9_]+)` \|(.+)\|\s*$", sec.group(1), re.M):
        cells = [c.strip() for c in row.group(2).split("|")]
        if len(cells) != 5:
            raise ValueError("konsol_formlari.md: %s satırında 6 sütun olmalı" % row.group(1))
        price = re.fullmatch(r"(\d+),(\d\d) USD", cells[4])
        if not price:
            raise ValueError("konsol_formlari.md: %s fiyatı '1,99 USD' biçiminde değil: %s" % (row.group(1), cells[4]))
        out.append({"id": row.group(1), "name": {"tr": cells[0], "en": cells[2]},
                    "desc": {"tr": cells[1], "en": cells[3]}, "usd": "%s.%s" % price.groups()})
    return out


def code_products():
    """Store.gd'deki PRODUCTS kimlikleri: mağazadaki ürünler bunlarla birebir aynı olmalı."""
    m = re.search(r"^const PRODUCTS := \{(.*?)^\}", _read(STORE_GD), re.S | re.M)
    return re.findall(r'^\s*"([a-z0-9_]+)":', m.group(1), re.M) if m else []


def screenshots(lang):
    """Play görüntüleri, sırayla (01_..., 02_...); Play en çok 8 alır."""
    return sorted(glob.glob(os.path.join(SHOTS_DIR, lang, "[0-9][0-9]_*.png")))[:8]


def apple_screenshots(device, lang):
    name, _ = APPLE_SETS[device]
    return sorted(glob.glob(os.path.join(SHOTS_DIR, "%s_%s" % (name, lang), "[0-9][0-9]_*.png")))[:10]


def review_note():
    """Apple ürün inceleme notu (konsol_formlari.md'deki tırnak içi İngilizce cümle)."""
    m = re.search(r"Apple ürün inceleme notu:\*\* \*\"(.+?)\"\*", _read(FORMS_MD), re.S)
    if not m:
        raise ValueError("konsol_formlari.md: Apple ürün inceleme notu bulunamadı")
    return " ".join(m.group(1).split())


CONTACT_EMAIL = "guneslabs.dev@gmail.com"


def app_review_note():
    """App Store sürüm inceleme notu (konsol_formlari.md, App Store Connect tablosundaki "İnceleme notu" satırı)."""
    m = re.search(r"^\| İnceleme notu \| \*\"(.+?)\"\* \|", _read(FORMS_MD), re.M)
    if not m:
        raise ValueError("konsol_formlari.md: App Store inceleme notu bulunamadı")
    return " ".join(m.group(1).split())


def review_screenshot():
    """Apple ürün inceleme görüntüsü: Ebeveyn Alanı'ndaki mağaza paneli (turun çıktısı, İngilizce)."""
    return os.path.join(SHOTS_DIR, "review_store_en.png")


def feature_graphic(lang):
    name = "one_cikan_1024x500.png" if lang == "tr" else "feature_1024x500.png"
    return os.path.join(SHOTS_DIR, lang, name)


def version():
    """Android (Play) ön ayarındaki sürüm adı ve kodu: ('1.0.0', 1)."""
    text = _read(os.path.join(ROOT, "export_presets.cfg"))
    m = re.search(r'name="Android \(Play\)".*?\[preset\.\d+\.options\](.*?)(?=^\[preset|\Z)', text, re.S | re.M)
    if not m:
        raise ValueError('export_presets.cfg: "Android (Play)" ön ayarı yok')
    name = re.search(r'^version/name="([^"]+)"', m.group(1), re.M)
    code = re.search(r"^version/code=(\d+)", m.group(1), re.M)
    if not name or not code:
        raise ValueError("export_presets.cfg: Android (Play) ön ayarında version/name ya da version/code yok")
    return name.group(1), int(code.group(1))


def check(stores=("play",)):
    """Sorunların listesi (boşsa her şey yüklenebilir). stores: "play" ve/veya "apple"."""
    problems = []
    for lang in LANGS:
        try:
            li = listing(lang)
        except ValueError as e:
            problems.append(str(e))
            continue
        for key in ("name", "subtitle", "short", "full", "keywords"):
            if len(li[key]) > LIMITS[key]:
                problems.append("%s %s: %d karakter (en çok %d)" % (lang, key, len(li[key]), LIMITS[key]))
        if ", " in li["keywords"] or " ," in li["keywords"]:
            problems.append("%s anahtar kelimelerde virgülün yanında boşluk var (Apple boşluğu da sayar)" % lang)
    try:
        prods = products()
    except ValueError as e:
        return problems + [str(e)]
    ids = [p["id"] for p in prods]
    if sorted(ids) != sorted(code_products()) or len(set(ids)) != len(ids):
        problems.append("konsol_formlari.md ürünleri Store.gd'dekilerle aynı değil: %s / %s" % (ids, code_products()))
    for p in prods:
        for lang in LANGS:
            if len(p["name"][lang]) > LIMITS["iap_name"]:
                problems.append("%s ad (%s) %d karakter" % (p["id"], lang, len(p["name"][lang])))
            if len(p["desc"][lang]) > LIMITS["iap_desc"]:
                problems.append("%s açıklama (%s) %d karakter" % (p["id"], lang, len(p["desc"][lang])))
    if "apple" in stores:
        try:
            review_note()
        except ValueError as e:
            problems.append(str(e))
        if not os.path.exists(review_screenshot()):
            problems.append("Apple inceleme görüntüsü yok: %s (tests/StoreShots.tscn)" % review_screenshot())
        for device, (name, size) in APPLE_SETS.items():
            for lang in LANGS:
                files = apple_screenshots(device, lang)
                if not files:
                    problems.append("build/magaza/%s_%s: görüntü yok (tests/StoreShots.tscn -- --apple)" % (name, lang))
                for f in files:
                    with Image.open(f) as im:
                        if im.size != size or im.mode != "RGB":
                            problems.append("%s: %sx%s %s (beklenen %sx%s RGB)" % (f, im.size[0], im.size[1], im.mode, *size))
    for lang in LANGS:
        if "play" not in stores:
            break
        files = screenshots(lang)
        if len(files) < 4:
            problems.append("build/magaza/%s: %d görüntü (tests/StoreShots.tscn ile üret)" % (lang, len(files)))
        for f in files:
            with Image.open(f) as im:
                if im.size != PLAY_SHOT:
                    problems.append("%s: %sx%s (beklenen %sx%s)" % (f, im.size[0], im.size[1], *PLAY_SHOT))
        fg = feature_graphic(lang)
        if not os.path.exists(fg):
            problems.append("öne çıkan görsel yok: %s" % fg)
        else:
            with Image.open(fg) as im:
                if im.size != FEATURE:
                    problems.append("%s: %sx%s (beklenen 1024x500)" % (fg, *im.size))
    if not os.path.exists(ICON):
        problems.append("simge yok: %s" % ICON)
    try:
        version()
    except ValueError as e:
        problems.append(str(e))
    return problems


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    found = check(("play", "apple") if "--apple" in sys.argv else ("play",))
    for lang in LANGS:
        li = listing(lang)
        print("%s: %s | %s | kısa %d, uzun %d, anahtar %d karakter" % (
            lang, li["name"], li["subtitle"], len(li["short"]), len(li["full"]), len(li["keywords"])))
    for p in products():
        print("  %-13s %-20s %-20s %s USD" % (p["id"], p["name"]["tr"], p["name"]["en"], p["usd"]))
    print("  Play görüntüleri: " + ", ".join("%s %d" % (l, len(screenshots(l))) for l in LANGS))
    for device, (name, _) in APPLE_SETS.items():
        print("  App Store %s: %s" % (name, ", ".join("%s %d" % (l, len(apple_screenshots(device, l))) for l in LANGS)))
    print("\n".join(["SORUN: " + p for p in found]) if found else "İçerik yüklenmeye hazır.")
    sys.exit(1 if found else 0)
