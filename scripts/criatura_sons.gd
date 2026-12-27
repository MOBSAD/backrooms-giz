extends RefCounted
# Sons gerados em código: "onda" recebe o tempo e devolve de -1 a 1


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
	return gerar(0.9, func(t: float):
		var volta := fmod(t * (420.0 - t * 180.0), 1.0) - 0.5
		return (volta + randf_range(-0.5, 0.5)) * minf(t * 12.0, 1.0) * (1.0 - t / 0.9))


# Desconfiou
static func estalos() -> AudioStreamWAV:
	return gerar(0.6, func(t: float):
		return randf_range(-1.0, 1.0) * exp(-fmod(t, 0.11) * 130.0))


# Desistiu
static func lamento() -> AudioStreamWAV:
	return gerar(1.4, func(t: float):
		return sin(TAU * (150.0 - t * 45.0) * t + sin(t * 30.0) * 1.5) * sin(PI * t / 1.4) * 0.7)


# Giz batendo
static func batida() -> AudioStreamWAV:
	return gerar(0.18, func(t: float):
		return randf_range(-1.0, 1.0) * exp(-t * 45.0) + sin(TAU * 900.0 * t) * exp(-t * 30.0) * 0.5)
