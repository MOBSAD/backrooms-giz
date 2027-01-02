extends RefCounted

# Pontos de referência sem colisão. Malhas e materiais são compartilhados.

const Cenario := preload("res://scripts/cenario.gd")
const Superficies := preload("res://scripts/superficies.gd")
# O que fica largado no chão de cada ambiente, na ordem de TEMAS no main.gd
const MIUDOS := [
	["folhas"], ["entulho"], ["folhas", "entulho"], ["boia"], ["folhas"], ["entulho"], ["folhas"],
	[], ["folhas"], ["cone"], ["folhas", "entulho"], ["entulho", "cone"], ["folhas"],
]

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
	var tipos: Array = Superficies.TEMAS[main.tema["nome"]]
	var miudos: Array = MIUDOS[main.ultimo_tema % MIUDOS.size()]

	var celulas: Array = main.celulas_livres()
	var total := mini(celulas.size() / 6, 18)
	var folga: float = main.tamanho_celula * 0.18

	for i in total:
		var base: Vector3 = main.posicao_centro(celulas[i])
		var lado := Vector3(randf_range(-folga, folga), 0, randf_range(-folga, folga))
		var giro := randf() * TAU
		match i % 4:
			0, 1:
				if tipos[1] == "carpete": # remendo no carpete
					peca(main, carpetes[i % 2], base + Vector3(0, 0.005, 0), giro)
			2:
				if not miudos.is_empty():
					var objeto := Cenario._objeto(main, base + lado)
					objeto.rotation.y = giro
					Cenario._visual(objeto, miudos.pick_random(), main.altura_parede)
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
