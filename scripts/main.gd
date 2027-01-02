extends Node3D

const Modificadores := preload("res://scripts/modificadores.gd")
const Estatisticas := preload("res://scripts/estatisticas.gd")
const Decoracao := preload("res://scripts/decoracao.gd")
const Piscada := preload("res://scripts/piscada.gd")
const Sistemas := preload("res://scripts/sistemas.gd")
const Interacao := preload("res://scripts/interacao.gd")
const Gerador := preload("res://scripts/gerador.gd")
const PainelSaida := preload("res://scripts/painel_saida.gd")
const Valvula := preload("res://scripts/valvula.gd")

@export var fusivel_scene: PackedScene
@export var giz_scene: PackedScene
@export var quantidade_giz: int = 2
@export_range(8, 40, 1) var tamanho_maximo: int = 14
@export var lampada_scene: PackedScene
@export_range(0.0, 0.22) var distorcao: float = 0.2 # 0 = paredes retas
@onready var transicao: ColorRect = $HUD/Transicao
@onready var titulo: Label = $HUD/Transicao/Titulo

const Superficies := preload("res://scripts/superficies.gd")
const ARQUIVO_RECORDE := "user://recorde.cfg"

const DIRECOES: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)
]
const ESPESSURA := 0.25

# Cores: parede, chão, teto, luz
const TEMAS := [
	{"nome": "Escritório Amarelo", "parede": Color(0.75, 0.66, 0.3), "chao": Color(0.4, 0.33, 0.18),
		"teto": Color(0.7, 0.68, 0.5), "luz": Color(1.0, 0.92, 0.6), "neblina": 0.02},
	{"nome": "Porão de Concreto", "parede": Color(0.35, 0.36, 0.37), "chao": Color(0.2, 0.2, 0.21),
		"teto": Color(0.15, 0.15, 0.16), "luz": Color(0.7, 0.8, 1.0), "neblina": 0.05},
	{"nome": "Ala Vermelha", "parede": Color(0.4, 0.12, 0.1), "chao": Color(0.15, 0.08, 0.07),
		"teto": Color(0.12, 0.05, 0.05), "luz": Color(1.0, 0.25, 0.2), "neblina": 0.06},
	{"nome": "Piscinas", "parede": Color(0.75, 0.87, 0.88), "chao": Color(0.25, 0.55, 0.6),
		"teto": Color(0.8, 0.85, 0.85), "luz": Color(0.75, 1.0, 1.0), "neblina": 0.015},
	{"nome": "Hospital Abandonado", "parede": Color(0.55, 0.68, 0.6), "chao": Color(0.3, 0.32, 0.3),
		"teto": Color(0.6, 0.63, 0.6), "luz": Color(0.85, 1.0, 0.9), "neblina": 0.03},
	{"nome": "Esgoto", "parede": Color(0.22, 0.27, 0.16), "chao": Color(0.1, 0.13, 0.07),
		"teto": Color(0.1, 0.12, 0.08), "luz": Color(0.65, 0.85, 0.35), "neblina": 0.07},
	{"nome": "Hotel Antigo", "parede": Color(0.35, 0.18, 0.2), "chao": Color(0.28, 0.1, 0.1),
		"teto": Color(0.45, 0.38, 0.3), "luz": Color(1.0, 0.75, 0.45), "neblina": 0.025},
	{"nome": "Vazio Azul", "parede": Color(0.15, 0.19, 0.42), "chao": Color(0.07, 0.09, 0.2),
		"teto": Color(0.02, 0.03, 0.08), "luz": Color(0.5, 0.64, 1.0), "neblina": 0.04},
	{"nome": "Escola Abandonada", "parede": Color(0.48, 0.43, 0.32), "chao": Color(0.19, 0.17, 0.14),
		"teto": Color(0.58, 0.56, 0.48), "luz": Color(1.0, 0.86, 0.62), "neblina": 0.035},
	{"nome": "Estacionamento", "parede": Color(0.28, 0.3, 0.33), "chao": Color(0.12, 0.13, 0.15),
		"teto": Color(0.19, 0.2, 0.22), "luz": Color(0.75, 0.82, 1.0), "neblina": 0.065},
	{"nome": "Shopping Abandonado", "parede": Color(0.52, 0.43, 0.38), "chao": Color(0.27, 0.23, 0.2),
		"teto": Color(0.63, 0.58, 0.5), "luz": Color(1.0, 0.82, 0.62), "neblina": 0.025},
	{"nome": "Fábrica Desativada", "parede": Color(0.32, 0.29, 0.24), "chao": Color(0.16, 0.15, 0.13),
		"teto": Color(0.22, 0.21, 0.18), "luz": Color(1.0, 0.62, 0.32), "neblina": 0.055},
	{"nome": "Arquivo Subterrâneo", "parede": Color(0.31, 0.27, 0.22), "chao": Color(0.13, 0.12, 0.1),
		"teto": Color(0.2, 0.18, 0.15), "luz": Color(0.85, 0.72, 0.48), "neblina": 0.045},
]
# Formatos que combinam com cada ambiente
const LAYOUTS_DO_TEMA := {
	"Escritório Amarelo": ["escritórios", "salas", "corredores", "fileiras"],
	"Porão de Concreto": ["apertado", "corredores", "salas"],
	"Ala Vermelha": ["corredores", "apertado", "avenidas"],
	"Piscinas": ["átrio", "salão", "galpão"],
	"Hospital Abandonado": ["escritórios", "avenidas", "salas"],
	"Esgoto": ["corredores", "apertado", "avenidas"],
	"Hotel Antigo": ["escritórios", "corredores", "átrio"],
	"Vazio Azul": ["salão", "átrio", "galpão"],
	"Escola Abandonada": ["escritórios", "fileiras", "avenidas"],
	"Estacionamento": ["galpão", "fileiras", "salão"],
	"Shopping Abandonado": ["átrio", "avenidas", "salão"],
	"Fábrica Desativada": ["galpão", "fileiras", "salas"],
	"Arquivo Subterrâneo": ["fileiras", "apertado", "salas"],
}
const LAYOUTS := ["corredores", "salas", "salão", "avenidas", "apertado", "galpão",
	"átrio", "escritórios", "fileiras"]

# "static" mantém os valores quando a cena é recarregada
static var fase: int = 1
static var ultimo_tema: int = -1
static var ultimo_layout: int = -1
static var repetir: bool = false # morreu: volta para a mesma fase
static var semente: int = 0 # do mapa atual, para ele se repetir
static var giz_inicial: int = 0

var largura: int
var altura: int
var tamanho_celula: float
var altura_parede: float
var tema: Dictionary
var layout: String
var inicio: Vector2i
var saida_celula: Vector2i
var passagens: Dictionary = {}
var gerador: Gerador
var materiais: Dictionary = {}

var quantidade_fusiveis: int
var fusiveis_coletados: int = 0
var terminou: bool = false
var malha_ponta: CylinderMesh # uma só para todas as paredes
var malhas_piso: Dictionary = {} # blocos de piso do mesmo tamanho
var tempo_culling_luzes: float = 0.0
var luzes_na_hora: bool = true # sem transição na próxima escolha
var lampadas: Array[OmniLight3D] = []
var mods: Dictionary
var piscada: CanvasLayer
var relogio_piscada: Timer
var celulas_com_armario: Array[Vector2i] = []
var interacao: Node
var arremesso: Node
var sistemas: Node
var paredes: Dictionary = {} # paredes internas, que podem mudar
var vertices: Dictionary = {} # cantos da grade, deslocados para criar ângulos

@onready var contador: Label = $HUD/VBoxContainer/Contador


func _ready() -> void:
	giz_inicial = preload("res://scripts/inventario.gd").giz
	add_to_group("main")
	mods = Modificadores.para_fase(fase)
	sortear_fase()
	gerar_labirinto()
	aplicar_layout()
	inicio = gerador.escolher_inicio()
	saida_celula = celula_da_saida()
	criar_ambiente()
	criar_mapa()
	criar_luzes()
	controlar_zumbidos()
	limitar_visao()
	criar_interface()
	posicionar_jogador()
	criar_fusiveis()
	criar_giz()
	criar_saida()
	Decoracao.espalhar(self)
	preload("res://scripts/esconderijo.gd").espalhar(self)
	if tema["nome"] == "Esgoto":
		Valvula.espalhar(self)
		atualizar_contador()
	if tema["nome"] == "Estacionamento":
		preload("res://scripts/estacionamento.gd").espalhar(self)
	preload("res://scripts/cenario.gd").espalhar(self)
	preload("res://scripts/posteres.gd").espalhar(self)
	if tema["nome"] == "Vazio Azul":
		add_child(preload("res://scripts/vazio.gd").new())
	seed(semente + 1) # as câmeras também ficam no mesmo lugar
	criar_piscada()
	sistemas = Sistemas.new()
	add_child(sistemas)
	interacao = Interacao.new()
	add_child(interacao)
	arremesso = preload("res://scripts/arremesso.gd").new()
	add_child(arremesso)
	var arrastar := preload("res://scripts/arrastar.gd").new()
	arrastar.name = "Arrastar"
	add_child(arrastar)
	randomize() # o mapa está pronto; daqui em diante cada tentativa é diferente
	add_child(preload("res://scripts/criatura.gd").new())
	add_child(preload("res://scripts/ambiencia.gd").new())
	abrir_fase()


func _process(delta: float) -> void:
	if not terminou:
		Estatisticas.tempo += delta
	tempo_culling_luzes += delta
	if tempo_culling_luzes >= 0.4:
		tempo_culling_luzes = 0.0
		atualizar_luzes_proximas()


func criar_piscada() -> void:
	piscada = Piscada.new()
	add_child(piscada)
	if mods["piscada_max"] <= 0.0:
		return
	relogio_piscada = Timer.new()
	relogio_piscada.one_shot = true
	relogio_piscada.timeout.connect(_piscar_forcado)
	add_child(relogio_piscada)
	relogio_piscada.start(randf_range(mods["piscada_min"], mods["piscada_max"]))


func _piscar_forcado() -> void:
	if not terminou:
		piscada.piscar(0.15, $"Mudança".mudar_no_escuro)
	relogio_piscada.start(randf_range(mods["piscada_min"], mods["piscada_max"]))


func sortear_diferente(total: int, anterior: int) -> int:
	var novo := randi() % total
	while novo == anterior:
		novo = randi() % total
	return novo


func sortear_fase() -> void:
	if not repetir: # quem morreu volta para o mesmo mapa
		randomize()
		ultimo_tema = sortear_diferente(TEMAS.size(), ultimo_tema)
		var combinam: Array = LAYOUTS_DO_TEMA[TEMAS[ultimo_tema]["nome"]].filter(
			func(nome): return LAYOUTS.find(nome) != ultimo_layout
		)
		ultimo_layout = LAYOUTS.find(combinam.pick_random())
		semente = randi()
	repetir = false
	seed(semente)
	tema = TEMAS[ultimo_tema]
	layout = LAYOUTS[ultimo_layout]

	# A grade cresce com a fase, mas cada dimensão é sorteada separadamente.
	var progresso := maxf(0.0, float(fase - 1))
	var maximo := mini(9 + int(progresso * 1.25), tamanho_maximo)
	var minimo := mini(7 + int(progresso * 0.7), maximo)
	largura = randi_range(minimo, maximo)
	altura = randi_range(minimo, maximo)

	# As células também podem ficar maiores nas fases avançadas.
	var aumento_escala := minf(progresso * 0.1, 1.8)
	tamanho_celula = randf_range(4.0 + aumento_escala, 6.5 + aumento_escala)
	altura_parede = randf_range(2.8, 4.5)

	match layout:
		"apertado": # Corredores estreitos e teto baixo.
			tamanho_celula = randf_range(2.8, 3.3)
			altura_parede = 2.5
		"galpão": # Espaços enormes.
			tamanho_celula = randf_range(7.0 + aumento_escala * 0.5, 8.5 + aumento_escala * 0.5)
			altura_parede = randf_range(5.0, 6.0)
		"átrio": # Pé-direito alto.
			altura_parede = randf_range(4.0, 5.0)
		"escritórios": # Salas pequenas, com teto de escritório.
			tamanho_celula = randf_range(3.8, 4.8) + aumento_escala * 0.5
			altura_parede = randf_range(2.8, 3.2)

	if tema["nome"] == "Vazio Azul": # alto, para caber o que flutua
		altura_parede = maxf(altura_parede, 4.6)
	elif tema["nome"] == "Estacionamento": # cabe um carro e sobra passagem
		tamanho_celula = maxf(tamanho_celula, 5.4)

	# A quantidade de objetivos aumenta aos poucos, sem crescer indefinidamente.
	quantidade_fusiveis = randi_range(2, mini(3 + fase / 2, 10))

	materiais = Superficies.criar(tema, altura_parede, tamanho_celula, posicao_centro(Vector2i.ZERO))


func dentro(celula: Vector2i) -> bool:
	return celula.x >= 0 and celula.x < largura and celula.y >= 0 and celula.y < altura


func abrir(celula: Vector2i, direcao: Vector2i) -> void:
	var vizinha := celula + direcao
	if dentro(vizinha):
		passagens[celula][direcao] = true
		passagens[vizinha][-direcao] = true


func gerar_labirinto() -> void:
	for y in range(altura):
		for x in range(largura):
			passagens[Vector2i(x, y)] = {}

	gerador = Gerador.new(self)
	gerador.estruturar()
	gerador.preencher()


func aplicar_layout() -> void:
	gerador.abrir_extras()
	gerador.dar_voltas()
	gerador.conferir_pilares()


func celula_mais_distante(origem: Vector2i) -> Vector2i:
	var visitadas := {origem: true}
	var fila: Array[Vector2i] = [origem]
	var ultima := origem

	while not fila.is_empty():
		ultima = fila.pop_front()
		for direcao in passagens[ultima]:
			var vizinha: Vector2i = ultima + direcao
			if not visitadas.has(vizinha):
				visitadas[vizinha] = true
				fila.append(vizinha)

	return ultima


func posicao_centro(celula: Vector2i) -> Vector3:
	return Vector3(
		(celula.x - (largura - 1) / 2.0) * tamanho_celula,
		0.0,
		(celula.y - (altura - 1) / 2.0) * tamanho_celula
	)


func criar_ambiente() -> void:
	var ambiente: Environment = $WorldEnvironment.environment
	ambiente.background_mode = Environment.BG_COLOR
	ambiente.background_color = Color.BLACK
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = tema["luz"]
	ambiente.ambient_light_energy = 0.2
	# Segura o brilho perto das lâmpadas sem estourar a cor
	ambiente.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	ambiente.tonemap_white = 2.0
	ambiente.fog_enabled = true
	ambiente.fog_light_color = tema["parede"].darkened(0.6)
	ambiente.fog_light_energy = 1.0
	ambiente.fog_density = tema["neblina"]
	ambiente.background_color = ambiente.fog_light_color

func criar_bloco(posicao: Vector3, tamanho: Vector3, material: Material) -> StaticBody3D:
	var bloco := StaticBody3D.new()
	bloco.position = posicao

	var malha := BoxMesh.new()
	malha.size = tamanho
	var visual := MeshInstance3D.new()
	visual.mesh = malha
	visual.material_override = material
	bloco.add_child(visual)

	var forma := BoxShape3D.new()
	forma.size = tamanho
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	bloco.add_child(colisao)

	add_child(bloco)
	return bloco


# Colisão única (sem degraus), mas o visual é dividido em blocos de 2x2 células:
# o renderizador Mobile só aceita 8 luzes por malha
func criar_piso(posicao: Vector3, tamanho: Vector3, material: Material) -> void:
	var piso := criar_bloco(posicao, tamanho, material)
	(piso.get_child(0) as MeshInstance3D).visible = false

	for y in range(0, altura, 2):
		for x in range(0, largura, 2):
			var celulas := Vector2(mini(2, largura - x), mini(2, altura - y))
			var medida := Vector3(celulas.x * tamanho_celula, tamanho.y, celulas.y * tamanho_celula)
			if not malhas_piso.has(medida):
				var nova := BoxMesh.new()
				nova.size = medida
				malhas_piso[medida] = nova
			var visual := MeshInstance3D.new()
			visual.mesh = malhas_piso[medida]
			visual.material_override = material
			visual.position = Vector3(
				(x + celulas.x / 2.0 - largura / 2.0) * tamanho_celula,
				0.0,
				(y + celulas.y / 2.0 - altura / 2.0) * tamanho_celula
			)
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piso.add_child(visual)


# Desloca os cantos da grade. Paredes vizinhas usam o mesmo canto, então se encontram
func gerar_vertices() -> void:
	for j in range(altura + 1):
		for i in range(largura + 1):
			# Salas e colunas ficam mais retas que os corredores
			var limite := tamanho_celula * distorcao * gerador.folga(Vector2i(i, j))
			var ponto := Vector3(
				(i - largura / 2.0) * tamanho_celula,
				0.0,
				(j - altura / 2.0) * tamanho_celula
			)
			# Nas bordas o canto só desliza ao longo delas
			if i > 0 and i < largura:
				ponto.x += randf_range(-limite, limite)
			if j > 0 and j < altura:
				ponto.z += randf_range(-limite, limite)
			vertices[Vector2i(i, j)] = ponto


func criar_mapa() -> void:
	gerar_vertices()

	var total := Vector3(largura * tamanho_celula, 0.2, altura * tamanho_celula)
	criar_piso(Vector3(0, -0.1, 0), total, materiais["chao"])
	criar_piso(Vector3(0, altura_parede + 0.1, 0), total, materiais["teto"])

	# Bordas externas (fixas)
	for x in range(largura):
		criar_parede(vertices[Vector2i(x, 0)], vertices[Vector2i(x + 1, 0)])
		criar_parede(vertices[Vector2i(x, altura)], vertices[Vector2i(x + 1, altura)])
	for y in range(altura):
		criar_parede(vertices[Vector2i(0, y)], vertices[Vector2i(0, y + 1)])
		criar_parede(vertices[Vector2i(largura, y)], vertices[Vector2i(largura, y + 1)])

	var mancha := QuadMesh.new()
	mancha.size = Vector2(0.55, 0.8)
	mancha.material = Decoracao.material(tema["parede"].darkened(0.45))

	for celula in passagens:
		var abertas: Dictionary = passagens[celula]

		# Paredes internas (móveis)
		for z in 2:
			var direcao := Vector2i(1, 0) if z == 0 else Vector2i(0, 1)
			if dentro(celula + direcao) and not abertas.has(direcao):
				var chave := Vector3i(celula.x, celula.y, z)
				var lados := pontas(chave)
				paredes[chave] = criar_parede(lados[0], lados[1])

	for canto in gerador.pilares:
		var pilar := criar_bloco(
			vertices[canto] + Vector3(0, altura_parede / 2.0, 0),
			Vector3(0.8, altura_parede, 0.8),
			materiais["parede"]
		)
		if randf() < 0.6:
			Decoracao.manchar_pilar(pilar, mancha, altura_parede)


func criar_parede(a: Vector3, b: Vector3) -> StaticBody3D:
	var bloco := criar_bloco(
		Vector3.ZERO, Vector3(1.0, altura_parede, ESPESSURA), materiais["parede"]
	)

	# Pontas arredondadas: filhas da malha, então acompanham a parede
	if malha_ponta == null:
		malha_ponta = CylinderMesh.new()
		malha_ponta.top_radius = ESPESSURA / 2.0
		malha_ponta.bottom_radius = ESPESSURA / 2.0
		malha_ponta.height = altura_parede
		malha_ponta.radial_segments = 10
		malha_ponta.rings = 0
		malha_ponta.cap_top = false
		malha_ponta.cap_bottom = false
	for i in 2:
		var visual := MeshInstance3D.new()
		visual.mesh = malha_ponta
		visual.material_override = materiais["quina"]
		# De longe a quina quase não aparece: poupa dois desenhos por parede
		visual.visibility_range_end = 24.0
		visual.visibility_range_end_margin = 2.0
		bloco.get_child(0).add_child(visual)

	ajustar_parede(bloco, a, b)
	return bloco


# Estica e gira o bloco para ligar dois cantos
func ajustar_parede(bloco: Node3D, a: Vector3, b: Vector3) -> void:
	var direcao := b - a
	var comprimento := direcao.length()

	bloco.position = (a + b) / 2.0 + Vector3(0, altura_parede / 2.0, 0)
	bloco.rotation.y = atan2(-direcao.z, direcao.x)
	# A malha vai de canto a canto; a colisão sobra um pouco para fechar a quina
	var visual := bloco.get_child(0) as MeshInstance3D
	visual.mesh.size = Vector3(comprimento, altura_parede, ESPESSURA)
	(bloco.get_child(1) as CollisionShape3D).shape.size = Vector3(
		comprimento + ESPESSURA, altura_parede, ESPESSURA
	)
	(visual.get_child(0) as Node3D).position.x = -comprimento / 2.0
	(visual.get_child(1) as Node3D).position.x = comprimento / 2.0
	var occluder := bloco.get_node_or_null("Occluder") as OccluderInstance3D
	if occluder == null:
		occluder = OccluderInstance3D.new()
		occluder.name = "Occluder"
		bloco.add_child(occluder)
	var forma := PolygonOccluder3D.new()
	forma.polygon = PackedVector2Array([
		Vector2(-comprimento / 2.0, -altura_parede / 2.0),
		Vector2(comprimento / 2.0, -altura_parede / 2.0),
		Vector2(comprimento / 2.0, altura_parede / 2.0),
		Vector2(-comprimento / 2.0, altura_parede / 2.0),
	])
	occluder.occluder = forma

	# Marcas levadas para uma parede menor não podem sobrar para fora
	var limite := maxf(0.0, direcao.length() / 2.0 - 0.35)
	for i in range(2, bloco.get_child_count()):
		var marca := bloco.get_child(i) as Node3D
		marca.position.x = clampf(marca.position.x, -limite, limite)


# chave: x, y = célula; z = 0 (leste) ou 1 (sul)
func pontas(chave: Vector3i) -> Array:
	var inicial := Vector2i(chave.x + 1, chave.y) if chave.z == 0 else Vector2i(chave.x, chave.y + 1)
	return [vertices[inicial], vertices[Vector2i(chave.x + 1, chave.y + 1)]]


func posicao_parede(chave: Vector3i) -> Vector3:
	var lados := pontas(chave)
	return (lados[0] + lados[1]) / 2.0 + Vector3(0, altura_parede / 2.0, 0)


func posicionar_parede(bloco: Node3D, chave: Vector3i) -> void:
	var lados := pontas(chave)
	ajustar_parede(bloco, lados[0], lados[1])


# Não desenha o que a neblina já esconde
func limitar_visao() -> void:
	var camera: Camera3D = $Player/Camera3D
	camera.far = clampf(3.0 / float(tema["neblina"]), 40.0, 110.0)


# Um único relógio para todas as lâmpadas
func controlar_zumbidos() -> void:
	var relogio := Timer.new()
	relogio.wait_time = 0.5
	relogio.autostart = true
	relogio.timeout.connect(get_tree().call_group.bind("lampadas", "atualizar_zumbido"))
	add_child(relogio)


func criar_luzes() -> void:
	if lampada_scene == null:
		push_error("Arraste Lampada.tscn para 'Lampada Scene' no Inspector.")
		return

	for celula in passagens:
		# Menos luzes dinâmicas reduz fragmentos iluminados e custo no mobile.
		if (celula.x + celula.y) % 3 != 0 or randf() < 0.4:
			continue

		var luz: OmniLight3D = lampada_scene.instantiate()
		luz.position = posicao_centro(celula) + Vector3(0, altura_parede - 0.4, 0)
		luz.light_color = tema["luz"]
		luz.energia = randf_range(1.0, 1.9)
		luz.omni_range = tamanho_celula * 1.3
		luz.shadow_bias = 0.06
		luz.shadow_normal_bias = 1.5
		luz.distance_fade_enabled = true
		# Lâmpadas distantes se apagam aos poucos e não custam nada
		add_child(luz)
		lampadas.append(luz)

	var paineis := Superficies.luminarias(lampadas.size(), tema["luz"], tamanho_celula)
	add_child(paineis)
	for i in lampadas.size():
		var lugar := Vector3(lampadas[i].position.x, altura_parede - 0.02, lampadas[i].position.z)
		paineis.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, lugar))
		lampadas[i].luminarias = paineis.multimesh
		lampadas[i].indice = i
		lampadas[i].atualizar_brilho()
	aplicar_qualidade()


# Chamada também quando a opção muda no meio da fase
func aplicar_qualidade() -> void:
	var perfil: Dictionary = Config.perfil()
	for luz in lampadas:
		luz.distance_fade_begin = perfil["luz_inicio"]
		luz.distance_fade_length = perfil["luz_sumir"]
	get_tree().set_group("moveis_visuais", "visibility_range_end", perfil["objetos"])
	tempo_culling_luzes = 1.0 # refaz a escolha das lâmpadas já
	luzes_na_hora = true


func atualizar_luzes_proximas() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var distancias: Dictionary = {}
	for luz in lampadas:
		distancias[luz] = camera.global_position.distance_to(luz.global_position)
	var ordem := lampadas.duplicate()
	ordem.sort_custom(func(a, b): return distancias[a] < distancias[b])
	var perfil: Dictionary = Config.perfil()
	var limite: float = perfil["luz_inicio"] + perfil["luz_sumir"] # daí em diante já sumiu
	var maximo: int = perfil["lampadas"]
	if ordem.size() > maximo:
		limite = minf(limite, distancias[ordem[maximo]])
	var com_sombra: int = Config.LUZES_COM_SOMBRA[perfil["sombras"]]
	var limite_sombra := 0.0
	if com_sombra > 0:
		limite_sombra = distancias[ordem[com_sombra]] if ordem.size() > com_sombra else limite
	# A última escolhida chega a zero bem quando a próxima toma o lugar dela
	for luz in ordem:
		luz.aproximar(
			clampf((limite - distancias[luz]) / (limite * 0.3), 0.0, 1.0), luzes_na_hora,
			clampf((limite_sombra - distancias[luz]) / maxf(limite_sombra * 0.3, 0.01), 0.0, 1.0)
		)
	luzes_na_hora = false


func posicionar_jogador() -> void:
	var jogador := get_tree().get_first_node_in_group("player") as Node3D
	if jogador == null:
		push_warning("Não encontrei o Player no grupo 'player'.")
		return

	jogador.position = posicao_centro(inicio) + Vector3(0, 1.0, 0)

	var direcao: Vector2i = passagens[inicio].keys().pick_random()
	jogador.rotation.y = atan2(-direcao.x, -direcao.y)


# Células sem o início e a saída, embaralhadas
func celulas_livres() -> Array:
	var livres: Array = passagens.keys()
	livres.erase(inicio)
	livres.erase(saida_celula)
	livres.shuffle()
	return livres


func espalhar(cena: PackedScene, quantidade: int, altura_item: float) -> void:
	var livres := celulas_livres()
	var folga := tamanho_celula * 0.18

	for i in range(mini(quantidade, livres.size())):
		var item: Node3D = cena.instantiate()
		item.position = posicao_centro(livres[i]) + Vector3(
			randf_range(-folga, folga), altura_item, randf_range(-folga, folga)
		)
		add_child(item)


func criar_fusiveis() -> void:
	if fusivel_scene == null:
		push_error("Arraste Fusivel.tscn para 'Fusivel Scene' no Inspector.")
		return
	espalhar(fusivel_scene, quantidade_fusiveis, 0.27) # em pé no chão


func criar_giz() -> void:
	if giz_scene == null:
		push_error("Arraste Giz.tscn para 'Giz Scene' no Inspector.")
		return
	espalhar(giz_scene, maxi(1, roundi(quantidade_giz * mods["giz"])), 0.01)


func celula_da_saida() -> Vector2i:
	return saida_mais_longe(inicio)[0]


# A célula da borda com o caminho mais longo até a origem: [célula, passos]
func saida_mais_longe(origem: Vector2i) -> Array:
	var passos := {origem: 0}
	var fila: Array[Vector2i] = [origem]
	var ultima := origem
	var i := 0

	while i < fila.size():
		var atual := fila[i]
		i += 1
		if atual.x == 0 or atual.y == 0 or atual.x == largura - 1 or atual.y == altura - 1:
			ultima = atual
		for direcao in passagens[atual]:
			if not passos.has(atual + direcao):
				passos[atual + direcao] = passos[atual] + 1
				fila.append(atual + direcao)

	return [ultima, passos[ultima]]


# Porta e painel presos numa parede externa, que nunca muda de lugar
func criar_saida() -> void:
	var c := saida_celula
	var a: Vector3
	var b: Vector3
	if c.y == 0:
		a = vertices[c]
		b = vertices[c + Vector2i(1, 0)]
	elif c.y == altura - 1:
		a = vertices[c + Vector2i(0, 1)]
		b = vertices[c + Vector2i.ONE]
	elif c.x == 0:
		a = vertices[c]
		b = vertices[c + Vector2i(0, 1)]
	else:
		a = vertices[c + Vector2i(1, 0)]
		b = vertices[c + Vector2i.ONE]

	var meio := (a + b) / 2.0
	var normal := (b - a).cross(Vector3.UP).normalized()
	if normal.dot(posicao_centro(c) - meio) < 0.0:
		normal = -normal

	var painel := PainelSaida.new()
	painel.transform = Transform3D(
		Basis.looking_at(-normal),
		meio + normal * (ESPESSURA / 2.0 + 0.07) + Vector3(0, 1.3, 0)
	)
	painel.position += painel.basis.x * PainelSaida.DESLOCA
	add_child(painel)


func concluir_fase(espera: float = 0.0) -> void:
	if terminou:
		return
	terminou = true
	fechar_fase(espera)


# Começa preto com o nome da fase e clareia
func abrir_fase() -> void:
	transicao.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	titulo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	
	var jogador := get_tree().get_first_node_in_group("player")
	jogador.set_physics_process(false)

	registrar_recorde()
	titulo.text = "Fase %d\n%s\n\nFusíveis: %d" % [fase, tema["nome"], quantidade_fusiveis]
	if valvulas_abertas() > 0:
		titulo.text += "\nVálvulas: %d" % valvulas_abertas()
	transicao.modulate.a = 1.0
	transicao.show()

	var tween := create_tween()
	tween.tween_interval(2.2)
	tween.tween_property(transicao, "modulate:a", 0.0, 1.0)
	tween.tween_callback(transicao.hide)
	tween.tween_callback(jogador.set_physics_process.bind(true))


# Escurece e só então carrega a próxima fase
func fechar_fase(espera: float = 0.0) -> void:
	get_tree().get_first_node_in_group("player").set_physics_process(false)
	fase += 1

	titulo.text = ""
	transicao.modulate.a = 0.0
	transicao.show()

	var tween := create_tween()
	tween.tween_interval(espera) # a porta abre antes de escurecer
	tween.tween_property(transicao, "modulate:a", 1.0, 0.8)
	tween.tween_callback(get_tree().reload_current_scene)

func criar_interface() -> void:
	ajustar_margens()
	get_viewport().size_changed.connect(ajustar_margens)
	atualizar_contador()


# Afasta o HUD das bordas e do recorte da câmera no celular
func ajustar_margens() -> void:
	var margem := Config.margens()
	var caixa: Control = $HUD/VBoxContainer
	caixa.offset_left = margem.position.x
	caixa.offset_top = margem.position.y
	caixa.offset_right = -margem.size.x
	caixa.offset_bottom = -margem.size.y


func coletar_fusivel() -> void:
	if terminou:
		return
	$SomFusivel.play()

	fusiveis_coletados += 1
	Estatisticas.fusiveis += 1
	atualizar_contador()


func atualizar_contador() -> void:
	contador.text = "Fase %d | Fusíveis: %d / %d" % [fase, fusiveis_coletados, quantidade_fusiveis]
	var total := get_tree().get_nodes_in_group("valvula").size()
	if total > 0:
		contador.text += " | Válvulas: %d / %d" % [total - valvulas_abertas(), total]


func valvulas_abertas() -> int:
	return get_tree().get_nodes_in_group("valvula").filter(func(v): return not v.fechada).size()


func fechou_valvula() -> void:
	atualizar_contador()
	get_tree().call_group("saida", "atualizar")


# Salva a maior fase alcançada
func registrar_recorde() -> void:
	var config := ConfigFile.new()
	config.load(ARQUIVO_RECORDE) # na primeira vez o arquivo não existe
	var recorde: int = config.get_value("jogo", "fase", 1)

	if fase > recorde:
		config.set_value("jogo", "fase", fase)
		config.save(ARQUIVO_RECORDE)


func recorde_atual() -> int:
	var config := ConfigFile.new()
	config.load(ARQUIVO_RECORDE)
	return config.get_value("jogo", "fase", 1)


# Recomeça a fase em que morreu, com o giz que tinha ao entrar nela
func tentar_fase() -> void:
	preload("res://scripts/inventario.gd").giz = giz_inicial
	Estatisticas.fusiveis -= fusiveis_coletados
	repetir = true
	get_tree().paused = false
	get_tree().reload_current_scene()


func nova_run() -> void:
	fase = 1
	Estatisticas.zerar()
	preload("res://scripts/inventario.gd").giz = 0
	get_tree().paused = false
	get_tree().reload_current_scene()
