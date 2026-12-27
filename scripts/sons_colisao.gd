extends RefCounted
# Um som de pancada para cada material, gerado em código

const TAXA := 22050
# frequências (Hz), queda, chiado, abafamento (0 = nenhum)
const MATERIAIS := {
	"madeira": [[180.0, 410.0], 26.0, 0.35, 0.5],
	"metal": [[523.0, 1367.0, 2210.0], 7.0, 0.08, 0.0],
	"papelao": [[95.0], 30.0, 1.0, 0.85],
	"tecido": [[70.0], 22.0, 0.5, 0.93],
	"plastico": [[320.0, 690.0], 38.0, 0.2, 0.3],
	"borracha": [[85.0, 130.0], 18.0, 0.1, 0.8],
	"cristal": [[1480.0, 2350.0, 3120.0], 5.0, 0.03, 0.0],
}

static var prontos: Dictionary = {}


static func som(material: String) -> AudioStreamWAV:
	if prontos.has(material):
		return prontos[material]
	var dados: Array = MATERIAIS[material]
	var bytes := PackedByteArray()
	bytes.resize(int(TAXA * 0.6) * 2)
	var chiado := 0.0
	for i in bytes.size() / 2:
		var t := float(i) / TAXA
		var tom := 0.0
		for f in dados[0]:
			tom += sin(TAU * f * t)
		tom /= dados[0].size()
		chiado = lerpf(randf_range(-1.0, 1.0), chiado, dados[3])
		var v: float = (tom + chiado * dados[2] * 2.0) * exp(-t * dados[1])
		bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = TAXA
	wav.data = bytes
	prontos[material] = wav
	return wav


# Arrasto: o mesmo material, em pancadinhas curtas repetidas
static func arrasto(material: String) -> AudioStreamWAV:
	var base := som(material)
	var wav := AudioStreamWAV.new()
	wav.format = base.format
	wav.mix_rate = TAXA
	var pedaco := base.data.slice(0, int(TAXA * 0.09) * 2)
	wav.data = pedaco
	wav.loop_mode = AudioStreamWAV.LOOP_PINGPONG
	wav.loop_end = pedaco.size() / 2
	return wav
