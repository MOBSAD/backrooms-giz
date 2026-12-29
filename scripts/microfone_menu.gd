extends CanvasLayer
# Tela do microfone: ligar, calibrar e ajustar, com a barra ao vivo

const TEMPO_SILENCIO := 3.0
const TEMPO_VOZ := 5.0
const DESCARTE := 0.5 # ignora o clique no botão

enum Etapa { PARADO, SILENCIO, VOZ }

var etapa: Etapa = Etapa.PARADO
var tempo: float = 0.0
var amostras: Array[float] = []
var piso: float = 0.0
var pausado_ao_abrir: bool = false
var cena: Node

var barra := ProgressBar.new()
var instrucao := Label.new()
var botao_calibrar := Button.new()


func _ready() -> void:
	layer = 30 # acima do menu de pausa
	process_mode = Node.PROCESS_MODE_ALWAYS
	pausado_ao_abrir = get_tree().paused
	cena = get_tree().current_scene

	var fundo := ColorRect.new()
	fundo.color = Color(0.05, 0.05, 0.05, 0.97)
	add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centro := CenterContainer.new()
	fundo.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 10)
	centro.add_child(caixa)

	_texto(caixa, "Microfone").add_theme_font_size_override("font_size", 36)

	var ligado := CheckButton.new()
	ligado.text = "A criatura ouve você"
	ligado.button_pressed = Config.usar_microfone
	ligado.toggled.connect(func(valor: bool):
		Config.usar_microfone = valor
		Config.microfone.aplicar()
		Config.salvar()
		etapa = Etapa.PARADO
		_parado())
	caixa.add_child(ligado)

	barra.show_percentage = false
	barra.max_value = 1.0
	barra.step = 0.0
	barra.custom_minimum_size = Vector2(420, 24)
	# Risco amarelo: a partir daqui ela ouve
	barra.draw.connect(func():
		var x: float = barra.size.x * Config.microfone.limiar()
		barra.draw_rect(Rect2(x - 1, -3, 3, barra.size.y + 6), Color.YELLOW))
	caixa.add_child(barra)

	instrucao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instrucao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instrucao.custom_minimum_size = Vector2(420, 80)
	caixa.add_child(instrucao)

	botao_calibrar.text = "Calibrar"
	_botao(caixa, botao_calibrar, _comecar)
	var automatico := Button.new()
	automatico.text = "Voltar ao automático"
	_botao(caixa, automatico, func():
		Config.limiar_microfone = -1.0
		Config.salvar()
		etapa = Etapa.PARADO
		_parado())

	var sensi := _texto(caixa, _nome_sensi())
	var controle := HSlider.new()
	controle.max_value = 1.0
	controle.step = 0.05
	controle.value = Config.sensibilidade_microfone
	controle.custom_minimum_size = Vector2(420, 28)
	controle.value_changed.connect(func(valor: float):
		Config.sensibilidade_microfone = valor
		sensi.text = _nome_sensi()
		Config.salvar())
	caixa.add_child(controle)

	var voltar := Button.new()
	voltar.text = "Voltar"
	_botao(caixa, voltar, queue_free)
	_parado()


func _process(delta: float) -> void:
	# A pausa fechou ou a cena trocou por baixo: sai junto
	if get_tree().paused != pausado_ao_abrir or get_tree().current_scene != cena:
		queue_free()
		return
	var mic = Config.microfone
	barra.value = mic.nivel
	barra.self_modulate = Color.RED if mic.nivel >= mic.limiar() else Color.WHITE
	barra.queue_redraw()
	if etapa == Etapa.PARADO:
		return

	tempo += delta
	if tempo > DESCARTE:
		amostras.append(mic.bruto)
	if etapa == Etapa.SILENCIO and tempo >= TEMPO_SILENCIO:
		piso = _percentil(0.7)
		etapa = Etapa.VOZ
		tempo = 0.0
		amostras.clear()
		instrucao.text = "2 de 2: agora fale em voz normal, sem parar."
	elif etapa == Etapa.VOZ and tempo >= TEMPO_VOZ:
		_concluir(_percentil(0.75))


func _comecar() -> void:
	if not Config.microfone.entrada.playing:
		instrucao.text = "O microfone está desligado ou sem permissão."
		return
	etapa = Etapa.SILENCIO
	tempo = 0.0
	amostras.clear()
	botao_calibrar.disabled = true
	instrucao.text = "1 de 2: fique em silêncio."


func _concluir(voz: float) -> void:
	etapa = Etapa.PARADO
	botao_calibrar.disabled = false
	if voz - piso < 0.07:
		instrucao.text = "Quase não houve diferença entre silêncio e voz.\nConfira o microfone e o volume dele no sistema, e tente de novo."
		return
	Config.limiar_microfone = piso + (voz - piso) * 0.5
	Config.sensibilidade_microfone = 0.5
	Config.salvar()
	instrucao.text = "Pronto. Falando, a barra deve passar do risco amarelo."


func _parado() -> void:
	botao_calibrar.disabled = false
	var modo := "Calibrado por você." if Config.limiar_microfone >= 0.0 else "Ajuste automático."
	instrucao.text = modo + "\nUse fone de ouvido para o som do jogo não te denunciar."


func _percentil(parte: float) -> float:
	if amostras.is_empty():
		return 0.0
	var ordenado := amostras.duplicate()
	ordenado.sort()
	return ordenado[int((ordenado.size() - 1) * parte)]


func _nome_sensi() -> String:
	return "Sensibilidade: %d%%" % roundi(Config.sensibilidade_microfone * 100.0)


func _texto(pai: Node, texto: String) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pai.add_child(rotulo)
	return rotulo


func _botao(pai: Node, botao: Button, acao: Callable) -> void:
	botao.custom_minimum_size = Vector2(420, 48)
	botao.pressed.connect(acao)
	pai.add_child(botao)
