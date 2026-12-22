extends AudioStreamPlayer

var ultimo_passo: int = 0

@onready var player: CharacterBody3D = get_parent()
@onready var ofegar: AudioStreamPlayer = $"../Ofegar"


func _process(_delta: float) -> void:
	# Um passo a cada ciclo do balanço da câmera
	var passo := int(player.fase_passo / PI)
	if passo != ultimo_passo:
		ultimo_passo = passo
		pitch_scale = randf_range(0.9, 1.1) # evita som repetitivo
		play()

	if player.exausto and not ofegar.playing:
		ofegar.play()
	elif not player.exausto and ofegar.playing:
		ofegar.stop()
