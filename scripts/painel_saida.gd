extends Node3D
# Porta de serviço trancada e, ao lado, a caixa onde os fusíveis se encaixam.
# A origem fica na caixa, que é onde se interage; +Z aponta para dentro do mapa.

const Cenario := preload("res://scripts/cenario.gd")
const Sons := preload("res://scripts/sons_colisao.gd")
const FUSIVEL := preload("res://modelos/fusivel.res")

const PORTA_X := -1.12 # centro da porta, a partir da caixa
const DESLOCA := 0.78 # centraliza o conjunto na parede
const CHAO := -1.3
const FOLHA := Vector2(0.56, 2.0)
const AMARELO := Color(0.9, 0.68, 0.12)
const ACO := Color(0.5, 0.53, 0.52)
const ACO_ESCURO := Color(0.24, 0.26, 0.26)
const TRANCADA := Color(0.95, 0.12, 0.06)
const LIBERADA := Color(0.15, 1.0, 0.4)
const TEMPO_PORTA := 0.9

static var malha_fixa: ArrayMesh
static var malha_folha: ArrayMesh

var luzes := StandardMaterial3D.new()
var letreiro := Label3D.new()
var encaixados := MultiMesh.new()
var folhas: Array[MeshInstance3D] = []
var som := AudioStreamPlayer3D.new()
var colocados: int = 0

@onready var main = get_parent()


func _ready() -> void:
	add_to_group("interagivel")
	add_to_group("saida")
	luzes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if malha_fixa == null:
		criar_malhas()

	var fixa := MeshInstance3D.new()
	fixa.mesh = malha_fixa
	add_child(fixa)
	for lado in [-1.0, 1.0]:
		var folha := MeshInstance3D.new()
		folha.mesh = malha_folha
		folha.position = Vector3(PORTA_X + lado * FOLHA.x, CHAO + 0.04, 0.05)
		folha.rotation.y = 0.0 if lado < 0.0 else PI
		add_child(folha)
		folhas.append(folha)

	# O clarão do outro lado, que só aparece quando as folhas abrem
	var branco := StandardMaterial3D.new()
	branco.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	branco.albedo_color = Color(0.93, 1.0, 0.92)
	brilho(Vector3(FOLHA.x * 2.0, FOLHA.y, 0.01), Vector3(PORTA_X, CHAO + FOLHA.y / 2.0, -0.02), branco)
	# Luz acima da porta e luz de estado da caixa, na mesma cor
	brilho(Vector3(0.5, 0.06, 0.05), Vector3(PORTA_X, CHAO + FOLHA.y + 0.1, 0.16), luzes)
	brilho(Vector3(0.36, 0.035, 0.03), Vector3(0, 0.36, 0.1), luzes)

	encaixados.transform_format = MultiMesh.TRANSFORM_3D
	encaixados.mesh = FUSIVEL
	encaixados.instance_count = main.quantidade_fusiveis
	encaixados.visible_instance_count = 0
	for i in encaixados.instance_count:
		encaixados.set_instance_transform(i, Transform3D(
			Basis(Vector3.BACK, PI / 2.0).scaled(Vector3.ONE * 0.4), encaixe(i)
		))
	var grupo := MultiMeshInstance3D.new()
	grupo.multimesh = encaixados
	add_child(grupo)

	var placa := Label3D.new()
	placa.text = "SAÍDA"
	placa.font_size = 64
	placa.pixel_size = 0.0024
	placa.outline_size = 0
	placa.modulate = Color(0.95, 0.93, 0.8)
	placa.position = Vector3(PORTA_X, CHAO + FOLHA.y + 0.29, 0.125)
	add_child(placa)
	letreiro.font_size = 40
	letreiro.pixel_size = 0.0024
	letreiro.outline_size = 0
	letreiro.position = Vector3(0, 0.45, 0.085)
	add_child(letreiro)

	som.stream = Sons.som("metal")
	som.pitch_scale = 0.4
	som.position.x = PORTA_X
	add_child(som)
	atualizar()


# Duas fileiras de cinco
static func encaixe(i: int) -> Vector3:
	return Vector3((i % 5 - 2) * 0.1, 0.17 - (i / 5) * 0.3, 0.1)


func brilho(tamanho: Vector3, posicao: Vector3, material: Material) -> void:
	var malha := BoxMesh.new()
	malha.size = tamanho
	malha.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = malha
	visual.position = posicao
	add_child(visual)


static func criar_malhas() -> void:
	var o := Node3D.new()
	# Batente, com a placa em cima
	for lado in [-1.0, 1.0]:
		Cenario._cx(o, Vector3(0.14, FOLHA.y + 0.18, 0.26), Vector3(PORTA_X + lado * (FOLHA.x + 0.07), CHAO + FOLHA.y / 2.0 + 0.09, 0.05), ACO_ESCURO)
		Cenario._cx(o, Vector3(0.05, FOLHA.y, 0.02), Vector3(PORTA_X + lado * (FOLHA.x + 0.07), CHAO + FOLHA.y / 2.0, 0.185), AMARELO)
	Cenario._cx(o, Vector3(FOLHA.x * 2.0, 0.18, 0.24), Vector3(PORTA_X, CHAO + FOLHA.y + 0.09, 0.04), ACO_ESCURO)
	Cenario._cx(o, Vector3(0.72, 0.2, 0.1), Vector3(PORTA_X, CHAO + FOLHA.y + 0.27, 0.07), Color(0.05, 0.22, 0.13))
	Cenario._cx(o, Vector3(FOLHA.x * 2.0 + 0.28, 0.04, 0.34), Vector3(PORTA_X, CHAO + 0.02, 0.08), AMARELO.darkened(0.3))
	# Caixa de fusíveis: moldura, fundo escuro e os encaixes
	Cenario._cx(o, Vector3(0.62, 0.95, 0.1), Vector3(0, 0.08, 0), ACO)
	Cenario._cx(o, Vector3(0.54, 0.66, 0.02), Vector3(0, 0.01, 0.05), Color(0.05, 0.055, 0.06))
	for x in [-0.29, 0.29]:
		Cenario._cx(o, Vector3(0.04, 0.95, 0.16), Vector3(x, 0.08, 0.04), ACO_ESCURO)
	for y in [-0.38, 0.54]:
		Cenario._cx(o, Vector3(0.62, 0.04, 0.16), Vector3(0, y, 0.04), ACO_ESCURO)
	for i in 10:
		for y in [-0.095, 0.095]:
			Cenario._cx(o, Vector3(0.055, 0.03, 0.05), encaixe(i) + Vector3(0, y, -0.03), Color(0.5, 0.36, 0.16))
	# Porta da caixa, aberta para o lado, e o conduíte até a porta
	var tampa := Cenario._cx(o, Vector3(0.03, 0.9, 0.5), Vector3(0.36, 0.08, 0.28), ACO)
	tampa.rotation.y = 0.35
	Cenario._cil(o, 0.025, 0.5, Vector3(-0.1, 0.8, 0.03), ACO_ESCURO)
	Cenario._cil(o, 0.025, 0.4, Vector3(-0.29, 1.04, 0.03), ACO_ESCURO).rotation.z = PI / 2.0
	malha_fixa = Cenario._fundir(o)
	o.free()

	# Folha: origem na borda de fora, para encolher para dentro do batente
	o = Node3D.new()
	var l := FOLHA.x
	Cenario._cx(o, Vector3(l, FOLHA.y - 0.04, 0.06), Vector3(l / 2.0, FOLHA.y / 2.0 - 0.02, 0), ACO)
	for frente in [-1.0, 1.0]: # as duas faces: a outra folha é esta girada
		for y in [0.5, 1.45]:
			Cenario._cx(o, Vector3(l - 0.14, 0.72, 0.02), Vector3(l / 2.0, y, frente * 0.035), ACO.darkened(0.25))
		for i in 4:
			var faixa := Cenario._cx(o, Vector3(0.05, 0.17, 0.02), Vector3(0.09 + i * 0.125, 0.97, frente * 0.036), AMARELO)
			faixa.rotation.z = -0.6
		Cenario._cx(o, Vector3(0.03, 0.34, 0.06), Vector3(l - 0.07, 1.18, frente * 0.05), ACO_ESCURO)
	Cenario._cx(o, Vector3(0.02, FOLHA.y - 0.04, 0.08), Vector3(l - 0.01, FOLHA.y / 2.0 - 0.02, 0), ACO_ESCURO)
	malha_folha = Cenario._fundir(o)
	o.free()


func completo() -> bool:
	return colocados >= main.quantidade_fusiveis


func atualizar() -> void:
	letreiro.text = "%d/%d" % [colocados, main.quantidade_fusiveis]
	encaixados.visible_instance_count = mini(colocados, encaixados.instance_count)
	luzes.albedo_color = LIBERADA if completo() and main.valvulas_abertas() == 0 else TRANCADA


func texto(inventario: Node) -> String:
	if completo():
		var abertas: int = main.valvulas_abertas()
		return "saída alagada (válvulas abertas: %d)" % abertas if abertas > 0 else "abrir a saída"
	if inventario.fusiveis == 0:
		return "painel da saída (sem fusíveis)"
	if inventario.mao != inventario.FUSIVEL:
		return "painel da saída (segure o fusível na mão)"
	return "colocar fusíveis"


func tempo() -> float:
	if completo():
		return -1.0 if main.valvulas_abertas() > 0 else 0.6
	var inventario: Node = main.get_node("Player/Inventario")
	if inventario.fusiveis == 0 or inventario.mao != inventario.FUSIVEL:
		return -1.0
	return 3.0


func interagir(inventario: Node) -> void:
	if not completo():
		colocados += inventario.entregar_fusiveis()
		main.get_node("SomFusivel").play()
		atualizar()
		if not completo() or main.valvulas_abertas() > 0:
			return
	abrir()


func abrir() -> void:
	if main.terminou:
		return
	som.play()
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	for folha in folhas:
		tween.tween_property(folha, "scale:x", 0.06, TEMPO_PORTA)
	main.concluir_fase(TEMPO_PORTA)
