shader_type spatial;

// Móveis e peças: a cor vem dos vértices e o alfa diz do que é feito
// (1 = fosco, 0,3 = metal polido, 0 = brilha sozinho)
uniform vec3 tom : source_color = vec3(0.5); // cor do ambiente, que encarde tudo
uniform float encardido = 0.16;
uniform float desgaste = 0.5;
uniform sampler2D tex_ruido : repeat_enable, filter_linear_mipmap;

varying vec3 pos;
varying vec3 lado;
varying float do_chao;

void vertex() {
	pos = VERTEX;
	lado = NORMAL;
	do_chao = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 cor = pow(COLOR.rgb, vec3(2.2)); // vértice vem em sRGB
	vec2 uv = abs(lado.y) > 0.6 ? pos.xz : vec2(pos.x + pos.z, pos.y);
	float mancha = texture(tex_ruido, uv * 0.35 + 0.17).r;
	float grao = texture(tex_ruido, uv * 2.3).r;
	float fosco = COLOR.a;
	float luz = 1.0 - smoothstep(0.02, 0.1, fosco);

	vec3 suja = mix(cor, tom * 0.5, encardido);
	suja *= 1.0 + (grao - 0.5) * 0.35 * desgaste;
	suja *= 1.0 - smoothstep(0.45, 0.8, mancha) * 0.55 * desgaste;
	suja *= mix(0.55, 1.0, smoothstep(-0.05, 0.45, do_chao)); // encosta no chão
	ALBEDO = mix(suja, cor * 0.3, luz);
	EMISSION = cor * luz * (0.75 + 0.25 * grao);
	ROUGHNESS = clamp(mix(0.25, 0.95, fosco) + mancha * 0.2, 0.0, 1.0);
	SPECULAR = mix(0.7, 0.35, fosco);
}
