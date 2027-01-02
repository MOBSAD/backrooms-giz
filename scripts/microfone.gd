extends Node
# Ouve o seu microfone para a criatura ouvir também.
# Só mede o volume na hora: nada é gravado, salvo ou enviado.

const BARRAMENTO := "Microfone"
const Hud := preload("res://scripts/hud.gd")
const TEMPO_MINIMO := 0.25 # estalos e toques na tela não contam
const HISTERESE := 0.05 # para não ficar piscando no limite
const AMOSTRAS := 60 # 6 segundos de ruído de fundo
const MEMORIA_SOM := 0.3
const TEMPO_CALIBRAR := 1.5 # aprende o ruído do ambiente
const LIMIAR_MINIMO := 0.14
# Alcance na criatura, em metros
const OUVE_VOZ := 12.0 # ela desconfia e vem olhar
const OUVE_GRITO := 26.0 # ela sai caçando

var nivel: float = 0.0 # 0 silêncio, 1 estourando
var acima: float = 0.0
var restante: float = 0.0
var alcance_atual: float = 0.0

var entrada := AudioStreamPlayer.new()
var captura := AudioEffectCapture.new()
var medidor := ProgressBar.new()
var camada := CanvasLayer.new()
var painel := PanelContainer.new()
var icone := Control.new()
var cor := Color.WHITE
var piso: float = 1.0 # ruído de fundo deste microfone
var ligado_ha: float = 0.0
var historico: Array[float] = []
var relogio_amostra: float = 0.0
var preso_alto: float = 0.0 # há quanto tempo não baixa
var forte_ha: float = 0.0
var bruto: float = 0.0 # última medida, sem suavizar
var sem_sinal: float = 0.0 # segundos sem chegar nada do aparelho


func _ready() -> void:
	if AudioServer.get_bus_index(BARRAMENTO) == -1:
		var indice := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(indice, BARRAMENTO)
		AudioServer.set_bus_mute(indice, true) # você não ouve a própria voz
		# Só a faixa da voz: corta zumbido, batidas na mesa e chiado
		var graves := AudioEffectHighPassFilter.new()
		graves.cutoff_hz = 150.0
		AudioServer.add_bus_effect(indice, graves)
		var agudos := AudioEffectLowPassFilter.new()
		agudos.cutoff_hz = 3500.0
		AudioServer.add_bus_effect(indice, agudos)
		AudioServer.add_bus_effect(indice, captura)
	entrada.stream = AudioStreamMicrophone.new()
	entrada.bus = BARRAMENTO
	add_child(entrada)

	camada.layer = 3
	add_child(camada)
	criar_indicativo()
	camada.hide()

	get_tree().on_request_permissions_result.connect(_permissao)
	aplicar()


# Barra em pé com o ícone embaixo; a cor mostra o estado
func criar_indicativo() -> void:
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0, 0, 0, 0.6)
	fundo.set_corner_radius_all(10)
	fundo.set_content_margin_all(8)
	painel.add_theme_stylebox_override("panel", fundo)
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(painel)

	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.add_child(coluna)

	medidor.show_percentage = false
	medidor.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
	medidor.max_value = 1.0
	medidor.step = 0.0
	medidor.custom_minimum_size = Vector2(12, 130)
	medidor.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	medidor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# O risco no meio é o ponto em que ela passa a ouvir
	medidor.draw.connect(func():
		medidor.draw_rect(Rect2(-2, medidor.size.y / 2.0 - 1, medidor.size.x + 4, 3), Color.YELLOW))
	coluna.add_child(medidor)

	icone.custom_minimum_size = Vector2(24, 30)
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icone.draw.connect(desenhar_icone)
	coluna.add_child(icone)


func desenhar_icone() -> void:
	icone.draw_circle(Vector2(12, 7), 5.0, cor)
	icone.draw_rect(Rect2(7, 7, 10, 8), cor)
	icone.draw_circle(Vector2(12, 15), 5.0, cor)
	icone.draw_arc(Vector2(12, 15), 9.0, 0.0, PI, 16, cor, 2.0)
	icone.draw_line(Vector2(12, 24), Vector2(12, 28), cor, 2.0)
	icone.draw_line(Vector2(7, 28), Vector2(17, 28), cor, 2.0)


# Laranja: sem permissão ou sem sinal. Azul: calibrando. Vermelho: te ouvindo
func mostrar_estado() -> void:
	var nova := Color.WHITE
	if not entrada.playing or sem_sinal > 3.0:
		nova = Color.ORANGE
	elif ligado_ha < TEMPO_CALIBRAR and Config.limiar_microfone < 0.0:
		nova = Color.SKY_BLUE
	elif restante > 0.0:
		nova = Color.RED
	medidor.self_modulate = nova
	medidor.value = clampf(0.5 + (nivel - limiar()) * 2.0, 0.0, 1.0)
	if nova != cor:
		cor = nova
		icone.queue_redraw()

	# Canto inferior esquerdo, fora do recorte da câmera
	var tela := get_viewport().get_visible_rect().size
	var margem := Config.margens()
	if DisplayServer.is_touchscreen_available(): # no celular o lugar é editável
		Hud.aplicar(painel, "Microfone", tela, margem)
		return
	painel.position = Vector2(
		maxf(margem.position.x, 16.0),
		tela.y - painel.size.y - maxf(margem.size.y, 16.0))


# Liga ou desliga conforme a opção; no Android pede a permissão antes
func aplicar() -> void:
	if not Config.usar_microfone:
		entrada.stop()
		return
	if OS.get_name() == "Android" and not OS.request_permission("RECORD_AUDIO"):
		return # continua quando a resposta chegar
	if not entrada.playing:
		captura.clear_buffer()
		piso = 1.0
		ligado_ha = 0.0
		historico.clear()
		preso_alto = 0.0
		entrada.play()


func _permissao(permissao: String, concedida: bool) -> void:
	if concedida and permissao.ends_with("RECORD_AUDIO"):
		aplicar()


# Acima deste nível, ela ouve. Parte do ruído de fundo, então se ajusta
# sozinho a microfones baixos ou altos
func limiar() -> float:
	if Config.limiar_microfone >= 0.0: # calibrado na tela do microfone
		var ajuste := lerpf(0.12, -0.12, Config.sensibilidade_microfone)
		return clampf(Config.limiar_microfone + ajuste, 0.1, 0.95)
	var margem := lerpf(0.35, 0.1, Config.sensibilidade_microfone)
	return clampf(piso + margem, LIMIAR_MINIMO, 0.9)


# Ruído de fundo: o trecho mais quieto dos últimos segundos. A voz não entra
# na conta, a não ser que o som fique alto sem parar (um ventilador ligado)
func calibrar(medido: float, delta: float) -> void:
	ligado_ha += delta
	preso_alto = preso_alto + delta if medido >= limiar() else 0.0
	relogio_amostra -= delta
	if relogio_amostra > 0.0:
		return
	relogio_amostra = 0.1
	if ligado_ha < TEMPO_CALIBRAR or medido < limiar() or preso_alto > 8.0:
		historico.append(medido)
		if historico.size() > AMOSTRAS:
			historico.pop_front()
	if not historico.is_empty():
		var ordenado := historico.duplicate()
		ordenado.sort()
		piso = ordenado[int(ordenado.size() * 0.3)]


# Até onde a sua voz chega agora (0 = silêncio)
func alcance() -> float:
	return alcance_atual if restante > 0.0 else 0.0


func _process(delta: float) -> void:
	var cena := get_tree().current_scene
	camada.visible = Config.usar_microfone and cena != null and cena.is_in_group("main") and not get_tree().paused
	if not entrada.playing:
		nivel = 0.0
		restante = 0.0
		mostrar_estado()
		return

	var quadros := captura.get_buffer(captura.get_frames_available())
	var medido := 0.0
	sem_sinal = sem_sinal + delta if quadros.is_empty() else 0.0
	if not quadros.is_empty():
		var soma := 0.0
		for q in quadros:
			soma += q.length_squared() / 2.0
		var volume := sqrt(soma / quadros.size())
		medido = clampf((linear_to_db(maxf(volume, 0.0001)) + 60.0) / 60.0, 0.0, 1.0)
		bruto = medido
		calibrar(medido, delta)
	# Sobe na hora e desce devagar
	nivel = maxf(medido, nivel - delta * 2.0)

	restante = maxf(0.0, restante - delta)
	var corte := limiar()
	if restante > 0.0:
		corte -= HISTERESE
	if ligado_ha >= TEMPO_CALIBRAR and nivel >= corte:
		acima = minf(acima + delta, TEMPO_MINIMO)
	else:
		acima = maxf(0.0, acima - delta * 2.0) # uma sílaba curta não zera tudo
	forte_ha = forte_ha + delta if nivel >= corte + 0.2 else 0.0

	if acima >= TEMPO_MINIMO and nivel >= corte:
		var forte := forte_ha >= 0.2
		if forte or restante <= 0.0:
			alcance_atual = OUVE_GRITO if forte else OUVE_VOZ
		restante = MEMORIA_SOM
	mostrar_estado()
