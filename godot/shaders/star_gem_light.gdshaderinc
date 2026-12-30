// 石の中・かけらの面に映る、まわりの景色のかわり：上に明るい空、横にやわらかい明かり2つ、下は暗い床（star_gem.gdshader・star_gem_shard.gdshader）
vec3 around(vec3 d) {
	vec3 c = mix(vec3(0.10, 0.09, 0.10), vec3(0.62, 0.66, 0.74), smoothstep(-0.25, 0.55, d.y));
	c += vec3(2.0, 1.85, 1.7) * smoothstep(0.86, 0.95, dot(d, normalize(vec3(0.55, 0.62, 0.56))));
	c += vec3(0.8, 0.85, 1.0) * smoothstep(0.80, 0.93, dot(d, normalize(vec3(-0.80, 0.25, 0.35))));
	c += vec3(0.9, 0.8, 0.8) * smoothstep(0.90, 0.96, dot(d, normalize(vec3(0.45, 0.55, -0.70))));
	return c;
}
