extends RefCounted

# "static" mantém os valores entre as fases
static var tempo: float = 0.0
static var paredes_travadas: int = 0
static var fusiveis: int = 0


static func zerar() -> void:
	tempo = 0.0
	paredes_travadas = 0
	fusiveis = 0


static func resumo(fase: int, recorde: int) -> String:
	var s := int(tempo)
	return "Fim da run\n\nFase: %d  |  Recorde: %d\nTempo: %02d:%02d\nParedes travadas: %d\nFusíveis: %d" % [
		fase, recorde, s / 60, s % 60, paredes_travadas, fusiveis
	]
