"""Recording list for the voice actor: every line the game can play from a
recorded clip, with its file name and its Turkish and English text.

  python tools/voice_list.py            # writes docs/ses_kayit_listesi.csv
  python tools/voice_list.py --check    # only prints what is recorded / missing

A clip is res://audio/voice/<tr|en>/<key>.ogg (scripts/autoload/Speech.gd).
What the game says through Speech.say_key() can come from a clip: the words
(all worlds), Pitpit's fixed lines and the skeleton names. Lines with a
%s / %d in them (a name, a colour, a number put in at play time) and the story
pages are always read by the device's speech voice, so they are not listed.

The CSV is UTF-8 with a BOM so that Excel opens the Turkish letters right.
"""
import csv
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "ses_kayit_listesi.csv")
VOICE = os.path.join(ROOT, "audio", "voice")


def load_translations():
    rows = {}
    order = []
    with open(os.path.join(ROOT, "data", "translations.csv"), encoding="utf-8", newline="") as f:
        reader = csv.reader(f)
        header = next(reader)
        i_tr, i_en = header.index("tr"), header.index("en")
        for row in reader:
            if len(row) > max(i_tr, i_en) and row[0]:
                rows[row[0]] = (row[i_tr], row[i_en])
                order.append(row[0])
    return rows, order


def gamedata_words():
    """Keys of WORD_ICONS / COLOR_WORDS and the NUMBER_WORDS list in GameData.gd."""
    src = open(os.path.join(ROOT, "scripts", "autoload", "GameData.gd"), encoding="utf-8").read()
    found = []
    for name in ("COLOR_WORDS", "NUMBER_WORDS", "WORD_ICONS"):
        m = re.search(r"const %s := ([\[{])" % name, src)
        start = m.end()
        depth, i = 1, start
        while depth:
            depth += {"[": 1, "{": 1, "]": -1, "}": -1}.get(src[i], 0)
            i += 1
        body = src[start:i - 1]
        if m.group(1) == "{":
            found += re.findall(r'"([a-z0-9_]+)"\s*:', body)
        else:
            found += re.findall(r'"([a-z0-9_]+)"', body)
    return found


def build():
    tr, order = load_translations()
    habitats = json.load(open(os.path.join(ROOT, "data", "habitats.json"), encoding="utf-8"))
    rows = []
    seen = set()

    def add(group, key):
        if key in seen or key not in tr:
            return
        seen.add(key)
        rows.append((group, key) + tr[key])

    for key in order:
        if key.startswith("PIT_") and "%" not in tr[key][0] + tr[key][1]:
            add("Pıtpıt", key)
    for key in order:
        if key.startswith("SKEL_"):
            add("İskelet adı", key)
    for hid, h in sorted(habitats.items(), key=lambda kv: kv[1].get("order", 0)):
        name = tr.get(h.get("name_key", ""), (hid, hid))[0]
        for key in h.get("foods", []) + [h.get("trial_food", "")] + h.get("words", []):
            add("Kelime: " + name, key)
    for key in gamedata_words():
        add("Kelime: diğer", key)
    return rows


def recorded(lang, key):
    return os.path.exists(os.path.join(VOICE, lang, key + ".ogg"))


def main():
    # Turkish names in the summary line: a Windows console is cp1252 otherwise
    sys.stdout.reconfigure(encoding="utf-8")
    rows = build()
    have = {lang: sum(recorded(lang, r[1]) for r in rows) for lang in ("tr", "en")}
    groups = {}
    for r in rows:
        groups[r[0].split(":")[0]] = groups.get(r[0].split(":")[0], 0) + 1
    print("lines: %d (%s)" % (len(rows), ", ".join("%s %d" % kv for kv in groups.items())))
    print("recorded: tr %d / %d, en %d / %d" % (have["tr"], len(rows), have["en"], len(rows)))
    if "--check" in sys.argv:
        return
    with open(OUT, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["No", "Grup", "Anahtar", "Türkçe", "İngilizce", "TR dosyası", "EN dosyası", "TR kayıt", "EN kayıt"])
        for n, (group, key, t, e) in enumerate(rows, 1):
            w.writerow([n, group, key, t, e,
                        "audio/voice/tr/%s.ogg" % key, "audio/voice/en/%s.ogg" % key,
                        "var" if recorded("tr", key) else "", "var" if recorded("en", key) else ""])
    print("wrote", os.path.relpath(OUT, ROOT))


if __name__ == "__main__":
    main()
