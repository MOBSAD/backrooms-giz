extends RefCounted
# Móveis e objetos de cada tema, nos cantos das células e no teto.
# Só o jogador esbarra neles (camada 2): não atrapalham a criatura nem os raios.

const CAMADA := 2
const MADEIRA := Color(0.36, 0.22, 0.11)
const METAL := Color(0.38, 0.4, 0.43)
const ESCURO := Color(0.09, 0.09, 0.1)
const BRANCO := Color(0.82, 0.84, 0.8)
const PAPELAO := Color(0.52, 0.38, 0.2)
const FERRUGEM := Color(0.42, 0.2, 0.08)
const VERDE := Color(0.14, 0.36, 0.16)
const VERMELHO := Color(0.5, 0.08, 0.08)
const AZUL := Color(0.12, 0.35, 0.65)
const TELA := Color(0.12, 0.3, 0.32)

# Do que cada objeto é feito (define o som); o que não está aqui é metal
const FEITO_DE := {
	"mesa": "madeira", "carteira": "madeira", "cadeira": "madeira", "banco": "madeira",
	"caixas": "papelao", "cama": "tecido", "maca": "tecido", "espreguicadeira": "plastico",
	"planta": "plastico", "cone": "plastico", "manequim": "plastico", "abajur": "tecido",
	"pneus": "borracha", "cristal": "cristal",
}

# Cada tema, na ordem de TEMAS no main.gd
const TEMAS := [
	["mesa", "cadeira", "arquivo", "planta"], # escritório
	["caixas", "barril", "estante"], # porão
	["cadeira", "caixas", "barril", "cano"], # ala vermelha
	["espreguicadeira", "boia", "planta"], # piscinas
	["maca", "soro", "armario", "cadeira"], # hospital
	["cano", "cano", "barril", "entulho"], # esgoto
	["cama", "abajur", "cadeira", "planta"], # hotel
	["cristal", "cristal", "entulho"], # vazio azul
	["carteira", "carteira", "armario", "estante"], # escola
	["cone", "pneus", "barril"], # estacionamento
	["manequim", "banco", "planta", "caixas"], # shopping
	["maquina", "cano", "barril", "caixas"], # fábrica
	["estante", "estante", "arquivo", "caixas"], # arquivo
]

# Os que têm partes sorteadas ganham alguns modelos diferentes
const VARIACOES := {"estante": 4, "entulho": 4, "cristal": 4}

static var cache: Dictionary = {}
static var modelos: Dictionary = {} # cada móvel é montado uma vez: [malha, forma da colisão]
static var material_unico: StandardMaterial3D


static func espalhar(main: Node3D) -> void:
	var lista: Array = TEMAS[main.ultimo_tema % TEMAS.size()]
	var tubo_teto := CylinderMesh.new()
	tubo_teto.bottom_radius = 0.09
	tubo_teto.top_radius = 0.09
	tubo_teto.height = main.tamanho_celula * 0.6
	tubo_teto.radial_segments = 10
	tubo_teto.rings = 0
	var escala := 0.75 if main.tamanho_celula < 3.5 else 1.0
	for celula in main.passagens:
		var centro := Vector3.ZERO
		var cantos: Array[Vector3] = []
		for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE]:
			cantos.append(main.vertices[celula + d])
			centro += main.vertices[celula + d] / 4.0

		# Canos no teto, no esgoto, na fábrica e no porão
		if main.ultimo_tema in [1, 5, 11] and randf() < 0.35:
			var teto := _objeto(main, centro + Vector3(0, main.altura_parede - 0.18, 0))
			teto.rotation.y = 0.0 if randf() < 0.5 else PI / 2.0
			var tubo := _peca(teto, tubo_teto, Vector3.ZERO, FERRUGEM)
			tubo.rotation.z = PI / 2.0

		if celula in main.celulas_com_armario or celula == main.inicio or celula == main.saida_celula or randf() > 0.45:
			continue
		var canto: Vector3 = cantos.pick_random()
		var para_dentro := (centro - canto).normalized()
		var objeto := _objeto(main, canto + para_dentro * 1.15 * escala)
		objeto.rotation.y = atan2(para_dentro.x, para_dentro.z) # de frente para a sala
		objeto.scale = Vector3.ONE * escala
		_montar(objeto, lista.pick_random(), main.altura_parede / escala)


static func _objeto(main: Node3D, posicao: Vector3) -> Node3D:
	var no := Node3D.new()
	no.position = posicao
	main.add_child(no)
	return no


static func _montar(o: Node3D, nome: String, teto: float) -> void:
	var chave := "%s%d" % [nome, randi() % int(VARIACOES.get(nome, 1))]
	if nome == "cano": # vai até o teto, que muda a cada fase
		chave += "_%.3f" % teto
	if not modelos.has(chave):
		var molde := Node3D.new()
		var medida := _construir(molde, nome, teto)
		var forma_nova: BoxShape3D = null
		if medida != Vector3.ZERO:
			forma_nova = BoxShape3D.new()
			forma_nova.size = medida
		modelos[chave] = [_fundir(molde), forma_nova]
		molde.free()

	var unica := MeshInstance3D.new()
	unica.mesh = modelos[chave][0]
	_limitar_distancia(unica)
	o.add_child(unica)

	var solido: BoxShape3D = modelos[chave][1]
	if solido == null:
		return
	var corpo := RigidBody3D.new()
	corpo.freeze = true
	corpo.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	corpo.collision_layer = CAMADA
	corpo.set_meta("nome", nome)
	if nome != "cano": # cano é preso na parede
		corpo.set_meta("material", FEITO_DE.get(nome, "metal"))
	# Ao soltar, o móvel precisa pousar no piso e parar nas paredes.
	corpo.collision_mask = 1
	var forma := CollisionShape3D.new()
	forma.shape = solido
	forma.position.y = solido.size.y / 2.0
	corpo.add_child(forma)
	o.add_child(corpo)


# Longe, a neblina já esconde; o quanto depende da qualidade
static func _limitar_distancia(visual: MeshInstance3D) -> void:
	visual.visibility_range_end = Config.perfil()["objetos"]
	visual.add_to_group("moveis_visuais")


# Monta as peças soltas e devolve o tamanho da colisão (zero = sem colisão)
static func _construir(o: Node3D, nome: String, teto: float) -> Vector3:
	var solido := Vector3(0.7, 1.0, 0.6)
	match nome:
		"mesa", "carteira":
			var l := 1.1 if nome == "mesa" else 0.7
			_cx(o, Vector3(l, 0.06, 0.6), Vector3(0, 0.75, 0), MADEIRA)
			_pernas(o, l - 0.1, 0.5, 0.74, METAL)
			if nome == "mesa":
				_cx(o, Vector3(0.45, 0.3, 0.05), Vector3(0, 1.0, -0.1), ESCURO)
				_cx(o, Vector3(0.39, 0.24, 0.01), Vector3(0, 1.0, -0.07), TELA)
			else:
				_cx(o, Vector3(0.4, 0.05, 0.35), Vector3(0, 0.45, 0.45), MADEIRA)
				_cx(o, Vector3(0.4, 0.4, 0.04), Vector3(0, 0.7, 0.62), MADEIRA)
		"cadeira":
			_cx(o, Vector3(0.45, 0.06, 0.45), Vector3(0, 0.48, 0), MADEIRA)
			_cx(o, Vector3(0.45, 0.5, 0.05), Vector3(0, 0.76, -0.2), MADEIRA)
			_pernas(o, 0.37, 0.37, 0.46, METAL)
			solido = Vector3(0.5, 1.0, 0.5)
		"arquivo", "armario":
			var alto := 1.3 if nome == "arquivo" else 1.8
			var cor := METAL if nome == "arquivo" else AZUL.darkened(0.3)
			_cx(o, Vector3(0.6, alto, 0.45), Vector3(0, alto / 2.0, 0), cor)
			for i in 3:
				_cx(o, Vector3(0.2, 0.04, 0.02), Vector3(0, alto * (0.25 + i * 0.25), 0.235), ESCURO)
		"estante":
			for x in [-0.45, 0.45]:
				_cx(o, Vector3(0.05, 1.8, 0.35), Vector3(x, 0.9, 0), METAL)
			for i in 4:
				var y := 0.2 + i * 0.5
				_cx(o, Vector3(0.9, 0.04, 0.35), Vector3(0, y, 0), METAL)
				if i < 3:
					_cx(o, Vector3(randf_range(0.3, 0.75), 0.28, 0.26), Vector3(0, y + 0.16, 0), PAPELAO)
			solido = Vector3(0.95, 1.8, 0.4)
		"caixas":
			_cx(o, Vector3(0.65, 0.5, 0.55), Vector3(0, 0.25, 0), PAPELAO)
			_cx(o, Vector3(0.45, 0.4, 0.4), Vector3(0.05, 0.7, 0), PAPELAO.darkened(0.2))
		"barril":
			_cil(o, 0.3, 0.9, Vector3(0, 0.45, 0), FERRUGEM)
			for y in [0.2, 0.7]:
				_cil(o, 0.315, 0.05, Vector3(0, y, 0), ESCURO)
		"cano":
			_cil(o, 0.13, teto, Vector3(0, teto / 2.0, 0), FERRUGEM)
			_cil(o, 0.19, 0.08, Vector3(0, 1.0, 0), METAL)
			_cil(o, 0.07, 0.3, Vector3(0, 1.0, 0.2), METAL).rotation.x = PI / 2.0
			solido = Vector3(0.35, 1.5, 0.35)
		"entulho":
			for i in 5:
				var p := _cx(o, Vector3.ONE * randf_range(0.12, 0.3), Vector3(randf_range(-0.3, 0.3), 0.08, randf_range(-0.3, 0.3)), METAL.darkened(0.45))
				p.rotation = Vector3(randf(), randf(), randf())
			solido = Vector3.ZERO
		"maca", "cama", "espreguicadeira", "banco":
			var cor: Color = {"maca": BRANCO, "cama": VERMELHO, "espreguicadeira": AZUL, "banco": MADEIRA}[nome]
			_cx(o, Vector3(1.3, 0.16, 0.6), Vector3(0, 0.45, 0), cor)
			_pernas(o, 1.2, 0.5, 0.4, METAL)
			if nome == "espreguicadeira":
				_cx(o, Vector3(0.6, 0.08, 0.6), Vector3(-0.8, 0.68, 0), cor).rotation.z = -0.8
			elif nome != "banco":
				_cx(o, Vector3(0.3, 0.1, 0.45), Vector3(-0.45, 0.58, 0), BRANCO)
			solido = Vector3(1.3, 0.6, 0.6)
		"soro":
			_cil(o, 0.02, 1.7, Vector3(0, 0.85, 0), METAL)
			_cil(o, 0.25, 0.04, Vector3(0, 0.02, 0), METAL)
			_cx(o, Vector3(0.16, 0.26, 0.07), Vector3(0.1, 1.55, 0), TELA.lightened(0.4))
			solido = Vector3(0.3, 1.5, 0.3)
		"planta":
			_cil(o, 0.2, 0.35, Vector3(0, 0.17, 0), FERRUGEM)
			for i in 5:
				_cx(o, Vector3(0.1, 0.65, 0.02), Vector3(0, 0.6, 0), VERDE).rotation = Vector3(0.45, i * TAU / 5.0, 0)
			solido = Vector3(0.45, 0.9, 0.45)
		"abajur":
			_cil(o, 0.025, 1.4, Vector3(0, 0.7, 0), ESCURO)
			_cil(o, 0.2, 0.3, Vector3(0, 1.5, 0), PAPELAO.lightened(0.3))
			solido = Vector3(0.35, 1.5, 0.35)
		"boia":
			var aro := TorusMesh.new()
			aro.inner_radius = 0.2
			aro.outer_radius = 0.4
			_peca(o, aro, Vector3(0, 0.1, 0), VERMELHO)
			solido = Vector3.ZERO
		"cristal":
			for i in 3:
				var c := _cx(o, Vector3(0.16, randf_range(0.5, 1.2), 0.16), Vector3((i - 1) * 0.22, 0.3, 0), AZUL.lightened(0.3))
				c.rotation.z = (1 - i) * 0.3
		"cone":
			_cil(o, 0.18, 0.55, Vector3(0, 0.3, 0), Color(0.9, 0.38, 0.05), 0.02)
			_cx(o, Vector3(0.45, 0.04, 0.45), Vector3(0, 0.02, 0), ESCURO)
			solido = Vector3(0.45, 0.6, 0.45)
		"pneus":
			for i in 3:
				_cil(o, 0.35, 0.2, Vector3(0, 0.11 + i * 0.22, 0), ESCURO)
		"manequim":
			_cil(o, 0.25, 0.04, Vector3(0, 0.02, 0), METAL)
			_cil(o, 0.03, 0.8, Vector3(0, 0.4, 0), METAL)
			_cil(o, 0.14, 0.6, Vector3(0, 1.1, 0), BRANCO, 0.22)
			_cil(o, 0.11, 0.22, Vector3(0, 1.58, 0), BRANCO)
			solido = Vector3(0.5, 1.7, 0.4)
		"maquina":
			_cx(o, Vector3(0.9, 1.2, 0.6), Vector3(0, 0.6, 0), VERDE.darkened(0.3))
			_cx(o, Vector3(0.5, 0.25, 0.02), Vector3(0, 0.9, 0.31), ESCURO)
			_cil(o, 0.05, 0.05, Vector3(0.25, 0.6, 0.31), VERMELHO).rotation.x = PI / 2.0
			_cil(o, 0.1, 0.6, Vector3(-0.2, 1.5, 0), METAL)
			solido = Vector3(0.9, 1.3, 0.6)

	return solido


# Junta as peças numa malha só: cada objeto vira um único desenho
static func _fundir(o: Node3D) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normais := PackedVector3Array()
	var cores := PackedColorArray()
	var indices := PackedInt32Array()

	for filho in o.get_children():
		var v := filho as MeshInstance3D
		if v == null:
			continue
		var dados: Array = (v.mesh as PrimitiveMesh).get_mesh_arrays()
		var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
		var direcoes: PackedVector3Array = dados[Mesh.ARRAY_NORMAL]
		var cor: Color = (v.material_override as StandardMaterial3D).albedo_color
		var t := v.transform
		var inicio := vertices.size()
		for i in pontos.size():
			vertices.append(t * pontos[i])
			normais.append((t.basis * direcoes[i]).normalized())
			cores.append(cor)
		for i in dados[Mesh.ARRAY_INDEX]:
			indices.append(inicio + i)
		o.remove_child(v)
		v.free()

	if material_unico == null:
		material_unico = StandardMaterial3D.new()
		material_unico.vertex_color_use_as_albedo = true
		material_unico.vertex_color_is_srgb = true
		material_unico.roughness = 0.85

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normais
	arrays[Mesh.ARRAY_COLOR] = cores
	arrays[Mesh.ARRAY_INDEX] = indices
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	malha.surface_set_material(0, material_unico)

	return malha


static func _peca(pai: Node3D, malha: PrimitiveMesh, posicao: Vector3, cor: Color) -> MeshInstance3D:
	if not cache.has(cor):
		var material := StandardMaterial3D.new()
		material.albedo_color = cor
		material.roughness = 0.85
		cache[cor] = material
	var v := MeshInstance3D.new()
	v.mesh = malha
	v.material_override = cache[cor]
	v.position = posicao
	_limitar_distancia(v)
	pai.add_child(v)
	return v


static func _cx(pai: Node3D, tamanho: Vector3, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var malha := BoxMesh.new()
	malha.size = tamanho
	return _peca(pai, malha, posicao, cor)


static func _cil(pai: Node3D, raio: float, altura: float, posicao: Vector3, cor: Color, topo: float = -1.0) -> MeshInstance3D:
	var malha := CylinderMesh.new()
	malha.bottom_radius = raio
	malha.top_radius = raio if topo < 0.0 else topo
	malha.height = altura
	malha.radial_segments = 10
	malha.rings = 0
	return _peca(pai, malha, posicao, cor)


static func _pernas(pai: Node3D, largura: float, fundo: float, altura: float, cor: Color) -> void:
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			_cx(pai, Vector3(0.05, altura, 0.05), Vector3(x * largura, altura / 2.0, z * fundo), cor)
