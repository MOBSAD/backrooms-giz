extends Area3D


func _ready() -> void:
	add_to_group("interagivel")


func texto(_inventario: Node) -> String:
	return "pegar fusível"


func tempo() -> float:
	return 0.0


func interagir(inventario: Node) -> void:
	inventario.adicionar_fusivel()
	get_tree().get_first_node_in_group("main").coletar_fusivel()
	queue_free()
