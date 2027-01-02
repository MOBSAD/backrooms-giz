extends Node3D
# Armário onde o jogador se esconde. O +Z aponta para fora da parede.

const Cenario := preload("res://scripts/cenario.gd")
const Sons := preload("res://scripts/sons_colisao.gd")

const MEDIDA := Vector3(0.9, 2.1, 0.7)
const MEIO := 1.1 # altura do centro, para a mira da interação
const PASSO_FORA := 0.95 # do centro até onde se fica na frente
const DO_CANTO := 0.95 # longe da quina, para não fechar a passagem se a parede sumir
const COR := Color(0.2, 0.27, 0.26)
const FRESTAS := 4

static var malha_corpo: ArrayMesh
static var malha_porta: ArrayMesh

var ocupado: bool = false
var corpo := MeshInstance3D.new()
var porta := MeshInstance3D.new()
var dobradica := Node3D.new()
var som := AudioStreamPlayer3D.new()
var escuro: CanvasLayer
var tween: Tween

@onready var main = get_parent()
@onready var player: CharacterBody3D = main.get_node("Player")


# ---------- distribuição ----------

static func espalhar(cena: Node3D) -> void:
	var total := clampi(2 + cena.passagens.size() / 40, 3, 6)
	var usadas: Array[Vector2i] = []
	# Primeiro bem separados; se não couber, aceita mais perto
	for separacao in [3, 2, 1]:
		for celula in cena.celulas_livres():
			if usadas.size() >= total:
				break
			if _distancia(celula, cena.saida_celula) < 2 or _distancia(celula, cena.inicio) < 1:
				continue
			if usadas.any(func(outra): return _distancia(celula, outra) < separacao):
				continue
			var lugar := _lugar(cena, celula)
			if lugar.is_empty():
				continue
			usadas.append(celula)
			var armario = new()
			armario.transform = Transform3D(Basis.looking_at(-lugar[1]), lugar[0] + Vector3.UP * MEIO)
			cena.add_child(armario)
	cena.celulas_com_armario = usadas


static func _distancia(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


# Encostado numa parede que existe, com espaço para entrar: [posição, normal]
static func _lugar(cena: Node3D, celula: Vector2i) -> Array:
	var v: Dictionary = cena.vertices
	var centro: Vector3 = cena.posicao_centro(celula)
	var bordas := [
		[Vector2i(0, -1), v[celula], v[celula + Vector2i(1, 0)]],
		[Vector2i(1, 0), v[celula + Vector2i(1, 0)], v[celula + Vector2i.ONE]],
		[Vector2i(0, 1), v[celula + Vector2i.ONE], v[celula + Vector2i(0, 1)]],
		[Vector2i(-1, 0), v[celula + Vector2i(0, 1)], v[celula]],
	]
	var opcoes := []
	for borda in bordas:
		if cena.passagens[celula].has(borda[0]):
			continue
		for pontas in [[borda[1], borda[2]], [borda[2], borda[1]]]:
			var direcao: Vector3 = (pontas[1] - pontas[0]).normalized()
			var normal := direcao.cross(Vector3.UP).normalized()
			if normal.dot(centro - pontas[0]) < 0.0:
				normal = -normal
			var onde: Vector3 = pontas[0] + direcao * DO_CANTO + normal * (MEDIDA.z / 2.0 + 0.16)
			# Sobra passagem ao lado, mesmo que esta parede mude de lugar?
			var livre: bool = pontas[0].distance_to(pontas[1]) - DO_CANTO - MEDIDA.x / 2.0 > 1.15
			var fora := onde + normal * PASSO_FORA
			for outra in bordas:
				if fora.distance_to(Geometry3D.get_closest_point_to_segment(fora, outra[1], outra[2])) < 0.72:
					livre = false
			if livre:
				opcoes.append([onde, normal])
	return opcoes.pick_random() if not opcoes.is_empty() else []


# ---------- montagem ----------

func _ready() -> void:
	add_to_group("interagivel")
	add_to_group("esconderijo")
	if malha_corpo == null:
		criar_malhas()
	corpo.mesh = malha_corpo
	porta.mesh = malha_porta
	add_child(corpo)
	dobradica.position = Vector3(-MEDIDA.x / 2.0, 0, MEDIDA.z / 2.0)
	dobradica.add_child(porta)
	add_child(dobradica)
	for visual in [corpo, porta]:
		Cenario._limitar_distancia(visual)

	# Camada dos móveis: só o jogador esbarra, a criatura passa
	var bloco := StaticBody3D.new()
	bloco.collision_layer = Cenario.CAMADA
	bloco.collision_mask = 0
	var caixa := BoxShape3D.new()
	caixa.size = MEDIDA
	var forma := CollisionShape3D.new()
	forma.shape = caixa
	forma.position.y = MEDIDA.y / 2.0 - MEIO
	bloco.add_child(forma)
	add_child(bloco)

	som.stream = Sons.som("metal")
	som.pitch_scale = 0.55
	som.volume_db = -8.0
	som.max_distance = 18.0
	add_child(som)


static func criar_malhas() -> void:
	var m := MEDIDA
	var base := -MEIO
	var molde := Node3D.new()
	Cenario._cx(molde, Vector3(m.x, m.y, 0.04), Vector3(0, base + m.y / 2.0, -m.z / 2.0 + 0.02), COR)
	for lado in [-0.5, 0.5]:
		Cenario._cx(molde, Vector3(0.04, m.y, m.z), Vector3(lado * (m.x - 0.04), base + m.y / 2.0, 0), COR)
	for y in [0.06, m.y - 0.02]:
		Cenario._cx(molde, Vector3(m.x, 0.04, m.z), Vector3(0, base + y, 0), COR.darkened(0.2))
	malha_corpo = Cenario._fundir(molde)
	molde.free()

	# A porta gira pela borda esquerda
	molde = Node3D.new()
	Cenario._cx(molde, Vector3(m.x - 0.02, m.y - 0.06, 0.04), Vector3(m.x / 2.0, base + m.y / 2.0, 0), COR.lightened(0.08))
	for i in FRESTAS:
		Cenario._cx(molde, Vector3(m.x * 0.6, 0.03, 0.01), Vector3(m.x / 2.0, 0.35 + i * 0.09, 0.022), Cenario.ESCURO)
	Cenario._cx(molde, Vector3(0.04, 0.2, 0.05), Vector3(m.x - 0.12, 0.0, 0.03), Cenario.METAL)
	malha_porta = Cenario._fundir(molde)
	molde.free()


# ---------- interação ----------

func texto(_inventario: Node) -> String:
	return "sair do armário" if ocupado else "esconder-se no armário"


func tempo() -> float:
	return 0.0 if ocupado else 0.6


func interagir(_inventario: Node) -> void:
	if player.esconderijo == null:
		entrar()
	elif ocupado:
		sair()


# No chão, na frente da porta
func frente() -> Vector3:
	var ponto := global_position + global_basis.z * PASSO_FORA
	ponto.y = 0.0
	return ponto


func entrar() -> void:
	# Ela confere se está vendo antes de você sumir
	get_tree().call_group("criatura", "jogador_escondeu", self)
	player.esconder(self)
	mexer_porta(true)
	var dentro := Vector3(global_position.x, player.global_position.y, global_position.z)
	var giro := player.rotation.y + angle_difference(player.rotation.y, global_rotation.y + PI)
	novo_tween()
	tween.tween_property(player, "global_position", dentro, 0.35)
	tween.parallel().tween_property(player, "rotation:y", giro, 0.35)
	tween.tween_callback(func():
		ocupado = true
		mexer_porta(false)
		mostrar_por_fora(false)
		escurecer())


func sair() -> void:
	ocupado = false
	clarear()
	mostrar_por_fora(true)
	mexer_porta(true)
	var fora := frente()
	fora.y = player.global_position.y
	novo_tween()
	tween.tween_property(player, "global_position", fora, 0.3)
	tween.tween_callback(func():
		player.sair_do_esconderijo()
		mexer_porta(false))


# A criatura abriu com você dentro
func revelar() -> void:
	if tween:
		tween.kill()
	ocupado = false
	clarear()
	mostrar_por_fora(false)
	som.play()


# A criatura abriu e não havia ninguém
func abrir_vazio() -> void:
	mexer_porta(true)
	novo_tween()
	tween.tween_interval(1.2)
	tween.tween_callback(mexer_porta.bind(false))


func novo_tween() -> void:
	if tween:
		tween.kill()
	tween = create_tween()


func mexer_porta(aberta: bool) -> void:
	som.play()
	create_tween().tween_property(dobradica, "rotation:y", -1.7 if aberta else 0.0, 0.3)


# De dentro, o que aparece é a fresta desenhada na tela
func mostrar_por_fora(mostrar: bool) -> void:
	corpo.visible = mostrar
	porta.visible = mostrar


func escurecer() -> void:
	escuro = CanvasLayer.new()
	escuro.layer = -1 # atrás do HUD e dos botões do celular
	add_child(escuro)
	var tela := Control.new()
	tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tela.draw.connect(desenhar_frestas.bind(tela))
	tela.resized.connect(tela.queue_redraw)
	escuro.add_child(tela)
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func clarear() -> void:
	if escuro:
		escuro.queue_free()
		escuro = null


func desenhar_frestas(tela: Control) -> void:
	var t := tela.size
	var preto := Color(0.01, 0.012, 0.012)
	var topo := t.y * 0.26
	var fim := t.y * 0.72
	var lado := t.x * 0.1
	tela.draw_rect(Rect2(0, 0, t.x, topo), preto)
	tela.draw_rect(Rect2(0, fim, t.x, t.y - fim), preto)
	for x in [0.0, t.x - lado]:
		tela.draw_rect(Rect2(x, topo, lado, fim - topo), preto)
	var vao := (fim - topo) / FRESTAS
	for i in range(1, FRESTAS):
		tela.draw_rect(Rect2(lado, topo + vao * i - t.y * 0.018, t.x - lado * 2.0, t.y * 0.036), preto)
