extends Node3D

const ALCANCE_MIRA := 12.0
const DISTANCIA_PERTO := 2.5

static var bip: AudioStreamWAV

var cabeca := Node3D.new()
var led_material := StandardMaterial3D.new()
var som := AudioStreamPlayer3D.new()
var ativo: bool = true


# O +Z do nó aponta para fora da parede
func spawn(posicao: Vector3, normal: Vector3) -> void:
	global_transform = Transform3D(Basis.looking_at(-normal), posicao)


func limpar() -> void:
	queue_free()


func _ready() -> void:
	var escuro := StandardMaterial3D.new()
	escuro.albedo_color = Color(0.12, 0.12, 0.13)
	led_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led_material.albedo_color = Color(1, 0.05, 0.05)

	caixa(self, Vector3(0.08, 0.08, 0.2), Vector3(0, 0, 0.1), escuro) # suporte
	add_child(cabeca)
	cabeca.position.z = 0.24
	caixa(cabeca, Vector3(0.18, 0.16, 0.28), Vector3.ZERO, escuro) # corpo
	caixa(cabeca, Vector3(0.05, 0.05, 0.02), Vector3(0, 0, 0.15), led_material) # LED

	if bip == null:
		bip = criar_bip()
	som.stream = bip
	add_child(som)


func caixa(pai: Node3D, tamanho: Vector3, posicao: Vector3, material: Material) -> void:
	var malha := BoxMesh.new()
	malha.size = tamanho
	malha.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = malha
	visual.position = posicao
	pai.add_child(visual)


# Dois tons descendentes, gerados em código
static func criar_bip() -> AudioStreamWAV:
	var taxa := 22050
	var dados := PackedByteArray()
	for i in int(taxa * 0.18):
		var frequencia := 1400.0 if i < taxa * 0.09 else 700.0
		dados.append(int(sin(TAU * frequencia * i / taxa) * 50.0) & 0xFF)
	var audio := AudioStreamWAV.new()
	audio.mix_rate = taxa
	audio.data = dados
	return audio


func _physics_process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not ativo or camera == null:
		return

	var local := to_local(camera.global_position) - cabeca.position
	var giro := clampf(atan2(local.x, local.z), -1.3, 1.3)
	cabeca.rotation.y = lerp_angle(cabeca.rotation.y, giro, 1.0 - exp(-1.5 * delta))

	var ate := cabeca.global_position - camera.global_position
	var distancia := ate.length()
	var mirando := distancia < ALCANCE_MIRA and (-camera.global_basis.z).angle_to(ate) < deg_to_rad(5.0)
	if (mirando or distancia < DISTANCIA_PERTO) and a_vista(camera, distancia):
		desarmar()


func a_vista(camera: Camera3D, distancia: float) -> bool:
	var raio := PhysicsRayQueryParameters3D.create(camera.global_position, cabeca.global_position)
	var jogador := get_tree().get_first_node_in_group("player") as CollisionObject3D
	raio.exclude = [jogador.get_rid()]
	var batida := get_world_3d().direct_space_state.intersect_ray(raio)
	return batida.is_empty() or camera.global_position.distance_to(batida["position"]) > distancia - 0.3


func desarmar() -> void:
	ativo = false
	led_material.albedo_color = Color(0.08, 0.0, 0.0)
	som.play()
