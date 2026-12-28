extends Node3D

const CameraFalsa := preload("res://scripts/camera_falsa.gd")
const PortaFalsa := preload("res://scripts/porta_falsa.gd")
const LuzesEmergencia := preload("res://scripts/luzes_emergencia.gd")

const MAX_CAMERAS := 3
const CHANCE_PORTA := 0.35 # por mudança, quando não há porta no mapa

var porta: PortaFalsa
var chave_porta: Vector3i
var luzes: LuzesEmergencia
var relogio := Timer.new()

@onready var main = get_parent()
@onready var mudanca = main.get_node("Mudança")


func _ready() -> void:
	luzes = LuzesEmergencia.new()
	add_child(luzes)
	criar_cameras()
	mudanca.labirinto_mudou.connect(_ao_mudar)
	mudanca.apagao_comecou.connect(_ao_apagar)

	relogio.one_shot = true
	relogio.timeout.connect(_luz_aleatoria)
	add_child(relogio)
	relogio.start(randf_range(15.0, 30.0))


func criar_cameras() -> void:
	var longe: Array = main.paredes.values().filter(
		func(p): return p.position.distance_to(main.posicao_centro(main.inicio)) > main.tamanho_celula * 2.0
	)
	longe.shuffle()

	for parede in longe.slice(0, MAX_CAMERAS):
		var normal: Vector3 = parede.global_basis.z * [-1.0, 1.0].pick_random()
		var posicao: Vector3 = parede.global_position + normal * (main.ESPESSURA / 2.0)
		posicao.y = minf(main.altura_parede - 0.4, 2.4)

		var camera := CameraFalsa.new()
		add_child(camera)
		camera.spawn(posicao, normal)
		camera.reparent(parede) # vai junto se a parede mudar de lugar


func _ao_mudar(_abertas: Array) -> void:
	# O portal usado permanece apagado até a parede ser recomposta.
	if is_instance_valid(porta):
		if not main.paredes.has(chave_porta):
			return
		porta.limpar()
		porta = null

	if randf() > CHANCE_PORTA:
		return

	# Passagem perto do jogador, mas fora da vista dele
	var camera := get_viewport().get_camera_3d()
	var perto: Array = mudanca.passagens_abertas().filter(
		func(c): return (
			camera.global_position.distance_to(main.posicao_parede(c)) < main.tamanho_celula * 3.0
			and not mudanca.visivel(camera, c)
		)
	)
	if perto.is_empty():
		return

	chave_porta = perto.pick_random()
	var lados: Array = main.pontas(chave_porta)
	var direcao: Vector3 = lados[1] - lados[0]
	var origem: Vector3 = main.posicao_centro(Vector2i(chave_porta.x, chave_porta.y))
	var destinos: Array = main.celulas_livres().filter(func(c):
		return c != Vector2i(chave_porta.x, chave_porta.y) and main.posicao_centro(c).distance_to(origem) > main.tamanho_celula * 2.0
	)
	if destinos.is_empty():
		destinos = main.celulas_livres().filter(func(c): return c != Vector2i(chave_porta.x, chave_porta.y))
	if destinos.is_empty():
		return
	var destino: Vector2i = destinos.pick_random()
	porta = PortaFalsa.new()
	porta.destino = main.posicao_centro(destino) + Vector3.UP
	porta.spawn((lados[0] + lados[1]) / 2.0, atan2(-direcao.z, direcao.x))
	add_child(porta)


func _ao_apagar() -> void:
	luzes.limpar()
	for i in LuzesEmergencia.MAXIMO:
		_acender_perto(mudanca.duracao_apagao)


func _luz_aleatoria() -> void:
	_acender_perto(6.0)
	relogio.start(randf_range(15.0, 30.0))


# Só em cruzamentos (3 ou mais saídas) perto do jogador
func _acender_perto(duracao: float) -> void:
	var jogador := get_tree().get_first_node_in_group("player") as Node3D
	var cruzamentos: Array = main.passagens.keys().filter(
		func(c): return main.passagens[c].size() >= 3 and main.posicao_centro(c).distance_to(jogador.position) < main.tamanho_celula * 3.0
	)
	if cruzamentos.is_empty():
		return
	var teto := Vector3(0, main.altura_parede, 0)
	luzes.spawn(main.posicao_centro(cruzamentos.pick_random()) + teto, Vector3.DOWN, duracao)
