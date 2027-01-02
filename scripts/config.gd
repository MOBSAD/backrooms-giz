extends CanvasLayer
# Autoload "Config": guarda as opções, limita os quadros e mostra o contador de FPS

const ARQUIVO := "user://config.cfg"
# "lampadas": quantas ficam ligadas. "luz_inicio" e "luz_sumir": onde começam a
# sumir e em quantos metros. "objetos": até onde os móveis aparecem.
const PERFIS := [
	{"nome": "Baixa", "escala": 0.6, "lampadas": 6, "luz_inicio": 12.0, "luz_sumir": 7.0,
		"objetos": 26.0, "portal": Vector2i(192, 288), "portal_intervalo": 3},
	{"nome": "Média", "escala": 0.8, "lampadas": 9, "luz_inicio": 15.0, "luz_sumir": 9.0,
		"objetos": 34.0, "portal": Vector2i(288, 432), "portal_intervalo": 2},
	{"nome": "Alta", "escala": 1.0, "lampadas": 12, "luz_inicio": 18.0, "luz_sumir": 10.0,
		"objetos": 40.0, "portal": Vector2i(384, 576), "portal_intervalo": 2},
]
const FPS_MAXIMO := 120
const VERSAO_CONFIG := 3 # aumente quando um padrão antigo precisar ser trocado

var sensibilidade: float = 1.0 # multiplicador, vale para mouse e toque
var limite_fps: int = 120 if OS.has_feature("mobile") else 60 # 0 = ilimitado
var mostrar_fps: bool = true
var vsync: bool = false
var volume: float = 1.0 # volume geral do jogo, de 0 a 1
var escala_3d: float = 0.8 if OS.has_feature("mobile") else 1.0
var qualidade: int = 1 if OS.has_feature("mobile") else 2 # posição em PERFIS
var modo_leve: bool = false # renderizador Compatibility, só no PC
var usar_microfone: bool = true # a criatura ouve você
var sensibilidade_microfone: float = 0.5
var limiar_microfone: float = -1.0 # negativo: ajuste automático
var hud: Dictionary = {} # peças movidas no editor: nome -> centro e escala
var hud_opacidade: float = 1.0
var microfone: Node
var contador: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20

	var config := ConfigFile.new()
	var carregou_config := config.load(ARQUIVO) == OK
	if carregou_config:
		sensibilidade = config.get_value("controles", "sensibilidade", sensibilidade)
		hud = config.get_value("controles", "hud", hud)
		hud_opacidade = config.get_value("controles", "hud_opacidade", hud_opacidade)
		limite_fps = config.get_value("video", "limite_fps", limite_fps)
		mostrar_fps = config.get_value("video", "mostrar_fps", mostrar_fps)
		vsync = config.get_value("video", "vsync", vsync)
		volume = config.get_value("audio", "volume", volume)
		escala_3d = config.get_value("video", "escala_3d", escala_3d)
		qualidade = clampi(config.get_value("video", "qualidade", qualidade), 0, PERFIS.size() - 1)
		modo_leve = config.get_value("video", "modo_leve", modo_leve)
		usar_microfone = config.get_value("audio", "usar_microfone", usar_microfone)
		sensibilidade_microfone = config.get_value("audio", "sensibilidade_microfone", sensibilidade_microfone)
		limiar_microfone = config.get_value("audio", "limiar_microfone", limiar_microfone)
	# Uma vez só: troca os padrões antigos no celular, depois respeita a sua escolha
	var versao: int = config.get_value("video", "versao", 1) if carregou_config else VERSAO_CONFIG
	if versao < 3: # o microfone passou a vir ligado
		usar_microfone = true
	if versao < 2 and OS.has_feature("mobile"):
		if limite_fps == 60:
			limite_fps = 120
		if escala_3d >= 1.0:
			escala_3d = 0.8
	if versao < VERSAO_CONFIG:
		salvar()
	# Adiado: a árvore ainda está sendo montada
	if modo_leve and pode_modo_leve() and not em_modo_leve():
		reiniciar.call_deferred()

	contador = Label.new()
	contador.add_theme_color_override("font_outline_color", Color.BLACK)
	contador.add_theme_constant_override("outline_size", 6)
	contador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(contador)
	contador.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	contador.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	posicionar_contador()
	microfone = preload("res://scripts/microfone.gd").new()
	add_child(microfone)
	get_viewport().size_changed.connect(posicionar_contador)
	aplicar()


func _process(_delta: float) -> void:
	if mostrar_fps:
		contador.text = "%d FPS" % Engine.get_frames_per_second()


func aplicar() -> void:
	# Barramento 0 é o geral; a captura do microfone não é afetada
	AudioServer.set_bus_mute(0, volume <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	Engine.max_fps = limite_fps
	# Só o 3D diminui; o HUD continua nítido
	get_tree().root.scaling_3d_scale = escala_3d
	contador.visible = mostrar_fps
	# Desligado, o limite vale mesmo acima da taxa do monitor
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)


func perfil() -> Dictionary:
	return PERFIS[qualidade]


# A resolução 3D acompanha a qualidade, mas ainda pode ser ajustada depois
func mudar_qualidade(nova: int) -> void:
	qualidade = nova
	escala_3d = perfil()["escala"]
	aplicar()
	salvar()
	get_tree().call_group("main", "aplicar_qualidade")


func posicionar_contador() -> void:
	var margem := margens()
	contador.offset_right = -margem.size.x
	contador.offset_top = margem.position.y


# position = margens esquerda e superior; size = direita e inferior
func margens() -> Rect2:
	var minima := Vector2(24, 16)
	var inicio := minima
	var fim := minima
	if OS.has_feature("mobile"):
		var tela := Vector2(DisplayServer.window_get_size())
		var segura := Rect2(DisplayServer.get_display_safe_area())
		var escala := get_viewport().get_visible_rect().size / tela
		inicio = inicio.max(segura.position * escala)
		fim = fim.max((tela - segura.end) * escala)
	return Rect2(inicio, fim)


func salvar() -> void:
	var config := ConfigFile.new()
	config.set_value("controles", "sensibilidade", sensibilidade)
	config.set_value("controles", "hud", hud)
	config.set_value("controles", "hud_opacidade", hud_opacidade)
	config.set_value("video", "versao", VERSAO_CONFIG)
	config.set_value("video", "limite_fps", limite_fps)
	config.set_value("video", "mostrar_fps", mostrar_fps)
	config.set_value("video", "vsync", vsync)
	config.set_value("audio", "volume", volume)
	config.set_value("video", "escala_3d", escala_3d)
	config.set_value("video", "qualidade", qualidade)
	config.set_value("video", "modo_leve", modo_leve)
	config.set_value("audio", "usar_microfone", usar_microfone)
	config.set_value("audio", "sensibilidade_microfone", sensibilidade_microfone)
	config.set_value("audio", "limiar_microfone", limiar_microfone)
	config.save(ARQUIVO)


# No editor o reinício não se aplica
func pode_modo_leve() -> bool:
	return OS.has_feature("pc") and not OS.has_feature("editor")


func em_modo_leve() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


func reiniciar() -> void:
	var argumentos := PackedStringArray()
	if modo_leve:
		argumentos = ["--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3"]
	OS.set_restart_on_exit(true, argumentos)
	get_tree().quit()


# Controles de configuração, usados no menu principal e na pausa
func criar_opcoes(pai: Node, ao_mudar_sensi: Callable = Callable()) -> void:
	var categorias := VBoxContainer.new()
	categorias.add_theme_constant_override("separation", 12)
	pai.add_child(categorias)
	var graficos := _submenu(pai, categorias, "Gráficos")
	var audio := _submenu(pai, categorias, "Áudio")
	var jogo := _submenu(pai, categorias, "Jogabilidade")

	var texto_sensi := _texto(jogo, "Sensibilidade: %.1f" % sensibilidade)
	_barra(jogo, 0.2, 3.0, 0.1, sensibilidade, func(valor: float):
		sensibilidade = valor
		texto_sensi.text = "Sensibilidade: %.1f" % valor
		if ao_mudar_sensi.is_valid():
			ao_mudar_sensi.call()
		salvar())

	if DisplayServer.is_touchscreen_available():
		var botao_hud := Button.new()
		botao_hud.text = "Editar controles na tela"
		botao_hud.custom_minimum_size = Vector2(320, 48)
		botao_hud.pressed.connect(func():
			add_child(load("res://scripts/hud_editor.gd").new()))
		jogo.add_child(botao_hud)

	var texto_volume := _texto(audio, "Volume: %d%%" % roundi(volume * 100.0))
	_barra(audio, 0.0, 1.0, 0.05, volume, func(valor: float):
		volume = valor
		texto_volume.text = "Volume: %d%%" % roundi(valor * 100.0)
		aplicar()
		salvar())

	var texto_fps := _texto(graficos, _nome_limite())
	_barra(graficos, 0, FPS_MAXIMO, 5, limite_fps, func(valor: float):
		limite_fps = int(valor)
		texto_fps.text = _nome_limite()
		aplicar()
		salvar())

	var texto_escala := _texto(graficos, "Resolução 3D: %d%%" % roundi(escala_3d * 100.0))
	var barra_escala := _barra(graficos, 0.5, 1.0, 0.05, escala_3d, func(valor: float):
		escala_3d = valor
		texto_escala.text = "Resolução 3D: %d%%" % roundi(valor * 100.0)
		aplicar()
		salvar())

	var botao_qualidade := Button.new()
	botao_qualidade.text = "Qualidade: " + perfil()["nome"]
	botao_qualidade.custom_minimum_size = Vector2(320, 48)
	botao_qualidade.pressed.connect(func():
		mudar_qualidade((qualidade + 1) % PERFIS.size())
		botao_qualidade.text = "Qualidade: " + perfil()["nome"]
		barra_escala.value = escala_3d)
	graficos.add_child(botao_qualidade)
	graficos.move_child(botao_qualidade, 0)

	if pode_modo_leve():
		var leve := CheckButton.new()
		leve.text = "Modo leve (reinicia o jogo)"
		leve.button_pressed = modo_leve
		leve.toggled.connect(func(ligado: bool):
			modo_leve = ligado
			salvar()
			reiniciar())
		graficos.add_child(leve)

	var caixa := CheckButton.new()
	caixa.text = "Mostrar FPS"
	caixa.button_pressed = mostrar_fps
	caixa.toggled.connect(func(ligado: bool):
		mostrar_fps = ligado
		aplicar()
		salvar())
	graficos.add_child(caixa)

	var caixa_vsync := CheckButton.new()
	caixa_vsync.text = "VSync"
	caixa_vsync.button_pressed = vsync
	caixa_vsync.toggled.connect(func(ligado: bool):
		vsync = ligado
		aplicar()
		salvar())
	graficos.add_child(caixa_vsync)

	var botao_mic := Button.new()
	botao_mic.text = "Microfone e calibração"
	botao_mic.custom_minimum_size = Vector2(320, 48)
	botao_mic.pressed.connect(func():
		add_child(preload("res://scripts/microfone_menu.gd").new()))
	audio.add_child(botao_mic)


# Cria a página de uma categoria e o botão que leva até ela
func _submenu(pai: Node, categorias: Control, nome: String) -> VBoxContainer:
	var pagina := VBoxContainer.new()
	pagina.add_theme_constant_override("separation", 8)
	pagina.hide()
	pai.add_child(pagina)
	_texto(pagina, nome).add_theme_font_size_override("font_size", 28)

	var abrir := Button.new()
	abrir.text = nome
	abrir.custom_minimum_size = Vector2(320, 56)
	abrir.pressed.connect(func():
		categorias.hide()
		pagina.show())
	categorias.add_child(abrir)

	var conteudo := VBoxContainer.new()
	conteudo.add_theme_constant_override("separation", 8)
	pagina.add_child(conteudo)

	var voltar := Button.new()
	voltar.text = "‹ Categorias"
	voltar.custom_minimum_size = Vector2(320, 48)
	voltar.pressed.connect(func():
		pagina.hide()
		categorias.show())
	pagina.add_child(voltar)
	return conteudo


func _nome_limite() -> String:
	return "Limite de FPS: " + ("ilimitado" if limite_fps == 0 else str(limite_fps))


func _texto(pai: Node, texto: String) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pai.add_child(rotulo)
	return rotulo


func _barra(pai: Node, minimo: float, maximo: float, passo: float, valor: float, acao: Callable) -> HSlider:
	var barra := HSlider.new()
	barra.min_value = minimo
	barra.max_value = maximo
	barra.step = passo
	barra.value = valor
	barra.custom_minimum_size = Vector2(320, 28)
	barra.value_changed.connect(acao)
	pai.add_child(barra)
	return barra
