extends Area3D

@export var usos: int = 1 # riscos que cada giz dá


func _ready() -> void:
	body_entered.connect(_ao_entrar)


func _ao_entrar(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	var inventario := body.get_node_or_null("Inventario")
	if inventario:
		inventario.adicionar_giz(usos)
		queue_free()
