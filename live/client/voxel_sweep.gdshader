shader_type spatial;

// A band of rows climbs the box. A brick changes over when the band passes its centre height: bricks above the band are
// the old level, bricks below are the new one. Every brick moves about its OWN centre (the instance origin).
// style: 0 flip, 1 plane (same look, the plane is drawn by the scene), 2 sparks (particles are drawn by the scene),
//        3 scatter, 4 implode (the reverse particle effect), 5 dissolve, 6 house (the house spawn look, see below).
//        See transition_styles.gd.
uniform float line_y = 0.0;
uniform float band = 0.1;      // height of the changing zone
uniform float mode = 1.0;      // 0 = departing level, 1 = arriving level
uniform int style = 0;
uniform vec4 edge_color : source_color = vec4(0.3, 0.9, 1.0, 1.0);

// style 6, the house spawn look (ported from Tool-GameKit engines/respawn/calm/calm_bricks.gdshader style 10; standard:
// _agent-commons/reference/spawn-vfx-standard.md). Times are seconds on the transition clock `now`; the front sweeps top-down over
// [y0, y0 + h] during [in0, in1]. The arriving level flies in big and blue and lands; the replaced level shrinks, turns blue and
// fades out over [out0, out1] (+ jitter). A refine level (fly <= 0) arrives in place keyed on its parent cell. Values: transition_styles.gd HOUSE.
uniform float now = 0.0;
uniform float in0 = 0.0;
uniform float in1 = 1.0;
uniform float out0 = 1e9;
uniform float out1 = 1e9;
uniform float y0 = 0.0;
uniform float h = 1.0;
uniform float cell = 0.1;      // brick height of this level
uniform float lead = 0.6;      // fly-in time before landing
uniform float fly = 0.6;       // start height in bricks; 0 = refine in place
uniform float house_glow = 0.8;
uniform float grow = 1.8;      // start size of an arriving brick (above 1 it shrinks down onto its spot)
uniform float fade = 1.0;      // 1 = arriving bricks dither in from clear
uniform float xfade = 0.25;    // a replaced brick shrinks and fades over this long
uniform float xjit = 0.15;     // random per-brick delay on that

uniform sampler2DArray tex_albedo : source_color, filter_linear_mipmap, repeat_enable;  // loom: stone, wood, metal, cloth
uniform sampler2DArray tex_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float tile_m = 0.45;       // metres of brick face per texture tile

// Per material tag (0 default, 1 stone, 2 wood, 3 metal, 4 cloth, 5 glass, 6 emissive, 7 structural, 8 charred); see voxel_view.gd TAGS.
const float T_ROUGH[9]  = float[9](0.80, 0.90, 0.68, 0.34, 0.95, 0.10, 0.55, 0.55, 0.97);
const float T_METAL[9]  = float[9](0.00, 0.00, 0.00, 0.85, 0.00, 0.00, 0.00, 0.20, 0.00);
const float T_GRAIN[9]  = float[9](0.00, 0.50, 0.45, 0.30, 0.45, 0.00, 0.00, 0.40, 0.85);  // strength of the loom albedo/normal detail
const float T_RIM[9]    = float[9](0.10, 0.08, 0.12, 0.45, 0.20, 0.70, 0.10, 0.20, 0.03);   // fresnel / rim light
const float T_AO[9]     = float[9](0.32, 0.38, 0.30, 0.28, 0.30, 0.18, 0.15, 0.42, 0.45);   // darkening in the seams between bricks
const float T_TINT[9]   = float[9](1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 0.80, 0.55);   // albedo multiplier: structure reads darker and denser, char nearly black
const int   T_LAYER[9]  = int[9](-1, 0, 1, 2, 3, -1, -1, 1, 0);                              // loom layer: stone, wood, metal, cloth (structural uses wood, charred uses stone)
const float T_EMBER[9]  = float[9](0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.16);          // charred: a faint ember glow in the dark cracks, kept under the bloom threshold

varying vec4 vcol;
varying float glow;
varying vec3 lp;
varying vec3 ln;
varying vec3 bs;
varying flat float tag;
varying flat float jit;
varying float hs_vis;
varying float hs_tint;

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	const float m[16] = float[16](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);
	return (m[i] + 0.5) / 16.0;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	hs_vis = 1.0;
	hs_tint = 0.0;
	if (style == 6) {
		float fy = c.y;
		bool refine = fly <= 0.0;
		if (refine) fy = y0 + (floor((c.y - y0) / (2.0 * cell)) + 0.5) * 2.0 * cell;   // keyed on the parent cell
		float ff = clamp(1.0 - (fy - y0) / h, 0.0, 1.0);                               // top-down
		float t_in = mix(in0, in1, ff);
		float ld = lead;
		if (refine) { t_in += 0.8 * xfade + 0.3 * xjit * hash(c + 3.3); ld = max(xfade, 0.08); }   // zoom in while the parent fades off
		float a = clamp((now - t_in + ld) / ld, 0.0, 1.0);
		vec3 hdir = normalize(vec3(hash(c + 1.3) - 0.5, 0.9 + 0.6 * hash(c + 2.7), hash(c + 4.1) - 0.5));
		float k = 1.0 - a;
		vec3 hoff = hdir * k * k * fly;
		float t_out = mix(out0, out1, ff);
		float u = clamp((now - t_out - xjit * hash(c + 7.7)) / max(xfade, 1e-4), 0.0, 1.0);
		float shrink = (now < t_out) ? 1.0 : (u >= 1.0 ? 0.0 : mix(0.96, 0.35, u));
		float hs = (a <= 0.0) ? 0.0 : (grow > 1.0 ? mix(grow, 1.0, a) : clamp(a * 2.0, 0.0, 1.0)) * shrink;
		if (a < 1.0) hs_vis = mix(1.0, max(a, 0.02), fade);
		if (u > 0.0) hs_vis = min(hs_vis, max(1.0 - u, 0.02));
		hs_tint = (a <= 0.0) ? 0.0 : max(k, u);                                          // blue while not settled: arriving or leaving
		glow = 0.6 * hs_tint + 0.1 * step(0.999, a) * exp(-max(now - t_in, 0.0) * 6.0);
		lp = VERTEX;
		ln = NORMAL;
		bs = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		tag = floor(INSTANCE_CUSTOM.x * 8.0 + 0.5);
		jit = hash(vec3(float(INSTANCE_ID), 3.1, 7.7));
		VERTEX = VERTEX * hs + hoff;
		vcol = COLOR;
	} else {
	float d = line_y - c.y;                                  // > 0 once the band has passed this brick
	float r = hash(c);
	vec3 dir = normalize(vec3(hash(c + 1.3) - 0.5, hash(c + 2.7) - 0.15, hash(c + 4.1) - 0.5) + vec3(0.0001));
	float p = smoothstep(-band * 0.5, band * 0.5, d);
	float near = 1.0 - clamp(abs(d) / (band * 0.5), 0.0, 1.0);
	if (style == 3 || style == 4) {
		p = smoothstep(-band, band * 0.25, d);               // start early so bricks have time to travel
	} else if (style == 5) {
		float dj = d + (r - 0.5) * band * 1.6;               // every brick flips at its own random moment
		p = smoothstep(-0.12 * band, 0.12 * band, dj);
		near = 1.0 - clamp(abs(dj) / (band * 0.3), 0.0, 1.0);
	}
	float a = mix(1.0 - p, p, mode);                         // 1 = in place, 0 = gone
	float t = 1.0 - a;
	float s = a;
	vec3 off = vec3(0.0);
	if (style == 3) {                                        // bricks drift apart / drift in
		off = dir * t * 3.0;
	} else if (style == 4) {                                 // new bricks assemble from far away, old ones burst outward
		if (mode > 0.5) {
			off = dir * t * t * 10.0;
			s = clamp(a * 2.0, 0.0, 1.0);
		} else {
			off = dir * t * 7.0;
		}
	}
	float g = (style == 3 || style == 4) ? clamp(t * 1.6, 0.0, 1.0) : near;
	lp = VERTEX;
	ln = NORMAL;
	bs = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	tag = floor(INSTANCE_CUSTOM.x * 8.0 + 0.5);
	jit = hash(vec3(float(INSTANCE_ID), 3.1, 7.7));
	VERTEX = VERTEX * s * (g > 0.001 ? 0.94 : 1.0) + off;   // resting bricks are seamless; a moving brick opens a small gap
	vcol = COLOR;
	glow = g;
	}
}

void fragment() {
	if (hs_vis < 0.999 && bayer4(FRAGCOORD.xy) >= hs_vis) discard;
	int t = int(tag);
	vec3 a = abs(ln);
	vec3 axis = vec3(a.x > 0.5 ? 1.0 : 0.0, a.y > 0.5 ? 1.0 : 0.0, a.z > 0.5 ? 1.0 : 0.0);
	vec3 q = abs(lp) * 2.0;                                  // 0..1 across the cube; near 1 on two axes at once = a cube edge
	vec3 base = pow(vcol.rgb, vec3(2.2));                    // palette colours are sRGB; the instance colour arrives unconverted
	base *= 1.0 + (jit - 0.5) * 0.16;                        // each brick is a touch lighter or darker than its neighbours

	// Box faces are axis aligned, so triplanar projection reduces to the dominant axis; the offset is per brick.
	vec2 uv = axis.x > 0.5 ? lp.zy * bs.zy : (axis.y > 0.5 ? lp.xz * bs.xz : lp.xy * bs.xy);
	uv = uv / tile_m + vec2(jit * 7.0, fract(jit * 13.0) * 5.0);
	float grain = T_GRAIN[t];
	vec3 nl = ln;
	vec3 ember = vec3(0.0);
	base *= T_TINT[t];
	if (grain > 0.0) {
		float layer = float(T_LAYER[t]);
		vec3 tex = texture(tex_albedo, vec3(uv, layer)).rgb;
		vec3 nm = texture(tex_normal, vec3(uv, layer)).xyz * 2.0 - 1.0;
		base *= mix(vec3(1.0), tex * 1.7, grain);
		vec3 tu = axis.x > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 tv = axis.y > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
		nl = normalize(ln + (tu * nm.x + tv * nm.y) * grain * 1.4);
		ember = vec3(1.0, 0.32, 0.06) * T_EMBER[t] * smoothstep(0.30, 0.10, tex.r) * (0.5 + jit);  // glow where the texture is darkest
	}

	// Seams: near a face edge the brick darkens (contact AO) and its normal tips outward (a bevel that catches the light).
	vec3 tq = q * (1.0 - axis);                              // the two tangent axes only
	float m = max(tq.x, max(tq.y, tq.z));
	float seam = smoothstep(0.72, 1.0, m);
	vec3 outward = sign(lp) * step(vec3(m - 0.0001), tq) * (1.0 - axis);
	nl = normalize(nl + outward * seam * 0.55);
	base *= 1.0 - T_AO[t] * seam;

	if (style == 6) {
		base = mix(base, edge_color.rgb * 0.35, clamp(hs_tint, 0.0, 1.0) * 0.85);   // unsettled bricks read blue
	}
	ALBEDO = base;
	ROUGHNESS = T_ROUGH[t];
	METALLIC = T_METAL[t];
	SPECULAR = t == 5 ? 1.0 : 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(nl, 0.0)).xyz);
	RIM = T_RIM[t];
	RIM_TINT = 0.5;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 glass_glint = t == 5 ? vec3(0.55, 0.75, 1.0) * fres * 0.7 : vec3(0.0);
	vec3 self_lit = t == 6 ? base * 0.9 : vec3(0.0);        // emissive tag: reads lit even in shadow (kept under the bloom threshold)

	float qq = q.x + q.y + q.z - max(q.x, max(q.y, q.z)) - min(q.x, min(q.y, q.z));
	float rim = smoothstep(0.78, 1.0, qq);
	EMISSION = glass_glint + self_lit + ember + edge_color.rgb * glow * (style == 6 ? house_glow : 0.7 + 3.3 * rim);   // house: flat face glow, no cyan edge cage
}
