extends CanvasLayer
# Autoload "Config": guarda as opções, limita os quadros e mostra o contador de FPS

const ARQUIVO := "user://config.cfg"
const FPS_MAXIMO := 120

var sensibilidade: float = 1.0 # multiplicador, vale para mouse e toque
var limite_fps: int = 60 # 0 = ilimitado
var mostrar_fps: bool = true
var contador: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20

	var config := ConfigFile.new()
	if config.load(ARQUIVO) == OK:
		sensibilidade = config.get_value("controles", "sensibilidade", sensibilidade)
		limite_fps = config.get_value("video", "limite_fps", limite_fps)
		mostrar_fps = config.get_value("video", "mostrar_fps", mostrar_fps)

	contador = Label.new()
	contador.add_theme_color_override("font_outline_color", Color.BLACK)
	contador.add_theme_constant_override("outline_size", 6)
	contador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(contador)
	contador.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	contador.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	contador.offset_right = -40
	contador.offset_top = 12

	# Sem VSync, para o limite valer mesmo acima da taxa do monitor
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	aplicar()


func _process(_delta: float) -> void:
	contador.text = "%d FPS" % Engine.get_frames_per_second()


func aplicar() -> void:
	Engine.max_fps = limite_fps
	contador.visible = mostrar_fps


func salvar() -> void:
	var config := ConfigFile.new()
	config.set_value("controles", "sensibilidade", sensibilidade)
	config.set_value("video", "limite_fps", limite_fps)
	config.set_value("video", "mostrar_fps", mostrar_fps)
	config.save(ARQUIVO)


# Controles de configuração, usados no menu principal e na pausa
func criar_opcoes(pai: Node, ao_mudar_sensi: Callable = Callable()) -> void:
	var texto_sensi := _texto(pai, "Sensibilidade: %.1f" % sensibilidade)
	_barra(pai, 0.2, 3.0, 0.1, sensibilidade, func(valor: float):
		sensibilidade = valor
		texto_sensi.text = "Sensibilidade: %.1f" % valor
		if ao_mudar_sensi.is_valid():
			ao_mudar_sensi.call()
		salvar())

	var texto_fps := _texto(pai, _nome_limite())
	_barra(pai, 0, FPS_MAXIMO, 5, limite_fps, func(valor: float):
		limite_fps = int(valor)
		texto_fps.text = _nome_limite()
		aplicar()
		salvar())

	var caixa := CheckButton.new()
	caixa.text = "Mostrar FPS"
	caixa.button_pressed = mostrar_fps
	caixa.toggled.connect(func(ligado: bool):
		mostrar_fps = ligado
		aplicar()
		salvar())
	pai.add_child(caixa)


func _nome_limite() -> String:
	return "Limite de FPS: " + ("ilimitado" if limite_fps == 0 else str(limite_fps))


func _texto(pai: Node, texto: String) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pai.add_child(rotulo)
	return rotulo


func _barra(pai: Node, minimo: float, maximo: float, passo: float, valor: float, acao: Callable) -> void:
	var barra := HSlider.new()
	barra.min_value = minimo
	barra.max_value = maximo
	barra.step = passo
	barra.value = valor
	barra.custom_minimum_size = Vector2(320, 40)
	barra.value_changed.connect(acao)
	pai.add_child(barra)
