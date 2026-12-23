shader_type spatial;
render_mode unshaded, cull_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// A BoxMesh divide o UV em 6 faces
	p = fract(UV * vec2(3.0, 2.0)) * 2.0 - 1.0;
	float raio = length(p);
	float espiral = sin(atan(p.y, p.x) * 3.0 + raio * 14.0 - TIME * 4.0);
	vec3 cor = mix(vec3(0.02, 0.0, 0.06), vec3(0.55, 0.1, 0.8), smoothstep(0.2, 1.0, espiral));
	ALBEDO = cor * (1.2 - raio * 0.6);
}
