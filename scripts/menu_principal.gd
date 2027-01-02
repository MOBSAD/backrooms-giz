extends Control

const Main := preload("res://scripts/main.gd")
const Estatisticas := preload("res://scripts/estatisticas.gd")
const Inventario := preload("res://scripts/inventario.gd")
const Atualizacao := preload("res://scripts/atualizacao.gd")

const Personagem := preload("res://scripts/personagem.gd")

var boneco: Node3D
var botoes: VBoxContainer
var opcoes: VBoxContainer


func _ready() -> void:
	get_tree().paused = false
	get_tree().quit_on_go_back = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.emulate_mouse_from_touch = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fundo := ColorRect.new()
	fundo.color = Color(0.09, 0.08, 0.03)
	add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	criar_vitrine()

	var centro := CenterContainer.new()
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	botoes = _caixa(centro, "BACKROOMS GIZ")
	_botao(botoes, "Jogar", jogar).grab_focus()
	_botao(botoes, "Configurações", mostrar_opcoes.bind(true))
	_botao(botoes, "Sair", get_tree().quit)
	botoes.add_child(Atualizacao.new())
	var versao := Label.new()
	versao.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	versao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	botoes.add_child(versao)

	opcoes = _caixa(centro, "Configurações")
	Config.criar_opcoes(opcoes)
	_botao(opcoes, "Voltar", mostrar_opcoes.bind(false))
	opcoes.hide()
	preparar()


# Adianta aqui, um por quadro, o que travaria a primeira fase com a criatura.
# Se o jogador sair antes, o que faltar é feito na hora.
func preparar() -> void:
	var sons := preload("res://scripts/criatura_sons.gd")
	var tensao := preload("res://scripts/sons_tensao.gd")
	var passos := preload("res://scripts/sons_passos.gd")
	tree_exiting.connect(passos.largar_fila)
	var tarefas: Array[Callable] = [
		sons.grito, sons.estalos, sons.lamento, sons.risada, sons.batida,
		tensao.batimento, tensao.susto, func():
			var corpo := preload("res://scripts/criatura_corpo.gd").new()
			add_child(corpo)
			corpo.queue_free(),
		passos.adiantar_todos, # em segundo plano
	]
	for tarefa in tarefas:
		if not is_inside_tree(): # já saiu do menu
			return
		await get_tree().process_frame
		tarefa.call()


# O personagem à esquerda dos botões
func criar_vitrine() -> void:
	var quadro := SubViewportContainer.new()
	quadro.name = "Vitrine"
	quadro.stretch = true
	quadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(quadro)
	quadro.anchor_right = 0.34
	quadro.anchor_top = 0.08
	quadro.anchor_bottom = 0.96
	var tela := SubViewport.new()
	tela.own_world_3d = true
	tela.transparent_bg = true
	tela.msaa_3d = Viewport.MSAA_4X
	quadro.add_child(tela)

	boneco = Personagem.new()
	tela.add_child(boneco)
	boneco.item.mesh = preload("res://modelos/giz.res")
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0.82, -2.9)
	camera.rotation.y = PI
	camera.fov = 36.0
	tela.add_child(camera)
	for dados in [[Vector3(-35, 150, 0), 1.3, Color(1.0, 0.92, 0.74)], [Vector3(-10, -60, 0), 0.7, Color(0.7, 0.8, 1.0)]]:
		var luz := DirectionalLight3D.new()
		luz.rotation_degrees = dados[0]
		luz.light_energy = dados[1]
		luz.light_color = dados[2]
		tela.add_child(luz)


# Balança de um lado para o outro, mostrando a mochila e a filmadora
func _process(delta: float) -> void:
	boneco.rotation.y = sin(Time.get_ticks_msec() / 1400.0) * 0.7
	boneco.animar(0.0, 0.0, true, delta)


func _caixa(pai: Node, titulo: String) -> VBoxContainer:
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 16)
	pai.add_child(caixa)
	var rotulo := Label.new()
	rotulo.text = titulo
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.add_theme_font_size_override("font_size", 48)
	rotulo.add_theme_color_override("font_color", Color(0.85, 0.75, 0.35))
	caixa.add_child(rotulo)
	return caixa


func _botao(pai: Node, texto: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.custom_minimum_size = Vector2(320, 60)
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao


func mostrar_opcoes(mostrar: bool) -> void:
	botoes.visible = not mostrar
	get_node("Vitrine").visible = not mostrar # as opções ocupam o espaço
	opcoes.visible = mostrar


func jogar() -> void:
	# Toda partida começa do zero
	Main.fase = 1
	Estatisticas.zerar()
	Inventario.giz = 0
	get_tree().change_scene_to_file("res://cenas/main.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and opcoes.visible:
		mostrar_opcoes(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if opcoes.visible:
			mostrar_opcoes(false)
		else:
			get_tree().quit()
