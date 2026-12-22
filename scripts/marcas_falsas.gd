extends Node

@export var marca_scene: PackedScene
@export var fase_minima: int = 2
@export var intervalo_min: float = 20.0
@export var intervalo_max: float = 40.0
@export var maximo_por_fase: int = 5
@export var altura_marca: float = 1.4

var criadas: int = 0
var relogio: Timer

@onready var main = get_parent()
@onready var som: AudioStreamPlayer3D = $SomRisco

func _ready() -> void:
	relogio = Timer.new()
	relogio.one_shot = true
	relogio.timeout.connect(_ao_disparar)
	add_child(relogio)
	agendar()


func agendar() -> void:
	var fator: float = main.Modificadores.para_fase(main.fase)["intervalo_marcas"]
	relogio.start(randf_range(intervalo_min, intervalo_max) * fator)


func _ao_disparar() -> void:
	if main.fase >= fase_minima and criadas < maximo_por_fase + main.mods["marcas"]:
		criar_marca()
	agendar()


func criar_marca() -> void:
	if marca_scene == null:
		push_error("Arraste Marca.tscn para 'Marca Scene' no MarcasFalsas.")
		return

	var camera := get_viewport().get_camera_3d()

	# Só paredes distantes e fora da tela
	var escondidas: Array = main.paredes.values().filter(
		func(p):
			var longe: bool = camera.global_position.distance_to(p.global_position) > main.tamanho_celula * 1.5
			return longe and not camera.is_position_in_frustum(p.global_position)
	)
	if escondidas.is_empty():
		return

	var parede: Node3D = escondidas.pick_random()
	var lado: float = [-1.0, 1.0].pick_random()
	var folga: float = main.tamanho_celula * 0.15

	var marca: Node3D = marca_scene.instantiate()
	# Posição local: a marca acompanha a parede se ela mudar
	marca.position = Vector3(
		randf_range(-folga, folga),
		altura_marca - main.altura_parede / 2.0,
		lado * (main.ESPESSURA / 2.0 + 0.01)
	)
	marca.rotation = Vector3(0, 0.0 if lado > 0 else PI, randi_range(0, 7) * PI / 4)
	parede.add_child(marca)
	criadas += 1

	som.global_position = marca.global_position
	som.pitch_scale = randf_range(0.75, 0.95) # mais grave que o seu risco
	som.play()
