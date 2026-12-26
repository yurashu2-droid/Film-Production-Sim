shader_type spatial;

// 会社の廃材置き場（production_yard.gd）でも使う：草は少なく（verge 0）、灰色の砕石で、油とわだちのしみ（oil）がある
uniform vec3 clay_dark = vec3(0.29, 0.217, 0.135);
uniform vec3 clay_light = vec3(0.42, 0.335, 0.226);
uniform float verge_amount = 1.0;
uniform float weed_amount = 1.0;
uniform float oil = 0.0;
varying vec2 world_xz;
varying float world_y;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_xz = at.xz;
	world_y = at.y;
}

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = fract(point);
	vec2 t = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), t.x),
			mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), t.x), t.y);
}

void fragment() {
	float large = noise(world_xz * 0.38);
	float mid = noise(world_xz * 1.7 + 9.0);
	float gravel = noise(world_xz * 10.0);
	float grit = noise(world_xz * 31.0);
	float verge = smoothstep(11.0, 16.8, abs(world_xz.y))
			+ smoothstep(13.5, 20.0, abs(world_xz.x));
	// 土手（高い所）は草に覆われる。土は、すそと踏み跡にだけ見える
	float bank = smoothstep(0.05, 0.7, world_y + (mid - 0.5) * 0.5);
	verge *= verge_amount;
	float weeds = weed_amount * smoothstep(0.62, 0.88, large + 0.37 * verge + (mid - 0.5) * 0.30);
	weeds = max(weeds * 0.75, bank * (0.72 + 0.28 * large));
	vec3 clay = mix(clay_dark, clay_light, large * 0.7 + mid * 0.3);
	vec3 green = mix(vec3(0.17, 0.235, 0.085), vec3(0.32, 0.345, 0.15), mid * 0.6 + large * 0.4);
	// 人のよく通るまん中は、踏み固められて明るい
	clay *= 1.0 + 0.10 * verge_amount * (1.0 - smoothstep(4.0, 11.0, length(world_xz + vec2(0.0, 2.0))));
	float stain = oil * smoothstep(0.66, 0.80, noise(world_xz * 0.62 + 31.0) + (mid - 0.5) * 0.22);
	clay *= 1.0 - 0.38 * stain;
	// 砕石：ところどころに明るい粒
	float chips = step(0.80, noise(world_xz * 17.0 + 5.0)) * (0.10 + 0.20 * grit);
	ALBEDO = mix(clay, green, weeds) * (0.80 + 0.26 * gravel + 0.14 * grit + chips * (1.0 - weeds) * (1.0 - stain));
	ROUGHNESS = 1.0 - 0.45 * stain;
}
