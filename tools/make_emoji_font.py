"""Oyunun emoji yazı tipini (fonts/emoji.ttf) üretir.

Simgeler (yemekler, kelimeler, düğmeler) emoji. Gömülü bir yazı tipi olmadan
Godot onları cihazın kendi emoji tipinden alır: Android 7-9'da yeni emojiler
(🫐 🪐 🧁 🦴 ...) boş kutu çıkar, 🩷 Android 14'ten önce hiç yoktur ve her
cihazda başka çizimle görünürler. Bu betik Noto Color Emoji'yi (SIL OFL 1.1,
Android'in kendi emoji tipi) yalnızca oyunun kullandığı emojilere indirir:
~10 MB yerine birkaç yüz KB.

Emoji eklendiğinde yeniden çalıştırın; tests/test_emoji.gd koddaki her emojinin
yazı tipinde olup olmadığına bakar.

    python tools/make_emoji_font.py NotoColorEmoji.ttf emoji-data.txt [çıktı.ttf]

  NotoColorEmoji.ttf  https://github.com/googlefonts/noto-emoji (2D/fonts/)
  emoji-data.txt      https://www.unicode.org/Public/15.1.0/ucd/emoji/emoji-data.txt

Kendiliğinden emoji görünen karakterler (Emoji_Presentation), kaynakta
ardından U+FE0F gelenler ve U+1F000 sonrasındaki resimler (🗑 🖍) alınır:
◀ ✓ ✕ ★ gibi metin işaretleri yazı tipine girmez, eskisi gibi metin olarak
çizilir.
"""
import re
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ["scripts/**/*.gd", "addons/**/*.gd", "scenes/**/*.tscn", "data/*.json", "data/*.csv"]
OUT = ROOT / "fonts" / "emoji.ttf"
JOINERS = {0x200D, 0xFE0F, 0x20E3}
SKIN = range(0x1F3FB, 0x1F400)


def presentation(path: str) -> set:
	out = set()
	for line in open(path, encoding="utf-8"):
		m = re.match(r"([0-9A-F]+)(?:\.\.([0-9A-F]+))?\s*;\s*Emoji_Presentation", line)
		if m:
			a = int(m.group(1), 16)
			b = int(m.group(2) or m.group(1), 16)
			out.update(range(a, b + 1))
	return out


def used_emoji(emoji_presentation: set) -> tuple:
	"""Code points to keep and the text runs they appear in (for ligatures)."""
	keep = set()
	runs = []
	for pattern in SOURCES:
		for f in sorted(ROOT.glob(pattern)):
			text = f.read_text(encoding="utf-8")
			for i, ch in enumerate(text):
				cp = ord(ch)
				nxt = ord(text[i + 1]) if i + 1 < len(text) else 0
				if cp in emoji_presentation or cp >= 0x1F000 or (cp > 0x7F and nxt == 0xFE0F and cp not in JOINERS):
					keep.add(cp)
			# sequences joined into one picture (🧑‍🚀): their ligature stays
			for m in re.finditer("[\U0001F000-\U0001FAFF☀-➿⬀-⯿‍️⃣]+", text):
				if "‍" in m.group(0) or "⃣" in m.group(0):
					runs.append(m.group(0))
	# a run only counts when everything in it is an emoji we keep
	runs = [r for r in runs if all(ord(c) in keep or ord(c) in JOINERS for c in r)]
	return keep, runs


def main() -> None:
	if len(sys.argv) not in (3, 4):
		print(__doc__)
		sys.exit(1)
	font_path, data_path = sys.argv[1], sys.argv[2]
	out = Path(sys.argv[3]) if len(sys.argv) == 4 else OUT
	keep, runs = used_emoji(presentation(data_path))
	keep = {cp for cp in keep if cp not in SKIN}
	full = TTFont(font_path)
	cmap = full.getBestCmap()
	missing = sorted(cp for cp in keep if cp not in cmap)
	if missing:
		print("Noto Color Emoji'de yok: " + " ".join("U+%04X" % cp for cp in missing))
	opts = subset.Options()
	opts.layout_features = ["*"]
	opts.name_IDs = ["*"]
	opts.name_languages = ["*"]
	opts.notdef_outline = True
	opts.recalc_bounds = True
	sub = subset.Subsetter(opts)
	text = "".join(runs)
	sub.populate(unicodes=sorted(keep | (JOINERS & set(cmap))), text=text)
	sub.subset(full)
	out.parent.mkdir(exist_ok=True)
	full.save(out)
	print("%s: %d emoji, %d KB" % (out.name, len(keep) - len(missing), out.stat().st_size // 1024))


if __name__ == "__main__":
	main()
