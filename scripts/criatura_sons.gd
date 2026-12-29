extends RefCounted
# Sons gerados em código: "onda" recebe o tempo e devolve de -1 a 1


static var prontos: Dictionary = {} # cada som é gerado uma vez só


static func guardado(nome: String, duracao: float, onda: Callable) -> AudioStreamWAV:
	if not prontos.has(nome):
		prontos[nome] = gerar(duracao, onda)
	return prontos[nome]


static func gerar(duracao: float, onda: Callable) -> AudioStreamWAV:
	var taxa := 22050
	var dados := PackedByteArray()
	for i in int(taxa * duracao):
		var valor: float = onda.call(float(i) / taxa)
		dados.append(int(clampf(valor, -1.0, 1.0) * 100.0) & 0xFF)
	var audio := AudioStreamWAV.new()
	audio.mix_rate = taxa
	audio.data = dados
	return audio


# Achou você
static func grito() -> AudioStreamWAV:
	return guardado("grito", 0.9, func(t: float):
		var volta := fmod(t * (420.0 - t * 180.0), 1.0) - 0.5
		return (volta + randf_range(-0.5, 0.5)) * minf(t * 12.0, 1.0) * (1.0 - t / 0.9))


# Desconfiou
static func estalos() -> AudioStreamWAV:
	return guardado("estalos", 0.6, func(t: float):
		return randf_range(-1.0, 1.0) * exp(-fmod(t, 0.11) * 130.0))


# Desistiu
static func lamento() -> AudioStreamWAV:
	return guardado("lamento", 1.4, func(t: float):
		return sin(TAU * (150.0 - t * 45.0) * t + sin(t * 30.0) * 1.5) * sin(PI * t / 1.4) * 0.7)


# Achou graça de você
static func risada() -> AudioStreamWAV:
	return guardado("risada", 1.1, func(t: float):
		var pulso := pow(maxf(0.0, sin(TAU * 5.5 * t)), 2.0)
		var tom := fmod(t * (190.0 - t * 60.0), 1.0) - 0.5
		return (tom * 1.4 + randf_range(-0.25, 0.25)) * pulso * (1.0 - t / 1.1))


# Giz batendo
static func batida() -> AudioStreamWAV:
	return guardado("batida", 0.18, func(t: float):
		return randf_range(-1.0, 1.0) * exp(-t * 45.0) + sin(TAU * 900.0 * t) * exp(-t * 30.0) * 0.5)
