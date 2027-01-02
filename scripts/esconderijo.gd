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
const OLHO := 1.0 # altura dos olhos: o meio das frestas fica aqui
const PASSO_FRESTA := 0.08
const TIRA := 0.02 # chapa entre duas frestas
const LARGURA_FRESTA := 0.74
const RECUO := 0.04 # o jogador fica um pouco para o fundo
# Sem luz: a cor já vem sombreada dos vértices; o ruído dá o grão e a ferrugem
const SHADER_FORRO := """shader_type spatial;
render_mode unshaded;
uniform sampler2D tex_ruido : repeat_enable, filter_linear_mipmap;
varying vec3 pos;
varying vec3 lado;
void vertex() {
	pos = VERTEX;
	lado = abs(NORMAL);
}
void fragment() {
	vec2 uv = lado.y > 0.6 ? pos.xz : vec2(pos.x + pos.z, pos.y);
	float mancha = texture(tex_ruido, uv * 0.3 + 0.37).r;
	float grao = texture(tex_ruido, uv * 1.7).r;
	vec3 cor = pow(COLOR.rgb, vec3(2.2));
	float brilho = dot(cor, vec3(0.33));
	cor = mix(cor, brilho * vec3(2.1, 0.8, 0.3), smoothstep(0.5, 0.72, mancha) * 0.8);
	ALBEDO = cor * (0.75 + 0.5 * grao);
}
"""

static var malha_corpo: ArrayMesh
static var malha_porta: ArrayMesh # por fora, com o fundo escuro nas frestas
static var malha_vazada: ArrayMesh # a mesma, vazada, para ver através
static var malha_forro: ArrayMesh
static var malha_forro_porta: ArrayMesh
static var material_forro: ShaderMaterial

var ocupado: bool = false
var corpo := MeshInstance3D.new()
var porta := MeshInstance3D.new()
var dobradica := Node3D.new()
var forro := MeshInstance3D.new()
var forro_porta := MeshInstance3D.new()
var som := AudioStreamPlayer3D.new()
var tween: Tween
var tween_porta: Tween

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
	forro.mesh = malha_forro
	forro_porta.mesh = malha_forro_porta
	add_child(forro)
	dobradica.add_child(forro_porta)
	for visual in [forro, forro_porta]:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.hide()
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
	for vazada in [false, true]:
		molde = Node3D.new()
		_chapa_da_porta(molde, 0.01, 0.02, COR.lightened(0.08))
		if not vazada:
			Cenario._cx(molde, Vector3(LARGURA_FRESTA + 0.04, FRESTAS * PASSO_FRESTA + 0.04, 0.006), Vector3(m.x / 2.0, OLHO - MEIO, -0.004), Cenario.ESCURO)
		Cenario._cx(molde, Vector3(0.04, 0.2, 0.05), Vector3(m.x - 0.12, OLHO - MEIO - 0.34, 0.03), Cenario.METAL)
		Cenario._cx(molde, Vector3(0.16, 0.07, 0.008), Vector3(m.x / 2.0, 0.5, 0.022), Cenario.METAL) # plaqueta
		if vazada:
			malha_vazada = Cenario._fundir(molde)
		else:
			malha_porta = Cenario._fundir(molde)
		molde.free()
	criar_forro()


# Chapa com buracos de verdade entre as tiras
static func _chapa_da_porta(molde: Node3D, z: float, grossura: float, cor: Color) -> void:
	var meio := MEDIDA.x / 2.0
	var largura := MEDIDA.x - 0.02
	var altura := FRESTAS * PASSO_FRESTA - TIRA
	var centro := OLHO - MEIO
	var pe := 0.03 - MEIO
	var topo := MEDIDA.y - 0.03 - MEIO
	var baixo := centro - altura / 2.0
	var alto := centro + altura / 2.0
	Cenario._cx(molde, Vector3(largura, baixo - pe, grossura), Vector3(meio, (baixo + pe) / 2.0, z), cor)
	Cenario._cx(molde, Vector3(largura, topo - alto, grossura), Vector3(meio, (topo + alto) / 2.0, z), cor)
	var borda := (largura - LARGURA_FRESTA) / 2.0
	for lado in [-0.5, 0.5]:
		Cenario._cx(molde, Vector3(borda, altura, grossura), Vector3(meio + lado * (LARGURA_FRESTA + borda), centro, z), cor)
	for i in range(1, FRESTAS):
		Cenario._cx(molde, Vector3(LARGURA_FRESTA, TIRA, grossura), Vector3(meio, baixo - TIRA / 2.0 + i * PASSO_FRESTA, z), cor)


# O lado de dentro: chapa dobrada, ferrugem e um gancho, com a luz já pintada
static func criar_forro() -> void:
	var m := MEDIDA
	var base := -MEIO
	var alto := m.y - 0.13
	var meio_y := base + 0.08 + alto / 2.0
	var molde := Node3D.new()
	Cenario._cx(molde, Vector3(m.x - 0.08, alto, 0.01), Vector3(0, meio_y, -m.z / 2.0 + 0.046), COR)
	for x in [-0.22, 0.0, 0.22]:
		Cenario._cx(molde, Vector3(0.025, alto, 0.012), Vector3(x, meio_y, -m.z / 2.0 + 0.056), COR.lightened(0.1))
	Cenario._cx(molde, Vector3(m.x - 0.08, 0.01, m.z - 0.04), Vector3(0, base + 0.086, 0.006), Cenario.FERRUGEM)
	Cenario._cx(molde, Vector3(m.x - 0.08, 0.01, m.z - 0.04), Vector3(0, base + m.y - 0.046, 0.006), COR)
	for lado in [-1.0, 1.0]:
		var x: float = lado * (m.x / 2.0 - 0.046)
		Cenario._cx(molde, Vector3(0.01, alto, m.z - 0.04), Vector3(x, meio_y, 0.006), COR)
		for z in [-0.14, 0.06, 0.25]: # dobras da chapa
			Cenario._cx(molde, Vector3(0.014, alto, 0.022), Vector3(x - lado * 0.008, meio_y, z), COR.lightened(0.12))
		Cenario._cx(molde, Vector3(0.012, 0.03, m.z - 0.08), Vector3(x - lado * 0.01, OLHO - MEIO + 0.3, 0), COR.lightened(0.05))
	# Gancho na lateral, com um cabide de arame pendurado
	var gancho := Vector3(m.x / 2.0 - 0.075, OLHO - MEIO + 0.17, 0.155)
	Cenario._cil(molde, 0.006, 0.07, gancho, Cenario.METAL).rotation.z = PI / 2.0
	Cenario._cil(molde, 0.006, 0.03, gancho + Vector3(-0.032, 0.012, 0), Cenario.METAL)
	var no := gancho + Vector3(-0.012, -0.05, 0)
	Cenario._cil(molde, 0.003, 0.05, no + Vector3(0, 0.025, 0), Cenario.METAL)
	for lado in [-1.0, 1.0]:
		Cenario._cil(molde, 0.003, 0.15, no + Vector3(0, -0.035, lado * 0.065), Cenario.METAL).rotation.x = lado * 1.08
	Cenario._cil(molde, 0.003, 0.264, no + Vector3(0, -0.07, 0), Cenario.METAL).rotation.x = PI / 2.0
	malha_forro = _sombrear(Cenario._fundir(molde), Vector3(0, OLHO - MEIO, m.z / 2.0))
	molde.free()

	molde = Node3D.new()
	_chapa_da_porta(molde, -0.006, 0.012, COR)
	var abaixo := OLHO - MEIO - FRESTAS * PASSO_FRESTA / 2.0
	for y in [abaixo - 0.06, abaixo - 0.6, abaixo + FRESTAS * PASSO_FRESTA + 0.07]: # reforços
		Cenario._cx(molde, Vector3(m.x - 0.16, 0.03, 0.014), Vector3(m.x / 2.0, y, -0.017), COR.lightened(0.15))
	Cenario._cil(molde, 0.007, m.y - 0.2, Vector3(m.x - 0.065, meio_y, -0.02), Cenario.METAL) # tranca
	Cenario._cx(molde, Vector3(0.05, 0.09, 0.02), Vector3(m.x - 0.075, OLHO - MEIO - 0.34, -0.022), Cenario.METAL)
	for y in [-0.7, 0.05, 0.7]: # dobradiças
		Cenario._cil(molde, 0.01, 0.1, Vector3(0.055, y, -0.018), Cenario.FERRUGEM)
	malha_forro_porta = _sombrear(Cenario._fundir(molde), Vector3(m.x / 2.0, OLHO - MEIO, 0))
	molde.free()


# Pinta nos vértices a pouca luz que entra pelas frestas, sem depender das lâmpadas
static func _sombrear(malha: ArrayMesh, fresta: Vector3) -> ArrayMesh:
	var dados := malha.surface_get_arrays(0)
	var pontos: PackedVector3Array = dados[Mesh.ARRAY_VERTEX]
	var normais: PackedVector3Array = dados[Mesh.ARRAY_NORMAL]
	var cores: PackedColorArray = dados[Mesh.ARRAY_COLOR]
	for i in pontos.size():
		var ate := fresta - pontos[i]
		var luz := 0.3 + 0.35 * maxf(0.0, normais[i].dot(ate.normalized())) / (0.6 + ate.length_squared())
		cores[i] = Color(cores[i] * luz, 1.0)
	dados[Mesh.ARRAY_COLOR] = cores
	if material_forro == null:
		material_forro = ShaderMaterial.new()
		material_forro.shader = Shader.new()
		material_forro.shader.code = SHADER_FORRO
		material_forro.set_shader_parameter("tex_ruido", preload("res://texturas/ruido.png"))
	var pronta := ArrayMesh.new()
	pronta.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
	pronta.surface_set_material(0, material_forro)
	return pronta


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
	mostrar_interior(true)
	mexer_porta(true)
	var dentro := global_position - global_basis.z * RECUO
	dentro.y = player.global_position.y
	var giro := player.rotation.y + angle_difference(player.rotation.y, global_rotation.y + PI)
	novo_tween()
	tween.tween_property(player, "global_position", dentro, 0.35)
	tween.parallel().tween_property(player, "rotation:y", giro, 0.35)
	tween.tween_callback(func():
		ocupado = true
		mexer_porta(false))


func sair() -> void:
	ocupado = false
	mexer_porta(true)
	var fora := frente()
	fora.y = player.global_position.y
	novo_tween()
	tween.tween_interval(0.15) # a porta sai da frente primeiro
	tween.tween_property(player, "global_position", fora, 0.3)
	tween.tween_callback(func():
		player.sair_do_esconderijo()
		mostrar_interior(false)
		mexer_porta(false))


# A criatura abriu com você dentro
func revelar() -> void:
	if tween:
		tween.kill()
	ocupado = false
	mostrar_interior(true)
	mexer_porta(true, 0.15)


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


func mexer_porta(aberta: bool, duracao: float = 0.3) -> void:
	som.play()
	if tween_porta:
		tween_porta.kill()
	tween_porta = create_tween()
	tween_porta.tween_property(dobradica, "rotation:y", -1.7 if aberta else 0.0, duracao)


# Só existe para quem está dentro: o forro escuro e as frestas vazadas
func mostrar_interior(mostrar: bool) -> void:
	forro.visible = mostrar
	forro_porta.visible = mostrar
	porta.mesh = malha_vazada if mostrar else malha_porta
