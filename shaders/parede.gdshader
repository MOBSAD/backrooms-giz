shader_type spatial;

// Parede calculada pela posição dentro da própria malha, medida a partir das pontas:
// em toda quina o desenho chega na mesma fase, em qualquer ângulo e mesmo se a parede mudar
uniform vec4 cor : source_color = vec4(0.75, 0.66, 0.3, 1.0);
uniform float altura = 3.0;
uniform float listras = 3.0; // por metro, 0 = sem listras
uniform vec2 bloco = vec2(0.0); // tamanho do azulejo ou bloco em metros, 0 = sem
uniform float aspereza = 0.9;
uniform bool quina = false; // cilindro das pontas: sem desenho na horizontal
uniform vec4 neon : source_color = vec4(0.0); // juntas que brilham, no Vazio Azul
uniform sampler2D tex_ruido : repeat_enable, filter_linear_mipmap;

varying float ao_longo;
varying float meia; // metade do comprimento desta face
varying float pos_y;
varying vec2 pos_ruido;

void vertex() {
	ao_longo = abs(NORMAL.x) > 0.5 ? VERTEX.z : VERTEX.x;
	meia = abs(ao_longo);
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	pos_y = pos.y;
	// A origem da parede entra na conta para duas paredes não terem a mesma mancha
	float desvio = dot(MODEL_MATRIX[3].xz, vec2(1.7, 2.3));
	pos_ruido = vec2(ao_longo + desvio, pos.y);
}

// Linha fina que some de longe em vez de tremer. d e largura em metros
float linha(float d, float largura, float pixel) {
	return (1.0 - smoothstep(largura, largura + pixel, d)) * min(1.0, largura / pixel);
}

void fragment() {
	float v = pos_y;
	float comprimento = meia * 2.0;
	float u = quina ? 0.0 : ao_longo + meia; // 0 na ponta
	vec3 base = cor.rgb;

	if (listras > 0.0) {
		// Número inteiro de listras: sempre meia listra clara em cada ponta
		float s = quina ? 0.0 : u / comprimento * max(1.0, round(comprimento * listras));
		float borda = clamp(fwidth(s) * 2.0, 0.01, 1.0);
		float clara = smoothstep(0.5 - borda, 0.5 + borda, abs(fract(s) - 0.5) * 2.0);
		base *= mix(0.9, 1.0, clara);
	}
	if (bloco.x > 0.0) {
		float pixel = max(fwidth(v), 0.002);
		float fila = v / bloco.y;
		float junta = linha((0.5 - abs(fract(fila) - 0.5)) * bloco.y, 0.006, pixel);
		if (!quina) {
			float n = max(1.0, round(comprimento / bloco.x));
			float c = u / comprimento * n;
			float d = (0.5 - abs(fract(c) - 0.5)) * bloco.x;
			junta = max(junta, linha(d, 0.006, max(fwidth(u), 0.002)));
			// Cada peça com um tom
			base *= 0.95 + 0.1 * fract(floor(c) * 0.755 + floor(fila) * 0.57);
		}
		base *= 1.0 - junta * 0.4;
		// O brilho corre devagar pela parede, mais forte perto do chão
		EMISSION = neon.rgb * neon.a * junta * (0.12 + 0.5 * exp(-v * 1.3))
				* (0.7 + 0.3 * sin(TIME * 0.8 - v * 2.0));
	}

	// Manchas, mais fortes perto do chão
	float mancha = texture(tex_ruido, pos_ruido * 0.04).r * 0.6
			+ texture(tex_ruido, pos_ruido * 0.156).r * 0.4;
	float umidade = 1.0 - smoothstep(0.0, altura * 0.6, v);
	// Some perto das pontas: nenhuma mancha é cortada ao meio na quina
	float miolo = smoothstep(0.0, 0.3, min(u, comprimento - u));
	base *= 1.0 - smoothstep(0.5, 0.8, mancha) * (0.1 + umidade * 0.22) * miolo;

	float rodape = 1.0 - step(0.18, v);
	float friso = step(0.155, v) * rodape;
	float sanca = step(altura - 0.08, v);
	base = mix(base, cor.rgb * (0.3 + friso * 0.25), max(rodape, sanca));

	// Oclusão falsa: escurece perto do chão e do teto
	base *= mix(0.62, 1.0, smoothstep(0.0, 0.8, v));
	base *= mix(0.6, 1.0, smoothstep(0.0, 0.7, altura - v));
	ALBEDO = base;
	ROUGHNESS = aspereza;
}
