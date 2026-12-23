extends Node

const ALCANCE := 2.6

var alvo: Node3D
var progresso: float = 0.0
var segurando: bool = false
var aviso := Label.new()
var barra := ProgressBar.new()
var toque: bool = DisplayServer.is_touchscreen_available()

@onready var player: CharacterBody3D = get_parent().get_node("Player")
@onready var inventario: Node = player.get_node("Inventario")
@onready var slot_fusivel: Control = get_parent().get_node("HUD/Itens/SlotFusivel")
@onready var slot_giz: Control = get_parent().get_node("HUD/Itens/SlotGiz")


func _ready() -> void:
	if not InputMap.has_action("interagir"):
		InputMap.add_action("interagir")
		var tecla := InputEventKey.new()
		tecla.physical_keycode = KEY_F
		InputMap.action_add_event("interagir", tecla)
		var clique := InputEventMouseButton.new()
		clique.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("interagir", clique)
	criar_interface()
	carregar_icone(slot_fusivel, "fusivel")
	carregar_icone(slot_giz, "giz")


# Usa a imagem de texturas/imagens, se existir; senão fica o ícone da cena
func carregar_icone(slot: Control, nome: String) -> void:
	for extensao in ["png", "webp", "jpg", "svg"]:
		var caminho := "res://texturas/imagens/%s.%s" % [nome, extensao]
		if ResourceLoader.exists(caminho):
			(slot.get_node("Linha/Icone") as TextureRect).texture = load(caminho)
			return


func criar_interface() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 2
	add_child(camada)

	for controle in [aviso, barra]:
		camada.add_child(controle)
		controle.mouse_filter = Control.MOUSE_FILTER_IGNORE

	for rotulo in [aviso]:
		rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rotulo.add_theme_color_override("font_outline_color", Color.BLACK)
		rotulo.add_theme_constant_override("outline_size", 8)
		rotulo.add_theme_font_size_override("font_size", 24)

	barra.show_percentage = false
	barra.hide()


func _process(delta: float) -> void:
	posicionar()
	var novo := procurar()
	if novo != alvo:
		alvo = novo
		cancelar()

	var livre := toque or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	aviso.text = ""
	if alvo and livre:
		var tecla := "Usar" if toque else "F / clique"
		var verbo := "Segure" if alvo.tempo() > 0.0 else "Aperte"
		aviso.text = "Interagir: %s\n%s %s" % [alvo.texto(inventario), verbo, tecla]
		if Input.is_action_just_pressed("interagir"):
			segurando = true
		if not Input.is_action_pressed("interagir"):
			cancelar()
		if segurando:
			avancar(delta)

	atualizar_slot(slot_fusivel, inventario.fusiveis)
	atualizar_slot(slot_giz, inventario.giz)


# Slot vazio fica apagado
func atualizar_slot(slot: Control, quantidade: int) -> void:
	(slot.get_node("Linha/Qtd") as Label).text = str(quantidade)
	slot.modulate.a = 1.0 if quantidade > 0 else 0.4


func avancar(delta: float) -> void:
	var necessario: float = alvo.tempo()
	# tempo negativo significa "não dá para usar agora"
	if necessario < 0.0:
		return
	progresso += delta
	barra.visible = necessario > 0.0
	barra.value = progresso / maxf(necessario, 0.01) * 100.0
	if progresso >= necessario:
		var usado := alvo
		cancelar()
		usado.interagir(inventario)


func cancelar() -> void:
	segurando = false
	progresso = 0.0
	barra.hide()


func posicionar() -> void:
	var tela := get_viewport().get_visible_rect().size
	aviso.size = Vector2(600, 70)
	aviso.position = Vector2(tela.x / 2.0 - 300, tela.y * 0.6)
	barra.size = Vector2(240, 16)
	barra.position = Vector2(tela.x / 2.0 - 120, tela.y * 0.6 + 80)


# O objeto mais centralizado, perto e sem parede no meio
func procurar() -> Node3D:
	var camera := get_viewport().get_camera_3d()
	var melhor: Node3D = null
	var menor := deg_to_rad(35.0)

	for no in get_tree().get_nodes_in_group("interagivel"):
		if no.is_queued_for_deletion():
			continue
		var ate: Vector3 = no.global_position - camera.global_position
		var angulo := (-camera.global_basis.z).angle_to(ate)
		if ate.length() > ALCANCE or angulo >= menor:
			continue

		var raio := PhysicsRayQueryParameters3D.create(camera.global_position, no.global_position)
		raio.exclude = [player.get_rid()]
		var batida := camera.get_world_3d().direct_space_state.intersect_ray(raio)
		if not batida.is_empty() and camera.global_position.distance_to(batida["position"]) < ate.length() - 0.4:
			continue

		melhor = no
		menor = angulo
	return melhor
