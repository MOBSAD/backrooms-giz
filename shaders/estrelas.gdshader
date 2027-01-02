shader_type spatial;
render_mode unshaded, fog_disabled;

// Teto do Vazio Azul: um céu sem fundo. Depende só da direção do olhar, então parece infinito
uniform sampler2D tex_ruido : repeat_enable, filter_linear_mipmap;

float sorte(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5);
}

void fragment() {
	vec3 d = normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz);
	vec2 uv = d.xz / (abs(d.y) + 0.35);
	float nuvem = texture(tex_ruido, uv * 0.16 + TIME * 0.0012).r * texture(tex_ruido, uv * 0.31 - TIME * 0.0009).r;
	vec3 cor = mix(vec3(0.004, 0.006, 0.022), vec3(0.03, 0.07, 0.24), smoothstep(0.05, 0.75, nuvem));
	cor += vec3(0.07, 0.02, 0.12) * smoothstep(0.2, 0.9, nuvem);
	for (int i = 0; i < 2; i++) {
		vec2 g = uv * (i == 0 ? 16.0 : 34.0);
		vec2 c = floor(g);
		float s = sorte(c + float(i) * 17.0);
		vec2 centro = 0.25 + 0.5 * vec2(sorte(c + 3.1), sorte(c + 7.7));
		float raio = mix(0.05, 0.14, sorte(c + 11.0));
		float brilho = smoothstep(raio, 0.0, distance(fract(g), centro)) * step(0.72, s);
		cor += brilho * mix(vec3(0.55, 0.7, 1.0), vec3(1.0), sorte(c + 5.0)) * (0.7 + 0.3 * sin(TIME * 1.5 + s * 60.0));
	}
	ALBEDO = cor;
}
