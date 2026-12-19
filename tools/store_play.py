"""Google Play'e yükleme (Android Publisher API v3, hizmet hesabı anahtarıyla).

    python tools/store_play.py --dry-run                                   # ağa çıkmadan ne yükleneceğini gösterir
    python tools/store_play.py --key=C:/yol/play.json --listing --images   # mağaza sayfası (TR + EN) ve görseller
    python tools/store_play.py --key=... --bundle=build/android/yaratiko.aab [--track=internal] [--status=draft]
    python tools/store_play.py --key=... --products                        # sekiz tek seferlik ürün: oluştur/güncelle, etkinleştir
    python tools/store_play.py --key=... --details --email=destek@ornek.com [--website=https://...]

Önce (Play Console'da, bir kez): uygulama oluşturulur; hizmet hesabı Kullanıcılar ve izinler'den davet edilir.
Google, ilk AAB'nin konsoldan elle yüklenmesini isteyebilir; ürünler de ancak BILLING izinli bir derleme yüklendikten
sonra açılabilir. Bu yüzden sıra: ilk AAB (dahili test) -> --products -> --listing --images.
Metin ve görseller store_content.py'den gelir (docs/magaza_metinleri.md, docs/konsol_formlari.md, build/magaza/).
Fokurdi'deki betiğin Yaratiko uyarlaması; o da gerçek bir Play hesabında henüz denenmedi.
"""
import base64
import json
import os
import sys
import time

import requests

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import store_content as sc  # noqa: E402

API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/" + sc.PACKAGE
UPLOAD = "https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/" + sc.PACKAGE
SCOPE = "https://www.googleapis.com/auth/androidpublisher"
PLAY_LANG = {"tr": "tr-TR", "en": "en-US"}
PURCHASE_OPTION = "buy"


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def access_token(key_path):
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import padding
    info = json.load(open(key_path, encoding="utf-8"))
    now = int(time.time())
    head = {"alg": "RS256", "typ": "JWT", "kid": info["private_key_id"]}
    claims = {"iss": info["client_email"], "scope": SCOPE, "aud": info["token_uri"], "iat": now, "exp": now + 3600}
    signing_input = b64(json.dumps(head).encode()) + "." + b64(json.dumps(claims).encode())
    key = serialization.load_pem_private_key(info["private_key"].encode(), password=None)
    sig = key.sign(signing_input.encode(), padding.PKCS1v15(), hashes.SHA256())
    r = requests.post(info["token_uri"], data={"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
                                               "assertion": signing_input + "." + b64(sig)}, timeout=60)
    if r.status_code != 200:
        sys.exit("Erişim anahtarı alınamadı: %s %s" % (r.status_code, r.text))
    return r.json()["access_token"]


class Play:
    def __init__(self, token):
        self.s = requests.Session()
        self.s.headers["Authorization"] = "Bearer " + token
        self.edit = None

    def call(self, method, url, ok=(200,), **kw):
        r = self.s.request(method, url, timeout=kw.pop("timeout", 120), **kw)
        if r.status_code not in ok:
            raise RuntimeError("%s %s -> %s\n%s" % (method, url.replace(API, ""), r.status_code, r.text[:2000]))
        return r.json() if r.content else {}

    # ---------------------------------------------------------------- edit (mağaza sayfası, görsel, derleme)
    def begin(self):
        self.edit = self.call("POST", API + "/edits")["id"]

    def commit(self):
        url = "%s/edits/%s:commit" % (API, self.edit)
        try:
            self.call("POST", url)
        except RuntimeError as e:
            if "changesNotSentForReview" not in str(e):
                raise
            self.call("POST", url + "?changesNotSentForReview=true")
            print("  değişiklikler kaydedildi; incelemeye Play Console'dan gönderilecek")

    def details(self, email, website):
        body = {"defaultLanguage": PLAY_LANG["tr"], "contactEmail": email}
        if website:
            body["contactWebsite"] = website
        self.call("PATCH", "%s/edits/%s/details" % (API, self.edit), json=body)

    def listing(self, lang):
        li = sc.listing(lang)
        body = {"language": PLAY_LANG[lang], "title": li["name"], "shortDescription": li["short"],
                "fullDescription": li["full"]}
        self.call("PUT", "%s/edits/%s/listings/%s" % (API, self.edit, PLAY_LANG[lang]), json=body)

    def images(self, lang, kind, files):
        base = "%s/edits/%s/listings/%s/%s" % (API, self.edit, PLAY_LANG[lang], kind)
        self.call("DELETE", base, ok=(200, 204))
        for f in files:
            with open(f, "rb") as fh:
                self.call("POST", base.replace(API, UPLOAD) + "?uploadType=media", data=fh.read(),
                          headers={"Content-Type": "image/png"})

    def bundle(self, path, track, status, notes):
        with open(path, "rb") as fh:
            res = self.call("POST", "%s/edits/%s/bundles?uploadType=media" % (UPLOAD, self.edit), data=fh,
                            headers={"Content-Type": "application/octet-stream"}, timeout=1800)
        code = str(res["versionCode"])
        release = {"name": sc.version()[0], "versionCodes": [code], "status": status,
                   "releaseNotes": [{"language": PLAY_LANG[l], "text": notes[l]} for l in sc.LANGS]}
        self.call("PUT", "%s/edits/%s/tracks/%s" % (API, self.edit, track), json={"track": track, "releases": [release]})
        return code

    # ---------------------------------------------------------------- tek seferlik ürünler (monetization API)
    def convert(self, usd):
        units, cents = usd.split(".")
        return self.call("POST", API + "/pricing:convertRegionPrices",
                         json={"price": {"currencyCode": "USD", "units": units, "nanos": int(cents) * 10000000}})

    def product(self, p, conv):
        regions = [{"regionCode": code, "price": c["price"], "availability": "AVAILABLE"}
                   for code, c in sorted(conv["convertedRegionPrices"].items())]
        other = conv["convertedOtherRegionsPrice"]
        body = {
            "packageName": sc.PACKAGE, "productId": p["id"],
            "listings": [{"languageCode": PLAY_LANG[l], "title": p["name"][l], "description": p["desc"][l]}
                         for l in sc.LANGS],
            "purchaseOptions": [{
                "purchaseOptionId": PURCHASE_OPTION,
                # Eski Billing kitaplıkları (eklentinin kullandığı) yalnız "geriye uyumlu" satın alma seçeneğini görür
                "buyOption": {"legacyCompatible": True, "multiQuantityEnabled": False},
                "regionalPricingAndAvailabilityConfigs": regions,
                "newRegionsConfig": {"usdPrice": other["usdPrice"], "eurPrice": other["eurPrice"],
                                     "availability": "AVAILABLE"},
            }],
        }
        params = {"allowMissing": "true", "updateMask": "listings,purchaseOptions",
                  "regionsVersion.version": conv["regionVersion"]["version"]}
        self.call("PATCH", "%s/onetimeproducts/%s" % (API, p["id"]), params=params, json=body)

    def activate(self, ids):
        reqs = [{"activatePurchaseOptionRequest": {"packageName": sc.PACKAGE, "productId": pid,
                                                   "purchaseOptionId": PURCHASE_OPTION}} for pid in ids]
        self.call("POST", API + "/oneTimeProducts/-/purchaseOptions:batchUpdateStates", json={"requests": reqs})


RELEASE_NOTES = {"tr": "Yaratiko'nun ilk sürümü: çiz, canlansın; Çayır ücretsiz, altı dünya daha açılabilir.",
                 "en": "Yaratiko's first release: draw it, watch it come alive; the Meadow is free, six more worlds to add."}


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    flags = {a[2:] for a in sys.argv[1:] if a.startswith("--") and "=" not in a}
    args = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
    problems = sc.check()
    if problems:
        sys.exit("İçerik hazır değil:\n" + "\n".join(problems))
    shots = {l: sc.screenshots(l) for l in sc.LANGS}
    if "dry-run" in flags or "key" not in args:
        for l in sc.LANGS:
            li = sc.listing(l)
            print("%s: %s (kısa %d, uzun %d karakter), %d görüntü + öne çıkan görsel" % (
                PLAY_LANG[l], li["name"], len(li["short"]), len(li["full"]), len(shots[l])))
        for p in sc.products():
            print("  ürün %s: %s / %s, %s USD (yerel fiyatlar Play'in önerisiyle)" % (
                p["id"], p["name"]["tr"], p["name"]["en"], p["usd"]))
        aab = args.get("bundle", os.path.join(sc.ROOT, "build", "android", "yaratiko.aab"))
        print("  sürüm: %s (kod %d)" % sc.version())
        print("  derleme: %s (%s)" % (aab, "%.1f MB" % (os.path.getsize(aab) / 1e6) if os.path.exists(aab) else "yok"))
        if "key" not in args:
            print("Yüklemek için --key=<hizmet hesabı JSON> ver.")
        return
    play = Play(access_token(args["key"]))
    if {"listing", "images", "details"} & flags or "bundle" in args:
        play.begin()
        if "details" in flags:
            if "email" not in args:
                sys.exit("--details için --email gerekli")
            play.details(args["email"], args.get("website"))
            print("İletişim bilgileri yazıldı")
        if "listing" in flags:
            for l in sc.LANGS:
                play.listing(l)
            print("Mağaza sayfası metinleri yazıldı (tr-TR, en-US)")
        if "images" in flags:
            icon = sc.ICON
            for l in sc.LANGS:
                play.images(l, "icon", [icon])
                play.images(l, "featureGraphic", [sc.feature_graphic(l)])
                for kind in ("phoneScreenshots", "sevenInchScreenshots", "tenInchScreenshots"):
                    play.images(l, kind, shots[l])
            print("Görseller yüklendi: simge, öne çıkan görsel, telefon ve tablet görüntüleri")
        if "bundle" in args:
            track, status = args.get("track", "internal"), args.get("status", "draft")
            code = play.bundle(args["bundle"], track, status, RELEASE_NOTES)
            print("Derleme yüklendi: sürüm kodu %s, kanal %s (%s)" % (code, track, status))
        play.commit()
        print("Değişiklikler kaydedildi.")
    if "products" in flags:
        prods = sc.products()
        conversions = {}
        for p in prods:
            if p["usd"] not in conversions:
                conversions[p["usd"]] = play.convert(p["usd"])
            play.product(p, conversions[p["usd"]])
            tr_price = conversions[p["usd"]]["convertedRegionPrices"].get("TR", {}).get("price", {})
            print("  %s hazır (Türkiye: %s %s)" % (p["id"], tr_price.get("units", "?"), tr_price.get("currencyCode", "")))
        play.activate([p["id"] for p in prods])
        print("%d ürün etkin." % len(prods))


if __name__ == "__main__":
    try:
        main()
    except RuntimeError as e:
        sys.exit("Play API hatası: %s" % e)
