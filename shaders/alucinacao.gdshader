shader_type canvas_item;

uniform sampler2D tela : hint_screen_texture, filter_linear;
uniform float forca : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y * 18.0 + TIME * 2.5) * 0.012 * forca;
	uv.y += cos(uv.x * 14.0 + TIME * 1.8) * 0.010 * forca;
	vec2 desvio = (uv - 0.5) * 0.03 * forca * (1.0 + sin(TIME * 3.0));

	vec3 cor;
	cor.r = texture(tela, uv + desvio).r;
	cor.g = texture(tela, uv).g;
	cor.b = texture(tela, uv - desvio).b;
	cor = mix(cor, cor.brg, forca * (0.5 + 0.5 * sin(TIME * 0.9)));
	cor *= 1.0 - forca * smoothstep(0.3, 0.75, distance(SCREEN_UV, vec2(0.5)));
	COLOR = vec4(cor, 1.0);
}
