extends RefCounted
# Seus hábitos. "static" mantém de uma fase para a outra; uma run nova zera.

static var tempo_total: float = 0.0
static var tempo_correndo: float = 0.0
static var tempo_parado: float = 0.0
static var riscos: int = 0
static var distracoes: int = 0
# Para onde você costuma virar: -1 esquerda, 0 frente, 1 direita
static var viradas: Dictionary = {-1: 0, 0: 0, 1: 0}
# Como você já escapou dela
static var fugas: Dictionary = {"correndo": 0, "agachado": 0, "longe": 0, "armario": 0}


static func zerar() -> void:
	tempo_total = 0.0
	tempo_correndo = 0.0
	tempo_parado = 0.0
	riscos = 0
	distracoes = 0
	viradas = {-1: 0, 0: 0, 1: 0}
	fugas = {"correndo": 0, "agachado": 0, "longe": 0, "armario": 0}


static func observar(delta: float, correndo: bool, rapidez: float) -> void:
	tempo_total += delta
	if correndo and rapidez > 0.5:
		tempo_correndo += delta
	elif rapidez < 0.3:
		tempo_parado += delta


static func corredor() -> bool:
	return tempo_total > 40.0 and tempo_correndo / tempo_total > 0.2


static func cauteloso() -> bool:
	return tempo_total > 40.0 and tempo_parado / tempo_total > 0.3


static func riscador() -> bool:
	return riscos >= 8


# Cada vez que cai no truque do giz, confia menos nele
static func chance_de_cair() -> float:
	return maxf(0.25, 1.0 - distracoes * 0.2)


# Cada fuga num armário faz ela conferir mais os próximos
static func chance_armario() -> float:
	return minf(0.6, 0.1 + fugas["armario"] * 0.15)


static func anotar_virada(antes: Vector2i, agora: Vector2i) -> void:
	if agora == antes:
		viradas[0] += 1
	elif agora == Vector2i(-antes.y, antes.x):
		viradas[1] += 1
	elif agora == Vector2i(antes.y, -antes.x):
		viradas[-1] += 1


static func virada_favorita() -> int:
	# Poucos dados: aposta em seguir reto
	if viradas[-1] + viradas[1] < 6:
		return 0
	var lado := 1 if viradas[1] >= viradas[-1] else -1
	return lado if viradas[lado] * 2 > viradas[0] else 0


# De 0 a 1: cresce com as fases e a cada vez que você escapa
static func raiva(fase: int) -> float:
	var escapes: int = fugas["correndo"] + fugas["agachado"] + fugas["longe"] + fugas["armario"]
	return clampf((fase - 2) * 0.08 + escapes * 0.12, 0.0, 1.0)


static func o_que_aprendeu() -> String:
	if fugas["armario"] >= 2:
		return "Ela aprendeu a olhar dentro dos armários."
	if fugas["agachado"] >= 2:
		return "Ela aprendeu a procurar embaixo."
	if virada_favorita() != 0:
		return "Ela sabe para que lado você costuma virar."
	if corredor():
		return "Ela lembra que você corre."
	if cauteloso():
		return "Ela lembra que você espera parado."
	if riscador():
		return "Ela aprendeu a seguir seus riscos."
	if distracoes >= 2:
		return "Ela já conhece o truque do giz."
	return ""
