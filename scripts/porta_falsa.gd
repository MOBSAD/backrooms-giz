extends Node3D

# Sem colisão: atravessar leva para a alucinação
signal atravessada(retorno: Vector3)

const SHADER := preload("res://shaders/portal.gdshader")

static var batente: StandardMaterial3D
static var vao: ShaderMaterial

var retorno: Vector3 # centro da célula ao lado
var fragmentos: Array[MeshInstance3D] = []
var tempo: float = 0.0


func spawn(posicao: Vector3, rotacao_y: float) -> void:
	position = posicao
	rotation.y = rotacao_y


func limpar() -> void:
	queue_free()


func _ready() -> void:
	if batente == null:
		batente = StandardMaterial3D.new()
		batente.albedo_color = Color(0.28, 0.18, 0.1)
		vao = ShaderMaterial.new()
		vao.shader = SHADER

	for x in [-0.7, 0.7]:
		caixa(Vector3(0.14, 2.3, 0.2), Vector3(x, 1.15, 0), batente)
	caixa(Vector3(1.54, 0.14, 0.2), Vector3(0, 2.37, 0), batente)
	caixa(Vector3(1.26, 2.3, 0.04), Vector3(0, 1.15, 0), vao)

	# Lascas roxas que saem da porta
	for i in 6:
		fragmentos.append(caixa(Vector3(0.09, 0.09, 0.09), Vector3.ZERO, vao))


func caixa(tamanho: Vector3, posicao: Vector3, material: Material) -> MeshInstance3D:
	var malha := BoxMesh.new()
	malha.size = tamanho
	malha.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = malha
	visual.position = posicao
	add_child(visual)
	return visual


func _process(delta: float) -> void:
	tempo += delta
	for i in fragmentos.size():
		var a := tempo * 0.8 + TAU * i / fragmentos.size()
		fragmentos[i].position = Vector3(cos(a) * 1.0, 1.2 + sin(a) * 1.0, sin(a * 3.0) * 0.35)
		fragmentos[i].rotate_y(delta * 3.0)

	var jogador := get_tree().get_first_node_in_group("player") as Node3D
	var local := to_local(jogador.global_position)
	if absf(local.x) < 0.65 and absf(local.z) < 0.35:
		atravessada.emit(retorno)
		limpar()
		set_process(false)
