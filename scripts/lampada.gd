extends OmniLight3D

@onready var zumbido: AudioStreamPlayer3D = $Zumbido


func _ready() -> void:
	add_to_group("lampadas")
	# Começa em ponto aleatório para as lâmpadas não soarem iguais
	if zumbido.stream:
		zumbido.play(randf() * zumbido.stream.get_length())

	# Quem chama atualizar_zumbido() é o relógio único do Main
	zumbido.stream_paused = true


func atualizar_zumbido() -> void:
	var camera := get_viewport().get_camera_3d()
	var perto := camera != null and global_position.distance_to(camera.global_position) < 12.0
	zumbido.stream_paused = not (visible and perto) # o silêncio faz parte do susto


func piscar(duracao: float = 3.0) -> void:
	var energia := light_energy
	var tempo := 0.0

	while tempo < duracao:
		var espera := randf_range(0.05, 0.2)
		light_energy = energia * randf_range(0.05, 1.0)
		await get_tree().create_timer(espera, false).timeout # para junto com a pausa
		tempo += espera

	light_energy = energia

func ligar(acesa: bool) -> void:
	visible = acesa
	atualizar_zumbido()
