extends RefCounted
# O que ela sabe de você. Os hábitos ficam em disco e valem para as próximas
# runs; "fugas" e a raiva são só da run atual.

const ARQUIVO := "user://criatura.cfg"
const VERSAO := 1
# O novo pesa mais que o velho, e por isso nenhuma soma cresce sem parar
const MANTEM_VIRADA := 0.98 # soma até 50
const MANTEM_FUGA := 0.85 # soma até 6,7
const MANTEM_FASE := 0.85 # truques que você parou de usar
const MAX_VIRADAS := 50.0
const MAX_FUGAS := 6.7
const MAX_RISCOS := 16.0
const MAX_DISTRACOES := 5.0
const JANELA := 240.0 # segundos de jogo que definem o seu ritmo

# ---------- só desta run ----------
static var fugas: Dictionary = {"correndo": 0, "agachado": 0, "longe": 0, "armario": 0}

# ---------- permanente ----------
static var tempo_total: float = 0.0 # para de contar em JANELA
static var taxa_correndo: float = 0.0
static var taxa_parada: float = 0.0
static var riscos: float = 0.0
static var distracoes: float = 0.0
# Para onde você costuma virar: -1 esquerda, 0 frente, 1 direita
static var viradas: Dictionary = {-1: 0.0, 0: 0.0, 1: 0.0}
# Como você costuma escapar dela
static var costume: Dictionary = {"correndo": 0.0, "agachado": 0.0, "longe": 0.0, "armario": 0.0}

static var carregada: bool = false
static var mudou: bool = false


static func zerar_run() -> void:
	fugas = {"correndo": 0, "agachado": 0, "longe": 0, "armario": 0}


static func zerar() -> void:
	zerar_run()
	tempo_total = 0.0
	taxa_correndo = 0.0
	taxa_parada = 0.0
	riscos = 0.0
	distracoes = 0.0
	viradas = {-1: 0.0, 0: 0.0, 1: 0.0}
	costume = {"correndo": 0.0, "agachado": 0.0, "longe": 0.0, "armario": 0.0}
	mudou = false


# ---------- disco ----------

static func carregar() -> void:
	if carregada:
		return
	carregada = true
	var config := ConfigFile.new()
	if not FileAccess.file_exists(ARQUIVO) or config.load(ARQUIVO) != OK:
		return
	if _numero(config, "memoria", "versao", 1000.0) != VERSAO:
		return
	tempo_total = _numero(config, "ritmo", "tempo", JANELA)
	taxa_correndo = _numero(config, "ritmo", "correndo", 1.0)
	taxa_parada = _numero(config, "ritmo", "parado", 1.0)
	riscos = _numero(config, "truques", "riscos", MAX_RISCOS)
	distracoes = _numero(config, "truques", "distracoes", MAX_DISTRACOES)
	for lado in viradas:
		viradas[lado] = _numero(config, "viradas", str(lado), MAX_VIRADAS)
	for como in costume:
		costume[como] = _numero(config, "fugas", como, MAX_FUGAS)


# Arquivo mexido ou estragado: valor ruim vira zero
static func _numero(config: ConfigFile, secao: String, chave: String, maximo: float) -> float:
	var valor: Variant = config.get_value(secao, chave, 0.0)
	if not (valor is float or valor is int) or not is_finite(valor):
		return 0.0
	return clampf(valor, 0.0, maximo)


static func salvar() -> void:
	if not mudou:
		return
	var config := ConfigFile.new()
	config.set_value("memoria", "versao", VERSAO)
	config.set_value("ritmo", "tempo", tempo_total)
	config.set_value("ritmo", "correndo", taxa_correndo)
	config.set_value("ritmo", "parado", taxa_parada)
	config.set_value("truques", "riscos", riscos)
	config.set_value("truques", "distracoes", distracoes)
	for lado in viradas:
		config.set_value("viradas", str(lado), viradas[lado])
	for como in costume:
		config.set_value("fugas", como, costume[como])
	# Troca o arquivo de uma vez: fechar no meio não estraga o antigo
	var novo := ARQUIVO + ".tmp"
	if config.save(novo) == OK and DirAccess.rename_absolute(novo, ARQUIVO) == OK:
		mudou = false


static func apagar() -> void:
	var run := fugas
	zerar()
	fugas = run # a raiva desta run continua
	carregada = true
	if FileAccess.file_exists(ARQUIVO):
		DirAccess.remove_absolute(ARQUIVO)


# ---------- anotações ----------

static func observar(delta: float, correndo: bool, rapidez: float) -> void:
	mudou = true
	tempo_total = minf(JANELA, tempo_total + delta)
	var peso := delta / maxf(tempo_total, delta)
	taxa_correndo = lerpf(taxa_correndo, 1.0 if correndo and rapidez > 0.5 else 0.0, peso)
	taxa_parada = lerpf(taxa_parada, 1.0 if rapidez < 0.3 else 0.0, peso)


static func anotar_virada(antes: Vector2i, agora: Vector2i) -> void:
	if agora == -antes: # meia-volta não é costume
		return
	for lado in viradas:
		viradas[lado] *= MANTEM_VIRADA
	if agora == antes:
		viradas[0] += 1.0
	elif agora == Vector2i(-antes.y, antes.x):
		viradas[1] += 1.0
	else:
		viradas[-1] += 1.0


static func anotar_fuga(como: String) -> void:
	mudou = true
	fugas[como] += 1
	for outro in costume:
		costume[outro] *= MANTEM_FUGA
	costume[como] += 1.0


static func anotar_risco() -> void:
	riscos = minf(MAX_RISCOS, riscos + 1.0)


static func anotar_distracao() -> void:
	mudou = true
	distracoes = minf(MAX_DISTRACOES, distracoes + 1.0)


# A cada fase, o que você deixou de fazer vai sumindo
static func envelhecer() -> void:
	riscos *= MANTEM_FASE
	distracoes *= MANTEM_FASE


# ---------- conclusões ----------

static func corredor() -> bool:
	return tempo_total > 40.0 and taxa_correndo > 0.2


static func cauteloso() -> bool:
	return tempo_total > 40.0 and taxa_parada > 0.3


static func riscador() -> bool:
	return riscos >= 8.0


# Cada vez que cai no truque do giz, confia menos nele
static func chance_de_cair() -> float:
	return maxf(0.25, 1.0 - distracoes * 0.2)


# Cada fuga num armário faz ela conferir mais os próximos
static func chance_armario() -> float:
	return minf(0.6, 0.1 + costume["armario"] * 0.15)


# Quanto da visão dela sobra quando você está agachado
static func visao_agachado() -> float:
	return minf(0.9, 0.6 + costume["agachado"] * 0.1)


static func virada_favorita() -> int:
	# Poucos dados: aposta em seguir reto
	if viradas[-1] + viradas[1] < 6.0:
		return 0
	var lado := 1 if viradas[1] >= viradas[-1] else -1
	return lado if viradas[lado] * 2.0 > viradas[0] else 0


# De 0 a 1: o quanto ela conhece você. Melhora os palpites, não a velocidade
static func familiaridade() -> float:
	var escapes: float = costume["correndo"] + costume["agachado"] + costume["longe"] + costume["armario"]
	var voltas: float = viradas[-1] + viradas[0] + viradas[1]
	return clampf(escapes / 6.0 * 0.6 + voltas / 45.0 * 0.4, 0.0, 1.0)


# De 0 a 1: cresce com as fases e a cada vez que você escapa nesta run
static func raiva(fase: int) -> float:
	var escapes: int = fugas["correndo"] + fugas["agachado"] + fugas["longe"] + fugas["armario"]
	return clampf((fase - 2) * 0.08 + escapes * 0.12, 0.0, 1.0)
