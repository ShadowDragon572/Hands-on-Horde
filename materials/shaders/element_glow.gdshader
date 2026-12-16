// Animated element effect, drawn as a material overlay on top of an infused hand
// and its weapon. One shader for all four elements; `style` picks the pattern.
// Additive and unshaded, so it only ever adds glow and never darkens the model.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.55, 0.35, 1.0);
// Same order as ElementData.Kind: 0 Fire, 1 Water, 2 Air, 3 Electro.
uniform int style = 0;
// Overall brightness. 0 turns it off.
uniform float strength = 1.0;
// Bigger = smaller, busier pattern.
uniform float pattern_scale = 8.0;
uniform float speed = 1.0;
// How tight the edge glow is. Higher = thinner rim.
uniform float rim_power = 2.0;
// Brightness steps. Low numbers look more PSX. 0 = smooth.
uniform float steps = 4.0;

// Cheap noise, so the shader needs no texture.
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Three layers of noise at different sizes: lumpy, natural shapes for fire and water.
float fbm(vec2 p) {
	float value = 0.0;
	float amount = 0.5;
	for (int i = 0; i < 3; i++) {
		value += amount * noise(p);
		p *= 2.0;
		amount *= 0.5;
	}
	return value;
}

void fragment() {
	// VERTEX is the surface point in view space (metres, relative to the camera).
	// Your hands are fixed to the camera, so the pattern sticks to them, and it's
	// the same size on the pistol and the rifle even though their meshes are scaled differently.
	vec2 p = VERTEX.xy * pattern_scale;
	float t = TIME * speed;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);

	vec3 color = glow_color.rgb;
	float pattern = 0.0;

	if (style == 0) {
		// Fire: lumpy noise scrolling upward, hot yellow where it's strongest.
		float n = fbm(p + vec2(0.0, -t * 2.0));
		pattern = smoothstep(0.45, 0.75, n);
		color = mix(glow_color.rgb, vec3(1.0, 0.9, 0.4), pattern);
	} else if (style == 1) {
		// Water: thin bright ripple lines drifting down.
		float n = fbm(p * 0.7 + vec2(0.0, t * 0.8));
		pattern = pow(1.0 - abs(sin(n * 12.0 - t * 2.0)), 6.0);
	} else if (style == 2) {
		// Air: soft streaks sweeping diagonally, broken up a little by noise.
		float band = fract((p.x + p.y * 0.6) * 0.35 - t * 1.5);
		pattern = smoothstep(0.0, 0.08, band) * (1.0 - smoothstep(0.08, 0.2, band));
		pattern *= 0.5 + 0.5 * noise(p + t);
	} else {
		// Electro: thin crackle lines that jump to a new random spot 12 times a second,
		// and sometimes skip a beat, so it flickers.
		float jump = floor(t * 8.0);
		float n = noise(p * 1.5 + vec2(jump * 3.17, jump * 1.31));
		pattern = pow(1.0 - abs(n * 2.0 - 1.0), 12.0);
		pattern *= step(0.3, hash(vec2(jump, 0.5)));
	}

	float glow = clamp(rim * 0.6 + pattern, 0.0, 1.0) * strength;
	if (steps > 0.0) {
		glow = floor(glow * steps + 0.5) / steps;  // Posterize: a few hard steps of brightness.
	}
	ALBEDO = color * glow;
}