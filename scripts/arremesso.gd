extends Node
# Jogar um giz: o barulho onde ele cai pode distrair a criatura

const Sons := preload("res://scripts/criatura_sons.gd")
const FORCA := 12.0
const GRAVIDADE := 9.8

var giz: MeshInstance3D # o que está no ar
var velocidade: Vector3
var estalo := AudioStreamPlayer3D.new()

@onready var main = get_parent()
@onready var player: CharacterBody3D = main.get_node("Player")
@onready var inventario: Node = player.get_node("Inventario")


func _ready() -> void:
	if not InputMap.has_action("jogar"):
		InputMap.add_action("jogar")
		var tecla := InputEventKey.new()
		tecla.physical_keycode = KEY_G
		InputMap.action_add_event("jogar", tecla)
	estalo.stream = Sons.batida()
	estalo.max_distance = 35.0
	estalo.volume_db = 6.0
	add_child(estalo)


func pode_jogar() -> bool:
	return (
		giz == null and player.esconderijo == null and not main.terminou and player.is_physics_processing()
		and inventario.mao == inventario.GIZ and inventario.giz > 0
	)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("jogar"):
		jogar()


func jogar() -> void:
	if not pode_jogar() or not inventario.usar_giz():
		return
	var malha := CylinderMesh.new()
	malha.top_radius = 0.02
	malha.bottom_radius = 0.02
	malha.height = 0.14
	var branco := StandardMaterial3D.new()
	branco.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	branco.albedo_color = Color(0.85, 0.85, 0.8)
	malha.material = branco

	var camera := get_viewport().get_camera_3d()
	giz = MeshInstance3D.new()
	giz.mesh = malha
	add_child(giz)
	# Sai da própria câmera, para não nascer do outro lado de uma parede
	giz.global_position = camera.global_position
	velocidade = -camera.global_basis.z * FORCA + Vector3.UP * 2.0


func _physics_process(delta: float) -> void:
	if giz == null:
		return
	velocidade.y -= GRAVIDADE * delta
	var de := giz.global_position
	var ate := de + velocidade * delta

	var raio := PhysicsRayQueryParameters3D.create(de, ate)
	raio.exclude = [player.get_rid()]
	raio.collision_mask = 1
	var toque := giz.get_world_3d().direct_space_state.intersect_ray(raio)
	if not toque.is_empty():
		cair(toque["position"] + toque["normal"] * 0.4)
	elif ate.y < -1.0:
		cair(de)
	else:
		giz.global_position = ate
		giz.rotate_x(delta * 14.0)


func cair(onde: Vector3) -> void:
	giz.queue_free()
	giz = null
	estalo.global_position = onde
	estalo.play()
	get_tree().call_group("criatura", "ouvir_impacto", onde)
	get_tree().call_group("carro", "ouvir_impacto", onde)
