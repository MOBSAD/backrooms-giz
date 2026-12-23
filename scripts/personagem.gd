extends Node3D
# O Riscador: explorador de capuz, óculos, cachecol e gizes no cinto.
# Feito só com formas simples. Pés em y = 0, olhos em y = 1.5, olhando para -Z.

const CAPA := Color(0.09, 0.36, 0.38)
const CAPA_ESCURA := Color(0.05, 0.22, 0.25)
const CACHECOL := Color(0.75, 0.16, 0.1)
const PELE := Color(0.82, 0.58, 0.42)
const COURO := Color(0.28, 0.16, 0.08)
const CALCA := Color(0.14, 0.13, 0.15)
const GIZ := Color(0.95, 0.94, 0.88)

var primeira_pessoa: bool = false # sem cabeça, para não tapar a câmera
var bracos: Array[Node3D] = []
var pernas: Array[Node3D] = []
var item: MeshInstance3D
var materiais: Dictionary = {}


func _ready() -> void:
	for lado in [-1.0, 1.0]:
		var perna := _junta(Vector3(0.13 * lado, 0.72, 0))
		_capsula(perna, 0.1, 0.6, Vector3(0, -0.3, 0), CALCA)
		_caixa(perna, Vector3(0.19, 0.17, 0.3), Vector3(0, -0.63, -0.05), COURO)
		pernas.append(perna)

		var braco := _junta(Vector3(0.33 * lado, 1.2, 0))
		braco.rotation.z = 0.1 * lado
		_capsula(braco, 0.085, 0.5, Vector3(0, -0.22, 0), CAPA)
		_cilindro(braco, 0.095, 0.095, 0.08, Vector3(0, -0.42, 0), CAPA_ESCURA)
		_bola(braco, 0.085, Vector3(0, -0.52, 0), COURO) # luva
		bracos.append(braco)

	# Capa mais larga embaixo, cinto e gizes
	_cilindro(self, 0.22, 0.34, 0.68, Vector3(0, 0.96, 0), CAPA)
	_cilindro(self, 0.29, 0.3, 0.07, Vector3(0, 0.86, 0), COURO)
	for i in 3:
		var toco := _cilindro(self, 0.022, 0.022, 0.15, Vector3(-0.1 + i * 0.07, 0.88, -0.3), GIZ)
		toco.rotation.z = -0.25
	_caixa(self, Vector3(0.34, 0.44, 0.2), Vector3(0, 1.04, 0.32), COURO) # mochila
	var rolo := _cilindro(self, 0.09, 0.09, 0.42, Vector3(0, 1.31, 0.32), CAPA_ESCURA)
	rolo.rotation.z = PI / 2.0

	if not primeira_pessoa:
		_criar_cabeca()

	item = MeshInstance3D.new()
	item.position = Vector3(0, -0.64, -0.02)
	item.scale = Vector3.ONE * 0.65
	bracos[1].add_child(item)


func _criar_cabeca() -> void:
	_cilindro(self, 0.17, 0.21, 0.13, Vector3(0, 1.31, 0), CACHECOL)
	var ponta := _caixa(self, Vector3(0.11, 0.38, 0.05), Vector3(0.13, 1.13, -0.27), CACHECOL)
	ponta.rotation = Vector3(0.2, 0, 0.12)
	_bola(self, 0.2, Vector3(0, 1.5, -0.01), PELE)
	_bola(self, 0.245, Vector3(0, 1.54, 0.06), CAPA) # capuz
	var bico := _cilindro(self, 0.0, 0.13, 0.24, Vector3(0, 1.64, 0.24), CAPA)
	bico.rotation.x = 2.1
	for lado in [-1.0, 1.0]:
		var aro := _cilindro(self, 0.068, 0.068, 0.05, Vector3(0.078 * lado, 1.53, -0.2), COURO)
		aro.rotation.x = PI / 2.0
		var lente := _cilindro(self, 0.048, 0.048, 0.06, Vector3(0.078 * lado, 1.53, -0.205), Color(1.0, 0.75, 0.2))
		lente.rotation.x = PI / 2.0
		var brilho := lente.mesh.material as StandardMaterial3D
		brilho.emission_enabled = true
		brilho.emission = brilho.albedo_color
		brilho.emission_energy_multiplier = 0.4


# Balanço das pernas e braço estendido quando segura algo
func animar(fase: float, forca: float, segurando: bool, delta: float) -> void:
	var passo := sin(fase) * 0.6 * forca
	pernas[0].rotation.x = passo
	pernas[1].rotation.x = -passo
	bracos[0].rotation.x = -passo * 0.6
	var alvo := 1.45 if segurando else passo * 0.6
	bracos[1].rotation.x = lerpf(bracos[1].rotation.x, alvo, 1.0 - exp(-10.0 * delta))
	# Em primeira pessoa o braço avança, para a mão entrar na visão
	if primeira_pessoa:
		var frente := -0.55 if segurando else 0.0
		bracos[1].position.z = lerpf(bracos[1].position.z, frente, 1.0 - exp(-10.0 * delta))


func _junta(posicao: Vector3) -> Node3D:
	var no := Node3D.new()
	no.position = posicao
	add_child(no)
	return no


func _peca(pai: Node, malha: PrimitiveMesh, posicao: Vector3, cor: Color) -> MeshInstance3D:
	if not materiais.has(cor):
		var material := StandardMaterial3D.new()
		material.albedo_color = cor
		material.roughness = 0.85
		materiais[cor] = material
	malha.material = materiais[cor]
	var visual := MeshInstance3D.new()
	visual.mesh = malha
	visual.position = posicao
	pai.add_child(visual)
	return visual


func _caixa(pai: Node, tamanho: Vector3, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var malha := BoxMesh.new()
	malha.size = tamanho
	return _peca(pai, malha, posicao, cor)


func _bola(pai: Node, raio: float, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var malha := SphereMesh.new()
	malha.radius = raio
	malha.height = raio * 2.0
	malha.radial_segments = 12
	malha.rings = 6
	return _peca(pai, malha, posicao, cor)


func _capsula(pai: Node, raio: float, altura: float, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var malha := CapsuleMesh.new()
	malha.radius = raio
	malha.height = altura
	malha.radial_segments = 10
	malha.rings = 3
	return _peca(pai, malha, posicao, cor)


func _cilindro(pai: Node, topo: float, base: float, altura: float, posicao: Vector3, cor: Color) -> MeshInstance3D:
	var malha := CylinderMesh.new()
	malha.top_radius = topo
	malha.bottom_radius = base
	malha.height = altura
	malha.radial_segments = 10
	malha.rings = 0
	return _peca(pai, malha, posicao, cor)
