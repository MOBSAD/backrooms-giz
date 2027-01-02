extends RefCounted
# Molda o personagem: tubos de anéis, com cor e pesos por vértice, fundidos em duas
# malhas (corpo e cabeça). As malhas ficam em "static": só a primeira vez é calculada.

enum {QUADRIL, TRONCO, CABECA, OMBRO_E, COTOVELO_E, MAO_E, DEDOS_E, PONTAS_E, OMBRO_D, COTOVELO_D,
	MAO_D, DEDOS_D, PONTAS_D, COXA_E, JOELHO_E, PE_E, COXA_D, JOELHO_D, PE_D}

# O alfa da cor diz o material: 1 tecido, 0 luz acesa, entre eles a aspereza
const VINHO := Color(0.46, 0.19, 0.165)
const MARINHO := Color(0.215, 0.26, 0.35)
const CREME := Color(0.72, 0.66, 0.53)
const MOLETOM := Color(0.47, 0.47, 0.46)
const JEANS := Color(0.28, 0.36, 0.48)
const LONA := Color(0.35, 0.32, 0.21)
const LONA_ESCURA := Color(0.24, 0.22, 0.14)
const TENIS := Color(0.13, 0.13, 0.15)
const COURO := Color(0.3, 0.19, 0.11, 0.6)
const BORRACHA := Color(0.8, 0.77, 0.68, 0.7)
const PELE := Color(0.8, 0.58, 0.46, 0.62)
const CABELO := Color(0.17, 0.115, 0.08, 0.8)
const GIZ := Color(0.95, 0.94, 0.89, 0.95)
const PLASTICO := Color(0.34, 0.34, 0.35, 0.4)
const PRETO := Color(0.06, 0.06, 0.07, 0.35)

# Trama do tecido, vincos, sujeira e as faixas do casaco. UV e UV2.x guardam o ponto em
# repouso, para o desenho não escorregar quando o corpo dobra; UV2.y = 1 é casaco
const SHADER := """
shader_type spatial;

uniform vec3 alto;
uniform vec3 listra;
uniform vec3 baixo;

varying vec3 ponto;
varying float casaco;

float acaso(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float ruido(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(acaso(i), acaso(i + vec3(1, 0, 0)), f.x),
			mix(acaso(i + vec3(0, 1, 0)), acaso(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(acaso(i + vec3(0, 0, 1)), acaso(i + vec3(1, 0, 1)), f.x),
			mix(acaso(i + vec3(0, 1, 1)), acaso(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	ponto = vec3(UV, UV2.x) + 4.0;
	casaco = UV2.y;
}

void fragment() {
	float tecido = step(0.99, COLOR.a);
	float luz = 1.0 - step(0.01, COLOR.a);
	float grosso = ruido(ponto * vec3(26.0, 38.0, 26.0));
	float fino = ruido(ponto * 210.0);
	float tom = mix(1.0, mix(0.74, 1.12, grosso) * mix(0.86, 1.1, fino), mix(0.3, 1.0, tecido));
	vec3 cor = COLOR.rgb;
	if (casaco > 0.5) {
		// Casaco anos 90: ombros escuros, listra clara e o resto vinho
		float y = ponto.y - 4.0;
		float f = fwidth(y) + 0.0005;
		vec3 pano = mix(baixo, listra, smoothstep(1.19 - f, 1.19 + f, y));
		pano = mix(pano, alto, smoothstep(1.222 - f, 1.222 + f, y));
		pano *= mix(1.0, 0.45, smoothstep(0.003 + f, 0.002, min(abs(y - 1.19), abs(y - 1.222))));
		cor *= pano;
	}
	ALBEDO = pow(cor, vec3(2.2)) * tom;
	ROUGHNESS = mix(COLOR.a, 0.95, tecido);
	SPECULAR = mix(0.4, 0.2, tecido);
	// Vincos do pano, pela inclinação do ruído na tela
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float area = dot(px, r1);
	vec3 subida = sign(area) * (dFdx(grosso) * r1 + dFdy(grosso) * r2);
	NORMAL = normalize(abs(area) * NORMAL - 0.007 * tecido * subida);
	// Contorno fraco, para a silhueta não sumir no escuro
	float borda = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = ALBEDO * borda * borda * 0.06 + COLOR.rgb * luz * 1.5;
}
"""

static var corpo: ArrayMesh
static var cabeca: ArrayMesh

var vertices := PackedVector3Array()
var normais := PackedVector3Array()
var cores := PackedColorArray()
var uvs := PackedVector2Array()
var uvs2 := PackedVector2Array()
var ossos := PackedInt32Array()
var pesos := PackedFloat32Array()
var indices := PackedInt32Array()
var casaco: float = 0.0
var pano_torso: Array = [] # anéis prontos do casaco, para vestir as alças


static func preparar() -> void:
	if corpo:
		return
	var shader := Shader.new()
	shader.code = SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("alto", Vector3(MARINHO.r, MARINHO.g, MARINHO.b))
	material.set_shader_parameter("listra", Vector3(CREME.r, CREME.g, CREME.b))
	material.set_shader_parameter("baixo", Vector3(VINHO.r, VINHO.g, VINHO.b))
	var forma := new()
	forma.criar_torso()
	forma.criar_mochila()
	forma.criar_filmadora()
	forma.criar_pochete()
	for lado in [-1.0, 1.0]:
		forma.criar_braco(lado)
		forma.criar_mao(lado)
		forma.criar_perna(lado)
		forma.criar_tenis(lado)
	corpo = forma.fechar(material)
	forma = new()
	forma.criar_cabeca()
	forma.criar_cabelo()
	forma.criar_capuz()
	cabeca = forma.fechar(material)


# ---------- roupa ----------

# As faixas vêm do shader: aqui só o desgaste, mais claro nos ombros e encardido embaixo
func cor_casaco(p: Vector3) -> Color:
	return Color.WHITE.darkened(0.26 * smoothstep(1.12, 0.88, p.y))


func criar_torso() -> void:
	pano_torso = suavizar([
		[Vector3(0, 0.855, 0.005), 0.14, 0.1, 0.11, 2.3],
		[Vector3(0, 0.85, 0.005), 0.152, 0.11, 0.12, 2.3],
		[Vector3(0, 0.872, 0.005), 0.157, 0.114, 0.123, 2.3],
		[Vector3(0, 0.896, 0.005), 0.155, 0.112, 0.121, 2.3],
		[Vector3(0, 0.925, 0.005), 0.171, 0.126, 0.13, 2.3],
		[Vector3(0, 0.98, 0.003), 0.17, 0.124, 0.123, 2.3],
		[Vector3(0, 1.06, 0.0), 0.165, 0.12, 0.115, 2.4],
		[Vector3(0, 1.15, 0.0), 0.172, 0.124, 0.118, 2.5],
		[Vector3(0, 1.23, 0.002), 0.18, 0.122, 0.118, 2.5],
		[Vector3(0, 1.285, 0.006), 0.178, 0.108, 0.112, 2.3],
		[Vector3(0, 1.322, 0.012), 0.15, 0.086, 0.096, 2.1],
		[Vector3(0, 1.345, 0.016), 0.115, 0.068, 0.08, 2.0],
		[Vector3(0, 1.362, 0.018), 0.07, 0.05, 0.06, 2.0],
		[Vector3(0, 1.364, 0.018), 0.0, 0.0, 0.0, 2.0],
	], 1)
	casaco = 1.0
	tubo(pano_torso, 20, cor_casaco, [[TRONCO, 1.0], [QUADRIL, 0.97]], 0.06, func(p: Vector3) -> float:
		var solto := exp(-pow((p.y - 0.97) / 0.06, 2.0))
		return 0.004 * sin(p.y * 75.0 + sin(atan2(p.z, p.x) * 3.0) * 2.0) * (0.35 + solto)
	)
	casaco = 0.0
	# Zíper, com o puxador
	var ziper := []
	for i in 9:
		ziper.append([no_torso(PI / 2.0, 0.875 + i * 0.0555, 0.003), 0.006, 0.004, 0.005, 3.0])
	tubo(ziper, 6, Color(0.55, 0.52, 0.44, 0.45), TRONCO)
	tubo([[no_torso(PI / 2.0, 1.315, 0.008), 0.004, 0.003, 0.003], [no_torso(PI / 2.0, 1.285, 0.01), 0.006, 0.003, 0.003]], 6, CREME, TRONCO)
	tubo([ # barra de malha
		[Vector3(0, 0.852, 0.005), 0.15, 0.108, 0.118, 2.3],
		[Vector3(0, 0.858, 0.005), 0.161, 0.117, 0.127, 2.3],
		[Vector3(0, 0.893, 0.005), 0.16, 0.116, 0.126, 2.3],
		[Vector3(0, 0.902, 0.005), 0.152, 0.108, 0.118, 2.3],
	], 24, MARINHO, QUADRIL)
	# Bolsos
	for lado in [-1.0, 1.0]:
		var corte := []
		for i in 4:
			corte.append([no_torso(PI / 2.0 + lado * (0.72 + i * 0.09), 0.955 + i * 0.03, 0.0), 0.006, 0.004, 0.004])
		tubo(corte, 6, VINHO.darkened(0.45), TRONCO)


# Ponto na superfície do casaco: ângulo PI/2 é a frente
func no_torso(angulo: float, y: float, folga: float) -> Vector3:
	for i in range(1, pano_torso.size()):
		var a: Array = pano_torso[i - 1]
		var b: Array = pano_torso[i]
		if i > 6 and b[0].y >= y and b[0].y > a[0].y:
			var t := clampf((y - a[0].y) / (b[0].y - a[0].y), 0.0, 1.0)
			var volta := contorno(
				angulo, lerpf(a[1], b[1], t) + folga, lerpf(a[2], b[2], t) + folga, lerpf(a[3], b[3], t) + folga, a[4]
			)
			var centro: Vector3 = a[0].lerp(b[0], t)
			return Vector3(centro.x + volta.x, y, centro.z - volta.y)
	return Vector3(0, y, 0)


func criar_braco(lado: float) -> void:
	var manga := suavizar([
		[Vector3(0.1 * lado, 1.325, 0.012), 0.03, 0.045, 0.045],
		[Vector3(0.135 * lado, 1.314, 0.011), 0.043, 0.057, 0.06],
		[Vector3(0.163 * lado, 1.297, 0.01), 0.052, 0.064, 0.066],
		[Vector3(0.182 * lado, 1.262, 0.008), 0.055, 0.065, 0.066],
		[Vector3(0.2 * lado, 1.19, 0.008), 0.053, 0.061, 0.061],
		[Vector3(0.216 * lado, 1.1, 0.01), 0.049, 0.055, 0.055],
		[Vector3(0.224 * lado, 1.05, 0.009), 0.049, 0.053, 0.056],
		[Vector3(0.234 * lado, 0.98, 0.002), 0.048, 0.053, 0.053],
		[Vector3(0.245 * lado, 0.9, -0.008), 0.046, 0.05, 0.05],
		[Vector3(0.249 * lado, 0.872, -0.012), 0.044, 0.048, 0.048],
		[Vector3(0.25 * lado, 0.862, -0.013), 0.034, 0.038, 0.038],
		[Vector3(0.253 * lado, 0.828, -0.016), 0.033, 0.037, 0.037],
		[Vector3(0.253 * lado, 0.824, -0.016), 0.029, 0.033, 0.033],
		[Vector3(0.253 * lado, 0.84, -0.016), 0.02, 0.022, 0.022],
	], 1)
	var o := OMBRO_E if lado < 0.0 else OMBRO_D
	casaco = 1.0
	tubo(manga.slice(0, 19), 12, cor_casaco, [[o, 9.0], [o + 1, 1.062]], 0.035, func(p: Vector3) -> float:
		# Pano amontoado no cotovelo e acima do punho
		var dobra := exp(-pow((p.y - 1.06) / 0.05, 2.0)) + 1.2 * exp(-pow((p.y - 0.91) / 0.04, 2.0)) + 0.25
		return 0.0042 * dobra * sin(p.y * 130.0 + p.z * 45.0 * lado) * smoothstep(0.865, 0.88, p.y)
	)
	casaco = 0.0
	tubo(manga.slice(18), 12, MARINHO, o + 1) # punho


func criar_mao(lado: float) -> void:
	var mao := MAO_E if lado < 0.0 else MAO_D
	var x := 0.253 * lado
	# Pó de giz: some do pulso para as pontas dos dedos
	var tinta := func(p: Vector3) -> Color:
		var po := smoothstep(0.79, 0.68, p.y) * (0.5 + 0.35 * sin(p.z * 170.0 + p.y * 90.0))
		return PELE.lerp(GIZ, clampf(po + 0.12, 0.0, 0.8))
	tubo(suavizar([
		[Vector3(x, 0.85, -0.016), 0.019, 0.024, 0.024],
		[Vector3(x, 0.815, -0.017), 0.0185, 0.025, 0.025],
		[Vector3(x, 0.785, -0.018), 0.0175, 0.034, 0.03],
		[Vector3(x - 0.002 * lado, 0.75, -0.019), 0.0165, 0.039, 0.036, 2.4],
		[Vector3(x - 0.004 * lado, 0.722, -0.019), 0.0135, 0.039, 0.037, 2.6],
		[Vector3(x - 0.005 * lado, 0.708, -0.019), 0.008, 0.034, 0.032, 2.6],
		[Vector3(x - 0.005 * lado, 0.705, -0.019), 0.0, 0.0, 0.0],
	], 0), 10, tinta, [[mao - 1, 9.0], [mao, 0.83]], 0.02)
	var comprimentos := [0.07, 0.079, 0.074, 0.058]
	for d in 4:
		var z: float = -0.047 + d * 0.0187
		var raio := 0.0098 if d < 3 else 0.0085
		var dedo := []
		for i in 5:
			var t := i / 4.0
			var abre := (d - 1.5) * 0.004 * t
			dedo.append([
				Vector3(x - lado * (0.004 + 0.018 * t * t), 0.722 - comprimentos[d] * t, z + abre),
				raio * (1.06 - 0.28 * t), raio * (1.06 - 0.28 * t), raio * (1.06 - 0.28 * t)
			])
		dedo.append([dedo[4][0] + Vector3(-0.003 * lado, -0.005, 0), 0.004, 0.004, 0.004])
		dedo.append([dedo[4][0] + Vector3(-0.003 * lado, -0.006, 0), 0.0, 0.0, 0.0])
		tubo(dedo, 6, tinta, [[mao, 9.0], [mao + 1, 0.716], [mao + 2, 0.686]], 0.008)
	tubo(suavizar([
		[Vector3(x, 0.795, -0.03), 0.01, 0.01, 0.01],
		[Vector3(x - 0.006 * lado, 0.772, -0.05), 0.0135, 0.013, 0.013],
		[Vector3(x - 0.013 * lado, 0.745, -0.064), 0.011, 0.0105, 0.0105],
		[Vector3(x - 0.019 * lado, 0.72, -0.068), 0.0095, 0.0095, 0.0095],
		[Vector3(x - 0.023 * lado, 0.702, -0.067), 0.006, 0.006, 0.006],
		[Vector3(x - 0.0235 * lado, 0.7, -0.067), 0.0, 0.0, 0.0],
	], 0), 8, tinta, mao)


func cor_jeans(p: Vector3) -> Color:
	var cor := JEANS.darkened(0.12)
	var frente := smoothstep(0.0, -0.06, p.z)
	# Desbotado na coxa e no joelho, sujo na barra
	cor = cor.lerp(Color(0.5, 0.57, 0.63), 0.5 * frente * (
		exp(-pow((p.y - 0.47) / 0.05, 2.0)) + 0.7 * exp(-pow((p.y - 0.68) / 0.1, 2.0))
	))
	cor = cor.lerp(Color(0.26, 0.21, 0.13), 0.6 * smoothstep(0.24, 0.06, p.y))
	# Onde ele limpa as mãos de giz
	var palma := Vector2((absf(p.x) - 0.13) / 0.035, (p.y - 0.7) / 0.045).length()
	cor = cor.lerp(GIZ, 0.6 * frente * smoothstep(1.15, 0.5, palma) * (0.7 + 0.3 * sin(p.x * 230.0)))
	cor.a = 1.0
	return cor


func criar_perna(lado: float) -> void:
	var coxa := COXA_E if lado < 0.0 else COXA_D
	if lado < 0.0:
		tubo(suavizar([
			[Vector3(0, 0.93, 0.005), 0.14, 0.1, 0.108, 2.3],
			[Vector3(0, 0.875, 0.007), 0.142, 0.094, 0.104, 2.3],
			[Vector3(0, 0.845, 0.008), 0.12, 0.078, 0.09, 2.1],
			[Vector3(0, 0.8, 0.008), 0.08, 0.066, 0.08, 2.0],
			[Vector3(0, 0.765, 0.008), 0.03, 0.045, 0.055, 2.0],
			[Vector3(0, 0.76, 0.008), 0.0, 0.0, 0.0, 2.0],
		], 0), 20, cor_jeans, QUADRIL)
	tubo(suavizar([
		[Vector3(0.072 * lado, 0.895, 0.005), 0.07, 0.092, 0.1],
		[Vector3(0.077 * lado, 0.83, 0.006), 0.073, 0.091, 0.103],
		[Vector3(0.08 * lado, 0.76, 0.004), 0.076, 0.09, 0.099],
		[Vector3(0.085 * lado, 0.66, 0.0), 0.07, 0.082, 0.085],
		[Vector3(0.089 * lado, 0.55, -0.003), 0.062, 0.071, 0.071],
		[Vector3(0.09 * lado, 0.47, -0.004), 0.059, 0.066, 0.063],
		[Vector3(0.091 * lado, 0.4, 0.002), 0.058, 0.061, 0.067],
		[Vector3(0.093 * lado, 0.3, 0.007), 0.058, 0.06, 0.067],
		[Vector3(0.095 * lado, 0.2, 0.01), 0.056, 0.059, 0.061],
		[Vector3(0.096 * lado, 0.12, 0.008), 0.059, 0.065, 0.062],
		[Vector3(0.096 * lado, 0.078, 0.004), 0.06, 0.071, 0.064],
		[Vector3(0.096 * lado, 0.066, 0.004), 0.059, 0.07, 0.063],
		[Vector3(0.096 * lado, 0.07, 0.004), 0.05, 0.06, 0.053],
	], 1), 12, cor_jeans, [[coxa, 9.0], [coxa + 1, 0.47], [coxa + 2, 0.05]], 0.045, func(p: Vector3) -> float:
		var barra := smoothstep(0.24, 0.1, p.y) * smoothstep(0.066, 0.085, p.y)
		var dobra := 0.8 * exp(-pow((p.y - 0.47) / 0.06, 2.0)) * smoothstep(-0.02, 0.03, p.z) + 1.5 * barra + 0.15
		return 0.0045 * dobra * sin(p.y * 125.0 + p.x * 50.0 + p.z * 30.0)
	)


func criar_tenis(lado: float) -> void:
	var pe := PE_E if lado < 0.0 else PE_D
	var x := 0.1 * lado
	# Sola: contorno de pé, mais largo na frente
	var sola := []
	for dados in [[0.0, 0.94], [0.003, 1.0], [0.019, 1.0], [0.019, 1.01], [0.023, 1.01], [0.023, 1.0], [0.03, 0.98], [0.031, 0.9]]:
		sola.append([Vector3(x, dados[0], -0.03), 0.05 * dados[1], 0.143 * dados[1], 0.113 * dados[1], 2.5])
	tubo(sola, 20, func(p: Vector3) -> Color:
		return BORRACHA.darkened(0.4 * smoothstep(0.02, 0.0, p.y))
	, pe, 0.0, func(p: Vector3) -> float:
		return -0.008 * smoothstep(-0.02, 0.06, p.z) * absf(p.x - x) / 0.05)
	# Cabedal do calcanhar ao bico
	tubo(suavizar([
		[Vector3(x, 0.045, 0.078), 0.0, 0.0, 0.0],
		[Vector3(x, 0.045, 0.076), 0.022, 0.035, 0.02],
		[Vector3(x, 0.04, 0.06), 0.037, 0.07, 0.02],
		[Vector3(x, 0.035, 0.015), 0.04, 0.085, 0.015],
		[Vector3(x, 0.033, -0.035), 0.043, 0.066, 0.012],
		[Vector3(x, 0.03, -0.085), 0.046, 0.044, 0.01],
		[Vector3(x, 0.029, -0.112), 0.0465, 0.0375, 0.009],
		[Vector3(x, 0.029, -0.1125), 0.048, 0.039, 0.009],
		[Vector3(x, 0.028, -0.125), 0.0455, 0.035, 0.008],
		[Vector3(x, 0.026, -0.152), 0.036, 0.027, 0.006],
		[Vector3(x, 0.024, -0.166), 0.018, 0.016, 0.004],
		[Vector3(x, 0.024, -0.168), 0.0, 0.0, 0.0],
	], 0), 14, func(p: Vector3) -> Color:
		return BORRACHA.darkened(0.06) if p.z < -0.1122 else TENIS
	, pe, 0.0, Callable(), Vector3.UP)
	# Cadarço cruzado
	for i in 4:
		var z := -0.05 - i * 0.017
		var alto := 0.097 - i * 0.0085
		var fita := []
		for j in 5:
			var t := (j - 2) / 2.0
			fita.append([Vector3(x + t * 0.021, alto - t * t * 0.007, z - t * 0.004), 0.0042, 0.003, 0.003])
		tubo(fita, 4, CREME, pe, 0.0, Callable(), Vector3.UP)


# ---------- equipamento ----------

func criar_mochila() -> void:
	tubo(suavizar([
		[Vector3(0, 0.985, 0.19), 0.0, 0.0, 0.0, 3.0],
		[Vector3(0, 0.987, 0.19), 0.09, 0.05, 0.05, 3.0],
		[Vector3(0, 1.0, 0.19), 0.122, 0.07, 0.07, 3.0],
		[Vector3(0, 1.04, 0.19), 0.134, 0.08, 0.085, 3.0],
		[Vector3(0, 1.14, 0.19), 0.136, 0.08, 0.09, 3.0],
		[Vector3(0, 1.24, 0.185), 0.13, 0.072, 0.082, 3.0],
		[Vector3(0, 1.28, 0.18), 0.12, 0.066, 0.072, 3.0],
	], 0), 20, func(p: Vector3) -> Color: return LONA.darkened(0.3 * smoothstep(1.1, 0.99, p.y))
	, TRONCO, 0.0, func(p: Vector3) -> float: return 0.004 * sin(p.y * 60.0 + p.x * 25.0))
	# Tampa caída por cima
	tubo(suavizar([
		[Vector3(0, 1.205, 0.188), 0.13, 0.07, 0.085, 3.0],
		[Vector3(0, 1.203, 0.188), 0.142, 0.084, 0.098, 3.0],
		[Vector3(0, 1.25, 0.184), 0.139, 0.081, 0.093, 3.0],
		[Vector3(0, 1.29, 0.178), 0.126, 0.072, 0.08, 2.8],
		[Vector3(0, 1.31, 0.172), 0.09, 0.05, 0.055, 2.5],
		[Vector3(0, 1.315, 0.17), 0.0, 0.0, 0.0, 2.5],
	], 0), 20, LONA_ESCURA, TRONCO)
	# Bolso de fora, onde ele conta os dias a giz
	tubo(suavizar([
		[Vector3(0, 1.015, 0.275), 0.0, 0.0, 0.0, 4.0],
		[Vector3(0, 1.017, 0.275), 0.085, 0.02, 0.02, 4.0],
		[Vector3(0, 1.03, 0.275), 0.095, 0.03, 0.03, 4.0],
		[Vector3(0, 1.15, 0.275), 0.095, 0.03, 0.03, 4.0],
		[Vector3(0, 1.165, 0.272), 0.085, 0.022, 0.022, 4.0],
		[Vector3(0, 1.167, 0.27), 0.0, 0.0, 0.0, 4.0],
	], 0), 16, LONA.lightened(0.07), TRONCO)
	for i in 4:
		var x := -0.05 + i * 0.019
		fita([Vector3(x, 1.06, 0.3055), Vector3(x + 0.004, 1.13, 0.3055)], 0.0035, Vector3.BACK, GIZ)
	fita([Vector3(-0.062, 1.068, 0.3065), Vector3(0.02, 1.122, 0.3065)], 0.0035, Vector3.BACK, GIZ)
	fita([Vector3(0.045, 1.06, 0.3055), Vector3(0.049, 1.13, 0.3055)], 0.0035, Vector3.BACK, GIZ)
	for lado in [-1.0, 1.0]:
		# Correias da tampa e alças por cima dos ombros
		fita([Vector3(0.075 * lado, 1.29, 0.258), Vector3(0.075 * lado, 1.25, 0.281),
			Vector3(0.075 * lado, 1.2, 0.29), Vector3(0.075 * lado, 1.165, 0.303)], 0.009, Vector3.BACK, COURO)
		var alca := [Vector3(0.095 * lado, 1.285, 0.13), Vector3(0.1 * lado, 1.35, 0.085), Vector3(0.1 * lado, 1.37, 0.03), Vector3(0.1 * lado, 1.361, -0.025)]
		for dados in [[0.82, 1.335], [0.64, 1.29], [0.61, 1.235], [0.65, 1.17], [0.76, 1.1], [1.0, 1.04], [1.5, 1.0]]:
			alca.append(no_torso(PI / 2.0 - lado * dados[0], dados[1], 0.011 if dados[1] > 1.28 else 0.007))
		alca.append(Vector3(0.14 * lado, 1.0, 0.14))
		fita(alca, 0.019, Vector3.ZERO, LONA_ESCURA)
	# Cobertor enrolado embaixo
	var rolo := []
	for dados in [[-0.175, 0.0], [-0.175, 0.03], [-0.172, 0.046], [-0.09, 0.05], [-0.085, 0.045], [-0.07, 0.045], [-0.065, 0.05],
			[0.065, 0.05], [0.07, 0.045], [0.085, 0.045], [0.09, 0.05], [0.172, 0.046], [0.175, 0.03], [0.175, 0.0]]:
		rolo.append([Vector3(dados[0], 0.94, 0.19), dados[1], dados[1], dados[1]])
	tubo(rolo, 10, func(p: Vector3) -> Color:
		var x := absf(p.x)
		if x > 0.066 and x < 0.089:
			return COURO
		return CREME.darkened(0.15) if x > 0.1 and x < 0.173 else MOLETOM.darkened(0.3)
	, TRONCO, 0.0, Callable(), Vector3.UP)


# Filmadora de mão presa ao peito, gravando
func criar_filmadora() -> void:
	var peito := []
	for i in 7:
		peito.append(no_torso(PI / 2.0 + lerpf(0.6, -0.6, i / 6.0), 1.165, 0.005))
	fita(peito, 0.011, Vector3.ZERO, LONA_ESCURA)
	var c := Vector3(0, 1.165, 0)
	tubo([
		[c + Vector3(0, 0, -0.118), 0.034, 0.03, 0.03, 5.0],
		[c + Vector3(0, 0, -0.178), 0.034, 0.03, 0.03, 5.0],
		[c + Vector3(0, 0, -0.183), 0.03, 0.026, 0.026, 5.0],
		[c + Vector3(0, 0, -0.183), 0.0, 0.0, 0.0, 5.0],
	], 16, PLASTICO, TRONCO, 0.0, Callable(), Vector3.UP)
	tubo([ # lente
		[c + Vector3(-0.006, -0.003, -0.18), 0.021, 0.021, 0.021],
		[c + Vector3(-0.006, -0.003, -0.208), 0.021, 0.021, 0.021],
		[c + Vector3(-0.006, -0.003, -0.208), 0.021, 0.021, 0.021],
		[c + Vector3(-0.006, -0.003, -0.208), 0.016, 0.016, 0.016],
		[c + Vector3(-0.006, -0.003, -0.208), 0.016, 0.016, 0.016],
		[c + Vector3(-0.006, -0.003, -0.2), 0.0, 0.0, 0.0],
	], 12, func(p: Vector3) -> Color:
		return Color(0.1, 0.13, 0.22, 0.08) if Vector2(p.x + 0.006, p.y - 1.162).length() < 0.0165 else PRETO
	, TRONCO, 0.0, Callable(), Vector3.UP)
	tubo([ # visor em cima
		[c + Vector3(0.016, 0.036, -0.125), 0.011, 0.01, 0.01, 4.0],
		[c + Vector3(0.016, 0.036, -0.17), 0.011, 0.01, 0.01, 4.0],
		[c + Vector3(0.016, 0.036, -0.17), 0.0, 0.0, 0.0, 4.0],
	], 10, PRETO, TRONCO, 0.0, Callable(), Vector3.UP)
	bola(c + Vector3(0.023, 0.014, -0.183), Vector3.ONE * 0.0045, Color(1.0, 0.12, 0.08, 0.0), TRONCO)


# Saquinho de giz na cintura
func criar_pochete() -> void:
	var c := Vector3(-0.125, 0.0, -0.115)
	tubo(suavizar([
		[c + Vector3(0, 0.765, 0), 0.0, 0.0, 0.0],
		[c + Vector3(0, 0.767, 0), 0.026, 0.022, 0.022],
		[c + Vector3(0, 0.785, 0), 0.038, 0.032, 0.03],
		[c + Vector3(0, 0.84, 0), 0.039, 0.033, 0.03],
		[c + Vector3(0, 0.865, 0), 0.036, 0.03, 0.028],
		[c + Vector3(0, 0.872, 0), 0.042, 0.036, 0.034],
		[c + Vector3(0, 0.885, 0), 0.041, 0.035, 0.033],
		[c + Vector3(0, 0.886, 0), 0.034, 0.028, 0.026],
		[c + Vector3(0, 0.868, 0), 0.0, 0.0, 0.0],
	], 0), 14, func(p: Vector3) -> Color:
		var cor := LONA.lightened(0.12) if p.y < 0.868 else CREME
		if p.y > 0.866 and Vector2(p.x - c.x, p.z - c.z).length() < 0.03:
			return GIZ
		return cor.lerp(GIZ, 0.45 * smoothstep(0.82, 0.88, p.y) * (0.6 + 0.4 * sin(p.x * 200.0)))
	, QUADRIL)
	for dados in [[-0.012, 0.004, 0.925, -0.01], [0.01, -0.006, 0.915, 0.012], [0.004, 0.012, 0.935, 0.004]]:
		var base := c + Vector3(dados[0], 0.86, dados[1])
		var topo := c + Vector3(dados[0] + dados[3], dados[2], dados[1] - 0.006)
		tubo([[base, 0.0075, 0.0075, 0.0075], [topo, 0.007, 0.007, 0.007], [topo, 0.007, 0.007, 0.007], [topo, 0.0, 0.0, 0.0]],
			8, GIZ, QUADRIL)


# ---------- cabeça ----------

const CRANIO := [ # altura, centro em z, largura, frente, trás
	[1.38, -0.052, 0.022, 0.03, 0.03],
	[1.392, -0.05, 0.036, 0.048, 0.042],
	[1.415, -0.035, 0.0515, 0.064, 0.06],
	[1.445, -0.014, 0.062, 0.083, 0.082],
	[1.475, -0.004, 0.0695, 0.092, 0.094],
	[1.505, 0.0, 0.0745, 0.093, 0.1],
	[1.54, 0.002, 0.077, 0.096, 0.103],
	[1.575, 0.003, 0.0755, 0.092, 0.098],
	[1.603, 0.004, 0.064, 0.076, 0.082],
	[1.62, 0.005, 0.044, 0.05, 0.056],
	[1.628, 0.006, 0.02, 0.022, 0.026],
]


func no_cranio(angulo: float, y: float, folga: float) -> Vector3:
	var i := 1
	while i < CRANIO.size() - 1 and CRANIO[i][0] < y:
		i += 1
	var t := clampf((y - CRANIO[i - 1][0]) / (CRANIO[i][0] - CRANIO[i - 1][0]), 0.0, 1.0)
	var m := []
	for k in 5:
		m.append(cubic_interpolate(CRANIO[i - 1][k], CRANIO[i][k], CRANIO[maxi(i - 2, 0)][k], CRANIO[mini(i + 1, CRANIO.size() - 1)][k], t))
	var volta := contorno(angulo, m[2] + folga, m[3] + folga, m[4] + folga, 2.2)
	return Vector3(volta.x, y, m[1] - volta.y)


func monte(x: float, y: float, largura: float, altura: float) -> float:
	return exp(-pow(x / largura, 2.0) - pow(y / altura, 2.0))


func criar_cabeca() -> void:
	# Pescoço
	tubo(suavizar([
		[Vector3(0, 1.3, 0.03), 0.062, 0.056, 0.056],
		[Vector3(0, 1.36, 0.024), 0.05, 0.05, 0.05],
		[Vector3(0, 1.4, 0.012), 0.047, 0.047, 0.05],
		[Vector3(0, 1.44, 0.01), 0.047, 0.045, 0.055],
	], 1), 14, PELE.darkened(0.16), [[CABECA, 9.0], [TRONCO, 1.38]], 0.03)
	# Grade com mais colunas na frente, para esculpir o rosto
	var colunas := 28
	var pontos := PackedVector3Array()
	var tintas := PackedColorArray()
	for l in 19:
		var y := lerpf(1.38, 1.628, l / 18.0)
		for c in colunas:
			var volta := TAU * c / colunas
			var angulo := PI / 2.0 - volta + 0.45 * sin(volta)
			var p := no_cranio(angulo, y, 0.0)
			var frente := smoothstep(-0.02, -0.07, p.z)
			var x := absf(p.x)
			p.z += frente * (
				0.013 * monte(x - 0.031, p.y - 1.501, 0.017, 0.012) # olhos fundos
				- 0.004 * monte(x - 0.03, p.y - 1.523, 0.024, 0.007) # sobrancelha saltada
				- 0.005 * monte(x - 0.043, p.y - 1.474, 0.017, 0.014) # maçã do rosto
				+ 0.004 * monte(x - 0.045, p.y - 1.437, 0.014, 0.018) # bochecha funda
				- 0.006 * monte(p.x, p.y - 1.395, 0.02, 0.012) # queixo
				- 0.003 * monte(p.x, p.y - 1.437, 0.022, 0.014)
			)
			pontos.append(p)
			var cor := PELE
			cor = cor.lerp(Color(0.48, 0.3, 0.27, 0.6), 0.55 * frente * monte(x - 0.031, p.y - 1.495, 0.02, 0.013)) # olheira
			cor = cor.lerp(Color(0.78, 0.42, 0.34, 0.6), 0.3 * frente * monte(x - 0.043, p.y - 1.468, 0.02, 0.015))
			# Barba por fazer
			# sobe pela costeleta e desce no meio da bochecha
			var linha := lerpf(1.452, 1.515, smoothstep(-0.055, 0.0, p.z)) - 0.012 * monte(x - 0.045, p.z + 0.07, 0.02, 0.03)
			var barba := smoothstep(linha + 0.014, linha - 0.05, p.y) * smoothstep(0.03, -0.005, p.z)
			barba = maxf(barba, 0.75 * monte(p.x, p.y - 1.45, 0.032, 0.01) * frente)
			cor = cor.lerp(Color(0.38, 0.29, 0.24, 0.7), 0.75 * barba)
			tintas.append(cor)
	grade(pontos, tintas, colunas, CABECA)
	tubo(suavizar([ # nariz
		[Vector3(0, 1.516, -0.084), 0.006, 0.006, 0.006],
		[Vector3(0, 1.505, -0.09), 0.0075, 0.007, 0.008],
		[Vector3(0, 1.488, -0.096), 0.0085, 0.009, 0.01],
		[Vector3(0, 1.473, -0.1), 0.0125, 0.0115, 0.012],
		[Vector3(0, 1.465, -0.099), 0.0135, 0.009, 0.012],
		[Vector3(0, 1.459, -0.095), 0.009, 0.005, 0.008],
		[Vector3(0, 1.458, -0.094), 0.0, 0.0, 0.0],
	], 1), 10, func(p: Vector3) -> Color: return PELE.lerp(Color(0.72, 0.4, 0.33, 0.55), 0.35 * smoothstep(1.49, 1.465, p.y))
	, CABECA)
	for dados in [[1.4415, 0.0034, 0.0], [1.4335, 0.0038, 0.0]]: # lábios
		var labio := []
		for i in 7:
			var t := (i - 3) / 3.0
			labio.append([Vector3(t * 0.0255, dados[0] + absf(t) * (1.4365 - dados[0]), -0.0985 + t * t * 0.0105 + dados[2]),
				dados[1] * (1.05 - t * t), 0.004 * (1.1 - t * t), 0.004])
		tubo(labio, 6, Color(0.6, 0.34, 0.3, 0.5).darkened(0.12 if dados[0] > 1.44 else 0.0), CABECA)
	for lado in [-1.0, 1.0]:
		criar_olho(lado)
		# Orelha
		tubo(suavizar([
			[Vector3(0.07 * lado, 1.462, 0.012), 0.004, 0.005, 0.005],
			[Vector3(0.0755 * lado, 1.472, 0.012), 0.0065, 0.01, 0.01],
			[Vector3(0.08 * lado, 1.492, 0.016), 0.007, 0.0145, 0.015],
			[Vector3(0.0835 * lado, 1.51, 0.02), 0.0065, 0.0165, 0.016],
			[Vector3(0.082 * lado, 1.522, 0.021), 0.005, 0.01, 0.011],
			[Vector3(0.081 * lado, 1.525, 0.021), 0.0, 0.0, 0.0],
		], 1), 8, PELE.lerp(Color(0.75, 0.4, 0.33, 0.6), 0.3), CABECA)


func criar_olho(lado: float) -> void:
	var centro := Vector3(0.0315 * lado, 1.5, -0.0735)
	var olho := []
	for i in 7: # o polo aponta para a frente, e a íris são os primeiros anéis
		var a: float = [0.0, 0.2, 0.2, 0.46, 0.46, 1.0, 1.5][i]
		var raio := sin(a) * 0.0125
		olho.append([centro + Vector3(0, 0, -cos(a) * 0.0125), raio, raio, raio])
	tubo(olho, 10, func(p: Vector3) -> Color:
		var longe := Vector2(p.x - centro.x, p.y - centro.y).length()
		if longe < 0.0026:
			return Color(0.02, 0.02, 0.02, 0.1)
		if longe > 0.0108:
			return PELE.darkened(0.25)
		return Color(0.24, 0.16, 0.09, 0.1) if longe < 0.0056 else Color(0.74, 0.7, 0.65, 0.2)
	, CABECA, 0.0, Callable(), Vector3.UP)
	# Pálpebras e sobrancelha
	for dados in [[0.0082, 0.0038, 1.0], [-0.0078, 0.003, 0.7]]:
		var palpebra := []
		for i in 6:
			var t := (i - 2.5) / 2.5
			palpebra.append([centro + Vector3(t * 0.0155, dados[0] * (1.0 - 0.55 * t * t), -0.0122 + t * t * 0.0055),
				dados[1] * (1.1 - 0.5 * t * t), 0.0035, 0.0035])
		tubo(palpebra, 6, PELE.lerp(Color(0.42, 0.25, 0.22, 0.6), dados[2] * 0.5), CABECA)
	var sobrancelha := []
	for i in 6:
		var t := i / 5.0
		sobrancelha.append([Vector3(lado * lerpf(0.013, 0.05, t), 1.5205 + 0.006 * sin(t * 2.4) - 0.001 * t, -0.0945 + 0.019 * t * t),
			0.0042 * (1.05 - t * 0.7), 0.003, 0.003])
	tubo(sobrancelha, 5, CABELO, CABECA)


func criar_cabelo() -> void:
	# Capa que segue o crânio, da linha do cabelo até o topo, com mechas em relevo
	var colunas := 28
	var linhas := 9
	var pontos := PackedVector3Array()
	var tintas := PackedColorArray()
	for l in linhas:
		var t := l / (linhas - 1.0)
		for c in colunas:
			var angulo := -TAU * c / colunas
			var frente := sin(angulo)
			var base := lerpf(1.4, 1.5, smoothstep(-0.7, -0.1, frente))
			base = lerpf(base, 1.566, smoothstep(0.3, 0.72, frente))
			var y := lerpf(base, 1.627, sin(t * PI / 2.0))
			var mecha := sin(c * 2.9 + l * 0.35) * 0.0035 + sin(c * 1.3 + 1.0) * 0.002
			var folga := -0.003 if l == 0 else 0.011 + 0.008 * t + mecha
			folga += 0.008 * smoothstep(0.4, 1.0, frente) * smoothstep(0.1, 0.5, t)
			var p := no_cranio(angulo, y, folga)
			p.y += 0.016 * t * t + mecha * t
			if l == linhas - 1:
				p = Vector3(0, 1.648, 0.008)
			pontos.append(p)
			tintas.append(CABELO.lightened(clampf(0.05 + mecha * 14.0, 0.0, 0.14)))
	grade(pontos, tintas, colunas, CABECA)
	# Mechas soltas: [início, direção de saída, queda, grossura]
	for m in [
		[Vector3(-0.03, 1.617, -0.07), Vector3(0.03, 0.014, -0.04), Vector3(0.025, -0.046, 0.006), 0.015],
		[Vector3(-0.045, 1.61, -0.062), Vector3(-0.004, 0.012, -0.044), Vector3(0.016, -0.05, 0.006), 0.014],
		[Vector3(-0.005, 1.622, -0.068), Vector3(0.036, 0.014, -0.036), Vector3(0.03, -0.04, 0.008), 0.015],
		[Vector3(0.02, 1.62, -0.062), Vector3(0.036, 0.008, -0.03), Vector3(0.02, -0.046, 0.012), 0.014],
		[Vector3(-0.055, 1.6, -0.05), Vector3(-0.026, 0.004, -0.024), Vector3(-0.002, -0.05, 0.004), 0.013],
		[Vector3(0.05, 1.605, -0.045), Vector3(0.03, 0.004, -0.02), Vector3(0.002, -0.05, 0.006), 0.013],
		[Vector3(0.0, 1.635, -0.01), Vector3(-0.03, 0.024, 0.0), Vector3(-0.03, -0.012, 0.01), 0.015],
		[Vector3(0.01, 1.635, 0.02), Vector3(0.026, 0.026, 0.014), Vector3(0.032, -0.014, 0.012), 0.015],
		[Vector3(0.0, 1.63, 0.05), Vector3(0.006, 0.02, 0.03), Vector3(0.004, -0.02, 0.03), 0.015],
		[Vector3(-0.045, 1.59, 0.075), Vector3(-0.016, 0.004, 0.026), Vector3(-0.01, -0.04, 0.012), 0.015],
		[Vector3(0.045, 1.58, 0.078), Vector3(0.014, 0.002, 0.026), Vector3(0.012, -0.04, 0.012), 0.015],
	]:
		var mecha := []
		for i in 5:
			var t := i / 4.0
			var grossura: float = m[3] * (1.0 - t * t) * (0.7 + 0.9 * t)
			mecha.append([m[0] + m[1] * t + m[2] * t * t, grossura, grossura * 0.5, grossura * 0.5])
		var fora := (Vector3(m[0].x, m[0].y - 1.53, m[0].z) * 10.0).normalized()
		tubo(mecha, 5, CABELO.lightened(0.04), CABECA, 0.0, Callable(), fora)


# Capuz do moletom, amassado em volta do pescoço e caído nas costas
func criar_capuz() -> void:
	var gola := []
	for i in 19:
		var a := lerpf(0.13, TAU - 0.13, i / 18.0)
		var ponta := 0.0 if i == 0 or i == 18 else 1.0
		var tras := 0.5 - 0.5 * cos(a) # 0 na garganta, 1 na nuca
		gola.append([
			Vector3(sin(a) * (0.072 + 0.016 * tras), 1.35 + 0.036 * tras, lerpf(-0.062, 0.088, tras)),
			(0.024 + 0.012 * tras) * ponta, (0.025 + 0.01 * tras) * ponta, (0.022 + 0.012 * tras) * ponta
		])
	tubo(gola, 9, MOLETOM, TRONCO, 0.0, func(p: Vector3) -> float:
		return 0.004 * sin(atan2(p.x, p.z) * 11.0 + p.y * 90.0)
	, Vector3.UP)
	tubo(suavizar([
		[Vector3(0, 1.4, 0.075), 0.03, 0.02, 0.01],
		[Vector3(0, 1.395, 0.1), 0.082, 0.035, 0.024, 2.2],
		[Vector3(0, 1.36, 0.118), 0.1, 0.045, 0.036, 2.2],
		[Vector3(0, 1.32, 0.124), 0.082, 0.04, 0.034, 2.0],
		[Vector3(0, 1.285, 0.12), 0.04, 0.03, 0.022, 2.0],
		[Vector3(0, 1.28, 0.12), 0.0, 0.0, 0.0],
	], 1), 14, MOLETOM.darkened(0.06), TRONCO, 0.0, func(p: Vector3) -> float:
		return 0.005 * sin(p.y * 95.0 - absf(p.x) * 60.0))
	for lado in [-1.0, 1.0]: # cordões
		var cordao := []
		for i in 5:
			var t := i / 4.0
			cordao.append([Vector3(lado * (0.026 + 0.006 * t), 1.335 - 0.1 * t, lerpf(-0.078, -0.13, sqrt(t))), 0.0032, 0.0032, 0.0032])
		cordao.append([cordao[4][0], 0.0055, 0.0055, 0.0055])
		cordao.append([cordao[4][0] + Vector3(0, -0.014, 0), 0.0045, 0.0045, 0.0045])
		cordao.append([cordao[4][0] + Vector3(0, -0.014, 0), 0.0, 0.0, 0.0])
		tubo(cordao, 5, CREME, TRONCO)


# ---------- formas ----------
# Anel: [centro, largura, frente, trás, quina]. Quina 2 é elipse; maior, mais quadrado.

func contorno(angulo: float, largura: float, frente: float, tras: float, quina: float) -> Vector2:
	var c := cos(angulo)
	var s := sin(angulo)
	return Vector2(
		signf(c) * pow(absf(c), 2.0 / quina) * largura,
		signf(s) * pow(absf(s), 2.0 / quina) * (frente if s > 0.0 else tras)
	)


# Mais anéis entre os dados. Em cada corte entra um par colado, para a cor mudar seca
func suavizar(aneis: Array, extras: int, cortes: Array = []) -> Array:
	var saida := []
	for i in aneis.size() - 1:
		var vizinhos := [aneis[maxi(i - 1, 0)], aneis[i], aneis[i + 1], aneis[mini(i + 2, aneis.size() - 1)]]
		var passos := [0.0]
		for e in extras:
			passos.append((e + 1.0) / (extras + 1.0))
		for y in cortes:
			var t := inverse_lerp(vizinhos[1][0].y, vizinhos[2][0].y, y)
			if t > 0.001 and t <= 1.0:
				passos.append_array([t - 0.003, t])
		passos.sort()
		for t in passos:
			saida.append(anel_entre(vizinhos, t))
	saida.append(anel_entre([aneis[-1], aneis[-1], aneis[-1], aneis[-1]], 1.0))
	return saida


func anel_entre(v: Array, t: float) -> Array:
	var anel := [v[1][0].cubic_interpolate(v[2][0], v[0][0], v[3][0], t)]
	for k in range(1, 4):
		anel.append(maxf(0.0, cubic_interpolate(v[1][k], v[2][k], v[0][k], v[3][k], t)))
	anel.append(lerpf(_quina(v[1]), _quina(v[2]), t))
	return anel


func _quina(anel: Array) -> float:
	return anel[4] if anel.size() > 4 else 2.0


# Liga os anéis num tubo. "cor" é uma cor ou função do ponto; "cadeia" é um osso ou
# [[osso, _], [osso, altura em que assume]] de um lado para o outro
func tubo(aneis: Array, lados: int, cor: Variant, cadeia: Variant, mistura := 0.0,
		relevo := Callable(), frente := Vector3.FORWARD) -> void:
	var pontos := PackedVector3Array()
	var tintas := PackedColorArray()
	for i in aneis.size():
		var eixo := Vector3.ZERO
		if i < aneis.size() - 1:
			eixo += (aneis[i + 1][0] - aneis[i][0]).normalized()
		if i > 0:
			eixo += (aneis[i][0] - aneis[i - 1][0]).normalized()
		if eixo.length() < 0.5: # a boca dobra para dentro: usa o eixo do vizinho
			eixo = (aneis[i][0] - aneis[i - 1][0]) if i > 0 else Vector3.UP
		if eixo.is_zero_approx():
			eixo = Vector3.UP
		eixo = eixo.normalized()
		# Dobras de barra invertem o eixo: mantém o sentido geral do tubo
		var geral: Vector3 = aneis[mini(i + 2, aneis.size() - 1)][0] - aneis[maxi(i - 2, 0)][0]
		if eixo.dot(geral) < 0.0:
			eixo = -eixo
		var f := (frente - eixo * frente.dot(eixo)).normalized()
		var l := eixo.cross(f)
		for k in lados:
			var volta := contorno(TAU * k / lados, aneis[i][1], aneis[i][2], aneis[i][3], _quina(aneis[i]))
			var fora := l * volta.x + f * volta.y
			var p: Vector3 = aneis[i][0] + fora
			tintas.append(cor if cor is Color else cor.call(p))
			if relevo.is_valid() and aneis[i][1] > 0.0:
				p += fora.normalized() * relevo.call(p)
			pontos.append(p)
	grade(pontos, tintas, lados, cadeia, mistura)


# Fita chata que acompanha os pontos; "fora" ZERO = afasta do eixo do corpo
func fita(linha: Array, largura: float, fora: Vector3, cor: Color) -> void:
	var pontos := PackedVector3Array()
	var tintas := PackedColorArray()
	for i in linha.size():
		var eixo: Vector3 = (linha[mini(i + 1, linha.size() - 1)] - linha[maxi(i - 1, 0)]).normalized()
		var n := fora
		if n == Vector3.ZERO:
			n = Vector3(linha[i].x * 0.45, maxf(0.0, linha[i].y - 1.27) * 1.6, linha[i].z).normalized()
		n = (n - eixo * n.dot(eixo)).normalized()
		var l := eixo.cross(n)
		for canto in [Vector2(1, -0.5), Vector2(1, 0.5), Vector2(0.8, 1), Vector2(-0.8, 1), Vector2(-1, 0.5), Vector2(-1, -0.5)]:
			pontos.append(linha[i] + l * canto.x * largura + n * canto.y * 0.0045)
			tintas.append(cor.darkened(0.25) if absf(canto.x) == 1.0 else cor)
	grade(pontos, tintas, 6, TRONCO)


func bola(centro: Vector3, raios: Vector3, cor: Color, osso: int) -> void:
	var aneis := []
	for i in 5:
		var a := PI * i / 4.0
		aneis.append([centro + Vector3(0, -cos(a) * raios.y, 0), sin(a) * raios.x, sin(a) * raios.z, sin(a) * raios.z])
	tubo(aneis, 8, cor, osso)


# Fecha a grade de pontos (linhas de "lados" vértices) e calcula normais suaves
func grade(pontos: PackedVector3Array, tintas: PackedColorArray, lados: int, cadeia: Variant,
		mistura := 0.0) -> void:
	var inicio := vertices.size()
	var soma := PackedVector3Array()
	soma.resize(pontos.size())
	for l in pontos.size() / lados - 1:
		for k in lados:
			var a := l * lados + k
			var b := l * lados + (k + 1) % lados
			for tri in [[a, b, a + lados], [b, b + lados, a + lados]]:
				var n := (pontos[tri[1]] - pontos[tri[0]]).cross(pontos[tri[2]] - pontos[tri[0]])
				if n.length_squared() < 1e-18:
					continue
				for v in tri:
					soma[v] += n
					indices.append(inicio + v)
	for i in pontos.size():
		var p := pontos[i]
		vertices.append(p)
		normais.append(-soma[i].normalized() if soma[i].length_squared() > 0.0 else Vector3.UP)
		cores.append(tintas[i])
		uvs.append(Vector2(p.x, p.y))
		uvs2.append(Vector2(p.z, casaco))
		pesar(p, cadeia, mistura)


# Dois ossos por vértice, misturados perto de cada junta
func pesar(p: Vector3, cadeia: Variant, mistura: float) -> void:
	if cadeia is int:
		ossos.append_array([cadeia, 0, 0, 0])
		pesos.append_array([1.0, 0.0, 0.0, 0.0])
		return
	var de: int = cadeia[0][0]
	var para := de
	var t := 0.0
	for i in range(1, cadeia.size()):
		var agora := smoothstep(cadeia[i][1] + mistura, cadeia[i][1] - mistura, p.y)
		if agora > 0.0:
			de = cadeia[i - 1][0]
			para = cadeia[i][0]
			t = agora
	ossos.append_array([de, para, 0, 0])
	pesos.append_array([1.0 - t, t, 0.0, 0.0])


func fechar(material: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normais
	arrays[Mesh.ARRAY_COLOR] = cores
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uvs2
	arrays[Mesh.ARRAY_BONES] = ossos
	arrays[Mesh.ARRAY_WEIGHTS] = pesos
	arrays[Mesh.ARRAY_INDEX] = indices
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	malha.surface_set_material(0, material)
	return malha
