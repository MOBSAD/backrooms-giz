extends RefCounted
# Seus hábitos. "static" mantém de uma fase para a outra; uma run nova zera.

static var tempo_total: float = 0.0
static var tempo_correndo: float = 0.0
static var tempo_parado: float = 0.0
static var riscos: int = 0
static var distracoes: int = 0


static func zerar() -> void:
	tempo_total = 0.0
	tempo_correndo = 0.0
	tempo_parado = 0.0
	riscos = 0
	distracoes = 0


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


static func o_que_aprendeu() -> String:
	if corredor():
		return "Ela lembra que você corre."
	if cauteloso():
		return "Ela lembra que você espera parado."
	if riscador():
		return "Ela aprendeu a seguir seus riscos."
	if distracoes >= 2:
		return "Ela já conhece o truque do giz."
	return ""
