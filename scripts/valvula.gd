extends Node3D
# Válvula de um cano vazando, no esgoto. Segure o volante e gire: D fecha, A abre.
# A origem fica no cano, na altura do volante; +Z aponta para o jogador.

const Cenario := preload("res://scripts/cenario.gd")
const SonsPassos := preload("res://scripts/sons_passos.gd")
const Ambiencia := preload("res://scripts/ambiencia.gd")

const ALTURA := 1.2
const TOTAL := TAU * 3.0 # quanto girar até fechar
const RAPIDEZ := 4.7 # radianos por segundo: uns 4 s segurando D
const ALCANCE := 2.8
const PARA_A_PAREDE := 0.28 # o cano é mais fino que o armário
const VOLANTE := Vector3(0, 0, 0.4)

static var malhas_cano: Dictionary = {} # por altura de teto
static var malha_volante: ArrayMesh

var giro: float = 0.0
var fechada: bool = false
var volante := MeshInstance3D.new()
var luz := StandardMaterial3D.new()
var agua := CPUParticles3D.new()
var chiado := AudioStreamPlayer3D.new()
var rangido := AudioStreamPlayer3D.new()
var falta_ranger: float = 0.0

@onready var main = get_parent()
@onready var player: CharacterBody3D = main.get_node("Player")


# Encostadas em paredes, longe umas das outras e dos armários
static func espalhar(cena: Node3D) -> void:
	var Esconderijo := preload("res://scripts/esconderijo.gd")
	var total := clampi(2 + cena.fase / 5, 2, 4)
	var usadas: Array[Vector2i] = []
	for separacao in [5, 3, 1]:
		for celula in cena.celulas_livres():
			if usadas.size() >= total:
				break
			if celula in cena.celulas_com_armario or Esconderijo._distancia(celula, cena.inicio) < 2:
				continue
			if usadas.any(func(outra): return Esconderijo._distancia(celula, outra) < separacao):
				continue
			var lugar: Array = Esconderijo._lugar(cena, celula)
			if lugar.is_empty():
				continue
			usadas.append(celula)
			var valvula = new()
			valvula.transform = Transform3D(
				Basis.looking_at(-lugar[1]), lugar[0] - lugar[1] * PARA_A_PAREDE + Vector3.UP * ALTURA
			)
			cena.add_child(valvula)
	cena.celulas_com_armario.append_array(usadas) # o cenário não põe móveis nelas


func _ready() -> void:
	add_to_group("interagivel")
	add_to_group("valvula")
	var teto: float = main.altura_parede
	if not malhas_cano.has(teto):
		malhas_cano.clear() # só a da fase atual
		malhas_cano[teto] = criar_cano(teto)
	if malha_volante == null:
		malha_volante = criar_volante()
	var cano := MeshInstance3D.new()
	cano.mesh = malhas_cano[teto]
	add_child(cano)
	volante.mesh = malha_volante
	volante.position = VOLANTE
	add_child(volante)
	for visual in [cano, volante]:
		Cenario._limitar_distancia(visual)

	luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luz.albedo_color = Color(1.0, 0.18, 0.08)
	var malha_luz := SphereMesh.new()
	malha_luz.radius = 0.035
	malha_luz.height = 0.07
	malha_luz.radial_segments = 8
	malha_luz.rings = 4
	malha_luz.material = luz
	var lampada := MeshInstance3D.new()
	lampada.mesh = malha_luz
	lampada.position = Vector3(0, 0.42, 0.17)
	add_child(lampada)

	var bloco := StaticBody3D.new()
	bloco.collision_layer = Cenario.CAMADA
	bloco.collision_mask = 0
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(0.4, 2.0, 0.4)
	var forma := CollisionShape3D.new()
	forma.shape = caixa
	forma.position.y = 1.0 - ALTURA
	bloco.add_child(forma)
	add_child(bloco)
	criar_vazamento()

	rangido.stream = preload("res://scripts/sons_colisao.gd").som("metal")
	rangido.volume_db = -14.0
	rangido.max_distance = 14.0
	add_child(rangido)
	chiado.volume_db = -4.0
	chiado.unit_size = 3.0
	chiado.max_distance = 16.0
	chiado.bus = SonsPassos.ECO
	add_child(chiado)


static func criar_cano(teto: float) -> ArrayMesh:
	var o := Node3D.new()
	var ferro := Cenario.FERRUGEM
	var base := -ALTURA
	Cenario._cil(o, 0.13, teto, Vector3(0, base + teto / 2.0, 0), ferro)
	Cenario._cil(o, 0.2, 0.07, Vector3(0, base + 0.035, 0), ferro.darkened(0.4))
	for y in [-0.34, 0.27]: # flanges com parafusos
		Cenario._cil(o, 0.2, 0.07, Vector3(0, y, 0), Cenario.METAL)
		for i in 6:
			var a := TAU * i / 6.0
			Cenario._cil(o, 0.022, 0.12, Vector3(cos(a) * 0.165, y, sin(a) * 0.165), Cenario.ESCURO)
	Cenario._cil(o, 0.175, 0.34, Vector3(0, 0, 0), Cenario.METAL.darkened(0.25))
	Cenario._cil(o, 0.085, 0.18, Vector3(0, 0, 0.2), Cenario.METAL).rotation.x = PI / 2.0
	Cenario._cil(o, 0.03, 0.2, Vector3(0, 0, 0.32), Cenario.ESCURO).rotation.x = PI / 2.0
	Cenario._cx(o, Vector3(0.1, 0.1, 0.06), Vector3(0, 0.42, 0.14), Cenario.ESCURO)
	var malha := Cenario._fundir(o)
	o.free()
	return malha


static func criar_volante() -> ArrayMesh:
	var o := Node3D.new()
	var tinta := Color(0.62, 0.1, 0.06)
	var aro := TorusMesh.new()
	aro.inner_radius = 0.2
	aro.outer_radius = 0.25
	aro.rings = 20
	aro.ring_segments = 8
	Cenario._peca(o, aro, Vector3.ZERO, tinta).rotation.x = PI / 2.0
	for i in 3:
		var raio := Cenario._cx(o, Vector3(0.43, 0.035, 0.025), Vector3.ZERO, tinta.darkened(0.15))
		raio.rotation.z = PI * i / 3.0
	Cenario._cil(o, 0.055, 0.07, Vector3.ZERO, Cenario.METAL).rotation.x = PI / 2.0
	# Uma marca clara no aro deixa ver o giro
	Cenario._cx(o, Vector3(0.07, 0.07, 0.065), Vector3(0, 0.225, 0), Color(0.85, 0.8, 0.6))
	var malha := Cenario._fundir(o)
	o.free()
	return malha


# Jato saindo da junta de baixo, para o lado
func criar_vazamento() -> void:
	var gota := BoxMesh.new()
	gota.size = Vector3(0.018, 0.1, 0.018)
	var cor := StandardMaterial3D.new()
	cor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cor.albedo_color = Color(0.36, 0.45, 0.38)
	gota.material = cor
	agua.mesh = gota
	agua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	agua.amount = 22
	agua.lifetime = 0.55
	agua.position = Vector3(0.14, -0.3, 0.1)
	agua.direction = Vector3(0.8, 0.5, 0.6)
	agua.spread = 14.0
	agua.initial_velocity_min = 1.3
	agua.initial_velocity_max = 2.1
	agua.gravity = Vector3(0, -7.0, 0)
	agua.particle_flag_align_y = true
	agua.visibility_range_end = 14.0
	add_child(agua)


# ---------- uso ----------

func texto(_inventario: Node) -> String:
	if fechada:
		return "válvula fechada"
	if player.valvula != self:
		return "segurar a válvula"
	var quanto := roundi(giro / TOTAL * 100.0)
	if main.interacao.toque:
		return "mova o analógico para a direita para fechar: %d%%" % quanto
	return "D fecha   A abre   F solta   %d%%" % quanto


func tempo() -> float:
	return -1.0 if fechada else 0.0


func interagir(_inventario: Node) -> void:
	player.valvula = null if player.valvula == self else self


func soltar() -> void:
	if player.valvula == self:
		player.valvula = null


func _physics_process(delta: float) -> void:
	tocar_chiado()
	if player.valvula != self:
		return
	# Andar para trás ou para a frente solta: dá para fugir na hora
	var andar := Input.get_axis("mover_cima", "mover_baixo")
	var longe := player.global_position.distance_to(global_position) > ALCANCE
	if main.terminou or player.esconderijo or longe or absf(andar) > 0.7:
		soltar()
		return
	girar(Input.get_axis("mover_esquerda", "mover_direita") * RAPIDEZ * delta)


func girar(quanto: float) -> void:
	var antes := giro
	giro = clampf(giro + quanto, 0.0, TOTAL)
	volante.rotation.z = -giro # sentido horário para quem olha
	falta_ranger -= absf(giro - antes)
	if falta_ranger <= 0.0 and giro != antes:
		falta_ranger = 2.0
		rangido.pitch_scale = randf_range(0.5, 0.65) + 0.25 * giro / TOTAL
		rangido.play()
	var resto := 1.0 - giro / TOTAL
	agua.speed_scale = 0.6 + 0.4 * resto
	agua.scale_amount_max = 0.3 + 0.7 * resto
	agua.scale_amount_min = agua.scale_amount_max * 0.7
	chiado.volume_db = -4.0 - 14.0 * (1.0 - resto)
	if giro >= TOTAL:
		fechar()


func fechar() -> void:
	fechada = true
	soltar()
	agua.emitting = false
	chiado.stop()
	luz.albedo_color = Color(0.15, 1.0, 0.4)
	main.fechou_valvula()


# O som de água é gerado em segundo plano; começa quando ficar pronto
func tocar_chiado() -> void:
	if fechada or chiado.playing:
		return
	var sons := SonsPassos.pegar("fundo_agua", Ambiencia.gerar_fundo.bind("agua"))
	if not sons.is_empty():
		chiado.stream = sons[0]
		chiado.pitch_scale = 1.35
		chiado.play(randf() * 2.0)
