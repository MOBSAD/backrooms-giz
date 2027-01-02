extends Node3D

const ALCANCE_MIRA := 12.0
const DISTANCIA_PERTO := 2.5

const Cenario := preload("res://scripts/cenario.gd")
const BEGE := Color(0.66, 0.63, 0.54, 0.55)

static var bip: AudioStreamWAV
static var malha_base: ArrayMesh
static var malha_cabeca: ArrayMesh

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
	led_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led_material.albedo_color = Color(1, 0.05, 0.05)
	if malha_base == null:
		criar_malhas()
	visual(self, malha_base)
	add_child(cabeca)
	cabeca.position = Vector3(0, -0.02, 0.27)
	visual(cabeca, malha_cabeca)
	var ponto := SphereMesh.new()
	ponto.radius = 0.012
	ponto.height = 0.024
	ponto.radial_segments = 8
	ponto.rings = 4
	ponto.material = led_material
	visual(cabeca, ponto).position = Vector3(0.05, 0.035, 0.172)

	if bip == null:
		bip = criar_bip()
	som.stream = bip
	add_child(som)


func visual(pai: Node3D, malha: Mesh) -> MeshInstance3D:
	var novo := MeshInstance3D.new()
	novo.mesh = malha
	pai.add_child(novo)
	return novo


# Câmera de segurança antiga: placa na parede, braço, corpo com viseira e lente
static func criar_malhas() -> void:
	var o := Node3D.new()
	Cenario._cx(o, Vector3(0.17, 0.2, 0.035), Vector3(0, 0.03, 0.017), BEGE.darkened(0.15))
	for x in [-0.06, 0.06]:
		for y in [-0.045, 0.105]:
			Cenario._cil(o, 0.009, 0.012, Vector3(x, y, 0.037), Cenario.ESCURO).rotation.x = PI / 2.0
	Cenario._cil(o, 0.024, 0.2, Vector3(0, 0.075, 0.12), BEGE).rotation.x = PI / 2.0
	Cenario._cil(o, 0.034, 0.06, Vector3(0, 0.075, 0.25), Cenario.METAL)
	Cenario._cil(o, 0.02, 0.06, Vector3(0, 0.055, 0.27), Cenario.METAL)
	Cenario._cil(o, 0.008, 0.24, Vector3(0.045, 0.0, 0.1), Cenario.ESCURO).rotation.x = 1.25 # fio
	malha_base = Cenario._fundir(o)
	o.free()

	o = Node3D.new()
	Cenario._cx(o, Vector3(0.15, 0.13, 0.3), Vector3.ZERO, BEGE)
	Cenario._cx(o, Vector3(0.18, 0.016, 0.38), Vector3(0, 0.078, 0.03), BEGE.lightened(0.15)) # viseira
	for x in [-0.085, 0.085]:
		Cenario._cx(o, Vector3(0.01, 0.045, 0.36), Vector3(x, 0.06, 0.03), BEGE.lightened(0.1))
	Cenario._cx(o, Vector3(0.13, 0.11, 0.02), Vector3(0, -0.002, 0.152), Cenario.ESCURO)
	Cenario._cil(o, 0.044, 0.05, Vector3(-0.012, -0.008, 0.175), Cenario.ESCURO).rotation.x = PI / 2.0
	Cenario._cil(o, 0.034, 0.008, Vector3(-0.012, -0.008, 0.2), Color(0.1, 0.07, 0.2, 0.2)).rotation.x = PI / 2.0
	Cenario._cil(o, 0.013, 0.01, Vector3(-0.022, 0.002, 0.202), Color(0.5, 0.6, 0.75, 0.3)).rotation.x = PI / 2.0
	Cenario._cx(o, Vector3(0.006, 0.05, 0.14), Vector3(0.078, -0.01, -0.03), Color(0.75, 0.72, 0.62)) # etiqueta
	Cenario._cil(o, 0.025, 0.05, Vector3(0, -0.01, -0.165), Cenario.ESCURO).rotation.x = PI / 2.0
	malha_cabeca = Cenario._fundir(o)
	o.free()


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
