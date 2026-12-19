"""App Store Connect'e yükleme (App Store Connect API, .p8 anahtarıyla imzalı ES256 JWT).

    python tools/store_appstore.py --dry-run                                  # ağa çıkmadan ne yükleneceğini gösterir
    python tools/store_appstore.py --key=C:/yol/AuthKey_ABC123.p8 --issuer=<Issuer ID> --check
    python tools/store_appstore.py --key=... --issuer=... --products [--family-sharing]
    python tools/store_appstore.py --key=... --issuer=... --listing [--site=https://ornek.com/] [--copyright="2027 Ad"]
    python tools/store_appstore.py --key=... --issuer=... --screenshots
    python tools/store_appstore.py --key=... --issuer=... --age-rating --kids-band=SIX_TO_EIGHT
    python tools/store_appstore.py --key=... --issuer=... --review [--first=Ad --last=Soyad --phone=+905551112233]
    python tools/store_appstore.py --key=... --issuer=... --content-rights

Önce (App Store Connect'te, bir kez): uygulama kaydı açılır (API ile açılamıyor): bundle ID com.guneslabs.yaratiko,
birincil dil Türkçe, SKU yaratiko. Anahtar ve Issuer ID: Users and Access > Integrations > App Store Connect API.
Web arayüzünde kalanlar (API'de yok ya da kişisel bilgi): App Privacy, uygulamanın fiyatı ve ülkeleri, inceleme
iletişim bilgileri (docs/konsol_formlari.md). İlk uygulama içi ürünler, uygulamanın ilk sürümüyle birlikte incelemeye
gider (sürüm sayfasında seçilir).
Metin ve görseller store_content.py'den gelir (docs/magaza_metinleri.md, docs/konsol_formlari.md, build/magaza/).
Her adım yeniden çalıştırılabilir: var olan kayıt güncellenir, görüntüler silinip yeniden yüklenir.
Fokurdi'deki betiğin Yaratiko uyarlaması; gerçek bir App Store Connect hesabında henüz denenmedi.
Kids yaş bandı: karar SIX_TO_EIGHT (konsol_formlari.md). --kids-band=FIVE_AND_UNDER | SIX_TO_EIGHT | NINE_TO_ELEVEN; verilmezse yazılmaz.
"""
import base64
import hashlib
import json
import os
import re
import sys
import time

import requests

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import store_content as sc  # noqa: E402

API = "https://api.appstoreconnect.apple.com"
LOCALE = {"tr": "tr", "en": "en-US"}
# 6,9" iPhone görüntüleri (2868x1320) 6,7"/6,9" takımına, 13" iPad görüntüleri (2752x2064) 12,9"/13" takımına girer
DISPLAY = {"iphone": "APP_IPHONE_67", "ipad": "APP_IPAD_PRO_3GEN_129"}
PRIMARY_CATEGORY = "EDUCATION"   # konsol_formlari.md: birincil Eğitim, Kids bandı senin kararın
KIDS_BANDS = ("FIVE_AND_UNDER", "SIX_TO_EIGHT", "NINE_TO_ELEVEN")
# Yaş derecelendirmesi: içerik soruları "yok" (konsol_formlari.md). Ebeveyn denetimi var (süre hatırlatıcı, ebeveyn kapısı).
AGE_NONE = ("alcoholTobaccoOrDrugUseOrReferences", "contests", "gamblingSimulated", "gunsOrOtherWeapons",
            "horrorOrFearThemes", "matureOrSuggestiveThemes", "medicalOrTreatmentInformation",
            "profanityOrCrudeHumor", "sexualContentGraphicAndNudity", "sexualContentOrNudity",
            "violenceCartoonOrFantasy", "violenceRealistic", "violenceRealisticProlongedGraphicOrSadistic")
AGE_FALSE = ("gambling", "unrestrictedWebAccess", "lootBox", "messagingAndChat", "userGeneratedContent",
             "advertising", "ageAssurance", "healthOrWellnessTopics", "socialMedia", "sharedLocation",
             "datingAndRelationships")
AGE_TRUE = ("parentalControls",)
EDITABLE = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY")


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def key_id(key_path):
    m = re.fullmatch(r"AuthKey_([A-Z0-9]+)\.p8", os.path.basename(key_path))
    if not m:
        sys.exit("Anahtar dosyasının adı AuthKey_<KEY ID>.p8 olmalı: %s" % key_path)
    return m.group(1)


def no_emoji(text):
    """Apple'in açıklama alanı emoji kabul etmez (Play eder): emojiler ve onlardan kalan baştaki boşluk düşer."""
    out = "".join(c for c in text if ord(c) <= 0xFFFF and c not in "\ufe0f\u200d")
    return "\n".join(line.lstrip() for line in out.split("\n"))


def jwt(key_path, issuer, lifetime=1200):
    """App Store Connect API belirteci: ES256, en çok 20 dakika geçerli."""
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import ec
    from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature
    now = int(time.time())
    head = {"alg": "ES256", "kid": key_id(key_path), "typ": "JWT"}
    claims = {"iss": issuer, "iat": now, "exp": now + lifetime, "aud": "appstoreconnect-v1"}
    signing_input = b64(json.dumps(head).encode()) + "." + b64(json.dumps(claims).encode())
    with open(key_path, "rb") as fh:
        key = serialization.load_pem_private_key(fh.read(), password=None)
    # JWT, DER değil ham r || s ister (32 + 32 bayt)
    r, s = decode_dss_signature(key.sign(signing_input.encode(), ec.ECDSA(hashes.SHA256())))
    return signing_input + "." + b64(r.to_bytes(32, "big") + s.to_bytes(32, "big"))


def ref(kind, ident):
    return {"type": kind, "id": ident}


class ASC:
    def __init__(self, key_path, issuer):
        self.key_path, self.issuer = key_path, issuer
        self.s = requests.Session()
        self.token_at = 0.0

    def call(self, method, path, ok=(200, 201, 204), **kw):
        if time.time() - self.token_at > 900:  # belirteç 20 dakikada düşer; uzun yüklemelerde yenilenir
            self.s.headers["Authorization"] = "Bearer " + jwt(self.key_path, self.issuer)
            self.token_at = time.time()
        url = path if path.startswith("http") else API + path
        r = self.s.request(method, url, timeout=kw.pop("timeout", 120), **kw)
        if r.status_code not in ok:
            raise RuntimeError("%s %s -> %s\n%s" % (method, url.replace(API, ""), r.status_code, r.text[:3000]))
        return r.json() if r.content else {}

    def all(self, path, params=None):
        res = self.call("GET", path, params=params)
        out = list(res["data"])
        while res.get("links", {}).get("next"):
            res = self.call("GET", res["links"]["next"])
            out += res["data"]
        return out

    def create(self, kind, attributes=None, relationships=None, included=None, path=None):
        data = {"type": kind}
        if attributes:
            data["attributes"] = attributes
        if relationships:
            data["relationships"] = {k: {"data": v} for k, v in relationships.items()}
        body = {"data": data}
        if included:
            body["included"] = included
        return self.call("POST", path or "/v1/" + kind, json=body)["data"]

    def update(self, kind, ident, attributes=None, relationships=None, path=None):
        data = {"type": kind, "id": ident}
        if attributes:
            data["attributes"] = attributes
        if relationships:
            data["relationships"] = {k: {"data": v} for k, v in relationships.items()}
        return self.call("PATCH", path or "/v1/%s/%s" % (kind, ident), json={"data": data}).get("data")

    def upload(self, kind, rel, rel_kind, rel_id, path):
        """Dosya yükleme: yer ayırt, parçaları Apple'ın verdiği adreslere gönder, MD5 ile onayla."""
        with open(path, "rb") as fh:
            data = fh.read()
        res = self.create(kind, {"fileName": os.path.basename(path), "fileSize": len(data)},
                          {rel: ref(rel_kind, rel_id)})
        for op in res["attributes"]["uploadOperations"]:
            part = data[op["offset"]:op["offset"] + op["length"]]
            headers = {h["name"]: h["value"] for h in op.get("requestHeaders") or []}
            r = requests.request(op["method"], op["url"], data=part, headers=headers, timeout=300)
            if r.status_code >= 300:
                raise RuntimeError("yükleme %s -> %s %s" % (os.path.basename(path), r.status_code, r.text[:500]))
        self.update(kind, res["id"], {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()})
        return res["id"]

    # ---------------------------------------------------------------- uygulama, sürüm
    def app(self):
        apps = [a for a in self.call("GET", "/v1/apps", params={"filter[bundleId]": sc.PACKAGE})["data"]
                if a["attributes"]["bundleId"] == sc.PACKAGE]
        if not apps:
            sys.exit("App Store Connect'te %s kimlikli uygulama yok: önce uygulama kaydını aç." % sc.PACKAGE)
        return apps[0]

    def app_info(self, app_id):
        infos = self.all("/v1/apps/%s/appInfos" % app_id)
        for info in infos:
            a = info["attributes"]
            if (a.get("state") or a.get("appStoreState")) not in ("READY_FOR_DISTRIBUTION", "READY_FOR_SALE"):
                return info
        return infos[0]

    def version(self, app_id):
        vs = self.all("/v1/apps/%s/appStoreVersions" % app_id,
                      {"filter[platform]": "IOS", "filter[appStoreState]": ",".join(EDITABLE)})
        if not vs:
            sys.exit("Düzenlenebilir iOS sürümü yok: App Store Connect'te yeni sürüm aç (%s)." % sc.version()[0])
        return vs[0]

    # ---------------------------------------------------------------- mağaza sayfası
    def listing(self, app_id, site, copyright_text):
        info = self.app_info(app_id)
        self.update("appInfos", info["id"], relationships={"primaryCategory": ref("appCategories", PRIMARY_CATEGORY)})
        locs = {l["attributes"]["locale"]: l for l in self.all("/v1/appInfos/%s/appInfoLocalizations" % info["id"])}
        for lang in sc.LANGS:
            li = sc.listing(lang)
            attrs = {"name": li["name"], "subtitle": li["subtitle"]}
            if site:
                attrs["privacyPolicyUrl"] = site + "privacy.html"
            if LOCALE[lang] in locs:
                self.update("appInfoLocalizations", locs[LOCALE[lang]]["id"], attrs)
            else:
                self.create("appInfoLocalizations", dict(attrs, locale=LOCALE[lang]), {"appInfo": ref("appInfos", info["id"])})
        ver = self.version(app_id)
        vattrs = {}
        if ver["attributes"]["versionString"] != sc.version()[0]:
            vattrs["versionString"] = sc.version()[0]
        if copyright_text:
            vattrs["copyright"] = copyright_text
        if vattrs:
            self.update("appStoreVersions", ver["id"], vattrs)
        vlocs = {l["attributes"]["locale"]: l
                 for l in self.all("/v1/appStoreVersions/%s/appStoreVersionLocalizations" % ver["id"])}
        for lang in sc.LANGS:
            li = sc.listing(lang)
            attrs = {"description": no_emoji(li["full"]), "keywords": li["keywords"]}
            if site:
                attrs["supportUrl"] = site + "support.html"
            if LOCALE[lang] in vlocs:
                self.update("appStoreVersionLocalizations", vlocs[LOCALE[lang]]["id"], attrs)
            else:
                self.create("appStoreVersionLocalizations", dict(attrs, locale=LOCALE[lang]),
                            {"appStoreVersion": ref("appStoreVersions", ver["id"])})
        return vattrs.get("versionString", ver["attributes"]["versionString"])

    def screenshots(self, app_id):
        ver = self.version(app_id)
        vlocs = {l["attributes"]["locale"]: l
                 for l in self.all("/v1/appStoreVersions/%s/appStoreVersionLocalizations" % ver["id"])}
        for lang in sc.LANGS:
            loc = vlocs.get(LOCALE[lang])
            if loc is None:
                sys.exit("%s sürüm metni yok: önce --listing çalıştır." % LOCALE[lang])
            sets = {s["attributes"]["screenshotDisplayType"]: s
                    for s in self.all("/v1/appStoreVersionLocalizations/%s/appScreenshotSets" % loc["id"])}
            for device, display in DISPLAY.items():
                st = sets.get(display) or self.create(
                    "appScreenshotSets", {"screenshotDisplayType": display},
                    {"appStoreVersionLocalization": ref("appStoreVersionLocalizations", loc["id"])})
                for old in self.all("/v1/appScreenshotSets/%s/appScreenshots" % st["id"]):
                    self.call("DELETE", "/v1/appScreenshots/" + old["id"])
                files = sc.apple_screenshots(device, lang)
                for f in files:  # sırayla yüklenir, mağazada aynı sırada görünür
                    self.upload("appScreenshots", "appScreenshotSet", "appScreenshotSets", st["id"], f)
                print("  %s %s: %d görüntü" % (LOCALE[lang], display, len(files)))

    def age_rating(self, app_id, band):
        info = self.app_info(app_id)
        decl = self.call("GET", "/v1/appInfos/%s/ageRatingDeclaration" % info["id"])["data"]
        known = set(decl.get("attributes") or {})
        attrs = {k: "NONE" for k in AGE_NONE}
        attrs.update({k: False for k in AGE_FALSE})
        attrs.update({k: True for k in AGE_TRUE})
        if band:
            attrs["kidsAgeBand"] = band
        dropped = []
        if known:  # Apple'ın bu sürümde sorduğu alanlarla sınırlı (sorular zamanla değişiyor)
            dropped = sorted(k for k in attrs if k not in known)
            attrs = {k: v for k, v in attrs.items() if k in known}
        self.update("ageRatingDeclarations", decl["id"], attrs)
        unanswered = sorted(k for k in known if k not in attrs and decl["attributes"].get(k) is None
                            and not k.endswith(("Override", "OverrideV2", "Url")))
        return unanswered, dropped

    # ---------------------------------------------------------------- uygulama içi ürünler
    # ---------------------------------------------------------------- inceleme bilgileri ve içerik hakları
    def review_details(self, app_id, first, last, phone):
        """Sürümün inceleme bilgileri: hesap gerekmez, not konsol_formlari.md'den, e-posta oyunun genel adresi.
        Verilmeyen ad / soyad / telefon yazılmaz; eksikler döner."""
        ver = self.version(app_id)
        attrs = {"contactFirstName": first, "contactLastName": last, "contactPhone": phone,
                 "contactEmail": sc.CONTACT_EMAIL, "demoAccountRequired": False, "notes": sc.app_review_note()}
        attrs = {k: v for k, v in attrs.items() if v is not None}
        res = self.call("GET", "/v1/appStoreVersions/%s/appStoreReviewDetail" % ver["id"], ok=(200, 404))
        if res.get("data"):
            self.update("appStoreReviewDetails", res["data"]["id"], attrs)
        else:
            if not phone:
                sys.exit("İnceleme bilgileri ilk kez yazılırken Apple telefon ister: --phone=+90... (ad ve soyadla birlikte)")
            self.create("appStoreReviewDetails", attrs, {"appStoreVersion": ref("appStoreVersions", ver["id"])})
        return sorted(k for k in ("contactFirstName", "contactLastName", "contactPhone") if k not in attrs)

    def content_rights(self, app_id):
        """Üçüncü taraf içerik: açık lisanslı emoji yazı tipi (fonts/emoji.ttf) var, kullanım hakkı lisansla tamam."""
        self.update("apps", app_id, {"contentRightsDeclaration": "USES_THIRD_PARTY_CONTENT"})

    def products(self, app_id, family):
        note, shot = sc.review_note(), sc.review_screenshot()
        with open(shot, "rb") as fh:
            shot_md5 = hashlib.md5(fh.read()).hexdigest()
        territories = [t["id"] for t in self.all("/v1/territories", {"limit": 200})]
        for p in sc.products():
            found = self.call("GET", "/v1/apps/%s/inAppPurchasesV2" % app_id,
                              params={"filter[productId]": p["id"], "limit": 1})["data"]
            attrs = {"name": p["name"]["en"], "reviewNote": note}
            if family:
                attrs["familySharable"] = True   # açıldıktan sonra kapatılamaz
            if found:
                iap = found[0]
                self.update("inAppPurchases", iap["id"], attrs, path="/v2/inAppPurchases/" + iap["id"])
            else:
                iap = self.create("inAppPurchases", dict(attrs, productId=p["id"], inAppPurchaseType="NON_CONSUMABLE",
                                                         familySharable=family),
                                  {"app": ref("apps", app_id)}, path="/v2/inAppPurchases")
            self._iap_localizations(iap["id"], p)
            self._iap_price(iap["id"], p["usd"])
            self._iap_availability(iap["id"], territories)
            self._iap_review_shot(iap["id"], shot, shot_md5)
            print("  %s hazır: %s / %s, %s USD" % (p["id"], p["name"]["tr"], p["name"]["en"], p["usd"]))

    def _iap_localizations(self, iap, p):
        have = {l["attributes"]["locale"]: l for l in self.all("/v2/inAppPurchases/%s/inAppPurchaseLocalizations" % iap)}
        for lang in sc.LANGS:
            attrs = {"name": p["name"][lang], "description": p["desc"][lang]}
            if LOCALE[lang] in have:
                self.update("inAppPurchaseLocalizations", have[LOCALE[lang]]["id"], attrs)
            else:
                self.create("inAppPurchaseLocalizations", dict(attrs, locale=LOCALE[lang]),
                            {"inAppPurchaseV2": ref("inAppPurchases", iap)})

    def _iap_price(self, iap, usd):
        """ABD temel ülke; öteki ülkelere Apple'ın eşdeğer fiyatı (Türkiye'de yerel kademe) kendiliğinden gelir."""
        points = self.all("/v2/inAppPurchases/%s/pricePoints" % iap, {"filter[territory]": "USA", "limit": 200})
        match = [pp for pp in points if pp["attributes"]["customerPrice"] == usd]
        if not match:
            raise RuntimeError("ABD'de %s USD fiyat noktası bulunamadı" % usd)
        self.create("inAppPurchasePriceSchedules", relationships={
            "inAppPurchase": ref("inAppPurchases", iap),
            "baseTerritory": ref("territories", "USA"),
            "manualPrices": [ref("inAppPurchasePrices", "${price}")],
        }, included=[{
            "type": "inAppPurchasePrices", "id": "${price}", "attributes": {"startDate": None},
            "relationships": {"inAppPurchaseV2": {"data": ref("inAppPurchases", iap)},
                              "inAppPurchasePricePoint": {"data": ref("inAppPurchasePricePoints", match[0]["id"])}},
        }])

    def _iap_availability(self, iap, territories):
        try:
            self.create("inAppPurchaseAvailabilities", {"availableInNewTerritories": True},
                        {"inAppPurchase": ref("inAppPurchases", iap),
                         "availableTerritories": [ref("territories", t) for t in territories]})
        except RuntimeError as e:
            if "-> 409" not in str(e):
                raise
            print("    ülkeler zaten seçili")

    def _iap_review_shot(self, iap, path, md5):
        cur = self.call("GET", "/v2/inAppPurchases/%s/appStoreReviewScreenshot" % iap).get("data")
        if cur:
            if (cur.get("attributes") or {}).get("sourceFileChecksum") == md5:
                return
            self.call("DELETE", "/v1/inAppPurchaseAppStoreReviewScreenshots/" + cur["id"])
        self.upload("inAppPurchaseAppStoreReviewScreenshots", "inAppPurchaseV2", "inAppPurchases", iap, path)


def dry_run(args, flags):
    print("Uygulama: %s, sürüm %s" % (sc.PACKAGE, sc.version()[0]))
    site = args.get("site")
    for lang in sc.LANGS:
        li = sc.listing(lang)
        print("%s: %s | %s | açıklama %d, anahtar kelime %d karakter" % (
            LOCALE[lang], li["name"], li["subtitle"], len(li["full"]), len(li["keywords"])))
        for device, display in DISPLAY.items():
            print("  %s: %d görüntü" % (display, len(sc.apple_screenshots(device, lang))))
    print("Gizlilik / destek adresi: %s" % ("%sprivacy.html, %ssupport.html" % (site, site) if site else "verilmedi (--site)"))
    print("Kategori %s, Kids %s; yaş derecelendirmesi: içerik soruları NONE, ebeveyn denetimi var" % (
        PRIMARY_CATEGORY, args.get("kids-band", "seçilmedi (--kids-band, senin kararın)")))
    for p in sc.products():
        print("  ürün %s (Non-Consumable): %s / %s, %s USD" % (p["id"], p["name"]["tr"], p["name"]["en"], p["usd"]))
    print("  inceleme görüntüsü: %s" % sc.review_screenshot())
    print("  Aile Paylaşımı: %s" % ("açık (geri alınamaz)" if "family-sharing" in flags else "kapalı"))
    if "key" not in args or "issuer" not in args:
        print("Yüklemek için --key=<AuthKey_XXXX.p8> ve --issuer=<Issuer ID> ver.")


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    flags = {a[2:] for a in sys.argv[1:] if a.startswith("--") and "=" not in a}
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    if args.get("site") and not args["site"].endswith("/"):
        args["site"] += "/"
    if args.get("site") and not args["site"].startswith("https://"):
        sys.exit("--site https:// ile başlamalı (Apple yalnız güvenli adres kabul eder)")
    if args.get("kids-band") and args["kids-band"] not in KIDS_BANDS:
        sys.exit("--kids-band şunlardan biri olmalı: %s" % ", ".join(KIDS_BANDS))
    problems = sc.check(("apple",))
    if problems:
        sys.exit("İçerik hazır değil:\n" + "\n".join(problems))
    if "dry-run" in flags or "key" not in args or "issuer" not in args:
        dry_run(args, flags)
        return
    asc = ASC(args["key"], args["issuer"])
    app = asc.app()
    print("Uygulama bulundu: %s (%s)" % (app["attributes"]["name"], app["id"]))
    if "check" in flags:
        ver = asc.version(app["id"])
        print("Düzenlenebilir sürüm: %s (%s)" % (ver["attributes"]["versionString"], ver["attributes"].get("appStoreState")))
    if "listing" in flags:
        v = asc.listing(app["id"], args.get("site"), args.get("copyright"))
        print("Mağaza metinleri yazıldı (tr, en-US), sürüm %s, kategori %s" % (v, PRIMARY_CATEGORY))
    if "screenshots" in flags:
        asc.screenshots(app["id"])
        print("Ekran görüntüleri yüklendi (Apple işledikten sonra konsolda görünür)")
    if "age-rating" in flags:
        left, dropped = asc.age_rating(app["id"], args.get("kids-band"))
        print("Yaş derecelendirmesi yazıldı (Kids %s)" % args.get("kids-band", "seçilmedi"))
        if left:
            print("  Konsolda elle yanıtlanacak yeni sorular: %s" % ", ".join(left))
        if dropped:
            print("  Apple'ın artık sormadığı alanlar (yazılmadı; Kids bandı aradaysa konsoldan seç): %s" % ", ".join(dropped))
    if "review" in flags:
        missing = asc.review_details(app["id"], args.get("first"), args.get("last"), args.get("phone"))
        print("İnceleme bilgileri yazıldı (e-posta, not, hesap gerekmez)")
        if missing:
            print("  Eksik (--first / --last / --phone ile ver): %s" % ", ".join(missing))
    if "content-rights" in flags:
        asc.content_rights(app["id"])
        print("İçerik hakları: üçüncü taraf içerik var, haklar tamam (açık lisanslı emoji yazı tipi)")
    if "products" in flags:
        asc.products(app["id"], "family-sharing" in flags)
        print("%d ürün hazır. İlk sürümle birlikte incelemeye gönderilir (sürüm sayfasında ürünleri seç)." % len(sc.products()))


if __name__ == "__main__":
    try:
        main()
    except RuntimeError as e:
        sys.exit("App Store Connect API hatası: %s" % e)
