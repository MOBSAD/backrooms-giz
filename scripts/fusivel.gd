extends Area3D


func _ready() -> void:
	body_entered.connect(_quando_jogador_entrar)


func _quando_jogador_entrar(body: Node3D) -> void:
	if body is CharacterBody3D:
		var main = get_tree().get_first_node_in_group("main")

		if main:
			main.coletar_fusivel()

		queue_free()
