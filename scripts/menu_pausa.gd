extends CanvasLayer

const Hud := preload("res://scripts/hud.gd")

var sensi_base: float
var fundo: ColorRect
var botao_toque: Label
var caixa_opcoes: Control
var botao_encerrar: Button
var confirmando: bool = false
var botao_menu: Button
var botao_tentar: Button
var morrendo: bool = false # cena de morte: sem pausa
var confirmando_menu: bool = false
var caixa_fim: VBoxContainer
var texto_fim: Label
var tem_toque: bool = DisplayServer.is_touchscreen_available()

@onready var player: CharacterBody3D = $"../Player"
@onready var controles: Control = get_node_or_null("../ControlesMobile")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # funciona com o jogo pausado
	layer = 10
	get_tree().quit_on_go_back = false # o "voltar" do Android abre o menu

	sensi_base = player.sensibilidade_mouse
	criar_interface()
	aplicar_sensibilidade()


func criar_interface() -> void:
	botao_toque = Label.new()
	botao_toque.text = "II"
	botao_toque.add_theme_font_size_override("font_size", 56)
	botao_toque.add_theme_color_override("font_outline_color", Color.BLACK)
	botao_toque.add_theme_constant_override("outline_size", 10)
	botao_toque.visible = tem_toque
	add_child(botao_toque)

	fundo = ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.75)
	fundo.visible = false
	add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro := CenterContainer.new()
	fundo.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Duas colunas, para tudo caber em telas baixas
	var colunas := HBoxContainer.new()
	colunas.add_theme_constant_override("separation", 64)
	centro.add_child(colunas)

	var opcoes := VBoxContainer.new()
	opcoes.add_theme_constant_override("separation", 8)
	colunas.add_child(opcoes)
	Config.criar_opcoes(opcoes, aplicar_sensibilidade)

	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 12)
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	colunas.add_child(caixa)

	criar_botao(caixa, "Continuar", alternar)
	botao_encerrar = criar_botao(caixa, "Encerrar run", encerrar_run)
	botao_menu = criar_botao(caixa, "Menu principal", pedir_menu)
	criar_botao(caixa, "Sair", get_tree().quit)
	var versao := Label.new()
	versao.text = "v%s" % ProjectSettings.get_setting("application/config/version")
	versao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(versao)

	caixa_opcoes = colunas
	caixa_fim = VBoxContainer.new()
	caixa_fim.add_theme_constant_override("separation", 20)
	caixa_fim.visible = false
	centro.add_child(caixa_fim)
	texto_fim = Label.new()
	texto_fim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa_fim.add_child(texto_fim)
	botao_tentar = criar_botao(caixa_fim, "Tentar esta fase", func(): get_parent().tentar_fase())
	botao_tentar.hide()
	criar_botao(caixa_fim, "Nova run", func(): get_parent().nova_run())
	criar_botao(caixa_fim, "Menu principal", ir_ao_menu)
	criar_botao(caixa_fim, "Sair", get_tree().quit)


func encerrar_run() -> void:
	# O primeiro toque só pede confirmação
	if not confirmando:
		confirmando = true
		botao_encerrar.text = "Toque de novo para encerrar"
		return
	var main := get_parent()
	texto_fim.text = main.Estatisticas.resumo(main.fase, main.recorde_atual())
	caixa_opcoes.hide()
	caixa_fim.show()


# Tela de fim quando a criatura pega o jogador
func fim_de_run(motivo: String) -> void:
	if not get_tree().paused:
		alternar()
	botao_tentar.show()
	var main := get_parent()
	texto_fim.text = motivo + "\n\n" + main.Estatisticas.resumo(main.fase, main.recorde_atual())
	caixa_opcoes.hide()
	caixa_fim.show()


func criar_botao(pai: Node, texto: String, acao: Callable) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.custom_minimum_size = Vector2(320, 60)
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao


func aplicar_sensibilidade() -> void:
	player.sensibilidade_mouse = sensi_base * Config.sensibilidade


# Na pausa, sair da run pede um segundo toque
func pedir_menu() -> void:
	if not confirmando_menu:
		confirmando_menu = true
		botao_menu.text = "Toque de novo para sair"
		return
	ir_ao_menu()


func ir_ao_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://cenas/menu.tscn")


func area_pausa() -> Rect2:
	var margem: Rect2 = controles.margem if controles else Rect2()
	return Hud.retangulo("Pausa", Config.hud, get_viewport().get_visible_rect().size, margem)


func _process(_delta: float) -> void:
	var fator := Hud.escala("Pausa", Config.hud)
	botao_toque.scale = Vector2.ONE * fator
	botao_toque.position = area_pausa().position + Vector2(45, 15) * fator

func _input(event: InputEvent) -> void:
	var tocou_pausa: bool = (
		tem_toque and not get_tree().paused
		and event is InputEventScreenTouch and event.pressed
		and area_pausa().has_point(event.position)
	)
	if event.is_action_pressed("ui_cancel") or tocou_pausa:
		get_viewport().set_input_as_handled()
		alternar()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		alternar()


func alternar() -> void:
	if caixa_fim.visible or morrendo:
		return
	var pausar := not get_tree().paused
	get_tree().paused = pausar
	fundo.visible = pausar
	botao_toque.visible = tem_toque and not pausar
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pausar else Input.MOUSE_MODE_CAPTURED

	if tem_toque:
		# Botões e slider precisam do toque emulando mouse
		Input.set_deferred("emulate_mouse_from_touch", pausar)
		if controles:
			soltar_controles()
			controles.visible = not pausar

	# Fechar o menu cancela a confirmação
	confirmando = false
	botao_encerrar.text = "Encerrar run"
	confirmando_menu = false
	botao_menu.text = "Menu principal"


# Evita que o joystick ou a corrida fiquem presos
func soltar_controles() -> void:
	for dedo in controles.botoes.keys():
		controles.soltar(dedo)
	controles.soltar(controles.dedo_mover)
	controles.soltar(controles.dedo_olhar)
	controles.queue_redraw()
