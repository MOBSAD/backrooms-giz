extends Node
# Segurar e arrastar móveis: E no PC, botão Arrastar no celular (liga e desliga)

const Sons := preload("res://scripts/sons_colisao.gd")
const ALCANCE := 2.2

var main: Node3D
var player: CharacterBody3D
var mirando: StaticBody3D
var preso: StaticBody3D
var distancia: float = 1.0
var som := AudioStreamPlayer.new()
var dica := Label.new()


func _ready() -> void:
	main = get_parent()
	player = main.get_node("Player")
	add_child(som)
	som.volume_db = -6.0
	var camada := CanvasLayer.new()
	add_child(camada)
	camada.add_child(dica)
	dica.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dica.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dica.offset_top = 60


func pode() -> bool:
	return preso != null or mirando != null


func alternar() -> void:
	if preso:
		soltar()
	elif mirando:
		preso = mirando
		var movel: Node3D = preso.get_parent()
		var d := movel.global_position - player.global_position
		distancia = maxf(Vector2(d.x, d.z).length(), 1.1)
		player.add_collision_exception_with(preso)
		player.arrastando = true
		som.stream = Sons.arrasto(preso.get_meta("material"))


func soltar() -> void:
	if preso:
		player.remove_collision_exception_with(preso)
	preso = null
	player.arrastando = false
	som.stop()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		alternar()


func _physics_process(_delta: float) -> void:
	if main.terminou or not player.is_physics_processing():
		soltar()
		mirando = null
		dica.text = ""
		return
	mirando = procurar()
	var toque := DisplayServer.is_touchscreen_available()
	if preso:
		mover()
		dica.text = "" if toque else "E: soltar"
	else:
		dica.text = "E: arrastar" if mirando and not toque else ""


func procurar() -> StaticBody3D:
	var camera: Camera3D = player.get_node("Camera3D")
	var de := camera.global_position
	var raio := PhysicsRayQueryParameters3D.create(de, de - camera.global_basis.z * ALCANCE, 3)
	raio.exclude = [player.get_rid()]
	var achado := player.get_world_3d().direct_space_state.intersect_ray(raio)
	if achado and achado.collider is StaticBody3D and achado.collider.has_meta("material"):
		return achado.collider
	return null


# O móvel vai à sua frente, sem atravessar paredes
func mover() -> void:
	var movel: Node3D = preso.get_parent()
	var frente := -player.global_basis.z
	var alvo := player.global_position + Vector3(frente.x, 0, frente.z).normalized() * distancia
	alvo.y = movel.global_position.y
	if movel.global_position.distance_to(player.global_position) > 3.0:
		soltar() # ficou preso em algum canto
		return
	var antes := movel.global_position
	var passo := antes.move_toward(alvo, 0.06)
	if livre(passo):
		movel.global_position = passo
	elif livre(Vector3(passo.x, antes.y, antes.z)): # desliza pela parede
		movel.global_position.x = passo.x
	elif livre(Vector3(antes.x, antes.y, passo.z)):
		movel.global_position.z = passo.z
	if movel.global_position.distance_to(antes) > 0.005:
		player.batida = 0.3 # arrastar faz barulho: ela ouve
		if not som.playing:
			som.play()
	else:
		som.stop()


func livre(onde: Vector3) -> bool:
	var forma: CollisionShape3D = preso.get_child(0)
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma.shape
	var xf := forma.global_transform
	xf.origin += onde - (preso.get_parent() as Node3D).global_position
	xf.origin.y += 0.05 # não conta o chão
	consulta.transform = xf.orthonormalized()
	consulta.collision_mask = 3 # paredes e outros móveis
	consulta.exclude = [player.get_rid(), preso.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(consulta, 1).is_empty()
