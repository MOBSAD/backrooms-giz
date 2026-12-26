extends Node3D
# Não enxerga: caça pelo som. Anda pela grade do labirinto, mesmo quando as paredes mudam.
# Lembra onde ouviu, tenta cortar o caminho, vasculha em volta e lê o giz.

const Corpo := preload("res://scripts/criatura_corpo.gd")

enum Estado { PATRULHA, INVESTIGAR, CACAR }

const FASE_MINIMA := 2
# Alcance em metros para cada barulho do jogador
const OUVE_CORRIDA := 22.0
const OUVE_OFEGO := 14.0
const OUVE_PASSO := 6.0
const OUVE_PARADO := 1.6
const OUVE_GIZ := 10.0
const OUVE_ITEM := 9.0
const OUVE_PAINEL := 18.0 # colocar fusíveis chama a atenção
const FARO_GIZ := 6.0 # distância para notar um risco seu
const VELOCIDADES := [1.8, 3.3, 5.2] # o jogador anda a 4 e corre a 7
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
var corpo: Corpo

# Memória
var suspeita: Dictionary = {} # célula -> o quanto ela acha que você anda por ali
var rumo := Vector3.ZERO # para onde você ia na última vez que ouviu
var buscar: Array[Vector2i] = [] # células que faltam vasculhar
var procurando: bool = false
var silencio: float = 0.0 # tempo sem ouvir nada
var giz_antes: int = 0
var fusiveis_antes: int = 0
var marcas_lidas: Dictionary = {}
var relogio_pensar: float = 0.0

@onready var main = get_parent()
@onready var player: CharacterBody3D = main.get_node("Player")


func _ready() -> void:
	visible = false
	if main.fase < FASE_MINIMA:
		set_physics_process(false)
		return
	corpo = Corpo.new()
	add_child(corpo)
	criar_sons()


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

	var antes := global_position
	silencio += delta
	relogio_pensar -= delta
	if relogio_pensar <= 0.0:
		relogio_pensar = 0.5
		pensar()

	ouvir()
	if not respiro.playing:
		respiro.play()

	var alvo := player.global_position
	alvo.y = 0.0
	var distancia := global_position.distance_to(alvo)

	if distancia < DISTANCIA_PEGAR and caminho_livre():
		pegar()
		return
	elif distancia < main.tamanho_celula and estado != Estado.PATRULHA and caminho_livre():
		rota.clear()
		andar(alvo, delta)
	elif parada > 0.0:
		parada -= delta
	else:
		seguir_rota(delta)

	corpo.animar(global_position.distance_to(antes), delta, estado == Estado.CACAR, parada > 0.0)


func aparecer() -> void:
	ativa = true
	visible = true
	global_position = main.posicao_centro(celula_longe())
	destino = sortear_celula()
	var inventario := player.get_node("Inventario")
	giz_antes = inventario.giz
	fusiveis_antes = inventario.fusiveis
	main.mensagem.text = "Você não está sozinho. Correr faz barulho."


# A célula mais distante em linha reta, para ela não surgir do outro lado da parede
func celula_longe() -> Vector2i:
	var melhor := Vector2i.ZERO
	for celula in main.passagens:
		var daqui: float = main.posicao_centro(celula).distance_to(player.global_position)
		if daqui > main.posicao_centro(melhor).distance_to(player.global_position):
			melhor = celula
	return melhor


# Até onde o que você está fazendo agora pode ser ouvido
func alcance_do_barulho() -> float:
	var real := player.get_real_velocity()
	var rapidez := Vector2(real.x, real.z).length()
	var alcance := OUVE_PARADO
	if player.correndo and rapidez > 0.5:
		alcance = OUVE_CORRIDA
	elif player.exausto:
		alcance = OUVE_OFEGO
	elif rapidez > 2.0:
		alcance = OUVE_PASSO

	if (player.get_node("SomRiscar") as AudioStreamPlayer).playing:
		alcance = maxf(alcance, OUVE_GIZ)
	var inventario := player.get_node("Inventario")
	if inventario.giz > giz_antes or inventario.fusiveis > fusiveis_antes:
		alcance = maxf(alcance, OUVE_ITEM)
	giz_antes = inventario.giz
	fusiveis_antes = inventario.fusiveis
	if main.interacao.progresso > 0.0:
		alcance = maxf(alcance, OUVE_PAINEL)
	return alcance


func ouvir() -> void:
	var alcance := alcance_do_barulho()
	var alvo := player.global_position
	alvo.y = 0.0
	if global_position.distance_to(alvo) > alcance:
		return

	if estado == Estado.PATRULHA:
		main.mensagem.text = "Algo ouviu você."
	# Quem já está caçando não desacelera por ouvir um barulho fraco
	if alcance >= OUVE_OFEGO:
		estado = Estado.CACAR
	elif estado != Estado.CACAR:
		estado = Estado.INVESTIGAR

	silencio = 0.0
	rumo = player.get_real_velocity()
	procurando = false
	buscar.clear()
	parada = 0.0
	var celula := celula_de(player.global_position)
	suspeita[celula] = suspeita.get(celula, 0.0) + 0.05
	destino = prever()


# Caçando de longe, ela mira até duas células à frente para cortar o caminho
func prever() -> Vector2i:
	var celula := celula_de(player.global_position)
	var longe: bool = global_position.distance_to(player.global_position) > main.tamanho_celula * 1.5
	if estado != Estado.CACAR or not longe or Vector2(rumo.x, rumo.z).length() < 2.0:
		return celula

	var direcao := Vector2i(0, 1 if rumo.z > 0.0 else -1)
	if absf(rumo.x) > absf(rumo.z):
		direcao = Vector2i(1 if rumo.x > 0.0 else -1, 0)
	for i in 2:
		if not main.passagens[celula].has(direcao):
			break
		celula += direcao
	return celula


# Duas vezes por segundo: esquece aos poucos e procura riscos de giz por perto
func pensar() -> void:
	for celula in suspeita.keys():
		suspeita[celula] *= 0.98
		if suspeita[celula] < 0.05:
			suspeita.erase(celula)

	for marca in get_tree().get_nodes_in_group("marca_jogador"):
		var id: int = marca.get_instance_id()
		var onde: Vector3 = marca.global_position
		onde.y = global_position.y
		if marcas_lidas.has(id) or global_position.distance_to(onde) > FARO_GIZ:
			continue
		marcas_lidas[id] = true
		var celula := celula_de(onde)
		suspeita[celula] = suspeita.get(celula, 0.0) + 0.7
		if estado == Estado.PATRULHA:
			destino = celula


# Células a até duas passagens, começando pelo lado para onde você ia
func vizinhanca(origem: Vector2i) -> Array[Vector2i]:
	var passos_ate := {origem: 0}
	var fila: Array[Vector2i] = [origem]
	var lista: Array[Vector2i] = []
	while not fila.is_empty():
		var atual: Vector2i = fila.pop_front()
		if passos_ate[atual] >= 2:
			continue
		for direcao in main.passagens[atual]:
			var vizinha: Vector2i = atual + direcao
			if not passos_ate.has(vizinha):
				passos_ate[vizinha] = passos_ate[atual] + 1
				fila.append(vizinha)
				lista.append(vizinha)

	var sentido := Vector2(rumo.x, rumo.z).normalized()
	lista.sort_custom(func(a: Vector2i, b: Vector2i):
		return Vector2(a - origem).normalized().dot(sentido) > Vector2(b - origem).normalized().dot(sentido))
	return lista.slice(0, 4)


# Chegou ao destino: decide o que fazer em seguida
func proximo_destino() -> void:
	if estado != Estado.PATRULHA and silencio < 1.0:
		destino = celula_de(player.global_position) # ainda está ouvindo você
		return
	if buscar.is_empty() and estado != Estado.PATRULHA and not procurando:
		procurando = true
		estado = Estado.INVESTIGAR
		buscar = vizinhanca(destino)

	if not buscar.is_empty():
		parada = 1.2 # para e escuta antes de seguir
		destino = buscar.pop_front()
		return

	procurando = false
	estado = Estado.PATRULHA
	parada = 1.0
	destino = escolher_ronda()


func escolher_ronda() -> Vector2i:
	# Muito tempo sem ouvir nada: um palpite de onde você está
	if silencio > 35.0:
		silencio = 15.0
		var perto := vizinhanca(celula_de(player.global_position))
		if not perto.is_empty():
			return perto.pick_random()

	if not suspeita.is_empty() and randf() < 0.5:
		var melhor: Vector2i = suspeita.keys()[0]
		for celula in suspeita:
			if suspeita[celula] > suspeita[melhor]:
				melhor = celula
		suspeita[melhor] *= 0.4
		return melhor

	# Rondar os objetivos: ela sabe onde você precisa ir
	var pontos := get_tree().get_nodes_in_group("interagivel")
	if not pontos.is_empty() and randf() < 0.6:
		return celula_de(pontos.pick_random().global_position)
	return sortear_celula()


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
		proximo_destino()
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
	var ate := player.global_position - global_position
	rotation.y = atan2(ate.x, ate.z)
	corpo.abrir_boca()
	main.get_node("MenuPausa").fim_de_run("Algo encontrou você.")
