extends RayCast3D

@export var marca_scene: PackedScene
@export_range(0.1, 1.0) var opacidade_preview: float = 0.35

var angulo: float = 0.0 # direção da seta
var preview: Node3D

@onready var player: CharacterBody3D = $"../.."
@onready var inventario: Node = $"../../Inventario"


func _ready() -> void:
	add_exception(player)
	criar_preview()


func criar_preview() -> void:
	if marca_scene == null:
		push_error("Arraste Marca.tscn para 'Marca Scene' no RayCast3D.")
		return

	preview = marca_scene.instantiate()
	preview.top_level = true # não herda o movimento da câmera
	preview.visible = false
	add_child(preview)

	# Cópia do material para não deixar as marcas reais transparentes
	var malha: MeshInstance3D = preview.get_node("MeshInstance3D")
	var material: StandardMaterial3D = malha.get_active_material(0).duplicate()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color.a = opacidade_preview
	malha.material_override = material


func _process(_delta: float) -> void:
	if preview == null:
		return

	preview.visible = is_colliding() and pode_riscar()
	if preview.visible:
		preview.global_transform = calcular_transform()


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if not (event is InputEventMouseButton and event.pressed):
		return

	match event.button_index:
		MOUSE_BUTTON_LEFT:
			riscar()
		MOUSE_BUTTON_WHEEL_UP:
			angulo -= PI / 4
		MOUSE_BUTTON_WHEEL_DOWN:
			angulo += PI / 4


# Giz na mão e nada para interagir na mira
func pode_riscar() -> bool:
	var main := get_tree().get_first_node_in_group("main")
	if main.interacao and main.interacao.alvo:
		return false
	if not player.is_physics_processing(): # tela de troca de fase
		return false
	return inventario.mao == inventario.GIZ and inventario.giz > 0


# Usado pelo preview e pela marca, para os dois ficarem iguais
func calcular_transform() -> Transform3D:
	var normal := get_collision_normal()

	var cima := Vector3.UP
	if absf(normal.y) > 0.9:
		cima = -player.global_basis.z

	var lado := cima.cross(normal).normalized()
	var base := Basis(lado, normal.cross(lado), normal)
	base = Basis(normal, -angulo) * base

	return Transform3D(base, get_collision_point() + normal * 0.01)


func riscar() -> void:
	force_raycast_update()
	if preview == null or not is_colliding() or not pode_riscar():
		return
	if not inventario.usar_giz():
		return

	var alvo: Node = get_collider()
	var main := get_tree().get_first_node_in_group("main")
	if alvo in main.paredes.values() and not main.get_node("Mudança").travada(alvo):
		main.Estatisticas.paredes_travadas += 1

	var marca: Node3D = marca_scene.instantiate()
	marca.add_to_group("marca_jogador") # só as suas travam paredes
	alvo.add_child(marca)
	marca.global_transform = calcular_transform()
	var som: AudioStreamPlayer = player.get_node("SomRiscar")
	som.pitch_scale = randf_range(0.85, 1.15) # cada risco soa diferente
	som.play()
