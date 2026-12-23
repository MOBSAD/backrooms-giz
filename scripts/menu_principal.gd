extends Control

const Main := preload("res://scripts/main.gd")
const Estatisticas := preload("res://scripts/estatisticas.gd")
const Inventario := preload("res://scripts/inventario.gd")
const Atualizacao := preload("res://scripts/atualizacao.gd")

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
