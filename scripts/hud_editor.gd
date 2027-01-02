extends CanvasLayer
# Editor do HUD: arraste cada peça, ajuste o tamanho e salve

const Hud := preload("res://scripts/hud.gd")
const ALVO_MINIMO := 56.0 # peças finas ainda precisam ser fáceis de pegar

var hud: Dictionary = Config.hud.duplicate(true) # só vale depois de salvar
var opacidade: float = Config.hud_opacidade
var escolhido: String = "Joystick"
var arrastando: bool = false
var pegada: Vector2 # distância do dedo ao centro da peça
var pausado_ao_abrir: bool = false
var cena: Node

var quadro := Control.new()
var painel := PanelContainer.new()
var texto_tamanho := Label.new()
var texto_opacidade := Label.new()
var barra_tamanho := HSlider.new()
var barra_opacidade := HSlider.new()


func _ready() -> void:
	layer = 30 # acima do menu de pausa
	process_mode = Node.PROCESS_MODE_ALWAYS
	pausado_ao_abrir = get_tree().paused
	cena = get_tree().current_scene

	var fundo := ColorRect.new()
	fundo.color = Color(0.07, 0.08, 0.1)
	add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(quadro)
	quadro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	quadro.draw.connect(desenhar)
	quadro.gui_input.connect(_no_quadro)
	quadro.resized.connect(quadro.queue_redraw)

	criar_painel()
	mostrar_escolhido()


func criar_painel() -> void:
	add_child(painel)
	painel.gui_input.connect(_no_painel)
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 8)
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.add_child(caixa)

	var ajuda := Label.new()
	ajuda.text = "Arraste as peças para mudar de lugar.\nEste painel também pode ser arrastado."
	for rotulo: Label in [ajuda, texto_tamanho, texto_opacidade]:
		rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE

	caixa.add_child(ajuda)
	caixa.add_child(texto_tamanho)
	_barra(caixa, barra_tamanho, Hud.ESCALA_MINIMA, Hud.ESCALA_MAXIMA, mudar_tamanho)
	caixa.add_child(texto_opacidade)
	_barra(caixa, barra_opacidade, 0.4, 2.0, mudar_opacidade)
	barra_opacidade.set_value_no_signal(opacidade)

	_botao(caixa, "Restaurar padrão", restaurar)
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	caixa.add_child(linha)
	_botao(linha, "Cancelar", queue_free)
	_botao(linha, "Salvar", salvar)
	painel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)


func _process(_delta: float) -> void:
	# A pausa fechou ou a cena trocou por baixo: sai junto
	if get_tree().paused != pausado_ao_abrir or get_tree().current_scene != cena:
		queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		queue_free()


func retangulo(nome: String) -> Rect2:
	return Hud.retangulo(nome, hud, quadro.size, Config.margens())


# A peça mais próxima do dedo, entre as que ele alcança
func procurar(ponto: Vector2) -> String:
	var achado := ""
	var menor := INF
	for nome: String in Hud.ITENS:
		var r := retangulo(nome)
		var sobra := (Vector2.ONE * ALVO_MINIMO - r.size).max(Vector2.ZERO) / 2.0
		var distancia := ponto.distance_to(r.get_center())
		if r.grow_individual(sobra.x, sobra.y, sobra.x, sobra.y).has_point(ponto) and distancia < menor:
			menor = distancia
			achado = nome
	return achado


func _no_quadro(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		arrastando = false
		if event.pressed:
			var nome := procurar(event.position)
			if nome != "":
				escolhido = nome
				arrastando = true
				pegada = retangulo(nome).get_center() - event.position
				mostrar_escolhido()
	elif event is InputEventMouseMotion and arrastando:
		mover(event.position + pegada)


func mover(centro: Vector2) -> void:
	guardar(centro, Hud.escala(escolhido, hud))
	# Regrava já limitado à tela
	guardar(retangulo(escolhido).get_center(), Hud.escala(escolhido, hud))
	quadro.queue_redraw()


# O centro é guardado em fração da tela, para servir em qualquer tamanho
func guardar(centro: Vector2, fator: float) -> void:
	var livre := Hud.area(quadro.size, Config.margens())
	hud[escolhido] = {"centro": (centro - livre.position) / livre.size, "escala": fator}


func _no_painel(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		painel.position = (painel.position + event.relative).clamp(
			Vector2.ZERO, (quadro.size - painel.size).max(Vector2.ZERO))


func mudar_tamanho(valor: float) -> void:
	guardar(retangulo(escolhido).get_center(), valor)
	mostrar_escolhido()


func mudar_opacidade(valor: float) -> void:
	opacidade = valor
	mostrar_escolhido()


func mostrar_escolhido() -> void:
	var fator := Hud.escala(escolhido, hud)
	barra_tamanho.set_value_no_signal(fator)
	texto_tamanho.text = "Tamanho de %s: %d%%" % [escolhido, roundi(fator * 100.0)]
	texto_opacidade.text = "Opacidade dos botões: %d%%" % roundi(opacidade * 100.0)
	quadro.queue_redraw()


func restaurar() -> void:
	hud.clear()
	opacidade = 1.0
	barra_opacidade.set_value_no_signal(opacidade)
	mostrar_escolhido()


func salvar() -> void:
	Config.hud = hud
	Config.hud_opacidade = opacidade
	Config.salvar()
	queue_free()


func desenhar() -> void:
	var fonte := quadro.get_theme_default_font()
	for nome: String in Hud.ITENS:
		var r := retangulo(nome)
		var borda := Color(1, 0.85, 0.3) if nome == escolhido else Color(0.45, 0.6, 1.0)
		var cor := Color(1, 1, 1, minf(0.2 * opacidade, 1.0))
		if Hud.ITENS[nome][3]:
			quadro.draw_circle(r.get_center(), r.size.x / 2.0, cor)
			quadro.draw_arc(r.get_center(), r.size.x / 2.0, 0.0, TAU, 48, borda, 3.0)
		else:
			quadro.draw_rect(r, cor)
			quadro.draw_rect(r, borda, false, 3.0)
		var largura := maxf(r.size.x, 120.0)
		var x := clampf(r.get_center().x - largura / 2.0, 0.0, quadro.size.x - largura)
		quadro.draw_string(fonte, Vector2(x, r.get_center().y + 7), nome,
			HORIZONTAL_ALIGNMENT_CENTER, largura, 20)


func _barra(pai: Node, barra: HSlider, minimo: float, maximo: float, acao: Callable) -> void:
	barra.min_value = minimo
	barra.max_value = maximo
	barra.step = 0.05
	barra.custom_minimum_size = Vector2(340, 32)
	barra.value_changed.connect(acao)
	pai.add_child(barra)


func _botao(pai: Node, texto: String, acao: Callable) -> void:
	var botao := Button.new()
	botao.text = texto
	botao.custom_minimum_size = Vector2(166, 48)
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.pressed.connect(acao)
	pai.add_child(botao)
