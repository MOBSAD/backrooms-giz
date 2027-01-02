extends Node3D
# Vazio Azul: para onde vai tudo o que o labirinto engole. Móveis de outros
# ambientes flutuam sem peso, e o chão acende onde alguém pisa: azul para você,
# vermelho para ela.

const Cenario := preload("res://scripts/cenario.gd")
const MAXIMO := 28
const ONDAS := 8 # igual ao piso.gdshader
const DURACAO := 2.0
const SOLTOS := ["mesa", "cadeira", "arquivo", "cama", "maca", "carteira", "poltrona", "manequim",
	"cone", "abajur", "caixas", "espreguicadeira", "soro", "banco", "pneus", "bebedouro"]

var flutuando: Array[Node3D] = []
var ondas: Array[Vector4] = []
var proxima: int = 0
var tempo: float = 0.0

@onready var main = get_parent()
@onready var chao: ShaderMaterial = main.materiais["chao"]


func _ready() -> void:
	add_to_group("vazio")
	ondas.resize(ONDAS)
	ondas.fill(Vector4(0, 0, -1, 0))
	chao.set_shader_parameter("ondas", ondas)
	var lugares: Array = main.passagens.keys()
	lugares.shuffle()
	for celula in lugares.slice(0, MAXIMO):
		var peca := Node3D.new()
		# Acima da cabeça, para não atrapalhar a passagem nem a visão
		peca.position = main.posicao_centro(celula) + Vector3(
			randf_range(-1.0, 1.0), randf_range(2.7, main.altura_parede - 0.9), randf_range(-1.0, 1.0)
		)
		peca.rotation = Vector3(randf_range(-0.9, 0.9), randf() * TAU, randf_range(-0.9, 0.9))
		peca.scale = Vector3.ONE * 0.8
		peca.set_meta("altura", peca.position.y)
		peca.set_meta("giro", Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)).normalized() * randf_range(0.05, 0.16))
		add_child(peca)
		Cenario._visual(peca, SOLTOS.pick_random(), main.altura_parede)
		flutuando.append(peca)


func _process(delta: float) -> void:
	tempo += delta
	for i in flutuando.size():
		var peca := flutuando[i]
		var giro: Vector3 = peca.get_meta("giro")
		peca.rotate(giro.normalized(), giro.length() * delta)
		peca.position.y = peca.get_meta("altura") + sin(tempo * 0.5 + i * 1.7) * 0.14

	var mudou := false
	for i in ONDAS:
		if ondas[i].z >= 0.0:
			ondas[i].z += delta
			if ondas[i].z >= DURACAO:
				ondas[i].z = -1.0
			mudou = true
	if mudou:
		chao.set_shader_parameter("ondas", ondas)


# Chamado a cada passo, seu ou dela
func pisar(onde: Vector3, criatura: bool) -> void:
	ondas[proxima] = Vector4(onde.x, onde.z, 0.0, 1.0 if criatura else 0.0)
	proxima = (proxima + 1) % ONDAS
