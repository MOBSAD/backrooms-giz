extends RefCounted
# Móveis e objetos de cada tema, nos cantos das células e no teto.
# Só o jogador esbarra neles (camada 2): não atrapalham a criatura nem os raios.

const CAMADA := 2
# O alfa diz do que é feito: 1 = fosco, 0,3 = metal polido, 0 = brilha (ver movel.gdshader)
const MADEIRA := Color(0.36, 0.22, 0.11, 0.7)
const METAL := Color(0.38, 0.4, 0.43, 0.35)
const ESCURO := Color(0.09, 0.09, 0.1, 0.5)
const BRANCO := Color(0.82, 0.84, 0.8)
const PAPELAO := Color(0.52, 0.38, 0.2)
const FERRUGEM := Color(0.42, 0.2, 0.08, 0.8)
const VERDE := Color(0.14, 0.36, 0.16)
const VERMELHO := Color(0.5, 0.08, 0.08)
const AZUL := Color(0.12, 0.35, 0.65)

# Do que cada objeto é feito (define o som); o que não está aqui é metal
const FEITO_DE := {
	"mesa": "madeira", "carteira": "madeira", "cadeira": "madeira", "banco": "madeira",
	"caixas": "papelao", "cama": "tecido", "maca": "tecido", "espreguicadeira": "plastico",
	"planta": "plastico", "cone": "plastico", "manequim": "plastico", "abajur": "tecido",
	"pneus": "borracha", "cristal": "cristal", "poltrona": "tecido", "bebedouro": "plastico",
	"lixeira": "plastico",
}

# Cada tema, na ordem de TEMAS no main.gd
const TEMAS := [
	["mesa", "mesa", "cadeira", "arquivo", "planta", "bebedouro"], # escritório
	["caixas", "barril", "estante", "maquina"], # porão
	["cadeira", "poltrona", "barril", "abajur"], # ala vermelha
	["espreguicadeira", "espreguicadeira", "boia", "planta"], # piscinas
	["maca", "maca", "soro", "armario", "bebedouro"], # hospital
	["cano", "cano", "barril", "entulho"], # esgoto
	["cama", "abajur", "poltrona", "planta"], # hotel
	["cristal", "cristal", "cristal", "entulho"], # vazio azul
	["carteira", "carteira", "armario", "estante", "bebedouro"], # escola
	["cone", "pneus", "barril", "lixeira"], # estacionamento
	["manequim", "banco", "planta", "lixeira"], # shopping
	["maquina", "maquina", "cano", "barril", "caixas"], # fábrica
	["estante", "estante", "arquivo", "caixas"], # arquivo
]

# Os que têm partes sorteadas ganham alguns modelos diferentes
const VARIACOES := {"estante": 4, "entulho": 4, "cristal": 4, "planta": 3, "caixas": 3}

static var cache: Dictionary = {}
static var modelos: Dictionary = {} # cada móvel é montado uma vez: [malha, forma da colisão]
static var material_unico: ShaderMaterial


static func espalhar(main: Node3D) -> void:
	var lista: Array = TEMAS[main.ultimo_tema % TEMAS.size()]
	material().set_shader_parameter("tom", main.tema["parede"])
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
			tubo.visibility_range_end = Config.perfil()["objetos"]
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


# Só a malha; devolve a forma da colisão (nula = não tem)
static func _visual(o: Node3D, nome: String, teto: float) -> BoxShape3D:
	var chave := "%s%d" % [nome, randi() % int(VARIACOES.get(nome, 1))]
	var Moveis := preload("res://scripts/moveis.gd")
	if nome == "cano": # vai até o teto, que muda a cada fase
		chave += "_%.3f" % teto
	var depois := randi()
	if not modelos.has(chave):
		var molde := Node3D.new()
		var medida: Vector3 = Moveis.construir(molde, nome, teto)
		var forma_nova: BoxShape3D = null
		if medida != Vector3.ZERO:
			forma_nova = BoxShape3D.new()
			forma_nova.size = medida
		modelos[chave] = [_fundir(molde), forma_nova]
		molde.free()
		seed(depois) # criar o modelo ou já tê-lo pronto dá o mesmo mapa

	var unica := MeshInstance3D.new()
	unica.mesh = modelos[chave][0]
	_limitar_distancia(unica)
	o.add_child(unica)
	return modelos[chave][1]


static func _montar(o: Node3D, nome: String, teto: float) -> void:
	var solido := _visual(o, nome, teto)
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
		var dados: Array = v.mesh.surface_get_arrays(0)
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

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normais
	arrays[Mesh.ARRAY_COLOR] = cores
	arrays[Mesh.ARRAY_INDEX] = indices
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	malha.surface_set_material(0, material())

	return malha


static func material() -> ShaderMaterial:
	if material_unico == null:
		material_unico = ShaderMaterial.new()
		material_unico.shader = preload("res://shaders/movel.gdshader")
		material_unico.set_shader_parameter("tex_ruido", preload("res://texturas/ruido.png"))
	return material_unico


static func _peca(pai: Node3D, malha: Mesh, posicao: Vector3, cor: Color) -> MeshInstance3D:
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
	return _peca(pai, _caixa(tamanho), posicao, cor)


# Caixa de cantos arredondados com os mesmos 24 vértices de uma comum:
# cada face encolhe e as normais se misturam nas quinas
static func _caixa(tamanho: Vector3) -> ArrayMesh:
	var m := tamanho / 2.0
	var b := minf(0.022, minf(m.x, minf(m.y, m.z)) * 0.45)
	var pontos := PackedVector3Array()
	var normais := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in 8:
		var s := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		for eixo in 3:
			var p := (m - Vector3.ONE * b) * s
			p[eixo] = m[eixo] * s[eixo]
			var n := Vector3.ZERO
			n[eixo] = s[eixo]
			pontos.append(p)
			normais.append(n)
	var tri := func(x: int, y: int, z: int):
		# Frente no sentido horário, olhando de fora
		var fora := normais[x] + normais[y] + normais[z]
		if (pontos[y] - pontos[x]).cross(pontos[z] - pontos[x]).dot(fora) > 0.0:
			indices.append_array([x, z, y])
		else:
			indices.append_array([x, y, z])
	for eixo in 3:
		var u := 1 << ((eixo + 1) % 3)
		var v := 1 << ((eixo + 2) % 3)
		for lado in [0, 1 << eixo]: # as seis faces
			tri.call(lado * 3 + eixo, (lado + u) * 3 + eixo, (lado + u + v) * 3 + eixo)
			tri.call(lado * 3 + eixo, (lado + u + v) * 3 + eixo, (lado + v) * 3 + eixo)
		for c in [0, u, v, u + v]: # as doze arestas, ao longo deste eixo
			var e: int = c + (1 << eixo)
			var f := (eixo + 1) % 3
			var g := (eixo + 2) % 3
			tri.call(c * 3 + f, e * 3 + f, e * 3 + g)
			tri.call(c * 3 + f, e * 3 + g, c * 3 + g)
	for c in 8:
		tri.call(c * 3, c * 3 + 1, c * 3 + 2)
	var dados := []
	dados.resize(Mesh.ARRAY_MAX)
	dados[Mesh.ARRAY_VERTEX] = pontos
	dados[Mesh.ARRAY_NORMAL] = normais
	dados[Mesh.ARRAY_INDEX] = indices
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
	return malha


static func _cil(pai: Node3D, raio: float, altura: float, posicao: Vector3, cor: Color, topo: float = -1.0) -> MeshInstance3D:
	var malha := CylinderMesh.new()
	malha.bottom_radius = raio
	malha.top_radius = raio if topo < 0.0 else topo
	malha.height = altura
	malha.radial_segments = 14
	malha.rings = 0
	return _peca(pai, malha, posicao, cor)


static func _pernas(pai: Node3D, largura: float, fundo: float, altura: float, cor: Color) -> void:
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			_cx(pai, Vector3(0.05, altura, 0.05), Vector3(x * largura, altura / 2.0, z * fundo), cor)
