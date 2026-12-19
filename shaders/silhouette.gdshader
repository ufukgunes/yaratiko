shader_type canvas_item;
// A picture as its shadow (Gölge Eşle): every pixel the ink colour, only the
// shape is left. A colour emoji darkened with modulate keeps its inner lines.
// shadow 1 = silhouette, 0 = the picture itself.

uniform float shadow : hint_range(0.0, 1.0) = 1.0;
uniform vec4 ink : source_color = vec4(0.12, 0.1, 0.18, 0.92);

void fragment() {
	vec4 pic = texture(TEXTURE, UV) * COLOR;
	COLOR = mix(pic, vec4(ink.rgb, ink.a * pic.a), shadow);
}
