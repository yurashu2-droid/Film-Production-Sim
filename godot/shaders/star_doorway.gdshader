shader_type spatial;
// 楽屋の車の戸口（star_bus.gd）。暗い中に、鏡の電球の列。lit で灯りがつく
render_mode unshaded, shadows_disabled;
uniform float lit = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(0.58, 1.40);
	// 奥の壁：上から下へ少し明るい、こげ茶
	vec3 c = mix(vec3(0.030, 0.020, 0.022), vec3(0.075, 0.045, 0.035), UV.y);
	// 掛けてある衣装の影
	float cloth = smoothstep(0.02, 0.0, abs(fract(p.x * 9.0) - 0.5) - 0.34) * step(p.y, 0.25) * step(-0.42, p.y);
	c *= 1.0 - 0.45 * cloth;
	// 灯りがつくと、奥の鏡の前から光がこぼれる。衣装の影は残す
	vec3 room = mix(vec3(1.9, 1.45, 0.85), vec3(0.85, 0.36, 0.12), smoothstep(0.05, 0.75, length((p - vec2(0.0, -0.18)) * vec2(1.7, 0.95))));
	c = mix(c, room * (1.0 - 0.30 * cloth) * (0.55 + 0.75 * lit), clamp(lit * 1.6, 0.0, 1.0));
	// 縁の電球
	vec2 q = abs(p);
	float d = min(length(vec2(q.x - 0.235, mod(p.y + 0.09, 0.18) - 0.09)), length(vec2(mod(p.x + 0.0784, 0.1567) - 0.0784, p.y + 0.62)));
	float bulb = smoothstep(0.036, 0.030, d);
	c = mix(c, mix(vec3(0.42, 0.38, 0.30), vec3(3.4, 2.9, 1.9), lit), bulb);
	ALBEDO = c;
}
