extends Node
# Ouve o seu microfone para a criatura ouvir também.
# Só mede o volume na hora: nada é gravado, salvo ou enviado.

const BARRAMENTO := "Microfone"
const TEMPO_MINIMO := 0.15 # um estalo isolado não conta
const MEMORIA_SOM := 0.3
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


func _ready() -> void:
	if AudioServer.get_bus_index(BARRAMENTO) == -1:
		var indice := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(indice, BARRAMENTO)
		AudioServer.set_bus_mute(indice, true) # você não ouve a própria voz
		AudioServer.add_bus_effect(indice, captura)
	entrada.stream = AudioStreamMicrophone.new()
	entrada.bus = BARRAMENTO
	add_child(entrada)

	camada.layer = 3
	add_child(camada)
	medidor.show_percentage = false
	medidor.max_value = 1.0
	medidor.step = 0.0
	medidor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(medidor)
	camada.hide()

	get_tree().on_request_permissions_result.connect(_permissao)
	aplicar()


# Liga ou desliga conforme a opção; no Android pede a permissão antes
func aplicar() -> void:
	if not Config.usar_microfone:
		entrada.stop()
		return
	if OS.get_name() == "Android" and not OS.request_permission("RECORD_AUDIO"):
		return # continua quando a resposta chegar
	if not entrada.playing:
		captura.clear_buffer()
		entrada.play()


func _permissao(permissao: String, concedida: bool) -> void:
	if concedida and permissao.ends_with("RECORD_AUDIO"):
		aplicar()


# Acima deste nível, ela ouve
func limiar() -> float:
	return lerpf(0.8, 0.3, Config.sensibilidade_microfone)


# Até onde a sua voz chega agora (0 = silêncio)
func alcance() -> float:
	return alcance_atual if restante > 0.0 else 0.0


func _process(delta: float) -> void:
	var cena := get_tree().current_scene
	camada.visible = entrada.playing and cena != null and cena.is_in_group("main") and not get_tree().paused
	if not entrada.playing:
		restante = 0.0
		return

	var quadros := captura.get_buffer(captura.get_frames_available())
	var medido := 0.0
	if not quadros.is_empty():
		var soma := 0.0
		for q in quadros:
			soma += q.length_squared() / 2.0
		var volume := sqrt(soma / quadros.size())
		medido = clampf((linear_to_db(maxf(volume, 0.0001)) + 60.0) / 60.0, 0.0, 1.0)
	# Sobe na hora e desce devagar
	nivel = maxf(medido, nivel - delta * 2.0)

	restante = maxf(0.0, restante - delta)
	if nivel >= limiar():
		acima += delta
		if acima >= TEMPO_MINIMO:
			var forte := nivel >= limiar() + 0.2
			if forte or restante <= 0.0:
				alcance_atual = OUVE_GRITO if forte else OUVE_VOZ
			restante = MEMORIA_SOM
	else:
		acima = 0.0

	var tela := get_viewport().get_visible_rect().size
	medidor.size = Vector2(160, 10)
	medidor.position = Vector2(tela.x / 2.0 - 80, 90)
	medidor.value = nivel
	medidor.self_modulate = Color.RED if nivel >= limiar() else Color.WHITE
