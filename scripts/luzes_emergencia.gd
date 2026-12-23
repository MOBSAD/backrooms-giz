extends Node3D

# Conjunto fixo de luzes reaproveitadas: nunca passa de MAXIMO
const MAXIMO := 2
const CORES: Array[Color] = [Color(1.0, 0.6, 0.15), Color(0.3, 1.0, 0.45)]

var luzes: Array[OmniLight3D] = []
var restante: Array[float] = []


func _ready() -> void:
	for i in MAXIMO:
		var luz := OmniLight3D.new()
		luz.shadow_enabled = false
		luz.omni_range = 6.0
		luz.visible = false

		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var malha := CylinderMesh.new()
		malha.top_radius = 0.16
		malha.bottom_radius = 0.16
		malha.height = 0.08
		malha.radial_segments = 10
		malha.material = material
		var difusor := MeshInstance3D.new()
		difusor.name = "Difusor"
		difusor.mesh = malha
		luz.add_child(difusor)

		add_child(luz)
		luzes.append(luz)
		restante.append(0.0)


# Devolve false se todas já estiverem em uso
func spawn(posicao: Vector3, normal: Vector3 = Vector3.DOWN, duracao: float = 6.0) -> bool:
	var i := restante.find(0.0)
	if i == -1:
		return false

	var luz := luzes[i]
	var cor: Color = CORES.pick_random()
	luz.position = posicao + normal * 0.25
	luz.light_color = cor
	(luz.get_node("Difusor") as MeshInstance3D).position = -normal * 0.2
	((luz.get_node("Difusor") as MeshInstance3D).mesh.material as StandardMaterial3D).albedo_color = cor
	luz.visible = true
	restante[i] = duracao
	return true


func limpar() -> void:
	for i in MAXIMO:
		luzes[i].visible = false
		restante[i] = 0.0


func _process(delta: float) -> void:
	for i in MAXIMO:
		if restante[i] <= 0.0:
			continue
		restante[i] = maxf(0.0, restante[i] - delta)
		luzes[i].visible = restante[i] > 0.0
		# Fraca, com quedas rápidas
		luzes[i].light_energy = 0.1 if randf() < 0.12 else randf_range(0.5, 0.7)
