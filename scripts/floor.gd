extends StaticBody3D

func _ready() -> void:
	var tamanho := Vector3(20.0, 0.2, 20.0)

	var malha := BoxMesh.new()
	malha.size = tamanho

	var visual := MeshInstance3D.new()
	visual.mesh = malha
	add_child(visual)

	var forma := BoxShape3D.new()
	forma.size = tamanho

	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	add_child(colisao)
