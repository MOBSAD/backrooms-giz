extends Node3D

var material := StandardMaterial3D.new()
var letreiro := Label3D.new()
var colocados: int = 0

@onready var main = get_parent()


func _ready() -> void:
	add_to_group("interagivel")
	material.albedo_color = Color(0.8, 0.1, 0.05)
	material.emission_enabled = true
	material.emission = material.albedo_color

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.2, 0.22, 0.22)
	caixa(Vector3(1.1, 1.0, 0.12), Vector3.ZERO, metal)
	caixa(Vector3(0.8, 0.12, 0.04), Vector3(0, 0.3, 0.08), material)

	letreiro.position = Vector3(0, 0.68, 0.05)
	letreiro.font_size = 48
	add_child(letreiro)
	atualizar()


func caixa(tamanho: Vector3, posicao: Vector3, mat: Material) -> void:
	var malha := BoxMesh.new()
	malha.size = tamanho
	malha.material = mat
	var visual := MeshInstance3D.new()
	visual.mesh = malha
	visual.position = posicao
	add_child(visual)


func atualizar() -> void:
	letreiro.text = "SAIDA %d/%d" % [colocados, main.quantidade_fusiveis]


func texto(inventario: Node) -> String:
	if inventario.fusiveis == 0:
		return "painel da saída (sem fusíveis)"
	if inventario.mao != inventario.FUSIVEL:
		return "painel da saída (segure o fusível na mão)"
	return "colocar fusíveis"


func tempo() -> float:
	var inventario: Node = main.get_node("Player/Inventario")
	if inventario.fusiveis == 0 or inventario.mao != inventario.FUSIVEL:
		return -1.0
	return 3.0


func interagir(inventario: Node) -> void:
	colocados += inventario.entregar_fusiveis()
	main.get_node("SomFusivel").play()
	atualizar()

	if colocados >= main.quantidade_fusiveis:
		material.albedo_color = Color(0.1, 1.0, 0.3)
		material.emission = material.albedo_color
		main.concluir_fase()
	else:
		main.mensagem.text = "Faltam %d fusíveis no painel." % (main.quantidade_fusiveis - colocados)
