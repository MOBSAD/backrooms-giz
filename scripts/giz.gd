extends Area3D

@export var usos: int = 1 # riscos que cada giz dá


func _ready() -> void:
	add_to_group("interagivel")


func texto(_inventario: Node) -> String:
	return "pegar giz"


func tempo() -> float:
	return 0.0


func interagir(inventario: Node) -> void:
	inventario.adicionar_giz(usos)
	queue_free()
