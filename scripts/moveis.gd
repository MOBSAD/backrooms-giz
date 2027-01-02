extends RefCounted
# O desenho de cada móvel, em peças que o cenário funde numa malha só.
# Todos pisam em y = 0 e têm a frente em +Z.

const C := preload("res://scripts/cenario.gd")
const TELA := Color(0.16, 0.5, 0.5, 0.0) # brilha
const PLASTICO := Color(0.62, 0.6, 0.53, 0.6)
const TECIDO := Color(0.3, 0.34, 0.4)
const FOLHA := Color(0.16, 0.34, 0.14, 0.75)
const PAPEL := Color(0.74, 0.71, 0.6)
const BORRACHA := Color(0.07, 0.07, 0.075, 0.9)


static func girado(peca: Node3D, graus: Vector3) -> Node3D:
	peca.rotation_degrees = graus
	return peca


static func esfera(o: Node3D, raio: float, posicao: Vector3, cor: Color, escala: Vector3 = Vector3.ONE) -> void:
	var malha := SphereMesh.new()
	malha.radius = raio
	malha.height = raio * 2.0
	malha.radial_segments = 14
	malha.rings = 7
	C._peca(o, malha, posicao, cor).scale = escala


static func aro(o: Node3D, dentro: float, fora: float, posicao: Vector3, cor: Color) -> Node3D:
	var malha := TorusMesh.new()
	malha.inner_radius = dentro
	malha.outer_radius = fora
	malha.rings = 20
	malha.ring_segments = 8
	return C._peca(o, malha, posicao, cor)


# Gaveta ou porta com puxador e porta-etiqueta
static func gaveta(o: Node3D, tamanho: Vector2, posicao: Vector3, cor: Color) -> void:
	C._cx(o, Vector3(tamanho.x, tamanho.y, 0.025), posicao, cor)
	C._cx(o, Vector3(tamanho.x * 0.3, 0.022, 0.035), posicao + Vector3(0, -tamanho.y * 0.12, 0.022), C.METAL.lightened(0.25))
	C._cx(o, Vector3(tamanho.x * 0.22, 0.05, 0.01), posicao + Vector3(0, tamanho.y * 0.22, 0.014), PAPEL)


# Devolve o tamanho da colisão (zero = sem colisão)
static func construir(o: Node3D, nome: String, teto: float) -> Vector3:
	match nome:
		"mesa":
			C._cx(o, Vector3(1.2, 0.045, 0.65), Vector3(0, 0.75, 0), C.MADEIRA.lightened(0.12))
			C._cx(o, Vector3(0.38, 0.66, 0.56), Vector3(0.38, 0.39, 0), C.METAL.darkened(0.15))
			for i in 3:
				gaveta(o, Vector2(0.34, 0.19), Vector3(0.38, 0.17 + i * 0.215, 0.285), C.METAL)
			for z in [-0.26, 0.26]:
				C._cx(o, Vector3(0.045, 0.73, 0.045), Vector3(-0.54, 0.365, z), C.METAL)
			C._cx(o, Vector3(0.9, 0.35, 0.02), Vector3(-0.1, 0.53, -0.28), C.MADEIRA.darkened(0.2))
			# Monitor de tubo, teclado e papéis
			C._cx(o, Vector3(0.42, 0.35, 0.16), Vector3(-0.12, 1.0, -0.04), PLASTICO)
			C._cx(o, Vector3(0.28, 0.25, 0.2), Vector3(-0.12, 0.99, -0.18), PLASTICO.darkened(0.15))
			C._cx(o, Vector3(0.33, 0.25, 0.012), Vector3(-0.12, 1.02, 0.042), TELA.darkened(0.45))
			C._cil(o, 0.11, 0.04, Vector3(-0.12, 0.8, -0.05), PLASTICO.darkened(0.2))
			C._cx(o, Vector3(0.4, 0.022, 0.14), Vector3(-0.12, 0.785, 0.2), PLASTICO.darkened(0.1))
			girado(C._cx(o, Vector3(0.2, 0.012, 0.28), Vector3(0.38, 0.78, 0.05), PAPEL), Vector3(0, 14, 0))
			C._cil(o, 0.04, 0.1, Vector3(0.2, 0.82, -0.16), C.VERMELHO)
			return Vector3(1.2, 1.15, 0.65)
		"carteira":
			C._cx(o, Vector3(0.66, 0.035, 0.46), Vector3(0, 0.74, -0.08), C.MADEIRA.lightened(0.2))
			C._cx(o, Vector3(0.58, 0.1, 0.36), Vector3(0, 0.66, -0.08), C.METAL.darkened(0.3))
			for x in [-0.28, 0.28]:
				girado(C._cx(o, Vector3(0.035, 0.74, 0.035), Vector3(x, 0.36, -0.2), C.METAL), Vector3(-6, 0, 0))
				C._cx(o, Vector3(0.035, 0.035, 0.85), Vector3(x, 0.03, 0.12), C.METAL)
				C._cx(o, Vector3(0.035, 0.42, 0.035), Vector3(x * 0.6, 0.22, 0.5), C.METAL)
			C._cx(o, Vector3(0.4, 0.03, 0.38), Vector3(0, 0.44, 0.44), C.MADEIRA.lightened(0.2))
			girado(C._cx(o, Vector3(0.4, 0.2, 0.025), Vector3(0, 0.76, 0.64), C.MADEIRA.lightened(0.2)), Vector3(8, 0, 0))
			for x in [-0.15, 0.15]:
				girado(C._cx(o, Vector3(0.025, 0.45, 0.025), Vector3(x, 0.62, 0.65), C.METAL), Vector3(8, 0, 0))
			girado(C._cx(o, Vector3(0.2, 0.02, 0.26), Vector3(0.05, 0.765, -0.08), C.VERMELHO.lightened(0.1)), Vector3(0, -12, 0))
			return Vector3(0.7, 1.0, 0.95)
		"cadeira": # de escritório, com rodinhas
			for i in 5:
				var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 5.0)
				C._cx(o, Vector3(0.05, 0.035, 0.28), d * 0.14 + Vector3.UP * 0.09, C.ESCURO).rotation.y = TAU * i / 5.0
				esfera(o, 0.035, d * 0.27 + Vector3.UP * 0.035, BORRACHA)
			C._cil(o, 0.03, 0.34, Vector3(0, 0.26, 0), C.METAL)
			C._cx(o, Vector3(0.47, 0.09, 0.45), Vector3(0, 0.47, 0), TECIDO)
			girado(C._cx(o, Vector3(0.05, 0.3, 0.03), Vector3(0, 0.58, -0.25), C.ESCURO), Vector3(-8, 0, 0))
			girado(C._cx(o, Vector3(0.43, 0.46, 0.08), Vector3(0, 0.86, -0.26), TECIDO), Vector3(-8, 0, 0))
			for x in [-0.26, 0.26]:
				C._cx(o, Vector3(0.05, 0.03, 0.26), Vector3(x, 0.68, -0.02), C.ESCURO)
				C._cx(o, Vector3(0.03, 0.2, 0.03), Vector3(x, 0.58, -0.05), C.ESCURO)
			return Vector3(0.55, 1.05, 0.55)
		"arquivo":
			var cor := Color(0.4, 0.42, 0.37, 0.5)
			C._cx(o, Vector3(0.52, 1.32, 0.55), Vector3(0, 0.67, 0), cor)
			for i in 4:
				gaveta(o, Vector2(0.46, 0.29), Vector3(0, 0.19 + i * 0.315, 0.285 if i != 2 else 0.36), cor.lightened(0.07))
			C._cx(o, Vector3(0.42, 0.22, 0.1), Vector3(0, 0.82, 0.3), C.ESCURO) # gaveta entreaberta
			for i in 4:
				C._cx(o, Vector3(0.36, 0.05, 0.012), Vector3(0, 0.95, 0.27 + i * 0.02), PAPEL.darkened(i * 0.08))
			C._cx(o, Vector3(0.36, 0.2, 0.3), Vector3(0.02, 1.43, -0.05), C.PAPELAO)
			return Vector3(0.55, 1.5, 0.6)
		"armario": # de vestiário, duas portas
			var cor := Color(0.2, 0.33, 0.42, 0.5)
			C._cx(o, Vector3(0.7, 1.75, 0.45), Vector3(0, 0.92, 0), cor.darkened(0.2))
			for x in [-0.17, 0.17]:
				C._cx(o, Vector3(0.325, 1.66, 0.03), Vector3(x, 0.93, 0.225), cor)
				for i in 4:
					C._cx(o, Vector3(0.19, 0.014, 0.012), Vector3(x, 1.5 + i * 0.045, 0.243), C.ESCURO)
				C._cx(o, Vector3(0.025, 0.11, 0.035), Vector3(x + 0.11, 0.98, 0.25), C.METAL.lightened(0.2))
				C._cx(o, Vector3(0.09, 0.045, 0.01), Vector3(x, 1.38, 0.243), PAPEL)
				C._cx(o, Vector3(0.05, 0.05, 0.4), Vector3(x * 1.85, 0.025, 0), C.ESCURO)
			return Vector3(0.7, 1.8, 0.5)
		"estante":
			for x in [-0.46, 0.46]:
				for z in [-0.16, 0.16]:
					C._cx(o, Vector3(0.035, 1.85, 0.035), Vector3(x, 0.925, z), C.METAL)
				girado(C._cx(o, Vector3(0.012, 0.95, 0.02), Vector3(x, 0.95, 0), C.METAL.darkened(0.2)), Vector3(18, 0, 0))
			for i in 4:
				var y := 0.18 + i * 0.52
				C._cx(o, Vector3(0.95, 0.03, 0.37), Vector3(0, y, 0), C.METAL.lightened(0.05))
				if i == 3:
					continue
				if randf() < 0.5: # pastas em pé
					var x := -0.4
					while x < 0.34:
						var l := randf_range(0.035, 0.07)
						var cor: Color = [C.VERMELHO, TECIDO, FOLHA, PAPEL.darkened(0.3), C.ESCURO].pick_random()
						var h := randf_range(0.26, 0.34)
						girado(C._cx(o, Vector3(l, h, 0.25), Vector3(x, y + 0.02 + h / 2.0, 0.02), cor), Vector3(0, 0, randf_range(-3, 3)))
						C._cx(o, Vector3(l * 0.6, 0.06, 0.01), Vector3(x, y + h * 0.7, 0.15), PAPEL)
						x += l + 0.008
				else:
					var largo := randf_range(0.3, 0.45)
					C._cx(o, Vector3(largo, 0.27, 0.3), Vector3(-0.2, y + 0.155, 0), C.PAPELAO)
					C._cx(o, Vector3(largo + 0.02, 0.05, 0.32), Vector3(-0.2, y + 0.28, 0), C.PAPELAO.lightened(0.1))
					C._cx(o, Vector3(0.28, 0.2, 0.27), Vector3(0.26, y + 0.12, 0), C.PAPELAO.darkened(0.15))
			return Vector3(0.98, 1.85, 0.42)
		"caixas":
			var giro := randf_range(-10, 10)
			for dados in [[Vector3(0.62, 0.46, 0.52), Vector3(0, 0.23, 0), giro], [Vector3(0.44, 0.36, 0.4), Vector3(-0.04, 0.64, 0), giro + 16.0]]:
				var t: Vector3 = dados[0]
				var eixo := Node3D.new()
				eixo.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(dados[2])), dados[1])
				for p in [[t, Vector3.ZERO, C.PAPELAO], [Vector3(0.07, t.y + 0.006, t.z + 0.006), Vector3.ZERO, C.PAPELAO.lightened(0.25)],
					[Vector3(0.14, 0.09, 0.01), Vector3(t.x * 0.28, -t.y * 0.2, t.z / 2.0 + 0.003), PAPEL]]:
					var peca := C._cx(o, p[0], Vector3.ZERO, p[2])
					peca.transform = eixo.transform * Transform3D(Basis.IDENTITY, p[1])
				eixo.free()
			if randf() < 0.6: # abas abertas
				girado(C._cx(o, Vector3(0.4, 0.012, 0.16), Vector3(-0.04, 0.86, 0.24), C.PAPELAO.darkened(0.1)), Vector3(50, giro + 16.0, 0))
			return Vector3(0.7, 0.85, 0.6)
		"barril":
			var cor := Color(0.2, 0.29, 0.34, 0.5)
			C._cil(o, 0.29, 0.88, Vector3(0, 0.45, 0), cor)
			for y in [0.03, 0.31, 0.6, 0.88]:
				aro(o, 0.27, 0.312, Vector3(0, y, 0), cor.darkened(0.15) if y > 0.1 else C.FERRUGEM)
			C._cil(o, 0.265, 0.02, Vector3(0, 0.885, 0), C.FERRUGEM.darkened(0.2))
			C._cil(o, 0.035, 0.03, Vector3(0.14, 0.905, 0.06), C.METAL)
			C._cx(o, Vector3(0.24, 0.17, 0.02), Vector3(0, 0.46, 0.285), Color(0.78, 0.6, 0.12))
			girado(C._cx(o, Vector3(0.09, 0.09, 0.02), Vector3(0, 0.46, 0.292), C.ESCURO), Vector3(0, 0, 45))
			return Vector3(0.62, 0.95, 0.62)
		"cano":
			C._cil(o, 0.12, teto, Vector3(0, teto / 2.0, 0), C.FERRUGEM)
			for y in [0.05, 1.0, teto - 0.25]:
				C._cil(o, 0.185, 0.06, Vector3(0, y, 0), C.METAL.darkened(0.2))
				for i in 6:
					var a := TAU * i / 6.0
					C._cil(o, 0.018, 0.09, Vector3(cos(a) * 0.155, y, sin(a) * 0.155), C.ESCURO)
			C._cil(o, 0.045, teto, Vector3(0.2, teto / 2.0, -0.02), C.METAL.darkened(0.35))
			# Manômetro
			C._cil(o, 0.02, 0.14, Vector3(0, 1.3, 0.17), C.METAL).rotation.x = PI / 2.0
			C._cil(o, 0.085, 0.05, Vector3(0, 1.3, 0.25), C.ESCURO).rotation.x = PI / 2.0
			C._cil(o, 0.07, 0.01, Vector3(0, 1.3, 0.277), PAPEL).rotation.x = PI / 2.0
			girado(C._cx(o, Vector3(0.008, 0.06, 0.006), Vector3(0.01, 1.315, 0.285), C.VERMELHO), Vector3(0, 0, -35))
			return Vector3(0.38, 1.5, 0.38)
		"entulho":
			for i in 9:
				var l := randf_range(0.07, 0.26)
				var p := C._cx(o, Vector3(l, l * randf_range(0.4, 0.8), l * 0.9), Vector3(randf_range(-0.38, 0.38), l * 0.2, randf_range(-0.38, 0.38)), Color(0.36, 0.35, 0.33).darkened(randf() * 0.4))
				p.rotation = Vector3(randf(), randf() * 3.0, randf())
			for i in 2:
				girado(C._cil(o, 0.012, 0.7, Vector3(randf_range(-0.2, 0.2), 0.16, 0), C.FERRUGEM), Vector3(75, randf() * 180.0, 0))
			return Vector3.ZERO
		"maca":
			C._cx(o, Vector3(1.55, 0.05, 0.6), Vector3(0, 0.55, 0), C.METAL)
			C._cx(o, Vector3(1.1, 0.1, 0.56), Vector3(0.2, 0.62, 0), Color(0.5, 0.58, 0.52))
			girado(C._cx(o, Vector3(0.55, 0.1, 0.56), Vector3(-0.56, 0.72, 0), Color(0.5, 0.58, 0.52)), Vector3(0, 0, -28))
			girado(C._cx(o, Vector3(0.26, 0.09, 0.42), Vector3(-0.6, 0.83, 0), C.BRANCO.darkened(0.12)), Vector3(0, 0, -28))
			girado(C._cx(o, Vector3(0.6, 0.03, 0.61), Vector3(0.4, 0.685, 0), C.BRANCO.darkened(0.2)), Vector3(0, 4, 0)) # lençol
			for z in [-0.31, 0.31]:
				C._cx(o, Vector3(0.8, 0.025, 0.025), Vector3(0.1, 0.84, z), C.METAL.lightened(0.2))
				for x in [-0.25, 0.1, 0.45]:
					C._cx(o, Vector3(0.02, 0.27, 0.02), Vector3(x, 0.7, z), C.METAL.lightened(0.2))
				for x in [-0.6, 0.6]:
					C._cx(o, Vector3(0.035, 0.46, 0.035), Vector3(x, 0.32, z * 0.8), C.METAL)
					C._cil(o, 0.06, 0.03, Vector3(x, 0.06, z * 0.8), BORRACHA).rotation.x = PI / 2.0
			C._cx(o, Vector3(1.2, 0.03, 0.4), Vector3(0, 0.25, 0), C.METAL.darkened(0.2))
			return Vector3(1.55, 0.9, 0.65)
		"cama":
			for dados in [[-0.95, 1.05], [0.95, 0.62]]: # cabeceira e pé
				C._cx(o, Vector3(0.07, dados[1], 0.95), Vector3(dados[0], dados[1] / 2.0, 0), C.MADEIRA)
				C._cx(o, Vector3(0.1, 0.06, 1.0), Vector3(dados[0], dados[1], 0), C.MADEIRA.darkened(0.2))
			C._cx(o, Vector3(1.85, 0.16, 0.9), Vector3(0, 0.3, 0), C.MADEIRA.darkened(0.15))
			C._cx(o, Vector3(1.82, 0.2, 0.86), Vector3(0, 0.46, 0), PAPEL)
			C._cx(o, Vector3(1.25, 0.1, 0.92), Vector3(0.28, 0.54, 0), C.VERMELHO)
			C._cx(o, Vector3(0.2, 0.115, 0.93), Vector3(-0.3, 0.545, 0), C.VERMELHO.lightened(0.25))
			girado(C._cx(o, Vector3(0.34, 0.13, 0.6), Vector3(-0.7, 0.61, 0), C.BRANCO.darkened(0.15)), Vector3(0, 5, 8))
			return Vector3(1.95, 0.9, 0.95)
		"poltrona":
			var cor := Color(0.36, 0.12, 0.13)
			C._cx(o, Vector3(0.8, 0.26, 0.72), Vector3(0, 0.25, 0), cor.darkened(0.2))
			C._cx(o, Vector3(0.52, 0.15, 0.58), Vector3(0, 0.44, 0.05), cor.lightened(0.05))
			girado(C._cx(o, Vector3(0.74, 0.68, 0.17), Vector3(0, 0.72, -0.3), cor), Vector3(-9, 0, 0))
			for x in [-0.36, 0.36]:
				C._cx(o, Vector3(0.15, 0.36, 0.68), Vector3(x, 0.44, 0.02), cor)
				C._cil(o, 0.085, 0.69, Vector3(x, 0.62, 0.02), cor).rotation.x = PI / 2.0
				for z in [-0.28, 0.28]:
					C._cil(o, 0.03, 0.12, Vector3(x * 0.9, 0.06, z), C.MADEIRA.darkened(0.3))
				esfera(o, 0.016, Vector3(x * 0.4, 0.86, -0.235), C.MADEIRA)
			return Vector3(0.9, 1.05, 0.8)
		"espreguicadeira":
			for z in [-0.28, 0.28]:
				C._cil(o, 0.022, 1.3, Vector3(0.15, 0.34, z), C.BRANCO).rotation.z = PI / 2.0
				girado(C._cil(o, 0.022, 0.75, Vector3(-0.75, 0.58, z), C.BRANCO), Vector3(0, 0, 50))
				for x in [-0.35, 0.65]:
					C._cil(o, 0.022, 0.34, Vector3(x, 0.17, z), C.BRANCO)
			for i in 9: # tiras de plástico
				C._cx(o, Vector3(0.105, 0.022, 0.58), Vector3(-0.38 + i * 0.13, 0.365, 0), C.AZUL.lightened(0.15) if i % 2 else C.BRANCO)
			for i in 5:
				girado(C._cx(o, Vector3(0.105, 0.022, 0.58), Vector3(-0.55 - i * 0.095, 0.44 + i * 0.08, 0), C.AZUL.lightened(0.15) if i % 2 else C.BRANCO), Vector3(0, 0, -40))
			return Vector3(1.7, 0.7, 0.65)
		"banco":
			for i in 4:
				C._cx(o, Vector3(1.4, 0.035, 0.095), Vector3(0, 0.45, -0.16 + i * 0.11), C.MADEIRA.lightened(0.05 * (i % 2)))
			for i in 3:
				girado(C._cx(o, Vector3(1.4, 0.09, 0.03), Vector3(0, 0.6 + i * 0.12, -0.25 - i * 0.02), C.MADEIRA.lightened(0.05 * (i % 2))), Vector3(-10, 0, 0))
			for x in [-0.55, 0.55]:
				C._cx(o, Vector3(0.05, 0.44, 0.06), Vector3(x, 0.22, 0.17), C.ESCURO)
				girado(C._cx(o, Vector3(0.05, 0.95, 0.06), Vector3(x, 0.45, -0.23), C.ESCURO), Vector3(-7, 0, 0))
				C._cx(o, Vector3(0.05, 0.04, 0.46), Vector3(x, 0.42, 0), C.ESCURO)
			return Vector3(1.4, 0.9, 0.6)
		"soro":
			for i in 5:
				var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 5.0)
				C._cx(o, Vector3(0.025, 0.025, 0.26), d * 0.13 + Vector3.UP * 0.07, C.METAL).rotation.y = TAU * i / 5.0
				esfera(o, 0.03, d * 0.26 + Vector3.UP * 0.03, BORRACHA)
			C._cil(o, 0.014, 1.75, Vector3(0, 0.93, 0), C.METAL.lightened(0.25))
			C._cx(o, Vector3(0.34, 0.016, 0.016), Vector3(0, 1.8, 0), C.METAL.lightened(0.25))
			C._cx(o, Vector3(0.14, 0.22, 0.05), Vector3(0.14, 1.64, 0), Color(0.62, 0.72, 0.68, 0.3))
			C._cx(o, Vector3(0.11, 0.17, 0.045), Vector3(-0.14, 1.67, 0), Color(0.42, 0.06, 0.06, 0.3))
			C._cil(o, 0.005, 0.8, Vector3(0.14, 1.13, 0), C.BRANCO)
			C._cx(o, Vector3(0.14, 0.2, 0.1), Vector3(0, 1.1, 0.06), PLASTICO)
			C._cx(o, Vector3(0.09, 0.05, 0.01), Vector3(0, 1.15, 0.112), TELA)
			return Vector3(0.4, 1.7, 0.4)
		"bebedouro":
			C._cx(o, Vector3(0.34, 0.95, 0.34), Vector3(0, 0.49, 0), PLASTICO.lightened(0.15))
			C._cx(o, Vector3(0.25, 0.2, 0.05), Vector3(0, 0.76, 0.155), C.ESCURO)
			for dados in [[-0.06, C.AZUL], [0.06, C.VERMELHO]]:
				C._cx(o, Vector3(0.035, 0.05, 0.06), Vector3(dados[0], 0.83, 0.19), dados[1])
			C._cx(o, Vector3(0.24, 0.02, 0.1), Vector3(0, 0.65, 0.19), C.METAL)
			var agua := Color(0.28, 0.45, 0.56, 0.25)
			C._cil(o, 0.06, 0.08, Vector3(0, 1.0, 0), agua)
			C._cil(o, 0.14, 0.3, Vector3(0, 1.2, 0), agua)
			for y in [1.1, 1.2, 1.3]:
				aro(o, 0.125, 0.15, Vector3(0, y, 0), agua.darkened(0.15))
			return Vector3(0.4, 1.4, 0.4)
		"planta":
			C._cil(o, 0.16, 0.34, Vector3(0, 0.17, 0), Color(0.45, 0.23, 0.14), 0.21)
			aro(o, 0.18, 0.225, Vector3(0, 0.34, 0), Color(0.45, 0.23, 0.14))
			C._cil(o, 0.18, 0.02, Vector3(0, 0.335, 0), Color(0.12, 0.08, 0.05))
			for i in 11: # folhas em arco, em dois pedaços
				var a := TAU * i / 11.0 + randf() * 0.4
				var abre := randf_range(12.0, 38.0)
				var l := randf_range(0.3, 0.5)
				var cor := FOLHA.darkened(randf() * 0.3)
				var base := Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, deg_to_rad(abre)), Vector3(0, 0.34, 0))
				C._cx(o, Vector3(0.05, l, 0.008), Vector3.ZERO, cor).transform = base * Transform3D(Basis.IDENTITY, Vector3(0, l / 2.0, 0))
				var ponta := base * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(38.0)), Vector3(0, l, 0))
				C._cx(o, Vector3(0.075, l * 0.8, 0.008), Vector3.ZERO, cor.lightened(0.06)).transform = ponta * Transform3D(Basis.IDENTITY, Vector3(0, l * 0.38, 0))
			return Vector3(0.45, 1.0, 0.45)
		"abajur":
			C._cil(o, 0.17, 0.035, Vector3(0, 0.02, 0), C.MADEIRA.darkened(0.3), 0.14)
			C._cil(o, 0.018, 1.35, Vector3(0, 0.7, 0), Color(0.5, 0.38, 0.16, 0.3))
			esfera(o, 0.045, Vector3(0, 0.7, 0), Color(0.5, 0.38, 0.16, 0.3))
			C._cil(o, 0.24, 0.3, Vector3(0, 1.48, 0), Color(0.72, 0.56, 0.34), 0.15)
			aro(o, 0.225, 0.25, Vector3(0, 1.335, 0), Color(0.4, 0.2, 0.12))
			C._cil(o, 0.2, 0.01, Vector3(0, 1.328, 0), Color(1.0, 0.72, 0.36, 0.0)) # luz por baixo
			C._cil(o, 0.004, 0.22, Vector3(0.09, 1.24, 0), C.METAL)
			return Vector3(0.42, 1.6, 0.42)
		"boia":
			for i in 8: # gomos alternados
				var a := TAU * (i + 0.5) / 8.0
				var gomo := C._cil(o, 0.085, 0.26, Vector3(cos(a) * 0.31, 0.09, sin(a) * 0.31), C.VERMELHO.lightened(0.15) if i % 2 else C.BRANCO)
				gomo.rotation = Vector3(PI / 2.0, -a, 0)
			aro(o, 0.395, 0.415, Vector3(0, 0.09, 0), PAPEL)
			return Vector3.ZERO
		"cristal": # lascas que brilham de baixo para cima
			for i in 6:
				var h := randf_range(0.35, 1.25) if i > 0 else 1.35
				var a := TAU * i / 5.0
				var d := Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else 0.19)
				var cor := Color(0.16, 0.42, 0.95, 0.06) if i % 2 else Color(0.3, 0.62, 1.0, 0.05)
				var malha := CylinderMesh.new()
				malha.bottom_radius = 0.09
				malha.top_radius = 0.0
				malha.height = h
				malha.radial_segments = 5
				malha.rings = 0
				var lasca := C._peca(o, malha, d + Vector3(0, h * 0.45, 0), cor)
				lasca.rotation = Vector3(sin(a), 0, -cos(a)) * (0.0 if i == 0 else 0.42)
			return Vector3(0.6, 1.1, 0.6)
		"cone":
			var laranja := Color(0.9, 0.34, 0.06, 0.7)
			C._cx(o, Vector3(0.42, 0.035, 0.42), Vector3(0, 0.02, 0), C.ESCURO)
			C._cil(o, 0.15, 0.6, Vector3(0, 0.33, 0), laranja, 0.025)
			C._cil(o, 0.115, 0.1, Vector3(0, 0.24, 0), C.BRANCO, 0.095)
			C._cil(o, 0.08, 0.08, Vector3(0, 0.42, 0), C.BRANCO, 0.063)
			return Vector3(0.45, 0.6, 0.45)
		"pneus":
			for i in 4:
				var p := Vector3([0.0, 0.03, -0.03, 0.02][i], 0.1 + i * 0.19, [0.0, -0.03, 0.02, 0.03][i])
				aro(o, 0.17, 0.36, p, BORRACHA)
				C._cil(o, 0.35, 0.11, p, BORRACHA.lightened(0.04))
				C._cil(o, 0.19, 0.125, p, C.METAL.darkened(0.3) if i == 3 else C.ESCURO)
			C._cil(o, 0.05, 0.14, Vector3(0.02, 0.67, 0.03), C.METAL)
			return Vector3(0.72, 0.8, 0.72)
		"lixeira":
			var verde := Color(0.13, 0.27, 0.2, 0.7)
			C._cx(o, Vector3(0.5, 0.78, 0.5), Vector3(0, 0.49, 0), verde)
			C._cx(o, Vector3(0.56, 0.06, 0.58), Vector3(0, 0.91, 0.01), verde.lightened(0.08))
			girado(C._cx(o, Vector3(0.5, 0.05, 0.3), Vector3(0, 0.965, -0.1), verde.lightened(0.08)), Vector3(-10, 0, 0))
			C._cx(o, Vector3(0.18, 0.18, 0.01), Vector3(0, 0.6, 0.253), PAPEL)
			for x in [-0.2, 0.2]:
				C._cil(o, 0.09, 0.05, Vector3(x, 0.09, -0.24), BORRACHA).rotation.z = PI / 2.0
			esfera(o, 0.16, Vector3(0.38, 0.13, 0.2), Color(0.06, 0.06, 0.07, 0.4), Vector3(1, 0.85, 1)) # saco
			return Vector3(0.6, 1.0, 0.6)
		"manequim":
			var pele := Color(0.74, 0.7, 0.62, 0.4)
			C._cil(o, 0.2, 0.025, Vector3(0, 0.015, 0), C.METAL)
			C._cil(o, 0.015, 0.5, Vector3(0.09, 0.25, 0), C.METAL)
			for x in [-0.085, 0.085]:
				C._cil(o, 0.045, 0.42, Vector3(x, 0.27, 0), pele, 0.065)
				C._cil(o, 0.062, 0.42, Vector3(x, 0.66, 0), pele, 0.09)
				C._cx(o, Vector3(0.075, 0.05, 0.2), Vector3(x, 0.045, 0.04), pele)
				esfera(o, 0.065, Vector3(x * 2.3, 1.36, 0), pele)
				girado(C._cil(o, 0.04, 0.34, Vector3(x * 2.6, 1.2, 0.01), pele, 0.05), Vector3(0, 0, signf(x) * 9.0))
				girado(C._cil(o, 0.03, 0.3, Vector3(x * 2.75, 0.93, 0.07), pele, 0.038), Vector3(-26, 0, 0))
			C._cil(o, 0.15, 0.2, Vector3(0, 0.92, 0), pele, 0.12)
			C._cil(o, 0.115, 0.36, Vector3(0, 1.2, 0), TECIDO.darkened(0.2), 0.18)
			C._cil(o, 0.17, 0.1, Vector3(0, 1.4, 0), TECIDO.darkened(0.2), 0.06)
			C._cil(o, 0.045, 0.12, Vector3(0, 1.48, 0), pele)
			esfera(o, 0.1, Vector3(0, 1.62, 0.01), pele, Vector3(0.85, 1.2, 1.0)) # sem rosto
			return Vector3(0.55, 1.7, 0.4)
		"maquina":
			var cor := Color(0.2, 0.33, 0.26, 0.5)
			C._cx(o, Vector3(1.0, 0.12, 0.7), Vector3(0, 0.06, 0), C.ESCURO)
			C._cx(o, Vector3(0.9, 0.75, 0.6), Vector3(0, 0.49, 0), cor)
			C._cx(o, Vector3(0.5, 0.45, 0.5), Vector3(-0.18, 1.08, -0.02), cor.lightened(0.06))
			for i in 5: # grade de ventilação
				C._cx(o, Vector3(0.36, 0.022, 0.02), Vector3(-0.18, 0.93 + i * 0.065, 0.235), C.ESCURO)
			girado(C._cx(o, Vector3(0.38, 0.04, 0.3), Vector3(0.24, 0.92, 0.16), C.METAL), Vector3(25, 0, 0))
			for i in 3:
				C._cil(o, 0.022, 0.03, Vector3(0.14 + i * 0.1, 0.955, 0.17), [C.VERMELHO, Color(0.75, 0.6, 0.1), FOLHA][i]).rotation.x = 0.43
			C._cil(o, 0.19, 0.08, Vector3(0.2, 0.5, 0.33), C.METAL.darkened(0.2)).rotation.x = PI / 2.0
			C._cil(o, 0.06, 0.12, Vector3(0.2, 0.5, 0.34), C.ESCURO).rotation.x = PI / 2.0
			C._cil(o, 0.11, 0.06, Vector3(-0.22, 0.56, 0.32), C.METAL.darkened(0.2)).rotation.x = PI / 2.0
			C._cx(o, Vector3(0.42, 0.025, 0.03), Vector3(0.0, 0.7, 0.34), BORRACHA) # correia
			C._cil(o, 0.08, 0.5, Vector3(-0.28, 1.5, -0.1), C.FERRUGEM)
			C._cil(o, 0.1, 0.05, Vector3(-0.28, 1.35, -0.1), C.METAL)
			C._cx(o, Vector3(0.94, 0.07, 0.012), Vector3(0, 0.17, 0.302), Color(0.75, 0.58, 0.1))
			return Vector3(1.0, 1.5, 0.7)
		"folhas": # papéis largados, sem colisão
			for i in 7:
				var folha := C._cx(o, Vector3(0.2, 0.004, 0.28), Vector3(randf_range(-0.5, 0.5), 0.004 + i * 0.002, randf_range(-0.5, 0.5)), PAPEL.darkened(randf() * 0.25))
				folha.rotation.y = randf() * TAU
			return Vector3.ZERO
	return Vector3.ZERO
