extends Node3D
# Não enxerga: caça pelo som. Anda pela grade do labirinto, mesmo quando as paredes mudam.

enum Estado { PATRULHA, INVESTIGAR, CACAR }

const FASE_MINIMA := 2
# Alcance em metros para cada barulho do jogador
const OUVE_CORRIDA := 22.0
const OUVE_OFEGO := 14.0
const OUVE_PASSO := 6.0
const OUVE_PARADO := 1.6
const VELOCIDADES := [1.6, 3.0, 5.0] # o jogador anda a 4 e corre a 7
const DISTANCIA_PEGAR := 1.1

var espera_inicial: float = 20.0
var ativa: bool = false
var estado: Estado = Estado.PATRULHA
var destino: Vector2i # célula que ela quer alcançar
var rota: Array[Vector3] = [] # pontos até a próxima célula
var parada: float = 0.0
var andado: float = 0.0
var passo := AudioStreamPlayer3D.new()
var respiro := AudioStreamPlayer3D.new()

@onready var main = get_parent()
@onready var player: CharacterBody3D = main.get_node("Player")


func _ready() -> void:
	visible = false
	if main.fase < FASE_MINIMA:
		set_physics_process(false)
		return
	criar_corpo()
	criar_sons()


func criar_corpo() -> void:
	var pele := StandardMaterial3D.new()
	pele.albedo_color = Color(0.03, 0.025, 0.025)
	pele.roughness = 1.0
	var orelha := pele.duplicate()
	orelha.emission_enabled = true
	orelha.emission = Color(0.5, 0.05, 0.03)

	_parte(_capsula(0.2, 1.3), pele, Vector3(0, 1.35, 0))
	_parte(_capsula(0.24, 0.55), pele, Vector3(0, 2.15, 0))
	for lado in [-1.0, 1.0]:
		_parte(_capsula(0.07, 1.0), pele, Vector3(lado * 0.13, 0.5, 0))
		_parte(_capsula(0.05, 1.4), pele, Vector3(lado * 0.3, 1.2, 0))
		# Orelhas enormes: a dica de que ela escuta
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.11
		cone.height = 0.42
		cone.radial_segments = 6
		var no := _parte(cone, orelha, Vector3(lado * 0.3, 2.35, 0))
		no.rotation.z = -lado * 0.9


func _capsula(raio: float, altura: float) -> CapsuleMesh:
	var malha := CapsuleMesh.new()
	malha.radius = raio
	malha.height = altura
	malha.radial_segments = 8
	malha.rings = 2
	return malha


func _parte(malha: Mesh, material: Material, posicao: Vector3) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.material_override = material
	no.position = posicao
	add_child(no)
	return no


# Sons graves no espaço 3D, para o jogador saber de que lado ela vem
func criar_sons() -> void:
	passo.stream = preload("res://sons/walk.ogg")
	passo.pitch_scale = 0.6
	passo.max_distance = 28.0
	passo.volume_db = 4.0
	respiro.stream = preload("res://sons/exhalation.ogg")
	respiro.pitch_scale = 0.5
	respiro.max_distance = 14.0
	for som in [passo, respiro]:
		som.position.y = 1.5
		add_child(som)


func _physics_process(delta: float) -> void:
	# Espera a transição de fase e não age no "outro mundo"
	if main.terminou or not player.is_physics_processing() or main.sistemas.alucinacao.ativa:
		return

	if not ativa:
		espera_inicial -= delta
		if espera_inicial <= 0.0:
			aparecer()
		return

	ouvir()
	if not respiro.playing:
		respiro.play()

	var alvo := player.global_position
	alvo.y = 0.0
	var distancia := global_position.distance_to(alvo)

	if distancia < DISTANCIA_PEGAR and caminho_livre():
		pegar()
	elif distancia < main.tamanho_celula and estado != Estado.PATRULHA and caminho_livre():
		rota.clear()
		andar(alvo, delta)
	elif parada > 0.0:
		parada -= delta
	else:
		seguir_rota(delta)


func aparecer() -> void:
	ativa = true
	visible = true
	global_position = main.posicao_centro(celula_longe())
	destino = sortear_celula()
	main.mensagem.text = "Você não está sozinho. Correr faz barulho."


# A célula mais distante em linha reta, para ela não surgir do outro lado da parede
func celula_longe() -> Vector2i:
	var melhor := Vector2i.ZERO
	for celula in main.passagens:
		var daqui: float = main.posicao_centro(celula).distance_to(player.global_position)
		if daqui > main.posicao_centro(melhor).distance_to(player.global_position):
			melhor = celula
	return melhor


func ouvir() -> void:
	var real := player.get_real_velocity()
	var rapidez := Vector2(real.x, real.z).length()
	var alcance := OUVE_PARADO
	if player.correndo and rapidez > 0.5:
		alcance = OUVE_CORRIDA
	elif player.exausto:
		alcance = OUVE_OFEGO
	elif rapidez > 2.0:
		alcance = OUVE_PASSO

	var alvo := player.global_position
	alvo.y = 0.0
	if global_position.distance_to(alvo) > alcance:
		return

	if estado == Estado.PATRULHA:
		main.mensagem.text = "Algo ouviu você."
	estado = Estado.CACAR if alcance >= OUVE_OFEGO else Estado.INVESTIGAR
	destino = celula_de(player.global_position)
	parada = 0.0


func seguir_rota(delta: float) -> void:
	if rota.is_empty():
		planejar()
		return
	andar(rota[0], delta)
	if global_position.distance_to(rota[0]) < 0.05:
		rota.pop_front()


func andar(ponto: Vector3, delta: float) -> void:
	var antes := global_position
	global_position = antes.move_toward(ponto, VELOCIDADES[estado] * delta)
	var direcao := global_position - antes
	if direcao.length() > 0.001:
		rotation.y = atan2(direcao.x, direcao.z)

	andado += direcao.length()
	if andado > 1.3:
		andado = 0.0
		passo.play()


# Decide só a próxima célula, então mudanças nas paredes já entram na conta
func planejar() -> void:
	var atual := celula_de(global_position)
	var centro: Vector3 = main.posicao_centro(atual)
	if global_position.distance_to(centro) > main.tamanho_celula * 0.6:
		rota = [centro]
		return

	if atual == destino:
		# Chegou onde ouviu: para um pouco e volta a patrulhar
		parada = 3.0 if estado != Estado.PATRULHA else 1.0
		estado = Estado.PATRULHA
		destino = sortear_celula()
		return

	# Busca em largura a partir do destino: "veio" aponta o próximo passo
	var veio := {destino: destino}
	var fila: Array[Vector2i] = [destino]
	while not fila.is_empty() and not veio.has(atual):
		var celula: Vector2i = fila.pop_front()
		for direcao in main.passagens[celula]:
			if not veio.has(celula + direcao):
				veio[celula + direcao] = celula
				fila.append(celula + direcao)

	if not veio.has(atual):
		destino = sortear_celula()
		return

	var proxima: Vector2i = veio[atual]
	rota = [meio_da_passagem(atual, proxima), main.posicao_centro(proxima)]


# Passa pelo meio da abertura, que é torta por causa dos ângulos
func meio_da_passagem(a: Vector2i, b: Vector2i) -> Vector3:
	var menor := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	var lados: Array = main.pontas(Vector3i(menor.x, menor.y, 0 if a.y == b.y else 1))
	return (lados[0] + lados[1]) / 2.0


func celula_de(posicao: Vector3) -> Vector2i:
	return Vector2i(
		clampi(roundi(posicao.x / main.tamanho_celula + (main.largura - 1) / 2.0), 0, main.largura - 1),
		clampi(roundi(posicao.z / main.tamanho_celula + (main.altura - 1) / 2.0), 0, main.altura - 1)
	)


func sortear_celula() -> Vector2i:
	return main.passagens.keys().pick_random()


# Não atravessa parede para pegar ninguém
func caminho_livre() -> bool:
	var altura := Vector3(0, 1.0, 0)
	var raio := PhysicsRayQueryParameters3D.create(
		global_position + altura, player.global_position
	)
	var toque := get_world_3d().direct_space_state.intersect_ray(raio)
	return toque.is_empty() or toque.collider == player


func pegar() -> void:
	main.terminou = true
	passo.stop()
	respiro.stop()
	main.get_node("MenuPausa").fim_de_run("Algo encontrou você.")
