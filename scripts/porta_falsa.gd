extends Node3D

# Portal de mão única: mostra o destino e fica inativo depois da travessia.
const LARGURA := 1.26
const ALTURA := 2.3
const VISTA_PERTO := 4.0 # colado no portal, sempre atualiza
const VISTA_MEDIA := 8.0 # daí em diante, atualiza menos vezes
const VISTA_LONGE := 20.0

var destino: Vector3
var ativo: bool = true
var fragmentos: Array[MeshInstance3D] = []
var abertura: MeshInstance3D
var viewport_portal: SubViewport
var camera_portal: Camera3D
var tempo: float = 0.0
var quadro: int = 0

static var batente: StandardMaterial3D
static var material_inativo: StandardMaterial3D

@onready var camera_jogador: Camera3D = get_tree().get_first_node_in_group("player").get_node("Camera3D")


func spawn(posicao: Vector3, rotacao_y: float) -> void:
	position = posicao
	rotation.y = rotacao_y


func _ready() -> void:
	if batente == null:
		batente = StandardMaterial3D.new()
		batente.albedo_color = Color(0.28, 0.18, 0.1)
		batente.roughness = 0.85
	material_inativo = StandardMaterial3D.new()
	material_inativo.albedo_color = Color(0.035, 0.025, 0.04)
	material_inativo.roughness = 1.0

	for x in [-0.7, 0.7]:
		caixa(Vector3(0.14, ALTURA, 0.2), Vector3(x, ALTURA / 2.0, 0), batente)
	caixa(Vector3(1.54, 0.14, 0.2), Vector3(0, ALTURA + 0.07, 0), batente)
	criar_abertura()

	for i in 6:
		fragmentos.append(caixa(Vector3(0.09, 0.09, 0.09), Vector3.ZERO, material_inativo))


func criar_abertura() -> void:
	viewport_portal = SubViewport.new()
	viewport_portal.name = "VistaDestino"
	viewport_portal.size = Config.perfil()["portal"]
	viewport_portal.world_3d = get_world_3d()
	viewport_portal.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport_portal)

	camera_portal = Camera3D.new()
	camera_portal.name = "CameraDestino"
	camera_portal.fov = camera_jogador.fov
	camera_portal.near = camera_jogador.near
	camera_portal.far = camera_jogador.far
	camera_portal.cull_mask = camera_jogador.cull_mask & 0xFFFFFFFD
	viewport_portal.add_child(camera_portal)
	camera_portal.current = true

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = viewport_portal.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	material.emission_enabled = true
	material.emission_texture = viewport_portal.get_texture()
	material.emission_energy_multiplier = 0.6

	var malha := QuadMesh.new()
	malha.size = Vector2(LARGURA, ALTURA)
	malha.material = material
	abertura = MeshInstance3D.new()
	abertura.name = "AberturaPortal"
	abertura.mesh = malha
	abertura.position.y = ALTURA / 2.0
	abertura.layers = 2
	abertura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(abertura)


func caixa(tamanho: Vector3, posicao: Vector3, material: Material) -> MeshInstance3D:
	var malha := BoxMesh.new()
	malha.size = tamanho
	malha.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = malha
	visual.position = posicao
	add_child(visual)
	return visual


func _process(delta: float) -> void:
	if not ativo:
		return
	tempo += delta
	for i in fragmentos.size():
		var angulo := tempo * 0.8 + TAU * i / fragmentos.size()
		fragmentos[i].position = Vector3(cos(angulo), 1.2 + sin(angulo), sin(angulo * 3.0) * 0.35)
		fragmentos[i].rotate_y(delta * 3.0)

	# Só desenha o destino quando dá para ver o portal, e de longe em quadros alternados
	quadro += 1
	var longe := camera_jogador.global_position.distance_to(global_position) > VISTA_MEDIA
	var intervalo: int = Config.perfil()["portal_intervalo"] if longe else 1
	if quadro % intervalo == 0:
		viewport_portal.render_target_update_mode = (
			SubViewport.UPDATE_ONCE if a_vista() else SubViewport.UPDATE_DISABLED
		)

	# Reaplica a posição e a rotação do olhar através do portal.
	var destino_transform := Transform3D(global_basis, destino)
	var meia_volta := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	var mapa := destino_transform * meia_volta * global_transform.affine_inverse()
	camera_portal.global_transform = mapa * camera_jogador.global_transform
	camera_portal.fov = camera_jogador.fov

	var jogador := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var local := to_local(jogador.global_position)
	if local.y > 0.0 and local.y < ALTURA and absf(local.x) < LARGURA * 0.5 and absf(local.z) < 0.35:
		jogador.global_transform = mapa * jogador.global_transform
		jogador.velocity = mapa.basis * jogador.velocity
		desativar()


# Perto, ou na tela e sem parede na frente
func a_vista() -> bool:
	var olho := camera_jogador.global_position
	var distancia := olho.distance_to(to_global(Vector3(0, ALTURA / 2.0, 0)))
	if distancia < VISTA_PERTO:
		return true
	if distancia > VISTA_LONGE:
		return false

	var espaco := get_world_3d().direct_space_state
	var na_tela := false
	var livre := false
	for x in [-0.55, 0.0, 0.55]:
		for y in [0.2, ALTURA / 2.0, ALTURA - 0.2]:
			var ponto := to_global(Vector3(x, y, 0))
			na_tela = na_tela or camera_jogador.is_position_in_frustum(ponto)
			livre = livre or espaco.intersect_ray(PhysicsRayQueryParameters3D.create(olho, ponto, 1)).is_empty()
	return na_tela and livre


func desativar() -> void:
	ativo = false
	viewport_portal.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var material := StandardMaterial3D.new()
	material.albedo_color = material_inativo.albedo_color
	material.roughness = 1.0
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var malha := QuadMesh.new()
	malha.size = Vector2(LARGURA, ALTURA)
	malha.material = material
	abertura.mesh = malha
	for fragmento in fragmentos:
		fragmento.hide()


func limpar() -> void:
	queue_free()
