extends Node
# Fundo sonoro de cada tema: um som contínuo bem baixo e, onde há água, goteiras.
# Passos e ambiência passam pelo barramento "Eco", que muda com o lugar.

const SonsPassos := preload("res://scripts/sons_passos.gd")
const TAXA := 11025 # só graves, não precisa de mais
const DURACAO := 6.0
const EMENDA := 0.5

# fundo, volume (dB), goteiras, tamanho da sala, abafamento, quantidade de eco
const LUGARES := {
	"Escritório Amarelo": ["zumbido", -24.0, false, 0.25, 0.9, 0.06],
	"Porão de Concreto": ["vento", -22.0, true, 0.55, 0.5, 0.18],
	"Ala Vermelha": ["grave", -22.0, false, 0.5, 0.6, 0.14],
	"Piscinas": ["agua", -25.0, true, 0.85, 0.2, 0.3],
	"Hospital Abandonado": ["zumbido", -25.0, false, 0.55, 0.35, 0.16],
	"Esgoto": ["agua", -23.0, true, 0.75, 0.4, 0.28],
	"Hotel Antigo": ["vento", -25.0, false, 0.25, 0.95, 0.05],
	"Vazio Azul": ["grave", -21.0, false, 0.95, 0.5, 0.3],
	"Escola Abandonada": ["vento", -25.0, false, 0.6, 0.4, 0.17],
	"Estacionamento": ["vento", -22.0, false, 0.85, 0.45, 0.24],
	"Shopping Abandonado": ["zumbido", -25.0, false, 0.85, 0.4, 0.2],
	"Fábrica Desativada": ["grave", -22.0, false, 0.8, 0.35, 0.22],
	"Arquivo Subterrâneo": ["vento", -24.0, false, 0.35, 0.8, 0.09],
}

var main: Node3D
var fundo := AudioStreamPlayer.new()
var gota := AudioStreamPlayer3D.new()
var lugar: Array
var espera: float = 3.0
var silencio: float = 0.0 # segundos sem energia


func _ready() -> void:
	main = get_parent()
	lugar = LUGARES.get(main.tema["nome"], LUGARES["Ala Vermelha"])
	preparar_eco(lugar)
	tree_exiting.connect(SonsPassos.largar_fila)
	SonsPassos.adiantar(SonsPassos.piso_de(main.tema))
	fundo.bus = SonsPassos.ECO
	fundo.volume_db = -80.0
	add_child(fundo)
	gota.bus = SonsPassos.ECO
	gota.volume_db = -16.0
	gota.max_distance = 25.0
	add_child(gota)
	# No apagão o zumbido e o vento param: o silêncio faz parte do susto
	var mudanca := main.get_node("Mudança")
	mudanca.apagao_comecou.connect(func(): silencio = mudanca.duracao_apagao)


static func preparar_eco(dados: Array) -> void:
	var indice := AudioServer.get_bus_index(SonsPassos.ECO)
	if indice == -1:
		indice = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(indice, SonsPassos.ECO)
		AudioServer.set_bus_send(indice, "Master") # o volume geral continua valendo
		AudioServer.add_bus_effect(indice, AudioEffectReverb.new())
	var eco: AudioEffectReverb = AudioServer.get_bus_effect(indice, 0)
	eco.room_size = dados[3]
	eco.damping = dados[4]
	eco.wet = dados[5]
	eco.dry = 1.0
	eco.hipass = 0.15 # sem embolar os graves


func _process(delta: float) -> void:
	silencio = maxf(0.0, silencio - delta)
	if not fundo.playing:
		var sons := SonsPassos.pegar("fundo_" + lugar[0], gerar_fundo.bind(lugar[0]))
		if not sons.is_empty():
			fundo.stream = sons[0]
			fundo.play(randf() * DURACAO)
	var alvo := 0.0 if silencio > 0.0 or main.terminou else db_to_linear(lugar[1])
	var agora := move_toward(db_to_linear(fundo.volume_db), alvo, delta * 0.05)
	fundo.volume_db = linear_to_db(maxf(agora, 0.0001))

	if lugar[2]:
		espera -= delta
		if espera <= 0.0:
			pingar()


func pingar() -> void:
	espera = randf_range(1.2, 6.0)
	var sons := SonsPassos.pegar("gotas", gerar_gotas)
	var camera := get_viewport().get_camera_3d()
	if sons.is_empty() or camera == null:
		return
	var lado := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(4.0, 14.0)
	gota.global_position = camera.global_position + lado
	gota.stream = sons.pick_random()
	gota.pitch_scale = randf_range(0.8, 1.25)
	gota.play()


static func gerar_gotas() -> Array:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 4
	var lista := []
	for n in 3:
		var som := PackedFloat32Array()
		som.resize(int(SonsPassos.TAXA * 0.3))
		SonsPassos.tom(som, 0.0, sorte.randf_range(2600.0, 3400.0), 180.0, 0.25)
		SonsPassos.tom(som, 0.012, sorte.randf_range(750.0, 1150.0), 28.0, 0.8, 4.0)
		SonsPassos.tom(som, sorte.randf_range(0.07, 0.11), sorte.randf_range(1300.0, 1900.0), 50.0, 0.25, 6.0)
		lista.append(SonsPassos.em_wav(SonsPassos.acabar(som), SonsPassos.TAXA))
	return lista


# Som contínuo que emenda sem clique: o fim se mistura com o que vem antes do começo
static func gerar_fundo(tipo: String) -> Array:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = hash(tipo)
	var total := int(TAXA * DURACAO)
	var sobra := int(TAXA * EMENDA)
	# tons [Hz inteiros, para fechar o ciclo], ruído, corte do ruído, agudos do ruído
	var tons: Array = {
		"zumbido": [[60.0, 0.1], [120.0, 0.16], [180.0, 0.04], [240.0, 0.07], [360.0, 0.03]],
		"vento": [[92.0, 0.03]],
		"grave": [[41.0, 0.16], [55.0, 0.14], [83.0, 0.1], [111.0, 0.05]],
		"agua": [],
	}[tipo]
	var ruido: Array = {
		"zumbido": [0.35, 500.0, 0.0], "vento": [1.3, 330.0, 0.0],
		"grave": [0.7, 180.0, 0.0], "agua": [0.3, 2200.0, 300.0],
	}[tipo]
	var corte := 1.0 - exp(-TAU * ruido[1] / TAXA)
	var corte_grave := 1.0 - exp(-TAU * ruido[2] / TAXA)
	var bruto := PackedFloat32Array()
	bruto.resize(total + sobra)
	var a := 0.0
	var b := 0.0
	var c := 0.0
	for i in total + sobra:
		a += (sorte.randf() * 2.0 - 1.0 - a) * corte
		b += (a - b) * corte
		c += (b - c) * corte_grave
		var t := float(i) / TAXA
		# Sopra mais forte e mais fraco, em ciclos que cabem na duração
		var sopro := 0.7 + 0.2 * sin(TAU * t / DURACAO) + 0.1 * sin(TAU * 3.0 * t / DURACAO + 1.0)
		bruto[i] = (b - c) * ruido[0] * sopro
	var som := PackedFloat32Array()
	som.resize(total)
	var soma := 0.0
	for i in total:
		var v := bruto[i + sobra]
		if i >= total - sobra:
			var x := float(i - total + sobra) / sobra
			v = v * sqrt(1.0 - x) + bruto[i - total + sobra] * sqrt(x)
		for dados in tons:
			v += sin(TAU * dados[0] * i / TAXA) * dados[1]
		som[i] = v
		soma += v * v
	# Todos com o mesmo volume médio (-20 dB); o de cada tema está em LUGARES
	var ganho := 0.1 / sqrt(maxf(soma / total, 0.000001))
	for i in total:
		som[i] *= ganho
	var wav := SonsPassos.em_wav(som, TAXA)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = total
	return [wav]
