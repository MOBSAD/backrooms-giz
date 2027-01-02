extends Node3D
# Corpo feito em código. Cada junta é UMA malha (um draw call), com cor por vértice.

const PELE := Color(0.46, 0.42, 0.38)
const SOMBRA := Color(0.24, 0.2, 0.19)
const OSSO := Color(0.66, 0.6, 0.5)
const CARNE := Color(0.42, 0.07, 0.06)
const DENTE := Color(0.82, 0.78, 0.63)
const UNHA := Color(0.07, 0.05, 0.04)

# Pele manchada e um contorno fraco, para a silhueta aparecer no escuro
const SHADER := """
shader_type spatial;

varying vec3 ponto;

void vertex() {
	ponto = VERTEX;
}

float ruido(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float manchas = mix(0.7, 1.1, ruido(ponto * 24.0)) * mix(0.8, 1.1, ruido(ponto * 8.0));
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * manchas;
	ROUGHNESS = 0.6;
	float contorno = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.05, 0.035, 0.035) * contorno;
}
"""

static var material: ShaderMaterial
static var malhas: Array[ArrayMesh] = [] # a forma nunca muda: só a primeira criatura é calculada

var juntas_feitas: int = 0
var tronco: Node3D
var pescoco: Node3D
var mandibula: Node3D
var ombros: Array[Node3D] = []
var cotovelos: Array[Node3D] = []
var quadris: Array[Node3D] = []
var joelhos: Array[Node3D] = []

var tempo: float = 0.0
var ciclo: float = 0.0
var forca: float = 0.0
var inclinacao: float = 0.22
var escuta: float = 0.0
var tique: float = 2.0
var tranco: float = 0.0
var agacho: float = 0.0


func _ready() -> void:
	if material == null:
		var shader := Shader.new()
		shader.code = SHADER
		material = ShaderMaterial.new()
		material.shader = shader
	criar_tronco()
	criar_cabeca()
	for lado in [-1.0, 1.0]:
		criar_braco(lado)
		criar_perna(lado)


func criar_tronco() -> void:
	var partes := [
		bola(Vector3(0, 0.02, 0), Vector3(0.15, 0.09, 0.1), PELE),
		osso(Vector3(0, 0.05, -0.02), Vector3(0, 0.34, 0.03), 0.075, 0.06, SOMBRA), # cintura fina
		bola(Vector3(0, 0.5, 0.06), Vector3(0.22, 0.27, 0.14), PELE),
		osso(Vector3(0, 0.34, 0.19), Vector3(0, 0.64, 0.205), 0.022, 0.022, OSSO),
	]
	for lado in [-1.0, 1.0]:
		for i in 4: # costelas
			var y := 0.36 + i * 0.08
			var meio := Vector3(lado * 0.13, y + 0.015, 0.19)
			partes.append(osso(Vector3(lado * 0.02, y, 0.2), meio, 0.015, 0.013, OSSO))
			partes.append(osso(meio, Vector3(lado * 0.21, y + 0.05, 0.1), 0.013, 0.008, OSSO))
		partes.append(osso(Vector3(0, 0.66, 0.1), Vector3(lado * 0.25, 0.68, 0.06), 0.035, 0.045, PELE))
		partes.append(bola(Vector3(lado * 0.26, 0.66, 0.05), Vector3(0.085, 0.075, 0.075), PELE))
	for i in 7: # espinha saltada
		var y := 0.08 + i * 0.09
		partes.append(osso(Vector3(0, y, -0.05), Vector3(0, y + 0.06, -0.17), 0.028, 0.0, OSSO))
	tronco = junta(self, Vector3(0, 1.12, 0), partes)


func criar_cabeca() -> void:
	var partes := [
		osso(Vector3.ZERO, Vector3(0, 0.15, 0.1), 0.06, 0.05, PELE),
		bola(Vector3(0, 0.24, 0.13), Vector3(0.125, 0.17, 0.15), PELE),
		bola(Vector3(0, 0.31, 0.05), Vector3(0.1, 0.12, 0.16), PELE, Vector3(-0.45, 0, 0)),
		bola(Vector3(0, 0.15, 0.2), Vector3(0.075, 0.045, 0.07), CARNE), # boca
	]
	for lado in [-1.0, 1.0]:
		# Sem olhos: só as órbitas vazias
		partes.append(bola(Vector3(lado * 0.052, 0.27, 0.255), Vector3(0.036, 0.028, 0.028), UNHA))
		partes.append(osso(Vector3(lado * 0.01, 0.31, 0.27), Vector3(lado * 0.11, 0.3, 0.22), 0.022, 0.014, SOMBRA))
		# Orelhas enormes: a dica de que ela escuta
		partes.append(osso(Vector3(lado * 0.1, 0.29, 0.1), Vector3(lado * 0.38, 0.52, 0.0), 0.075, 0.0, PELE))
		partes.append(osso(Vector3(lado * 0.125, 0.31, 0.13), Vector3(lado * 0.32, 0.47, 0.055), 0.042, 0.0, CARNE))
	for i in 7:
		var x := -0.06 + i * 0.02
		var z := 0.268 - x * x * 8.0
		var ponta := 0.11 if i % 3 == 0 else 0.13 # dentes desiguais
		partes.append(osso(Vector3(x, 0.175, z), Vector3(x, ponta, z + 0.006), 0.01, 0.0, DENTE))
	pescoco = junta(tronco, Vector3(0, 0.7, 0.06), partes)

	var queixo := [bola(Vector3(0, -0.035, 0.08), Vector3(0.085, 0.03, 0.09), PELE)]
	for i in 6:
		var x := -0.05 + i * 0.02
		var z := 0.152 - x * x * 8.0
		queixo.append(osso(Vector3(x, -0.015, z), Vector3(x, 0.028, z + 0.004), 0.009, 0.0, DENTE))
	mandibula = junta(pescoco, Vector3(0, 0.15, 0.13), queixo)
	criar_brilho()


# Um reflexo no fundo das órbitas: a pista para achá-la numa emboscada
func criar_brilho() -> void:
	var claro := StandardMaterial3D.new()
	claro.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	claro.albedo_color = Color(0.9, 0.8, 0.65)
	var ponto := SphereMesh.new()
	ponto.radius = 0.008
	ponto.height = 0.016
	ponto.radial_segments = 6
	ponto.rings = 3
	ponto.material = claro
	for lado in [-1.0, 1.0]:
		var olho := MeshInstance3D.new()
		olho.mesh = ponto
		olho.position = Vector3(lado * 0.052, 0.27, 0.283)
		pescoco.add_child(olho)


func criar_braco(lado: float) -> void:
	var cotovelo := Vector3(lado * 0.04, -0.48, -0.03)
	var ombro := junta(tronco, Vector3(lado * 0.28, 0.66, 0.05), [
		osso(Vector3.ZERO, cotovelo, 0.055, 0.03, PELE),
		bola(cotovelo, Vector3(0.042, 0.042, 0.042), SOMBRA),
	])
	var partes := [
		osso(Vector3.ZERO, Vector3(lado * 0.01, -0.5, 0.06), 0.036, 0.022, PELE),
		bola(Vector3(lado * 0.012, -0.53, 0.07), Vector3(0.045, 0.06, 0.025), SOMBRA),
	]
	for d in 4: # dedos longos com garras
		var x := (d - 1.5) * 0.025
		var meio := Vector3(x * 1.8, -0.74, 0.11)
		partes.append(osso(Vector3(x, -0.56, 0.07), meio, 0.013, 0.008, SOMBRA))
		partes.append(osso(meio, Vector3(x * 2.1, -0.81, 0.17), 0.009, 0.0, UNHA))
	ombros.append(ombro)
	cotovelos.append(junta(ombro, cotovelo, partes))


func criar_perna(lado: float) -> void:
	var joelho := Vector3(0, -0.56, 0.08)
	var tornozelo := Vector3(0, -0.54, -0.08)
	var quadril := junta(self, Vector3(lado * 0.11, 1.12, 0), [
		osso(Vector3.ZERO, joelho, 0.08, 0.042, PELE),
		bola(joelho, Vector3(0.055, 0.055, 0.055), SOMBRA),
	])
	var partes := [
		osso(Vector3.ZERO, tornozelo, 0.046, 0.028, PELE),
		osso(tornozelo, Vector3(0, -0.55, 0.1), 0.04, 0.025, SOMBRA),
	]
	for d in 3:
		var x := (d - 1) * 0.045
		partes.append(osso(Vector3(x * 0.5, -0.55, 0.08), Vector3(x, -0.555, 0.21), 0.018, 0.0, UNHA))
	quadris.append(quadril)
	joelhos.append(junta(quadril, joelho, partes))


# ---------- formas ----------

# Cilindro afinado que vai de "a" até "b"
func osso(a: Vector3, b: Vector3, raio_a: float, raio_b: float, cor: Color) -> Array:
	var malha := CylinderMesh.new()
	malha.bottom_radius = raio_a
	malha.top_radius = raio_b
	malha.height = a.distance_to(b)
	malha.radial_segments = 7
	malha.rings = 0
	var direcao := (b - a).normalized()
	var base := Basis(Vector3.RIGHT, PI) if direcao.y < -0.999 else Basis(Quaternion(Vector3.UP, direcao))
	return [malha, Transform3D(base, (a + b) / 2.0), cor]


func bola(centro: Vector3, raios: Vector3, cor: Color, giro := Vector3.ZERO) -> Array:
	var malha := SphereMesh.new()
	malha.radius = 1.0
	malha.height = 2.0
	malha.radial_segments = 10
	malha.rings = 5
	return [malha, Transform3D(Basis.from_euler(giro) * Basis.from_scale(raios), centro), cor]


func junta(pai: Node3D, posicao: Vector3, partes: Array) -> Node3D:
	if juntas_feitas == malhas.size():
		malhas.append(fundir(partes))
	var no := Node3D.new()
	no.position = posicao
	var visual := MeshInstance3D.new()
	visual.mesh = malhas[juntas_feitas]
	juntas_feitas += 1
	no.add_child(visual)
	pai.add_child(no)
	return no


func fundir(partes: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normais := PackedVector3Array()
	var cores := PackedColorArray()
	var indices := PackedInt32Array()

	for parte in partes:
		var dados: Array = parte[0].get_mesh_arrays()
		var t: Transform3D = parte[1]
		var para_normal := t.basis.inverse().transposed()
		var inicio := vertices.size()
		for i in dados[Mesh.ARRAY_VERTEX].size():
			vertices.append(t * dados[Mesh.ARRAY_VERTEX][i])
			normais.append((para_normal * dados[Mesh.ARRAY_NORMAL][i]).normalized())
			cores.append(parte[2])
		for i in dados[Mesh.ARRAY_INDEX]:
			indices.append(inicio + i)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normais
	arrays[Mesh.ARRAY_COLOR] = cores
	arrays[Mesh.ARRAY_INDEX] = indices
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	malha.surface_set_material(0, material)
	return malha


# ---------- animação ----------

func animar(andou: float, delta: float, cacando: bool, ouvindo: bool, espreitando := false) -> void:
	tempo += delta
	var suave := 1.0 - exp(-6.0 * delta)
	forca = move_toward(forca, clampf(andou / maxf(delta, 0.001) / 2.0, 0.0, 1.0), delta * 4.0)
	ciclo += andou * 2.8
	var curva := 0.55 if cacando else 0.22
	inclinacao = lerpf(inclinacao, 0.75 if espreitando else curva, suave)
	agacho = lerpf(agacho, 1.0 if espreitando else 0.0, suave)
	var quadril := 1.12 - 0.2 * agacho

	var passada := sin(ciclo) * forca
	tronco.position.y = quadril + absf(cos(ciclo)) * 0.05 * forca
	tronco.rotation = Vector3(inclinacao + sin(tempo * 1.7) * 0.025, passada * 0.12, 0)

	for i in 2:
		var lado := -1.0 if i == 0 else 1.0
		var onda := passada * lado
		quadris[i].position.y = quadril
		quadris[i].rotation.x = -onda * 0.55 - 0.7 * agacho
		joelhos[i].rotation.x = maxf(0.0, cos(ciclo) * lado) * 0.9 * forca + 1.3 * agacho
		if cacando: # braços esticados para a frente
			ombros[i].rotation.x = -inclinacao - 1.15 + sin(tempo * 9.0 + i * 2.0) * 0.14
			cotovelos[i].rotation.x = -0.5
		else:
			ombros[i].rotation.x = -inclinacao + onda * 0.4
			cotovelos[i].rotation.x = -0.25 - maxf(0.0, -onda) * 0.4
		ombros[i].rotation.z = lado * 0.12

	# Parada, ela vira e inclina a cabeça para escutar. De vez em quando, um tranco
	escuta = lerpf(escuta, 1.0 if ouvindo and not cacando else 0.0, suave)
	tique -= delta
	if tique <= 0.0:
		tique = randf_range(1.5, 4.0)
		tranco = randf_range(-0.7, 0.7)
	tranco = move_toward(tranco, 0.0, delta * 4.0)
	pescoco.rotation = Vector3(
		-inclinacao * 0.75,
		sin(tempo * 1.3) * 0.8 * escuta,
		sin(tempo * 0.8) * 0.4 * escuta + tranco
	)
	if cacando:
		mandibula.rotation.x = 0.7 + sin(tempo * 23.0) * 0.1
	else:
		mandibula.rotation.x = 0.08 + maxf(0.0, sin(tempo * 1.2)) * 0.1


func abrir_boca() -> void:
	mandibula.rotation.x = 1.0
