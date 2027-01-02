extends Node3D
# O Perdido: alguém comum de casaco anos 90, mochila, filmadora no peito e pó de giz nas mãos.
# Um esqueleto dobra a malha de personagem_forma.gd. Pés em y = 0, olhos em y = 1.5, olhando para -Z.

const Forma := preload("res://scripts/personagem_forma.gd")

# Osso: [pai, junta em repouso]. Os da direita espelham os da esquerda
const OSSOS := [
	[-1, Vector3(0, 0.9, 0)], [0, Vector3(0, 0.98, 0)], [1, Vector3(0, 1.39, 0.015)],
	[1, Vector3(-0.172, 1.318, 0.01)], [3, Vector3(-0.223, 1.062, 0.008)], [4, Vector3(-0.253, 0.83, -0.016)],
	[5, Vector3(-0.258, 0.716, -0.019)], [6, Vector3(-0.263, 0.686, -0.019)],
	[1, Vector3(0.172, 1.318, 0.01)], [8, Vector3(0.223, 1.062, 0.008)], [9, Vector3(0.253, 0.83, -0.016)],
	[10, Vector3(0.258, 0.716, -0.019)], [11, Vector3(0.263, 0.686, -0.019)],
	[0, Vector3(-0.08, 0.86, 0)], [13, Vector3(-0.09, 0.47, 0)], [14, Vector3(-0.097, 0.08, 0.02)],
	[0, Vector3(0.08, 0.86, 0)], [16, Vector3(0.09, 0.47, 0)], [17, Vector3(0.097, 0.08, 0.02)],
]
const COXA := 0.39
const CANELA := 0.39

var primeira_pessoa: bool = false # sem cabeça, para não tapar a câmera
var item: MeshInstance3D
var esqueleto: Skeleton3D
var agachar: float = 0.0 # 0 em pé, 1 agachado
var olhar: float = 0.0 # inclinação da câmera: para baixo é negativo
var tempo: float = 0.0
var fase_antes: float = 0.0
var rumo: float = 0.0 # giro do quadril para o lado em que anda
var sentido: float = 1.0 # -1 andando de costas
var corrida: float = 0.0
var pegada: float = 0.0 # 0 braço solto, 1 item erguido


func _ready() -> void:
	Forma.preparar()
	esqueleto = Skeleton3D.new()
	for i in OSSOS.size():
		var pai: int = OSSOS[i][0]
		esqueleto.add_bone(str(i))
		esqueleto.set_bone_parent(i, pai)
		var junta: Vector3 = OSSOS[i][1] - (OSSOS[pai][1] if pai >= 0 else Vector3.ZERO)
		esqueleto.set_bone_rest(i, Transform3D(Basis.IDENTITY, junta))
	esqueleto.reset_bone_poses()
	add_child(esqueleto)
	_vestir(Forma.corpo)
	if not primeira_pessoa:
		_vestir(Forma.cabeca)
	item = MeshInstance3D.new()
	if primeira_pessoa: # sem cabeça, a sombra ficaria estranha
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	animar(0.0, 0.0, false, 0.0)


func _vestir(malha: ArrayMesh) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = malha
	# O braço erguido sai da caixa de repouso
	visual.custom_aabb = AABB(Vector3(-0.7, -0.1, -1.0), Vector3(1.4, 1.9, 1.6))
	if primeira_pessoa:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	esqueleto.add_child(visual)
	visual.skeleton = visual.get_path_to(esqueleto)


# Direção do passo: x para a direita, y para a frente. As pernas viram e o tronco fica
func apontar(passo: Vector2, delta: float) -> void:
	var alvo := 0.0
	if passo != Vector2.ZERO:
		sentido = -1.0 if passo.y < -0.1 * passo.length() else 1.0
		alvo = clampf(atan2(-passo.x * sentido, absf(passo.y)), -1.2, 1.2)
	rumo = lerpf(rumo, alvo, 1.0 - exp(-9.0 * delta))


# Passada com joelhos e cotovelos, respiração e o braço direito erguido quando segura algo
func animar(fase: float, forca: float, segurando: bool, delta: float) -> void:
	tempo += delta
	var suave := 1.0 - exp(-10.0 * delta)
	if delta > 0.0:
		var ritmo := (fase - fase_antes) / delta
		corrida = lerpf(corrida, smoothstep(8.5, 12.0, ritmo) * forca, suave)
	fase_antes = fase
	pegada = lerpf(pegada, 1.0 if segurando else 0.0, suave)
	var balanco := sin(fase) * forca
	var folego := sin(tempo * 1.7)

	# Quadril desce no meio do passo e quando agacha
	var altura := 0.9 - 0.003 - 0.02 * absf(balanco) - 0.05 * corrida - 0.52 * agachar
	esqueleto.set_bone_pose_position(0, Vector3(0.008 * sin(tempo * 0.6) * (1.0 - forca), altura, 0.1 * agachar))
	_girar(0, Vector3(0, rumo - balanco * 0.12, 0))
	var curva := 0.03 + 0.05 * forca + 0.1 * corrida + 0.12 * agachar
	# O tronco desfaz o giro do quadril
	esqueleto.set_bone_pose_rotation(1, Quaternion(Vector3.UP, -rumo * 0.9)
			* Quaternion.from_euler(Vector3(-curva + folego * 0.008, balanco * 0.2, 0)))
	esqueleto.set_bone_pose_scale(1, Vector3(1.0 + 0.004 * folego, 1.0, 1.0 + 0.012 * folego))
	_girar(2, Vector3(curva * 0.8, -balanco * 0.08 + 0.1 * sin(tempo * 0.45) * (1.0 - forca), 0.02 * sin(tempo * 0.7)))

	for i in 2:
		_passo(13 + i * 3, fase * sentido + PI * i, forca, altura, -1.0 if i == 0 else 1.0)
	_braco(-1.0, -balanco, forca, 0.0)
	_braco(1.0, balanco, forca, pegada)
	_segurar()


# O pé faz o caminho e o joelho se ajeita (triângulo coxa, canela, tornozelo)
func _passo(osso: int, fase: float, forca: float, altura: float, lado: float) -> void:
	var s := sin(fase)
	var no_ar := maxf(0.0, cos(fase))
	var passada := 0.24 + 0.14 * corrida
	var frente := s * passada * forca - 0.02 * lado * (1.0 - forca)
	frente += agachar * (0.12 - 0.08 * lado)
	var ponta := -0.55 * maxf(0.0, -s) * forca + 0.22 * maxf(0.0, s) * no_ar * forca
	var pe_y := 0.08 + (0.07 + 0.1 * corrida) * no_ar * forca + 0.05 * maxf(0.0, -s) * forca
	var alvo := Vector2(frente - 0.02 + 0.1 * agachar, altura - 0.04 - pe_y) # à frente, abaixo do quadril
	var d := clampf(alvo.length(), 0.2, COXA + CANELA - 0.002)
	var coxa := atan2(alvo.x, alvo.y) + acos((COXA * COXA + d * d - CANELA * CANELA) / (2.0 * COXA * d))
	var joelho := acos((COXA * COXA + CANELA * CANELA - d * d) / (2.0 * COXA * CANELA)) - PI
	var abre := lado * (0.03 + 0.1 * agachar)
	_girar(osso, Vector3(coxa, 0, abre))
	_girar(osso + 1, Vector3(joelho, 0, 0))
	_girar(osso + 2, Vector3(ponta - coxa - joelho, -lado * 0.12, -abre))


func _braco(lado: float, onda: float, forca: float, ergue: float) -> void:
	var osso := 3 if lado < 0.0 else 8
	var desce := smoothstep(-0.3, -1.1, olhar)
	var ombro := Vector3(onda * (0.4 + 0.35 * corrida) + 0.02 + 0.35 * agachar, 0, lado * 0.02)
	var dobra := 0.16 + 0.25 * forca + 0.95 * corrida + 0.2 * maxf(0.0, onda) + 0.5 * agachar
	if ergue > 0.001:
		var alvo := Vector2(0.3, 1.55) # ombro e cotovelo
		if primeira_pessoa: # olhando para baixo o braço desce, para a mão não sair da tela
			alvo = Vector2(1.0, 0.95).lerp(Vector2(0.45, 1.05), desce)
		ombro = ombro.lerp(Vector3(alvo.x, 0.0, 0.05), ergue)
		dobra = lerpf(dobra, alvo.y, ergue)
	# Em primeira pessoa o ombro avança, para a mão entrar na visão
	var junta: Vector3 = OSSOS[osso][1] - OSSOS[1][1]
	if primeira_pessoa:
		junta += Vector3(0.02, lerpf(0.06, -0.04, desce) - 0.13 * agachar * desce, -0.2 + 0.05 * desce) * ergue
	esqueleto.set_bone_pose_position(osso, junta)
	_girar(osso, ombro)
	_girar(osso + 1, Vector3(dobra, 0, 0))
	_girar(osso + 2, Vector3(0.05, 0, 0).lerp(Vector3(-0.15, 0.0, 0.0), ergue))
	var fecha := lerpf(0.22 + 0.85 * corrida, 0.95, ergue)
	_girar(osso + 3, Vector3(0, 0, -lado * fecha))
	_girar(osso + 4, Vector3(0, 0, -lado * fecha * 1.3))


# O item fica atravessado no punho fechado
func _segurar() -> void:
	if item.mesh == null:
		return
	var giz := item.mesh.get_aabb().size.x < 0.45
	var tamanho := 0.3 if giz else 0.42
	item.transform = esqueleto.get_bone_global_pose(10) * Transform3D(
		Basis.from_euler(Vector3(0.25, PI / 2.0, 0)).scaled(Vector3.ONE * tamanho),
		Vector3(-0.04, -0.1, -0.035 if giz else -0.02)
	)


func _girar(osso: int, angulos: Vector3) -> void:
	esqueleto.set_bone_pose_rotation(osso, Quaternion.from_euler(angulos))
