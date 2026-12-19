class_name PdfWriter
extends RefCounted
## Minimal one-page PDF writer (spec 8.2 "boyama sayfası PDF/PNG"): an A4 page
## with one full-page JPEG image (DCTDecode). Enough for a printable colouring
## page without any plugin; every printer dialog and PDF viewer reads it.

const A4_PT := Vector2(595.28, 841.89)


static func image_page(img: Image, path: String, quality: float = 0.9) -> Error:
	var src := img.duplicate() as Image
	if src.has_mipmaps():
		src.clear_mipmaps()
	src.convert(Image.FORMAT_RGB8)
	var jpg := src.save_jpg_to_buffer(quality)
	if jpg.is_empty():
		return ERR_CANT_CREATE
	# fit the image on the page, keeping its aspect
	var scale := minf(A4_PT.x / src.get_width(), A4_PT.y / src.get_height())
	var w := src.get_width() * scale
	var h := src.get_height() * scale
	var x := (A4_PT.x - w) / 2.0
	var y := (A4_PT.y - h) / 2.0
	var content := "q %.2f 0 0 %.2f %.2f %.2f cm /Im0 Do Q" % [w, h, x, y]

	var out := PackedByteArray()
	var offsets: Array[int] = []
	out.append_array("%PDF-1.4\n%âãÏÓ\n".to_utf8_buffer())
	var objs: Array = [
		"<< /Type /Catalog /Pages 2 0 R >>",
		"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
		"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 %.2f %.2f] /Resources << /XObject << /Im0 4 0 R >> >> /Contents 5 0 R >>" % [A4_PT.x, A4_PT.y],
		null,  # the image stream, binary
		"<< /Length %d >>\nstream\n%s\nendstream" % [content.length(), content],
	]
	for i in objs.size():
		offsets.append(out.size())
		out.append_array(("%d 0 obj\n" % (i + 1)).to_utf8_buffer())
		if objs[i] == null:
			var head := "<< /Type /XObject /Subtype /Image /Width %d /Height %d /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length %d >>\nstream\n" % [src.get_width(), src.get_height(), jpg.size()]
			out.append_array(head.to_utf8_buffer())
			out.append_array(jpg)
			out.append_array("\nendstream".to_utf8_buffer())
		else:
			out.append_array(str(objs[i]).to_utf8_buffer())
		out.append_array("\nendobj\n".to_utf8_buffer())
	var xref := out.size()
	var table := "xref\n0 %d\n0000000000 65535 f \n" % (objs.size() + 1)
	for o in offsets:
		table += "%010d 00000 n \n" % o
	table += "trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % [objs.size() + 1, xref]
	out.append_array(table.to_utf8_buffer())
	# (as the saves are written: a full device leaves no half PDF)
	return OK if SafeFile.write_bytes(path, out) else ERR_FILE_CANT_WRITE
