shader_type canvas_item;
// Procedural graphite / coloured-pencil hatching.
// Vertex COLOR packing:  r = tone (0 paper .. 1 dark)   g = hatch angle seed
//                        b = coloured-pencil mix        a = 1 opaque paper base, <1 ink-only overlay (alpha)
// UV.x >= 50 marks "part space" fills; anything else is passed through untouched (strokes, UI).
uniform vec3 graphite = vec3(0.12, 0.12, 0.14);
uniform vec3 tint = vec3(0.70, 0.16, 0.14);
uniform vec3 paper = vec3(0.945, 0.915, 0.86);
uniform float boil = 0.0;

varying vec2 puv;
varying vec4 pcol;

float h21(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1,0)), f.x), mix(h21(i + vec2(0,1)), h21(i + vec2(1,1)), f.x), f.y);
}
// one hatch layer: returns ink coverage 0..1
float layer(vec2 p, float ang, float spacing, float tone, float gate, float seed){
	float ca = cos(ang), sa = sin(ang);
	vec2 d = vec2(ca, sa); vec2 n = vec2(-sa, ca);
	float s = dot(p, n) / spacing;
	s += (vn(p * 0.045 + seed) - 0.5) * 0.9;
	float id = floor(s);
	float f = fract(s);
	float r = h21(vec2(id, seed));
	// lines appear progressively as tone passes their personal threshold
	float on = smoothstep(gate + r * 0.25, gate + r * 0.25 + 0.12, tone);
	// stroke starts / ends along its length (broken pencil strokes)
	float t = dot(p, d) / 60.0 + r * 9.0;
	float seg = smoothstep(0.15, 0.5, vn(vec2(t, id * 3.7 + seed)));
	float w = 0.16 + 0.12 * tone;
	float cl = 1.0 - smoothstep(w * 0.5, w * 0.5 + 0.18, abs(f - 0.5));
	return cl * on * seg;
}
void vertex(){
	puv = UV;
	pcol = COLOR;
}
void fragment(){
	if (puv.x >= 50.0) {
	vec2 p = (puv - vec2(100.0, 0.0)) * 100.0; // part-space px
	float tone = clamp(pcol.r, 0.0, 1.0);
	float ang = pcol.g * 6.2831;
	float seed = floor(pcol.g * 977.0) * 0.37 + boil * 0.013;
	// slow boil: wobble coordinates a touch each boil step
	p += vec2(sin(boil * 1.7 + p.y * 0.03), cos(boil * 1.3 + p.x * 0.03)) * 0.8;
	float ink = 0.0;
	ink = max(ink, layer(p, ang, 6.5, tone, 0.04, seed));
	ink = max(ink, layer(p, ang + 1.05, 6.0, tone, 0.34, seed + 3.1));
	ink = max(ink, layer(p, ang - 0.55, 5.5, tone, 0.58, seed + 7.7));
	ink = max(ink, layer(p, ang + 1.9, 4.5, tone, 0.78, seed + 11.3));
	float grain = vn(p * 0.9 + boil * 0.31);
	float smudge = tone * 0.20 * (0.65 + 0.7 * grain);
	vec3 ink_col = mix(graphite, tint, pcol.b);
	if (pcol.a > 0.99) {
		vec3 base = paper - vec3(smudge * 0.55);
		base = mix(base, ink_col, pcol.b * smudge * 0.8);
		vec3 c = mix(base, ink_col, clamp(ink * 0.92, 0.0, 1.0));
		COLOR = vec4(c, 1.0);
	} else {
		float a = clamp(ink * 0.92 + smudge * 0.7, 0.0, 1.0) * pcol.a;
		COLOR = vec4(ink_col, a);
	}
	}
}
