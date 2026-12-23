shader_type spatial;

// Papel de parede, rodapé e sujeira calculados pela posição no mundo (sem textura)
uniform vec4 cor : source_color = vec4(0.75, 0.66, 0.3, 1.0);
uniform float altura = 3.0;

varying vec3 pos_mundo;
varying vec3 normal_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float aleatorio(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(
		mix(aleatorio(i), aleatorio(i + vec2(1.0, 0.0)), f.x),
		mix(aleatorio(i + vec2(0.0, 1.0)), aleatorio(i + vec2(1.0, 1.0)), f.x),
		f.y);
}

void fragment() {
	// Coordenada ao longo da parede, em qualquer ângulo
	float u = dot(pos_mundo.xz, vec2(normal_mundo.z, -normal_mundo.x));
	float v = pos_mundo.y;

	float listra = step(0.5, fract(u * 3.0));
	vec3 base = cor.rgb * mix(0.9, 1.0, listra);

	// Manchas, mais fortes perto do chão
	float mancha = ruido(vec2(u, v) * 1.3) * 0.6 + ruido(vec2(u, v) * 5.0) * 0.4;
	float umidade = 1.0 - smoothstep(0.0, altura * 0.6, v);
	base *= 1.0 - smoothstep(0.55, 0.85, mancha) * (0.08 + umidade * 0.18);

	float rodape = 1.0 - step(0.18, v);
	float sanca = step(altura - 0.08, v);
	ALBEDO = mix(base, cor.rgb * 0.3, max(rodape, sanca));
	ROUGHNESS = 0.9;
}
