extends RefCounted

# Pontos de referência sem colisão. Malhas e materiais são compartilhados.

static func material(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = cor
	m.roughness = 1.0
	return m


static func peca(pai: Node3D, malha: Mesh, posicao: Vector3, giro: float = 0.0) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = malha
	visual.position = posicao
	visual.rotation.y = giro
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(visual)
	return visual


static func espalhar(main: Node3D) -> void:
	var cor_chao: Color = main.tema["chao"]
	var carpetes: Array[PlaneMesh] = []
	for cor in [cor_chao.darkened(0.35), cor_chao.lightened(0.2)]:
		var plano := PlaneMesh.new()
		plano.size = Vector2.ONE * main.tamanho_celula * 0.6
		plano.material = material(cor)
		carpetes.append(plano)

	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.18
	cone.height = 0.5
	cone.radial_segments = 8
	cone.material = material(Color(0.9, 0.4, 0.05))

	var caixa := BoxMesh.new()
	caixa.size = Vector3(0.5, 0.35, 0.4)
	caixa.material = material(Color(0.45, 0.32, 0.18))

	var celulas: Array = main.celulas_livres()
	var total := mini(celulas.size() / 6, 18)
	var folga: float = main.tamanho_celula * 0.18

	for i in total:
		var base: Vector3 = main.posicao_centro(celulas[i])
		var lado := Vector3(randf_range(-folga, folga), 0, randf_range(-folga, folga))
		var giro := randf() * TAU
		match i % 4:
			0, 1:
				peca(main, carpetes[i % 2], base + Vector3(0, 0.005, 0), giro)
			2:
				var malha: Mesh = cone if randf() < 0.5 else caixa
				var altura: float = 0.25 if malha == cone else 0.175
				peca(main, malha, base + lado + Vector3(0, altura, 0), giro)
			3: # placa de saída caída (não é a saída de verdade)
				var placa := Label3D.new()
				placa.text = ["SA DA", "S IDA", "SAID"].pick_random()
				placa.modulate = Color(0.35, 0.55, 0.4)
				placa.shaded = true
				placa.font_size = 96
				placa.position = base + lado + Vector3(0, 0.02, 0)
				placa.rotation = Vector3(-PI / 2, giro, 0)
				main.add_child(placa)


static func manchar_pilar(pilar: Node3D, mancha: QuadMesh, altura: float) -> void:
	var giro: float = [0.0, PI / 2, PI, -PI / 2].pick_random()
	var posicao := Vector3(0, randf_range(-0.3, 0.3) * altura, 0) + Vector3(0, 0, 0.41).rotated(Vector3.UP, giro)
	peca(pilar, mancha, posicao, giro)
