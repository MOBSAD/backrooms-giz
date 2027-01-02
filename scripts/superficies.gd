extends RefCounted
# Materiais de parede, chão, teto e luminária de cada tema

const PAREDE := preload("res://shaders/parede.gdshader")
const PISO := preload("res://shaders/piso.gdshader")
const LUMINARIA := preload("res://shaders/luminaria.gdshader")
const ESTRELAS := preload("res://shaders/estrelas.gdshader")
const RUIDO := preload("res://texturas/ruido.png")

# "bloco" em metros; sem ele a parede é de papel listrado
const PAREDES := {
	"papel": {"listras": 3.0},
	"azulejo": {"listras": 0.0, "bloco": Vector2(0.3, 0.3), "aspereza": 0.35},
	"blocos": {"listras": 0.0, "bloco": Vector2(0.4, 0.2)},
	"vazio": {"listras": 0.0, "bloco": Vector2(1.0, 1.0), "aspereza": 0.4, "neon": Color(0.2, 0.5, 1.0)},
	"placas": {"listras": 0.0, "bloco": Vector2(1.25, 1.1)},
}
const PISOS := {
	"carpete": {"fibra": 0.55, "sujeira": 0.35},
	"azulejo": {"placa": Vector2(0.5, 0.5), "junta": 0.006, "fibra": 0.1, "sujeira": 0.3, "aspereza": 0.3},
	"concreto": {"placa": Vector2(2.5, 2.5), "junta": 0.012, "fibra": 0.3, "sujeira": 0.45, "aspereza": 0.65},
	"vazio": {"placa": Vector2(1.0, 1.0), "junta": 0.01, "aspereza": 0.25, "neon": Color(0.2, 0.5, 1.0)},
	"forro": {"placa": Vector2(0.62, 1.25), "junta": 0.012, "fibra": 0.25, "sujeira": 0.2},
}
# Parede, chão e teto
const TEMAS := {
	"Escritório Amarelo": ["papel", "carpete", "forro"],
	"Porão de Concreto": ["placas", "concreto", "concreto"],
	"Ala Vermelha": ["papel", "carpete", "forro"],
	"Piscinas": ["azulejo", "azulejo", "forro"],
	"Hospital Abandonado": ["azulejo", "azulejo", "forro"],
	"Esgoto": ["blocos", "concreto", "concreto"],
	"Hotel Antigo": ["papel", "carpete", "forro"],
	"Vazio Azul": ["vazio", "vazio", "estrelas"],
	"Escola Abandonada": ["blocos", "azulejo", "forro"],
	"Estacionamento": ["placas", "concreto", "concreto"],
	"Shopping Abandonado": ["papel", "azulejo", "forro"],
	"Fábrica Desativada": ["blocos", "concreto", "concreto"],
	"Arquivo Subterrâneo": ["blocos", "concreto", "forro"],
}


static func criar(tema: Dictionary, altura: float, celula: float, origem: Vector3) -> Dictionary:
	var tipos: Array = TEMAS.get(tema["nome"], ["papel", "carpete", "forro"])
	var parede := _material(PAREDE, tema["parede"], PAREDES[tipos[0]])
	parede.set_shader_parameter("altura", altura)
	var quina := parede.duplicate() as ShaderMaterial
	quina.set_shader_parameter("quina", true)
	return {
		"parede": parede,
		"quina": quina,
		"chao": _piso(tema["chao"], PISOS[tipos[1]], celula, origem),
		"teto": _material(ESTRELAS, tema["teto"], {}) if tipos[2] == "estrelas" else _piso(tema["teto"], PISOS[tipos[2]], celula, origem),
	}


static func _material(shader: Shader, cor: Color, valores: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("tex_ruido", RUIDO)
	material.set_shader_parameter("cor", cor)
	for nome in valores:
		material.set_shader_parameter(nome, valores[nome])
	return material


static func _piso(cor: Color, valores: Dictionary, celula: float, origem: Vector3) -> ShaderMaterial:
	var material := _material(PISO, cor, valores)
	if valores.has("placa"):
		material.set_shader_parameter("placa", encaixar(valores["placa"], celula))
		material.set_shader_parameter("origem", Vector2(origem.x, origem.z))
	return material


# Número ímpar de placas por célula: sempre há uma no centro, onde fica a luminária
static func encaixar(placa: Vector2, celula: float) -> Vector2:
	return Vector2(
		celula / (2.0 * roundf((celula / placa.x - 1.0) / 2.0) + 1.0),
		celula / (2.0 * roundf((celula / placa.y - 1.0) / 2.0) + 1.0)
	)


# Todas as luminárias num desenho só; cada lâmpada controla o brilho da sua
static func luminarias(total: int, cor: Color, celula: float) -> MultiMeshInstance3D:
	var tamanho := encaixar(PISOS["forro"]["placa"], celula)
	var malha := BoxMesh.new()
	malha.size = Vector3(tamanho.x, 0.06, tamanho.y)
	var material := ShaderMaterial.new()
	material.shader = LUMINARIA
	material.set_shader_parameter("cor", cor)
	material.set_shader_parameter("tamanho", tamanho)
	malha.material = material
	var grupo := MultiMesh.new()
	grupo.transform_format = MultiMesh.TRANSFORM_3D
	grupo.use_custom_data = true
	grupo.mesh = malha
	grupo.instance_count = total
	var visual := MultiMeshInstance3D.new()
	visual.name = "Luminarias"
	visual.multimesh = grupo
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return visual
