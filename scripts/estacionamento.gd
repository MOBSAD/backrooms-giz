extends Node3D
# Carro abandonado. Os que piscam um led vermelho ainda têm alarme: passar correndo,
# esbarrar ou acertar um giz dispara a buzina, que chama a criatura. Só funciona uma vez.

const Cenario := preload("res://scripts/cenario.gd")
const COMPRIDO := 3.5
const LARGO := 1.46
const DURACAO := 8.0
const PERTO := 0.95 # da lataria, correndo
const LATARIAS := [
	Color(0.42, 0.1, 0.09, 0.4), Color(0.16, 0.24, 0.36, 0.4), Color(0.56, 0.54, 0.47, 0.4),
	Color(0.18, 0.3, 0.24, 0.4), Color(0.3, 0.31, 0.33, 0.4), Color(0.5, 0.36, 0.13, 0.4),
]
# Contorno da cabine visto de lado: [z, y]
const CABINES := {
	"seda": [Vector2(-1.22, 0.72), Vector2(-0.78, 1.14), Vector2(0.22, 1.16), Vector2(0.84, 0.72)],
	"perua": [Vector2(-1.68, 0.72), Vector2(-1.5, 1.15), Vector2(0.22, 1.17), Vector2(0.84, 0.72)],
	"van": [Vector2(-1.7, 0.72), Vector2(-1.66, 1.52), Vector2(0.62, 1.54), Vector2(1.2, 0.72)],
}

static var modelos: Dictionary = {}
static var malha_vaga: ArrayMesh
static var buzina: AudioStreamWAV

var armado: bool = false
var resta: float = 0.0
var relogio: float = 0.0
var chamada: float = 0.0
var led: MeshInstance3D
var piscas := Node3D.new()
var som := AudioStreamPlayer3D.new()

@onready var main = get_parent()
@onready var player: CharacterBody3D = main.get_node("Player")


# ---------- distribuição ----------

static func espalhar(cena: Node3D) -> void:
	var total := clampi(cena.passagens.size() / 9, 4, 10)
	var carros := 0
	var vagas := 0
	for celula in cena.celulas_livres():
		if carros >= total and vagas >= total:
			break
		if celula in cena.celulas_com_armario:
			continue
		var lugar := _lugar(cena, celula)
		if lugar.is_empty():
			continue
		var onde := Transform3D(Basis.looking_at(lugar[1]), lugar[0])
		var vaga := MeshInstance3D.new()
		vaga.mesh = _vaga()
		vaga.transform = onde
		Cenario._limitar_distancia(vaga)
		cena.add_child(vaga)
		if carros >= total: # vaga vazia
			vagas += 1
			continue
		cena.celulas_com_armario.append(celula)
		var carro = new()
		carro.transform = onde
		carro.armado = carros % 5 < 3
		cena.add_child(carro)
		carro._montar(CABINES.keys().pick_random(), randi() % LATARIAS.size())
		carros += 1


# Encostado numa parede, sem tocar o meio da célula nem os itens: [posição, direção]
static func _lugar(cena: Node3D, celula: Vector2i) -> Array:
	var v: Dictionary = cena.vertices
	var a: Vector3 = v[celula]
	var b: Vector3 = v[celula + Vector2i(1, 0)]
	var c: Vector3 = v[celula + Vector2i.ONE]
	var d: Vector3 = v[celula + Vector2i(0, 1)]
	var centro: Vector3 = cena.posicao_centro(celula)
	var opcoes := []
	for borda in [[Vector2i(0, -1), a, b], [Vector2i(1, 0), b, c], [Vector2i(0, 1), c, d], [Vector2i(-1, 0), d, a]]:
		if cena.passagens[celula].has(borda[0]) or borda[1].distance_to(borda[2]) < COMPRIDO + 0.5:
			continue
		var direcao: Vector3 = (borda[2] - borda[1]).normalized()
		var normal := direcao.cross(Vector3.UP).normalized()
		if normal.dot(centro - borda[1]) < 0.0:
			normal = -normal
		if normal.dot(centro - borda[1]) < LARGO + 0.3 + 0.45: # a criatura passa pelo meio
			continue
		var onde: Vector3 = (borda[1] + borda[2]) / 2.0 + normal * (LARGO / 2.0 + 0.3)
		onde.y = 0.0
		var base := Transform3D(Basis.looking_at(direcao), onde)
		var livre := true
		for item in cena.get_tree().get_nodes_in_group("interagivel"):
			if _distancia(base, item.global_position) < 0.6:
				livre = false
		# As outras paredes da célula não podem atravessar a lataria
		for canto in [a, b, c, d]:
			if _distancia(base, canto) < 0.12:
				livre = false
		if livre:
			opcoes.append([onde, direcao if randf() < 0.5 else -direcao])
	return opcoes.pick_random() if not opcoes.is_empty() else []


# Da lataria até o ponto, no plano do chão
static func _distancia(base: Transform3D, ponto: Vector3) -> float:
	var p := base.affine_inverse() * ponto
	return Vector2(maxf(0.0, absf(p.x) - LARGO / 2.0), maxf(0.0, absf(p.z) - COMPRIDO / 2.0)).length()


# ---------- desenho: a frente fica em -Z ----------

# Lateral recortada pelo contorno, com a largura dada
static func _perfil(o: Node3D, contorno: Array, largura: float, cor: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := contorno.size()
	var meio := Vector2.ZERO
	for p in contorno:
		meio += p / n
	var x := largura / 2.0
	var tri := func(p: Vector3, q: Vector3, r: Vector3, fora: Vector3):
		var ordem := [p, q, r] if (q - p).cross(r - p).dot(fora) < 0.0 else [p, r, q]
		st.set_normal(fora)
		for ponto in ordem:
			st.add_vertex(ponto)
	for i in n:
		var p: Vector2 = contorno[i]
		var q: Vector2 = contorno[(i + 1) % n]
		var fora := Vector2(q.y - p.y, p.x - q.x).normalized()
		if fora.dot(p - meio) < 0.0:
			fora = -fora
		var f := Vector3(0, fora.y, -fora.x)
		tri.call(Vector3(-x, p.y, -p.x), Vector3(x, p.y, -p.x), Vector3(x, q.y, -q.x), f)
		tri.call(Vector3(-x, p.y, -p.x), Vector3(x, q.y, -q.x), Vector3(-x, q.y, -q.x), f)
		for lado in [-x, x]:
			tri.call(Vector3(lado, meio.y, -meio.x), Vector3(lado, p.y, -p.x), Vector3(lado, q.y, -q.x), Vector3(signf(lado), 0, 0))
	st.index()
	Cenario._peca(o, st.commit(), Vector3.ZERO, cor)


static func _malha(tipo: String, tinta: int) -> ArrayMesh:
	var chave := "%s%d" % [tipo, tinta]
	if modelos.has(chave):
		return modelos[chave]
	var C := Cenario
	var cor: Color = LATARIAS[tinta]
	var vidro := Color(0.05, 0.07, 0.08, 0.15)
	var preto := Color(0.05, 0.05, 0.055, 0.8)
	var cabine: Array = CABINES[tipo]
	var o := Node3D.new()
	var capo := 0.66 if tipo != "van" else 0.72
	_perfil(o, [Vector2(-1.72, 0.24), Vector2(-1.75, 0.46), Vector2(-1.7, 0.72), Vector2(0.86, 0.75),
		Vector2(1.58, capo), Vector2(1.74, 0.5), Vector2(1.72, 0.24)], LARGO, cor)
	_perfil(o, cabine, LARGO - 0.2, vidro)
	# Teto e colunas
	var tras: Vector2 = cabine[1]
	var frente: Vector2 = cabine[2]
	C._cx(o, Vector3(LARGO - 0.16, 0.045, frente.x - tras.x + 0.1), Vector3(0, (tras.y + frente.y) / 2.0 + 0.015, -(tras.x + frente.x) / 2.0), cor)
	for x in [-0.625, 0.625]:
		for par in [[cabine[0], tras], [frente, cabine[3]], [Vector2(-0.32, 0.72), Vector2(-0.32, frente.y)]]:
			var p: Vector2 = par[0]
			var q: Vector2 = par[1]
			var coluna := C._cx(o, Vector3(0.05, p.distance_to(q) + 0.03, 0.07), Vector3(x, (p.y + q.y) / 2.0, -(p.x + q.x) / 2.0), cor)
			coluna.rotation.x = -atan2(q.x - p.x, q.y - p.y)
			if q.y < p.y:
				coluna.rotation.x += PI
		if tipo == "van": # baú fechado atrás
			C._cx(o, Vector3(0.05, 0.76, 1.3), Vector3(x + signf(x) * 0.01, 1.13, 1.0), cor)
		# Frisos, maçanetas, retrovisor e vão das portas
		var fora := signf(x) * LARGO / 2.0
		C._cx(o, Vector3(0.02, 0.035, 2.9), Vector3(fora, 0.5, 0.0), preto)
		for z in [-0.72, 0.3, 1.0]:
			C._cx(o, Vector3(0.008, 0.42, 0.012), Vector3(fora, 0.5, z), preto)
		for z in [0.16, 0.86]:
			C._cx(o, Vector3(0.025, 0.025, 0.11), Vector3(fora, 0.64, z), C.METAL)
		C._cx(o, Vector3(0.13, 0.085, 0.05), Vector3(fora * 1.02, 0.8, -0.72), cor.darkened(0.2))
		# Ferrugem na barra da porta
		C._cx(o, Vector3(0.015, 0.09, 1.5), Vector3(fora, 0.28, 0.1), C.FERRUGEM)
		for z in [-1.1, 1.08]:
			var murcho := 0.05 if z > 0.0 and x > 0.0 else 0.0
			for roda in [[0.33, 0.06, preto, 0.0, 0.32], [0.265, 0.19, Color(0.065, 0.065, 0.07, 0.95), -0.05, 0.265], [0.15, 0.2, C.METAL.darkened(0.2), -0.045, 0.265], [0.05, 0.215, C.ESCURO, -0.045, 0.265]]:
				var peca := C._cil(o, roda[0], roda[1], Vector3(fora + signf(x) * roda[3] * 0.6, roda[4] - murcho, z), roda[2])
				peca.rotation.z = PI / 2.0
	# Para-choques, grade, faróis, lanternas e placa
	for dados in [[-1.76, 1.0], [1.76, -1.0]]:
		C._cx(o, Vector3(LARGO + 0.02, 0.13, 0.1), Vector3(0, 0.33, dados[0]), C.METAL.darkened(0.25))
		C._cx(o, Vector3(0.34, 0.1, 0.02), Vector3(0, 0.34, dados[0] - 0.055 * dados[1]), C.BRANCO.darkened(0.25))
	C._cx(o, Vector3(0.66, 0.13, 0.05), Vector3(0, 0.52, -1.73), preto)
	for i in 3:
		C._cx(o, Vector3(0.64, 0.012, 0.02), Vector3(0, 0.48 + i * 0.04, -1.76), C.METAL)
	for x in [-0.53, 0.53]:
		C._cx(o, Vector3(0.28, 0.13, 0.05), Vector3(x, 0.52, -1.73), Color(0.62, 0.64, 0.6, 0.15))
		C._cx(o, Vector3(0.3, 0.13, 0.05), Vector3(x, 0.56, 1.72), Color(0.34, 0.03, 0.03, 0.2))
	for x in [-0.25, 0.2]: # limpadores
		C._cx(o, Vector3(0.4, 0.012, 0.015), Vector3(x, 0.8, -0.79), preto).rotation.y = 0.12
	var malha := C._fundir(o)
	o.free()
	modelos[chave] = malha
	return malha


# Faixas pintadas e mancha de óleo
static func _vaga() -> ArrayMesh:
	if malha_vaga == null:
		var o := Node3D.new()
		var tinta := Color(0.6, 0.57, 0.42, 0.9)
		for z in [-2.0, 2.0]:
			Cenario._cx(o, Vector3(1.9, 0.006, 0.09), Vector3(0, 0.004, z), tinta)
		for x in [-0.95, 0.95]:
			Cenario._cx(o, Vector3(0.09, 0.006, 4.09), Vector3(x, 0.004, 0), tinta)
		for dados in [[0.34, 0.1, -0.7], [0.2, -0.22, -0.42], [0.12, 0.32, -0.2]]:
			Cenario._cil(o, dados[0], 0.004, Vector3(dados[1], 0.004, dados[2]), Color(0.03, 0.03, 0.035, 0.3))
		malha_vaga = Cenario._fundir(o)
		o.free()
	return malha_vaga


func _montar(tipo: String, tinta: int) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = _malha(tipo, tinta)
	Cenario._limitar_distancia(visual)
	add_child(visual)

	var corpo := StaticBody3D.new()
	corpo.collision_layer = Cenario.CAMADA
	corpo.collision_mask = 0
	var forma := CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	forma.shape.size = Vector3(LARGO, 1.5 if tipo == "van" else 1.15, COMPRIDO)
	forma.position.y = forma.shape.size.y / 2.0
	corpo.add_child(forma)
	add_child(corpo)

	add_to_group("carro")
	set_process(armado)
	if not armado:
		return
	add_to_group("interagivel")
	led = _luz(self, Vector3(0.03, 0.03, 0.03), Vector3(0.3, 0.8, -0.83), Color(1.0, 0.05, 0.05))
	add_child(piscas)
	for x in [-0.53, 0.53]:
		_luz(piscas, Vector3(0.29, 0.14, 0.05), Vector3(x, 0.52, -1.74), Color(1.0, 0.85, 0.5))
		_luz(piscas, Vector3(0.31, 0.14, 0.05), Vector3(x, 0.56, 1.73), Color(1.0, 0.35, 0.05))
	var clarao := OmniLight3D.new()
	clarao.light_color = Color(1.0, 0.6, 0.2)
	clarao.light_energy = 2.0
	clarao.omni_range = 6.0
	clarao.position = Vector3(0, 1.0, -2.1)
	piscas.add_child(clarao)
	piscas.hide()
	som.stream = _buzina()
	som.max_distance = 45.0
	som.unit_size = 6.0
	som.volume_db = -6.0
	som.position.y = 0.7
	add_child(som)


func _luz(pai: Node3D, tamanho: Vector3, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var caixa := BoxMesh.new()
	caixa.size = tamanho
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = cor
	caixa.material = material
	var luz := MeshInstance3D.new()
	luz.mesh = caixa
	luz.position = posicao
	pai.add_child(luz)
	return luz


# Duas notas juntas, meio segundo sim, meio não
static func _buzina() -> AudioStreamWAV:
	if buzina == null:
		var taxa := 22050
		var bytes := PackedByteArray()
		bytes.resize(taxa * 2)
		for i in taxa:
			var t := float(i) / taxa
			var v := 0.0
			for f in [415.0, 523.0]:
				v += sin(TAU * f * t) + 0.4 * sin(TAU * f * 2.0 * t) + 0.25 * sin(TAU * f * 3.0 * t)
			v *= smoothstep(0.0, 0.01, t) * smoothstep(0.52, 0.49, t)
			bytes.encode_s16(i * 2, int(clampf(v * 0.3, -1.0, 1.0) * 24000.0))
		buzina = AudioStreamWAV.new()
		buzina.format = AudioStreamWAV.FORMAT_16_BITS
		buzina.mix_rate = taxa
		buzina.data = bytes
		buzina.loop_mode = AudioStreamWAV.LOOP_FORWARD
		buzina.loop_end = taxa
	return buzina


# ---------- alarme ----------

func _process(delta: float) -> void:
	relogio += delta
	if armado:
		led.visible = fmod(relogio, 1.2) < 0.15
		var ate := _distancia(global_transform, player.global_position)
		if (player.correndo and ate < PERTO) or (player.batida > 0.0 and ate < 0.6):
			disparar()
		return
	resta -= delta
	piscas.visible = fmod(relogio, 1.0) < 0.5
	chamada -= delta
	if chamada <= 0.0:
		chamada = 2.0
		get_tree().call_group("criatura", "ouvir_alarme", global_position)
	if resta <= 0.0 or main.terminou:
		piscas.hide()
		som.stop()
		set_process(false)


func disparar() -> void:
	if not armado:
		return
	armado = false
	remove_from_group("interagivel")
	led.hide()
	relogio = 0.0
	resta = DURACAO
	som.play()


# Giz arremessado que caiu em cima ou colado
func ouvir_impacto(onde: Vector3) -> void:
	if armado and _distancia(global_transform, onde) < 0.7:
		disparar()


func texto(_inventario: Node) -> String:
	return "disparar o alarme"


func tempo() -> float:
	return 0.5


func interagir(_inventario: Node) -> void:
	disparar()
