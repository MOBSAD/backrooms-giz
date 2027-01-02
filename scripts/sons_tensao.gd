extends RefCounted
# Sons gerados em código: batimento e susto

const TAXA := 22050

static var prontos: Dictionary = {} # cada som é gerado uma vez só


static func _wav(amostras: PackedByteArray) -> AudioStreamWAV:
	var som := AudioStreamWAV.new()
	som.format = AudioStreamWAV.FORMAT_16_BITS
	som.mix_rate = TAXA
	som.data = amostras
	return som


# Duas pancadas graves: "tum-tum"
static func batimento() -> AudioStreamWAV:
	if prontos.has("batimento"):
		return prontos["batimento"]
	var dados := PackedByteArray()
	dados.resize(int(TAXA * 0.36) * 2)
	for i in dados.size() / 2:
		var t := float(i) / TAXA
		var v := sin(TAU * 58.0 * t) * exp(-t * 28.0)
		if t > 0.17:
			v += sin(TAU * 50.0 * t) * exp(-(t - 0.17) * 30.0) * 0.75
		dados.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	prontos["batimento"] = _wav(dados)
	return prontos["batimento"]


static func susto() -> AudioStreamWAV:
	if prontos.has("susto"):
		return prontos["susto"]
	var dados := PackedByteArray()
	dados.resize(int(TAXA * 0.8) * 2)
	for i in dados.size() / 2:
		var t := float(i) / TAXA
		var tom := signf(sin(TAU * (620.0 - 380.0 * t) * t))
		var v := (tom * 0.45 + randf_range(-0.55, 0.55)) * minf(1.0, (0.8 - t) * 4.0)
		dados.encode_s16(i * 2, int(v * 28000.0))
	prontos["susto"] = _wav(dados)
	return prontos["susto"]
