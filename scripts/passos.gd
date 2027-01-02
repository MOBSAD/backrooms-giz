extends AudioStreamPlayer

const SonsPassos := preload("res://scripts/sons_passos.gd")

var ultimo_passo: int = 0

@onready var player: CharacterBody3D = get_parent()
@onready var main: Node3D = player.get_parent()
@onready var ofegar: AudioStreamPlayer = $"../Ofegar"


func _process(_delta: float) -> void:
	# Um passo a cada ciclo do balanço da câmera
	var passo := int(player.fase_passo / PI)
	if passo != ultimo_passo:
		ultimo_passo = passo
		var jeito := "correr" if player.correndo else ("agachar" if player.agachado else "andar")
		SonsPassos.tocar(self, main.tema, jeito)
		if jeito != "agachar": # devagar, o chão do Vazio Azul não acende
			get_tree().call_group("vazio", "pisar", player.global_position, false)

	if player.exausto and not ofegar.playing:
		ofegar.play()
	elif not player.exausto and ofegar.playing:
		ofegar.stop()
