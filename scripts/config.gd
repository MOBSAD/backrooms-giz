extends CanvasLayer
# Autoload "Config": guarda as opções, limita os quadros e mostra o contador de FPS

const ARQUIVO := "user://config.cfg"
# "lampadas": quantas ficam ligadas. "luz_inicio" e "luz_sumir": onde começam a
# sumir e em quantos metros. "objetos": até onde os móveis aparecem.
const PERFIS := [
	{"nome": "Baixa", "escala": 0.6, "lampadas": 6, "luz_inicio": 12.0, "luz_sumir": 7.0,
		"objetos": 26.0, "portal": Vector2i(192, 288), "portal_intervalo": 3, "sombras": 0},
	{"nome": "Média", "escala": 0.8, "lampadas": 9, "luz_inicio": 15.0, "luz_sumir": 9.0,
		"objetos": 34.0, "portal": Vector2i(288, 432), "portal_intervalo": 2, "sombras": 0},
	{"nome": "Alta", "escala": 1.0, "lampadas": 12, "luz_inicio": 18.0, "luz_sumir": 10.0,
		"objetos": 40.0, "portal": Vector2i(384, 576), "portal_intervalo": 2, "sombras": 2},
]
# O que dá para ajustar à parte: cada opção usa estes campos do perfil do seu nível
const CAMPOS := {
	"lampadas": ["lampadas"],
	"distancia": ["luz_inicio", "luz_sumir", "objetos"],
	"portal": ["portal", "portal_intervalo"],
}
const LUZES_COM_SOMBRA := [0, 2, 4] # desligadas, simples, completas
const LIMITES_FPS := [0, 30, 45, 60] # 0 = ilimitado
const VERSAO_CONFIG := 4 # aumente quando um padrão antigo precisar ser trocado

var sensibilidade: float = 1.0 # multiplicador, vale para mouse e toque
var limite_fps: int = 0 if OS.has_feature("mobile") else 60 # um de LIMITES_FPS
var mostrar_fps: bool = true
var vsync: bool = false
var volume: float = 1.0 # volume geral do jogo, de 0 a 1
var escala_3d: float = 0.8 if OS.has_feature("mobile") else 1.0
var qualidade: int = 1 if OS.has_feature("mobile") else 2 # posição em PERFIS
var niveis: Dictionary = niveis_de(qualidade) # opção -> nível; começa igual à qualidade
var perfil_atual: Dictionary = {}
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
		niveis = niveis_de(qualidade)
		var salvos: Dictionary = config.get_value("video", "niveis", {})
		for opcao in niveis:
			niveis[opcao] = clampi(int(salvos.get(opcao, niveis[opcao])), 0, 2)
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
			limite_fps = 0
		if escala_3d >= 1.0:
			escala_3d = 0.8
	if limite_fps not in LIMITES_FPS: # a barra antiga aceitava qualquer valor
		limite_fps = limite_mais_perto(limite_fps)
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
	var completas: bool = niveis["sombras"] == 2
	get_tree().root.positional_shadow_atlas_size = 4096 if completas else 2048
	RenderingServer.positional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_LOW if completas else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW
	)
	# Desligado, o limite vale mesmo acima da taxa do monitor
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)


func perfil() -> Dictionary:
	if perfil_atual.is_empty():
		perfil_atual = PERFIS[qualidade].duplicate()
		for opcao in CAMPOS:
			for campo in CAMPOS[opcao]:
				perfil_atual[campo] = PERFIS[niveis[opcao]][campo]
		perfil_atual["sombras"] = niveis["sombras"]
	return perfil_atual


static func niveis_de(indice: int) -> Dictionary:
	return {
		"lampadas": indice, "distancia": indice, "portal": indice,
		"sombras": PERFIS[indice]["sombras"],
	}


static func limite_mais_perto(valor: int) -> int:
	if valor > 60:
		return 0
	var melhor := 60
	for limite in [30, 45]:
		if absi(limite - valor) < absi(melhor - valor):
			melhor = limite
	return melhor


# Volta tudo para o padrão da qualidade escolhida
func mudar_qualidade(nova: int) -> void:
	aplicar_graficos({
		"qualidade": nova, "niveis": niveis_de(nova), "escala": PERFIS[nova]["escala"],
		"limite_fps": limite_fps, "vsync": vsync, "mostrar_fps": mostrar_fps,
	})


func graficos_atuais() -> Dictionary:
	return {
		"qualidade": qualidade, "niveis": niveis.duplicate(), "escala": escala_3d,
		"limite_fps": limite_fps, "vsync": vsync, "mostrar_fps": mostrar_fps,
	}


func aplicar_graficos(novo: Dictionary) -> void:
	qualidade = novo["qualidade"]
	niveis = novo["niveis"].duplicate()
	escala_3d = novo["escala"]
	limite_fps = novo["limite_fps"]
	vsync = novo["vsync"]
	mostrar_fps = novo["mostrar_fps"]
	perfil_atual = {}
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
	config.set_value("video", "niveis", niveis)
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

	_botao_apagar_memoria(jogo)

	var texto_volume := _texto(audio, "Volume: %d%%" % roundi(volume * 100.0))
	_barra(audio, 0.0, 1.0, 0.05, volume, func(valor: float):
		volume = valor
		texto_volume.text = "Volume: %d%%" % roundi(valor * 100.0)
		aplicar()
		salvar())

	_criar_graficos(graficos)

	var botao_mic := Button.new()
	botao_mic.text = "Microfone e calibração"
	botao_mic.custom_minimum_size = Vector2(320, 48)
	botao_mic.pressed.connect(func():
		add_child(preload("res://scripts/microfone_menu.gd").new()))
	audio.add_child(botao_mic)


# Nada muda no jogo até apertar Aplicar; sair da página descarta o que não foi aplicado
func _criar_graficos(pagina: VBoxContainer) -> void:
	var novo := graficos_atuais()
	var mostrar: Array[Callable] = [] # atualizam o texto de cada controle
	var aplicar_tudo := Button.new()
	var atualizar := func():
		for acao in mostrar:
			acao.call()
		aplicar_tudo.disabled = novo == graficos_atuais()
		aplicar_tudo.text = "Aplicado" if aplicar_tudo.disabled else "Aplicar"

	var grade := GridContainer.new()
	grade.columns = 2
	grade.add_theme_constant_override("h_separation", 12)
	grade.add_theme_constant_override("v_separation", 8)
	pagina.add_child(grade)

	var botao_qualidade := _botao_opcao(grade, func():
		# Saindo de "Personalizada", volta primeiro para a qualidade de onde ela veio
		if not personalizada(novo):
			novo["qualidade"] = (novo["qualidade"] + 1) % PERFIS.size()
		novo["niveis"] = niveis_de(novo["qualidade"])
		novo["escala"] = PERFIS[novo["qualidade"]]["escala"]
		atualizar.call())
	mostrar.append(func(): botao_qualidade.text = "Qualidade: " + (
		"Personalizada" if personalizada(novo) else PERFIS[novo["qualidade"]]["nome"]
	))
	for dados in [
		["sombras", "Sombras", ["desligadas", "simples", "completas"]],
		["lampadas", "Luzes acesas", ["poucas", "médias", "muitas"]],
		["distancia", "Distância", ["curta", "média", "longa"]],
		["portal", "Portais", ["simples", "médios", "nítidos"]],
	]:
		var botao := _botao_opcao(grade, func():
			novo["niveis"][dados[0]] = (novo["niveis"][dados[0]] + 1) % 3
			atualizar.call())
		mostrar.append(func(): botao.text = "%s: %s" % [dados[1], dados[2][novo["niveis"][dados[0]]]])
	for dados in [["vsync", "VSync"], ["mostrar_fps", "Mostrar FPS"]]:
		var botao := _botao_opcao(grade, func():
			novo[dados[0]] = not novo[dados[0]]
			atualizar.call())
		mostrar.append(func(): botao.text = "%s: %s" % [dados[1], "ligado" if novo[dados[0]] else "desligado"])

	var caixa_escala := VBoxContainer.new()
	caixa_escala.add_theme_constant_override("separation", 0)
	grade.add_child(caixa_escala)
	var texto_escala := _texto(caixa_escala, "")
	var barra_escala := _barra(caixa_escala, 0.5, 1.0, 0.05, novo["escala"], func(valor: float):
		novo["escala"] = valor
		atualizar.call())
	barra_escala.custom_minimum_size.x = 0
	mostrar.append(func():
		barra_escala.set_value_no_signal(novo["escala"])
		texto_escala.text = "Resolução 3D: %d%%" % roundi(novo["escala"] * 100.0))

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 8)
	pagina.add_child(linha)
	_texto(linha, "Limite de FPS")
	var grupo := ButtonGroup.new()
	for limite in LIMITES_FPS:
		var botao := _botao_opcao(linha, func():
			novo["limite_fps"] = limite
			atualizar.call())
		botao.text = "Ilimitado" if limite == 0 else str(limite)
		botao.toggle_mode = true
		botao.button_group = grupo
		botao.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.3))
		botao.custom_minimum_size.x = 64
		botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mostrar.append(func(): botao.set_pressed_no_signal(novo["limite_fps"] == limite))

	aplicar_tudo.custom_minimum_size = Vector2(320, 48)
	aplicar_tudo.pressed.connect(func():
		aplicar_graficos(novo)
		atualizar.call())
	pagina.add_child(aplicar_tudo)

	if pode_modo_leve():
		var leve := CheckButton.new()
		leve.text = "Modo leve (reinicia o jogo)"
		leve.button_pressed = modo_leve
		leve.toggled.connect(func(ligado: bool):
			modo_leve = ligado
			salvar()
			reiniciar())
		pagina.add_child(leve)

	pagina.visibility_changed.connect(func():
		novo.merge(graficos_atuais(), true)
		atualizar.call())
	atualizar.call()


# Algum ajuste está diferente do padrão da qualidade?
static func personalizada(opcoes: Dictionary) -> bool:
	return (
		opcoes["niveis"] != niveis_de(opcoes["qualidade"])
		or not is_equal_approx(opcoes["escala"], PERFIS[opcoes["qualidade"]]["escala"])
	)


func _botao_opcao(pai: Node, acao: Callable) -> Button:
	var botao := Button.new()
	botao.custom_minimum_size = Vector2(290, 46)
	botao.pressed.connect(acao)
	pai.add_child(botao)
	return botao


# O primeiro toque só pede confirmação; sair da página cancela
func _botao_apagar_memoria(pai: Node) -> void:
	var normal := "Apagar memória da criatura"
	var botao := Button.new()
	botao.text = normal
	botao.custom_minimum_size = Vector2(320, 48)
	botao.pressed.connect(func():
		if not botao.has_meta("confirmar"):
			botao.set_meta("confirmar", true)
			botao.text = "Toque de novo para apagar"
			return
		botao.remove_meta("confirmar")
		load("res://scripts/criatura_memoria.gd").apagar()
		botao.text = "Ela esqueceu você")
	botao.visibility_changed.connect(func():
		botao.remove_meta("confirmar")
		botao.text = normal)
	pai.add_child(botao)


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
