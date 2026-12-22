shader_type canvas_item;

uniform float fechamento : hint_range(0.0, 1.0) = 0.0;
uniform float curva = 0.18;
uniform float suavidade = 0.08;

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	// Pálpebras arqueadas: o meio abre mais que os cantos
	float abertura = mix(0.5 + curva + suavidade, -suavidade, fechamento) - curva * x * x;
	float preto = smoothstep(abertura - suavidade, abertura + suavidade, abs(UV.y - 0.5));
	COLOR = vec4(0.0, 0.0, 0.0, max(preto, step(0.999, fechamento)));
}
