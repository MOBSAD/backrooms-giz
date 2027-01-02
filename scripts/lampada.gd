extends OmniLight3D

var acesa: bool = true # falso só no apagão
var perto: bool = true # longe ela é desligada, mas continua "acesa" para o jogo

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
	var audivel := camera != null and global_position.distance_to(camera.global_position) < 12.0
	zumbido.stream_paused = not (acesa and audivel) # o silêncio faz parte do susto


func piscar(duracao: float = 3.0) -> void:
	var energia := light_energy
	var tempo := 0.0

	while tempo < duracao:
		var espera := randf_range(0.05, 0.2)
		light_energy = energia * randf_range(0.05, 1.0)
		await get_tree().create_timer(espera, false).timeout # para junto com a pausa
		tempo += espera

	light_energy = energia

func ligar(ligada: bool) -> void:
	acesa = ligada
	visible = acesa and perto
	atualizar_zumbido()


# Invisível, a luz não custa nada para a placa de vídeo
func aproximar(esta_perto: bool) -> void:
	perto = esta_perto
	visible = acesa and perto
