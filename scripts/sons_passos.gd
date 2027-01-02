extends RefCounted
# Passos de cada piso. Usa sons/passos/<piso>_<n>.ogg (n de 1 a 9) se existir;
# se não, gera o som em código, em segundo plano, para não travar o jogo.

const TAXA := 32000
const VARIACOES := 4
const PASTA := "res://sons/passos/%s_%d.ogg"
const ENERGIA := 0.042 # volume médio igual para todos, em 0,58 s
const PICO := 0.85
const ECO := "Eco" # barramento criado em ambiencia.gd

# Piso de cada tema do main.gd, pelo nome
const PISO_DO_TEMA := {
	"Escritório Amarelo": "carpete", "Porão de Concreto": "umido", "Ala Vermelha": "concreto",
	"Piscinas": "molhado", "Hospital Abandonado": "azulejo", "Esgoto": "molhado",
	"Hotel Antigo": "carpete", "Vazio Azul": "metal", "Escola Abandonada": "azulejo",
	"Estacionamento": "concreto", "Shopping Abandonado": "azulejo",
	"Fábrica Desativada": "metal", "Arquivo Subterrâneo": "concreto",
}
const PISOS := ["molhado", "umido", "carpete", "concreto", "azulejo", "metal"]
# brilho: agudos; vao: segundos entre calcanhar e ponta; peso: grave da pancada
const JEITOS := {
	"andar": {"brilho": 1.0, "vao": 0.085, "peso": 1.0, "ataque": 1.0, "db": -3.0, "tom": 1.0},
	"correr": {"brilho": 1.35, "vao": 0.04, "peso": 1.4, "ataque": 0.6, "db": 0.0, "tom": 1.06},
	"agachar": {"brilho": 0.6, "vao": 0.13, "peso": 0.5, "ataque": 3.0, "db": -11.0, "tom": 0.94},
	"criatura": {"brilho": 0.85, "vao": 0.06, "peso": 1.7, "ataque": 1.0, "db": 0.0, "tom": 0.75},
}

static var prontos: Dictionary = {} # "piso_jeito" -> lista de sons
static var fila: Array = [] # [chave, função que gera]
static var fazendo: String = "" # o que está sendo gerado agora
static var tarefa: int = -1
static var ultimos: Dictionary = {} # última variação de cada um
static var gravados: Dictionary = {}
static var trava := Mutex.new()


static func piso_de(tema: Dictionary) -> String:
	return PISO_DO_TEMA.get(tema["nome"], "concreto")


# Toca um passo em qualquer AudioStreamPlayer ou AudioStreamPlayer3D
static func tocar(fonte: Node, tema: Dictionary, jeito: String, db: float = 0.0) -> void:
	var piso := piso_de(tema)
	var chave := piso + "_" + jeito
	var lista := gravacoes(piso)
	if lista.is_empty():
		lista = pegar(chave, gerar_piso.bind(piso, jeito))
	if lista.is_empty(): # ainda gerando: o som antigo cobre os primeiros passos
		lista = [preload("res://sons/walk.ogg")]
	var n := randi() % lista.size()
	if lista.size() > 1 and n == ultimos.get(chave, -1):
		n = (n + 1 + randi() % (lista.size() - 1)) % lista.size()
	ultimos[chave] = n
	fonte.stream = lista[n]
	fonte.pitch_scale = JEITOS[jeito]["tom"] * randf_range(0.95, 1.05)
	fonte.volume_db = db + JEITOS[jeito]["db"] + randf_range(-1.5, 0.5)
	if AudioServer.get_bus_index(ECO) != -1:
		fonte.bus = ECO
	fonte.play()


static func gravacoes(piso: String) -> Array:
	if not gravados.has(piso):
		gravados[piso] = []
		for n in range(1, 10):
			if ResourceLoader.exists(PASTA % [piso, n]):
				gravados[piso].append(load(PASTA % [piso, n]))
	return gravados[piso]


# Pede todos os jeitos de um piso, sem esperar
static func adiantar(piso: String) -> void:
	if gravacoes(piso).is_empty():
		for jeito in JEITOS:
			pegar(piso + "_" + jeito, gerar_piso.bind(piso, jeito))


# No menu: os jeitos mais usados de todos os pisos vêm primeiro
static func adiantar_todos() -> void:
	for jeito in JEITOS:
		for piso in PISOS:
			if gravacoes(piso).is_empty():
				pegar(piso + "_" + jeito, gerar_piso.bind(piso, jeito))


# Devolve o que já ficou pronto; se não há nada, põe na fila e devolve vazio
static func pegar(chave: String, gerar: Callable) -> Array:
	trava.lock()
	var lista: Array = prontos.get(chave, [])
	if lista.is_empty() and fazendo != chave and not fila.any(func(p): return p[0] == chave):
		fila.append([chave, gerar])
	trava.unlock()
	if lista.is_empty() and (tarefa == -1 or WorkerThreadPool.is_task_completed(tarefa)):
		if tarefa != -1:
			WorkerThreadPool.wait_for_task_completion(tarefa) # já acabou, só libera
		tarefa = WorkerThreadPool.add_task(trabalhar)
	return lista


# Ao sair da cena: o que faltar é pedido de novo por quem precisar. Uma tarefa
# só e sem fila, porque o Godot trava ao fechar com tarefas esperando a vez.
static func largar_fila() -> void:
	trava.lock()
	fila.clear()
	trava.unlock()


static func trabalhar() -> void:
	while true:
		trava.lock()
		if fila.is_empty():
			fazendo = ""
			trava.unlock()
			return
		var pedido: Array = fila.pop_front()
		fazendo = pedido[0]
		trava.unlock()
		var novos: Array = pedido[1].call()
		trava.lock()
		prontos[pedido[0]] = novos
		trava.unlock()


static func gerar_piso(piso: String, jeito: String) -> Array:
	var lista := []
	for n in VARIACOES:
		lista.append(em_wav(onda(piso, jeito, n), TAXA))
	return lista


static func onda(piso: String, jeito: String, variacao: int) -> PackedFloat32Array:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = hash(piso + jeito) + variacao * 7919
	var j: Dictionary = JEITOS[jeito]
	var b: float = j["brilho"] * sorte.randf_range(0.9, 1.1)
	var a: float = j["ataque"]
	var peso: float = j["peso"]
	var ponta: float = 0.004 + j["vao"] * sorte.randf_range(0.85, 1.2)
	var som := PackedFloat32Array()
	som.resize(int(TAXA * (0.5 if piso in ["molhado", "metal"] else 0.34)))

	match piso:
		"carpete": # abafado: quase só grave e o roçar das fibras
			batida(som, 0.0, 90.0, 34.0, 0.2 * peso)
			ruido(som, sorte, 0.0, 340.0 * b, 0.9, 0.006 * a, 32.0, 1.1)
			ruido(som, sorte, ponta, 380.0 * b, 0.9, 0.012 * a, 26.0, 0.7)
			ruido(som, sorte, ponta, 1500.0 * b, 1.2, 0.025 * a, 24.0, 0.07)
		"concreto": # seco, com areia sob a sola
			batida(som, 0.0, 115.0, 46.0, 0.26 * peso)
			ruido(som, sorte, 0.0, 1500.0 * b, 0.8, 0.0015 * a, 75.0, 0.8)
			ruido(som, sorte, ponta, 950.0 * b, 0.8, 0.003 * a, 55.0, 0.5)
			graos(som, sorte, ponta, 0.11, 22, 3600.0 * b, 0.22)
		"umido": # concreto com uma película de água
			batida(som, 0.0, 105.0, 42.0, 0.24 * peso)
			ruido(som, sorte, 0.0, 900.0 * b, 0.8, 0.002 * a, 60.0, 0.6)
			ruido(som, sorte, ponta, 2300.0 * b, 0.7, 0.012 * a, 30.0, 0.35)
			bolhas(som, sorte, ponta, 0.12, 7, b, 0.13)
		"azulejo": # estalo claro, com um resto de ressonância
			batida(som, 0.0, 140.0, 55.0, 0.2 * peso)
			ruido(som, sorte, 0.0, 3300.0 * b, 0.6, 0.0012 * a, 95.0, 0.8)
			ruido(som, sorte, ponta, 2500.0 * b, 0.5, 0.002 * a, 80.0, 0.5)
			for dados in [[1180.0, 38.0, 0.16], [2240.0, 52.0, 0.12], [3650.0, 70.0, 0.08]]:
				tom(som, 0.0, dados[0] * sorte.randf_range(0.96, 1.04), dados[1], dados[2] * b)
				tom(som, ponta, dados[0] * 1.07, dados[1] * 1.3, dados[2] * b * 0.5)
		"metal": # chapa oca: modos que não são múltiplos entre si
			batida(som, 0.0, 95.0, 30.0, 0.22 * peso)
			ruido(som, sorte, 0.0, 2600.0 * b, 0.6, 0.001 * a, 90.0, 0.5)
			ruido(som, sorte, ponta, 1800.0 * b, 0.6, 0.002 * a, 80.0, 0.3)
			for dados in [[186.0, 10.0, 0.16], [347.0, 11.0, 0.26], [713.0, 14.0, 0.2],
					[1129.0, 18.0, 0.13], [1868.0, 24.0, 0.09], [2941.0, 34.0, 0.06]]:
				var f: float = dados[0] * sorte.randf_range(0.97, 1.03)
				var g: float = dados[2] * (1.0 if f < 800.0 else b)
				tom(som, 0.0, f, dados[1], g)
				tom(som, ponta, f * 1.01, dados[1] * 1.2, g * 0.45)
		"molhado": # tapa na água, respingo, bolhas e a sola descolando
			batida(som, 0.0, 95.0, 38.0, 0.22 * peso)
			ruido(som, sorte, 0.0, 900.0 * b, 0.8, 0.003 * a, 34.0, 1.0)
			ruido(som, sorte, 0.008, 2000.0 * b, 0.7, 0.016 * a, 19.0, 0.42)
			ruido(som, sorte, ponta + 0.03, 3300.0 * b, 0.8, 0.03 * a, 16.0, 0.16)
			ruido(som, sorte, ponta + 0.05, 620.0 * b, 0.25, 0.03 * a, 26.0, 0.22)
			bolhas(som, sorte, 0.02, 0.3, 20, b, 0.17)
	return acabar(som)


# Ruído em torno de uma frequência (filtro de estado variável)
static func ruido(som: PackedFloat32Array, sorte: RandomNumberGenerator, inicio: float, freq: float,
		largura: float, ataque: float, queda: float, ganho: float) -> void:
	var f := 2.0 * sin(PI * minf(freq, 5000.0) / TAXA)
	var q := clampf(largura, 0.1, 1.2)
	var baixo := 0.0
	var faixa := 0.0
	var primeiro := int(inicio * TAXA)
	var sobe := 1.0 / maxf(1.0, ataque * TAXA)
	var cai := exp(-queda / TAXA)
	var nivel := ganho
	var entrada := 0.0
	for i in range(primeiro, som.size()):
		baixo += f * faixa
		faixa += f * (sorte.randf() * 2.0 - 1.0 - baixo - q * faixa)
		if entrada < 1.0:
			entrada = minf(1.0, entrada + sobe)
		else:
			nivel *= cai
			if nivel < 0.001:
				return
		som[i] += faixa * nivel * entrada


# Peso do corpo: grave que escorrega para baixo
static func batida(som: PackedFloat32Array, inicio: float, freq: float, queda: float, ganho: float) -> void:
	tom(som, inicio, freq * 1.7, queda, ganho, -6.0, 0.0025)


# Ressonância que some aos poucos; "sobe" é quanto o tom muda por segundo,
# em proporção, como numa bolha. Contas acumuladas, sem exp() por amostra.
static func tom(som: PackedFloat32Array, inicio: float, freq: float, queda: float, ganho: float,
		sobe: float = 0.0, ataque: float = 0.0007) -> void:
	var primeiro := int(inicio * TAXA)
	# Só até ficar inaudível
	var dura := minf(log(maxf(ganho, 0.002) / 0.001) / queda, 0.5 / maxf(-sobe, 0.01))
	var fim := mini(som.size(), primeiro + int(dura * TAXA))
	var passo := TAU * freq / TAXA
	var muda := passo * sobe / TAXA
	var cai := exp(-queda / TAXA)
	var sobe_nivel := 1.0 / (ataque * TAXA)
	var entrada := 0.0
	var fase := 0.0
	var nivel := ganho
	for i in range(primeiro, fim):
		if entrada < 1.0:
			entrada = minf(1.0, entrada + sobe_nivel)
			som[i] += sin(fase) * nivel * entrada
		else:
			som[i] += sin(fase) * nivel
		fase += passo
		passo += muda
		nivel *= cai


static func bolhas(som: PackedFloat32Array, sorte: RandomNumberGenerator, inicio: float, duracao: float,
		quantas: int, brilho: float, ganho: float) -> void:
	for n in quantas:
		var onde := sorte.randf() * sorte.randf() # mais delas no começo
		tom(som, inicio + onde * duracao, sorte.randf_range(420.0, 2400.0) * brilho,
			sorte.randf_range(45.0, 130.0), ganho * sorte.randf_range(0.3, 1.0) * (1.0 - onde * 0.6),
			sorte.randf_range(3.0, 14.0))


# Areia: estalinhos muito curtos
static func graos(som: PackedFloat32Array, sorte: RandomNumberGenerator, inicio: float, duracao: float,
		quantos: int, freq: float, ganho: float) -> void:
	for n in quantos:
		tom(som, inicio + sorte.randf() * duracao, freq * sorte.randf_range(0.5, 1.4),
			sorte.randf_range(500.0, 1100.0), ganho * sorte.randf_range(0.2, 1.0))


# Iguala o volume, limita o pico e fecha as pontas em zero
static func acabar(som: PackedFloat32Array) -> PackedFloat32Array:
	var soma := 0.0
	var pico := 0.0001
	for v in som:
		soma += v * v
		pico = maxf(pico, absf(v))
	var ganho := minf(ENERGIA / sqrt(maxf(soma / (TAXA * 0.58), 0.000001)), PICO / pico)
	var total := som.size()
	var saida := TAXA * 0.04
	for i in total:
		som[i] *= ganho * minf(1.0, i / 24.0) * minf(1.0, (total - 1 - i) / saida)
	return som


static func em_wav(som: PackedFloat32Array, taxa: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(som.size() * 2)
	for i in som.size():
		bytes.encode_s16(i * 2, int(clampf(som[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = taxa
	wav.data = bytes
	return wav
