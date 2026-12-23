extends Node3D

# O "outro mundo": distorção, cores, formas flutuando. Depois de um tempo, devolve o jogador.

const DURACAO := 15.0
const SHADER := preload("res://shaders/alucinacao.gdshader")

var ativa: bool = false
var tempo: float = 0.0
var volta: Vector3
var formas: Array[MeshInstance3D] = []
var original: Dictionary = {}
var tela := ColorRect.new()
var efeito := ShaderMaterial.new()

@onready var main = get_parent().get_parent()
@onready var player: CharacterBody3D = main.get_node("Player")
@onready var ambiente: Environment = main.get_node("WorldEnvironment").environment


func _ready() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 0 # distorce o 3D, não o HUD
	add_child(camada)
	efeito.shader = SHADER
	tela.material = efeito
	tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(tela)
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tela.hide()


# "retorno" é o centro de uma célula, onde nunca há parede
func entrar(retorno: Vector3) -> void:
	if ativa:
		return
	ativa = true
	volta = retorno
	# A troca de lugar acontece com os olhos fechados
	_de_olhos_fechados(_transportar)


# Espera outra piscada terminar, senão o callback se perderia
func _de_olhos_fechados(acao: Callable) -> void:
	while main.piscada.ocupado:
		await get_tree().process_frame
	main.piscada.piscar(0.3, acao)


func _transportar() -> void:
	for chave in ["fog_light_color", "fog_density", "ambient_light_color"]:
		original[chave] = ambiente.get(chave)
	ambiente.fog_light_color = Color(0.25, 0.02, 0.35)
	ambiente.fog_density = 0.12
	ambiente.ambient_light_color = Color(0.8, 0.2, 1.0)

	var destino: Vector2i = main.celulas_livres().front()
	player.global_position = main.posicao_centro(destino) + Vector3(0, 1.0, 0)
	criar_formas()
	tempo = DURACAO
	tela.show()
	main.mensagem.text = "Isso não é real."


func criar_formas() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.9, 0.3, 1.0)
	for i in 14:
		var malha = [TorusMesh.new(), PrismMesh.new(), BoxMesh.new()][i % 3]
		if malha is TorusMesh:
			malha.inner_radius = 0.15
			malha.outer_radius = 0.25
			malha.rings = 12
			malha.ring_segments = 6
		else:
			malha.set("size", Vector3.ONE * 0.25)
		malha.material = material
		var forma := MeshInstance3D.new()
		forma.mesh = malha
		add_child(forma)
		formas.append(forma)


func _process(delta: float) -> void:
	if tempo <= 0.0:
		return
	tempo -= delta
	efeito.set_shader_parameter("forca", clampf(minf(tempo, DURACAO - tempo), 0.0, 1.0))

	var agora := (DURACAO - tempo) * 0.6
	for i in formas.size():
		var angulo := agora + TAU * i / formas.size()
		var raio := 1.8 + sin(agora * 2.0 + i) * 0.7
		formas[i].global_position = player.global_position + Vector3(
			cos(angulo) * raio, 0.3 + sin(agora * 3.0 + i) * 0.6, sin(angulo) * raio
		)
		formas[i].rotate_x(delta * 2.0)
		formas[i].rotate_y(delta * 1.5)

	if tempo <= 0.0:
		_de_olhos_fechados(_voltar)


func _voltar() -> void:
	for chave in original:
		ambiente.set(chave, original[chave])
	for forma in formas:
		forma.queue_free()
	formas.clear()
	tela.hide()
	player.global_position = volta + Vector3(0, 1.0, 0)
	main.mensagem.text = ""
	ativa = false
