shader_type spatial;
render_mode unshaded;

// Painel de luz do teto. INSTANCE_CUSTOM.r = quanto está acesa, de 0 a 1
uniform vec4 cor : source_color = vec4(1.0);
uniform vec2 tamanho = vec2(0.6, 1.2);

varying vec2 pos;
varying float brilho;

void vertex() {
	pos = VERTEX.xz;
	brilho = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec2 d = tamanho * 0.5 - abs(pos);
	float moldura = 1.0 - step(0.035, min(d.x, d.y));
	// Duas lâmpadas compridas atrás do difusor
	float tubo = 1.0 - smoothstep(0.0, tamanho.x * 0.2, abs(abs(pos.x) - tamanho.x * 0.22));
	vec3 acesa = mix(cor.rgb, vec3(1.0), 0.35 * tubo) * (0.75 + 0.35 * tubo);
	vec3 difusor = mix(cor.rgb * 0.035, acesa, brilho);
	ALBEDO = mix(difusor, cor.rgb * (0.04 + 0.2 * brilho), moldura);
}
