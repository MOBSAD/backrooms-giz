shader_type spatial;

// Chão e teto pela posição no mundo: carpete, azulejo, concreto ou placas de forro
uniform vec4 cor : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec2 placa = vec2(1.0); // tamanho em metros
uniform vec2 origem = vec2(0.0); // centro de uma placa
uniform float junta = 0.0; // largura em metros, 0 = sem juntas
uniform float fibra = 0.0; // granulado fino
uniform float sujeira = 0.3;
uniform float aspereza = 0.9;
// Vazio Azul: juntas que brilham e ondas de luz onde alguém pisou
uniform vec4 neon : source_color = vec4(0.0);
uniform vec4 ondas[8]; // x, z, idade em segundos (negativa = nenhuma), 1 = criatura
uniform sampler2D tex_ruido : repeat_enable, filter_linear_mipmap;

varying vec2 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 base = cor.rgb;
	float mancha = texture(tex_ruido, pos * 0.045).r;
	float grao = texture(tex_ruido, pos * 0.9).r;
	float risco = 0.0;

	if (junta > 0.0) {
		vec2 g = (pos - origem) / placa + 0.5;
		vec2 d = (0.5 - abs(fract(g) - 0.5)) * placa;
		vec2 pixel = max(fwidth(pos), vec2(0.002));
		vec2 l = (1.0 - smoothstep(vec2(junta), vec2(junta) + pixel, d)) * min(vec2(1.0), junta / pixel);
		float h = fract(dot(floor(g), vec2(0.7549, 0.5698)));
		h = fract(h * h * 37.0);
		base *= 0.93 + 0.1 * h - step(0.94, h) * 0.18; // uma ou outra peça encardida
		risco = max(l.x, l.y);
		base *= 1.0 - risco * 0.45;
	}
	base *= 1.0 + (grao - 0.5) * fibra;
	base *= 1.0 - smoothstep(0.3, 0.9, mancha * 0.75 + grao * 0.25) * sujeira;
	if (neon.a > 0.0) {
		vec3 luz = neon.rgb * risco * 0.3;
		for (int i = 0; i < 8; i++) {
			float idade = ondas[i].z;
			if (idade < 0.0) {
				continue;
			}
			float d = distance(pos, ondas[i].xy);
			float frente = idade * 3.2;
			float anel = smoothstep(0.5, 0.0, abs(d - frente)) + 0.5 * smoothstep(frente, 0.0, d);
			float forca = anel * (1.0 - idade / 2.0);
			vec3 tinta = mix(neon.rgb, vec3(1.0, 0.08, 0.2), ondas[i].w);
			luz += tinta * forca * (0.1 + risco * 1.6);
		}
		EMISSION = luz;
	}
	ALBEDO = base;
	// Onde está sujo brilha menos
	ROUGHNESS = min(1.0, aspereza + mancha * 0.25);
}
