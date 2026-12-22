extends OmniLight3D

@onready var zumbido: AudioStreamPlayer3D = $Zumbido


func _ready() -> void:
	add_to_group("lampadas")
	# Começa em ponto aleatório para as lâmpadas não soarem iguais
	if zumbido.stream:
		zumbido.play(randf() * zumbido.stream.get_length())


func piscar(duracao: float = 3.0) -> void:
	var energia := light_energy
	var tempo := 0.0

	while tempo < duracao:
		var espera := randf_range(0.05, 0.2)
		light_energy = energia * randf_range(0.05, 1.0)
		await get_tree().create_timer(espera).timeout
		tempo += espera

	light_energy = energia

func ligar(acesa: bool) -> void:
	visible = acesa
	zumbido.stream_paused = not acesa # o silêncio faz parte do susto
