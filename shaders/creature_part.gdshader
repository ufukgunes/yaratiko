shader_type canvas_item;
// One shader for every creature part (drawn as a grid Polygon2D):
//  - vertex: jelly wobble + poke ripple (spec 6.4), anchored at the joint
//  - fragment: sticker outline (white ring + thin dark edge, spec 6.2.6)

uniform float wobble = 0.01;          // amplitude, fraction of part size
uniform float wobble_speed = 3.0;
uniform float time_offset = 0.0;
uniform float poke = 0.0;             // 1.0 on touch, decays from script
uniform vec2 poke_uv = vec2(0.5);
uniform vec2 anchor_uv = vec2(0.5, 1.0); // the joint: does not move
uniform vec2 size = vec2(256.0);      // texture size in local px
uniform float outline_px = 6.0;       // in texture pixels
uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.18, 0.13, 0.21, 0.85);
uniform float brightness = 1.0;
// printable colouring page: ink stays black, everything else white
uniform bool coloring = false;

varying vec4 v_tint; // vertex colour * modulate (COLOR in fragment already includes the texture)

void vertex() {
	v_tint = COLOR;
	float t = TIME * wobble_speed + time_offset;
	float k = clamp(distance(UV, anchor_uv) * 1.2, 0.0, 1.0);
	vec2 d = vec2(sin(t + UV.y * 6.2832), cos(t * 0.8 + UV.x * 6.2832) * 0.6) * wobble * size * k;
	if (poke > 0.001) {
		vec2 dir = UV - poke_uv;
		float dist = length(dir);
		float ripple = sin(dist * 22.0 - TIME * 16.0) * exp(-dist * 3.0);
		d += normalize(dir + vec2(0.0001)) * ripple * poke * 0.05 * size.x * k;
	}
	VERTEX += d;
}

void fragment() {
	// Always sample level 0 (as with plain linear filtering): automatic LOD
	// blows up while a creature turns through zero width and would show a
	// tiny, half-transparent mip. Mips are only for the 'empty' test below.
	vec4 c = textureLod(TEXTURE, UV, 0.0);
	// The picture is premultiplied (PartRenderer): a soft edge pixel holds
	// ink colour * alpha, so dividing gives the ink back, never a dark fringe.
	c.rgb /= max(c.a, 0.0001);
	vec4 col = vec4(0.0);
	// Fast paths (the 48-tap ring below is the costly part on phones):
	//  - fully inked pixels are covered by the drawing anyway
	//  - a coarse mip that sees no ink within the ring radius -> transparent
	// The texture has mipmaps; a texel of 2^lod px, bilinear, reaches
	// ~2^lod px around, so pick lod with 2^lod > ring radius.
	float reach = outline_px + 3.5;
	float lod = ceil(log2(reach)) + 2.0;  // +1 margin: bilinear reach is per axis
	bool solid = c.a > 0.999 && !coloring;
	bool empty = !solid && c.a < 0.001 && textureLod(TEXTURE, UV, lod).a < 0.001;
	if (solid) {
		col = vec4(c.rgb * brightness, 1.0);
	} else if (!empty) {
		float ring = 0.0;
		float ring2 = 0.0;
		for (int i = 0; i < 16; i++) {
			float a = float(i) * 0.3927;
			vec2 dir = vec2(cos(a), sin(a)) * TEXTURE_PIXEL_SIZE;
			ring = max(ring, textureLod(TEXTURE, UV + dir * outline_px, 0.0).a);
			ring = max(ring, textureLod(TEXTURE, UV + dir * outline_px * 0.5, 0.0).a);
			ring2 = max(ring2, textureLod(TEXTURE, UV + dir * (outline_px + 2.5), 0.0).a);
		}
		col = vec4(edge_color.rgb, ring2 * edge_color.a);
		col = mix(col, vec4(outline_color.rgb, 1.0), smoothstep(0.2, 0.7, ring));
		vec3 body = c.rgb * brightness;
		if (coloring) {
			float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
			// colour borders become lines too, so light-coloured outlines survive
			float edge = 0.0;
			for (int k = 0; k < 4; k++) {
				vec2 o = vec2(float(k == 0) - float(k == 1), float(k == 2) - float(k == 3)) * TEXTURE_PIXEL_SIZE * 2.0;
				vec4 n = textureLod(TEXTURE, UV + o, 0.0);
				edge = max(edge, n.a > 0.5 ? length(n.rgb / n.a - c.rgb) : 0.0);
			}
			body = (lum < 0.3 || edge > 0.35) ? vec3(0.08) : vec3(1.0);
			col = vec4(vec3(0.08), smoothstep(0.2, 0.7, ring));
		}
		col = mix(col, vec4(body, 1.0), c.a);
	}
	COLOR = col * v_tint;
}
