extends Node3D
# Ronda, desconfia, caça, procura e faz emboscadas. Aprende com o seu jeito de jogar.

const Corpo := preload("res://scripts/criatura_corpo.gd")
const Sentidos := preload("res://scripts/criatura_sentidos.gd")
const Memoria := preload("res://scripts/criatura_memoria.gd")
const Sons := preload("res://scripts/criatura_sons.gd")

enum Estado { RONDA, DESCONFIADA, CACANDO, PROCURANDO, EMBOSCADA }

const FASE_MINIMA := 2
# Na ordem dos estados. O jogador anda a 4 e corre a 7
const VELOCIDADES := [2.2, 3.6, 5.4, 3.4, 0.0]
const DISTANCIA_PEGAR := 1.1
const TEMPO_GRITO := 0.7 # parada antes de disparar: é a sua chance de reagir
const TEMPO_PARA_VER := 0.35
const OUVE_ARREMESSO := 26.0

var espera_inicial: float = 12.0
var ativa: bool = false
var estado: Estado = Estado.RONDA
var destino: Vector2i
var rota: Array[Vector3] = []
var parada: float = 0.0
var andado: float = 0.0

var corpo: Corpo
var sentidos: Sentidos
var passo := AudioStreamPlayer3D.new()
var respiro := AudioStreamPlayer3D.new()
var voz := AudioStreamPlayer3D.new()
var sons: Dictionary = {}

var pista: Vector3 # último lugar onde ela soube de você
var rumo := Vector3.ZERO
var sem_pista: float = 0.0
var certeza: float = 0.0
var vendo: bool = false
var surda: float = 0.0 # distraída: ignora barulhos fracos
var suspeita: Dictionary = {} # célula -> quanto você anda por ali
var buscar: Array[Vector2i] = []
var marcas_lidas: Dictionary = {}
var relogio_sentidos: float = 0.0

var indo_emboscar: bool = false
var foco_emboscada: Vector3
var tempo_emboscada: float = 0.0
var relogio_emboscada: float = 25.0

@onready var main = get_parent()
@onready var player: CharacterBody3D = main.get_node("Player")


func _ready() -> void:
	visible = false
	if main.fase < FASE_MINIMA:
		Memoria.zerar() # a fase 1 é sempre o começo de uma run
		set_physics_process(false)
		return
	add_to_group("criatura")
	corpo = Corpo.new()
	add_child(corpo)
	# Parede mudou: a rota antiga pode atravessá-la, então calcula de novo
	main.get_node("Mudança").labirinto_mudou.connect(func(_abertas): rota.clear())
	criar_sons()


func criar_sons() -> void:
	passo.stream = preload("res://sons/walk.ogg")
	passo.pitch_scale = 0.6
	passo.max_distance = 28.0
	passo.volume_db = 4.0
	respiro.stream = preload("res://sons/exhalation.ogg")
	respiro.max_distance = 14.0
	voz.max_distance = 45.0
	voz.volume_db = 6.0
	for som in [passo, respiro, voz]:
		som.position.y = 1.5
		add_child(som)
	sons = {"grito": Sons.grito(), "estalos": Sons.estalos(), "lamento": Sons.lamento()}


func _physics_process(delta: float) -> void:
	# Espera a transição de fase e não age no "outro mundo"
	if main.terminou or not player.is_physics_processing() or main.sistemas.alucinacao.ativa:
		return

	var real := player.get_real_velocity()
	Memoria.observar(delta, player.correndo, Vector2(real.x, real.z).length())

	if not ativa:
		espera_inicial -= delta
		if espera_inicial <= 0.0:
			aparecer()
		return

	var antes := global_position
	sem_pista += delta
	surda = maxf(0.0, surda - delta)
	relogio_sentidos -= delta
	if relogio_sentidos <= 0.0:
		relogio_sentidos = 0.1
		sentir(0.1)
	manter_sons()

	var alvo := sentidos.plano(player.global_position)
	var distancia := global_position.distance_to(alvo)
	if distancia < DISTANCIA_PEGAR and sentidos.linha_livre(alvo):
		pegar()
		return

	var sabe_onde: bool = estado == Estado.CACANDO and (vendo or (sem_pista < 0.3 and distancia < main.tamanho_celula))
	if parada > 0.0:
		parada -= delta
		if estado == Estado.CACANDO:
			olhar_para(pista)
	elif estado == Estado.EMBOSCADA:
		esperar(delta)
	elif sabe_onde and sentidos.caminho_largo(alvo):
		rota.clear()
		andar(alvo, delta)
	else:
		seguir_rota(delta)

	if estado == Estado.RONDA and not indo_emboscar:
		relogio_emboscada -= delta
		if relogio_emboscada <= 0.0:
			relogio_emboscada = randf_range(30.0, 50.0)
			planejar_emboscada()

	corpo.animar(
		global_position.distance_to(antes), delta, estado == Estado.CACANDO,
		parada > 0.0, estado == Estado.EMBOSCADA
	)


func aparecer() -> void:
	ativa = true
	visible = true
	global_position = main.posicao_centro(celula_longe())
	sentidos = Sentidos.new(self, main)
	destino = sortear_celula()

	var aviso := Memoria.o_que_aprendeu()
	if aviso == "":
		var toque := DisplayServer.is_touchscreen_available()
		aviso = "Com o giz na mão, %s para distraí-la." % ("toque em Jogar" if toque else "aperte G")
	main.mensagem.text = "Você não está sozinho. " + aviso


func celula_longe() -> Vector2i:
	var melhor := Vector2i.ZERO
	for celula in main.passagens:
		var daqui: float = main.posicao_centro(celula).distance_to(player.global_position)
		if daqui > main.posicao_centro(melhor).distance_to(player.global_position):
			melhor = celula
	return melhor


# ---------- percepção ----------

func sentir(delta: float) -> void:
	vendo = sentidos.ve_jogador(estado == Estado.CACANDO, estado == Estado.EMBOSCADA)
	if vendo:
		certeza = minf(1.0, certeza + delta / TEMPO_PARA_VER)
		if certeza >= 1.0 or estado == Estado.CACANDO:
			cacar(player.global_position)
		elif estado != Estado.EMBOSCADA: # na emboscada não se entrega antes do bote
			desconfiar(player.global_position)
	else:
		certeza = maxf(0.0, certeza - delta)

	var alcance := sentidos.barulho()
	var fraco := alcance < Sentidos.OUVE_OFEGO and alcance > Sentidos.OUVE_PARADO
	# Na emboscada ela deixa você chegar; distraída, só ouve o que é alto ou colado
	var ignora := fraco and (surda > 0.0 or estado == Estado.EMBOSCADA)
	if not ignora and sentidos.distancia_sonora(player.global_position, alcance) <= alcance:
		if fraco:
			if estado == Estado.CACANDO:
				atualizar_pista(player.global_position)
			else:
				desconfiar(player.global_position)
		else:
			cacar(player.global_position)

	for celula in suspeita.keys():
		suspeita[celula] *= 0.996
		if suspeita[celula] < 0.05:
			suspeita.erase(celula)
	ler_marcas()


# Riscos de giz por perto contam que você passou ali
func ler_marcas() -> void:
	var faro := 10.0 if Memoria.riscador() else 6.0
	for marca in get_tree().get_nodes_in_group("marca_jogador"):
		var id: int = marca.get_instance_id()
		var onde: Vector3 = sentidos.plano(marca.global_position)
		if marcas_lidas.has(id) or global_position.distance_to(onde) > faro:
			continue
		marcas_lidas[id] = true
		var celula := celula_de(onde)
		suspeita[celula] = suspeita.get(celula, 0.0) + 0.7
		if estado == Estado.RONDA and not indo_emboscar:
			destino = celula


# Chamada quando o giz arremessado cai
func ouvir_impacto(onde: Vector3) -> void:
	if not ativa or (estado == Estado.CACANDO and vendo):
		return
	if sentidos.distancia_sonora(onde, OUVE_ARREMESSO) > OUVE_ARREMESSO:
		return
	if randf() > Memoria.chance_de_cair():
		main.mensagem.text = "Ela não caiu nessa."
		return

	Memoria.distracoes += 1
	mudar_estado(Estado.DESCONFIADA)
	indo_emboscar = false
	buscar.clear()
	rota.clear()
	destino = celula_de(onde)
	pista = onde
	sem_pista = 2.0
	surda = 4.0
	parada = 0.4
	main.mensagem.text = "Ela foi atrás do barulho."


# ---------- decisões ----------

func atualizar_pista(onde: Vector3) -> void:
	pista = onde
	rumo = player.get_real_velocity()
	sem_pista = 0.0
	destino = prever()


func cacar(onde: Vector3) -> void:
	if estado != Estado.CACANDO:
		match estado:
			Estado.EMBOSCADA: parada = 0.4
			Estado.PROCURANDO: parada = 0.25
			_: parada = TEMPO_GRITO
		mudar_estado(Estado.CACANDO)
		var celula := celula_de(onde)
		suspeita[celula] = suspeita.get(celula, 0.0) + 1.0
	indo_emboscar = false
	buscar.clear()
	atualizar_pista(onde)


func desconfiar(onde: Vector3) -> void:
	if estado == Estado.CACANDO:
		return
	if estado != Estado.DESCONFIADA:
		parada = 0.5
		mudar_estado(Estado.DESCONFIADA)
	indo_emboscar = false
	buscar.clear()
	pista = onde
	sem_pista = 0.0
	destino = celula_de(onde)


func mudar_estado(novo: Estado) -> void:
	if novo == estado:
		return
	var antes := estado
	estado = novo
	match novo:
		Estado.CACANDO:
			falar("grito")
			main.mensagem.text = "Ela te achou. Corra."
		Estado.DESCONFIADA:
			falar("estalos")
			main.mensagem.text = "Algo ouviu você."
		Estado.RONDA:
			if antes == Estado.PROCURANDO:
				falar("lamento")
				main.mensagem.text = "Ela desistiu... por enquanto."


func falar(nome: String) -> void:
	voz.stream = sons[nome]
	voz.play()


# Na emboscada ela fica em silêncio absoluto
func manter_sons() -> void:
	if estado == Estado.EMBOSCADA:
		respiro.stop()
		return
	respiro.pitch_scale = 0.8 if estado == Estado.CACANDO else 0.5
	if not respiro.playing:
		respiro.play()


# Chegou ao destino
func chegar() -> void:
	match estado:
		Estado.CACANDO:
			if sem_pista < 1.0:
				contornar()
			else:
				comecar_busca()
		Estado.DESCONFIADA:
			comecar_busca()
		Estado.PROCURANDO:
			if buscar.is_empty():
				voltar_a_rondar()
			else:
				parada = 0.9 # para e escuta
				destino = buscar.pop_front()
		Estado.RONDA:
			if indo_emboscar:
				indo_emboscar = false
				tempo_emboscada = randf_range(14.0, 24.0)
				mudar_estado(Estado.EMBOSCADA)
				olhar_para(foco_emboscada)
			else:
				parada = 0.6
				destino = escolher_ronda()


# Você está na mesma célula, mas atrás de um pilar: dá a volta
func contornar() -> void:
	var alvo := sentidos.plano(player.global_position)
	for desvio in [Vector3.ZERO, Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
		if sentidos.caminho_largo(alvo + desvio):
			rota = [alvo + desvio]
			return
	var centro: Vector3 = main.posicao_centro(celula_de(global_position))
	if global_position.distance_to(centro) > 0.3:
		rota = [centro]


func comecar_busca() -> void:
	mudar_estado(Estado.PROCURANDO)
	buscar = vizinhanca(destino, 3, 6)
	parada = 1.0
	if not buscar.is_empty():
		destino = buscar.pop_front()


func voltar_a_rondar() -> void:
	mudar_estado(Estado.RONDA)
	parada = 1.0
	destino = escolher_ronda()


# Espera parada perto de um fusível ou do painel
func planejar_emboscada() -> void:
	var pontos := get_tree().get_nodes_in_group("interagivel")
	if pontos.is_empty() or randf() > 0.6:
		return
	var item: Node3D = pontos.pick_random()
	if main.fusiveis_coletados >= main.quantidade_fusiveis:
		for ponto in pontos:
			if "colocados" in ponto: # o painel da saída
				item = ponto

	var celula := celula_de(item.global_position)
	var opcoes: Array[Vector2i] = []
	for direcao in main.passagens[celula]:
		var vizinha: Vector2i = celula + direcao
		# Nunca bem do seu lado
		if main.posicao_centro(vizinha).distance_to(sentidos.plano(player.global_position)) > main.tamanho_celula * 2.5:
			opcoes.append(vizinha)
	if opcoes.is_empty():
		return

	destino = opcoes.pick_random()
	foco_emboscada = main.posicao_centro(celula)
	indo_emboscar = true


func esperar(delta: float) -> void:
	tempo_emboscada -= delta
	if tempo_emboscada <= 0.0:
		voltar_a_rondar()


# Caçando de longe, mira à frente para cortar o caminho
func prever() -> Vector2i:
	var celula := celula_de(pista)
	var longe: bool = global_position.distance_to(pista) > main.tamanho_celula * 1.5
	if estado != Estado.CACANDO or not longe or Vector2(rumo.x, rumo.z).length() < 2.0:
		return celula

	var direcao := Vector2i(0, 1 if rumo.z > 0.0 else -1)
	if absf(rumo.x) > absf(rumo.z):
		direcao = Vector2i(1 if rumo.x > 0.0 else -1, 0)
	for i in (3 if Memoria.corredor() else 2):
		if not main.passagens[celula].has(direcao):
			break
		celula += direcao
	return celula


# Células em volta, começando pelo lado para onde você ia
func vizinhanca(origem: Vector2i, raio: int, maximo: int) -> Array[Vector2i]:
	var passos := {origem: 0}
	var fila: Array[Vector2i] = [origem]
	var lista: Array[Vector2i] = []
	while not fila.is_empty():
		var atual: Vector2i = fila.pop_front()
		if passos[atual] >= raio:
			continue
		for direcao in main.passagens[atual]:
			var vizinha: Vector2i = atual + direcao
			if not passos.has(vizinha):
				passos[vizinha] = passos[atual] + 1
				fila.append(vizinha)
				lista.append(vizinha)

	var sentido := Vector2(rumo.x, rumo.z).normalized()
	lista.sort_custom(func(a: Vector2i, b: Vector2i):
		return Vector2(a - origem).normalized().dot(sentido) > Vector2(b - origem).normalized().dot(sentido))
	return lista.slice(0, maximo)


func escolher_ronda() -> Vector2i:
	# Muito tempo sem sinal: um palpite de onde você está
	var limite := 18.0 if Memoria.cauteloso() else 28.0
	if sem_pista > limite:
		sem_pista = limite * 0.5
		var perto := vizinhanca(celula_de(player.global_position), 2, 6)
		if not perto.is_empty():
			return perto.pick_random()

	if not suspeita.is_empty() and randf() < 0.5:
		var melhor: Vector2i = suspeita.keys()[0]
		for celula in suspeita:
			if suspeita[celula] > suspeita[melhor]:
				melhor = celula
		suspeita[melhor] *= 0.4
		return melhor

	var pontos := get_tree().get_nodes_in_group("interagivel")
	if not pontos.is_empty() and randf() < 0.6:
		return celula_de(pontos.pick_random().global_position)
	return sortear_celula()


# ---------- movimento ----------

func seguir_rota(delta: float) -> void:
	if rota.is_empty():
		planejar()
		return
	andar(rota[0], delta)
	if global_position.distance_to(rota[0]) < 0.05:
		rota.pop_front()


func andar(ponto: Vector3, delta: float) -> void:
	var antes := global_position
	olhar_para(ponto)
	global_position = antes.move_toward(ponto, VELOCIDADES[estado] * delta)

	andado += global_position.distance_to(antes)
	if andado > 1.3:
		andado = 0.0
		passo.play()


func olhar_para(ponto: Vector3) -> void:
	var direcao := ponto - global_position
	if Vector2(direcao.x, direcao.z).length() > 0.01:
		rotation.y = atan2(direcao.x, direcao.z)


# Decide só a próxima célula, então mudanças nas paredes já entram na conta
func planejar() -> void:
	var atual := celula_de(global_position)
	if atual == destino:
		chegar()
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
	var meio := meio_da_passagem(atual, proxima)
	var centro: Vector3 = main.posicao_centro(atual)
	# Se não dá para cortar direto, volta ao centro da célula primeiro
	if not sentidos.caminho_largo(meio) and global_position.distance_to(centro) > 0.3:
		rota = [centro]
		return
	rota = [meio, main.posicao_centro(proxima)]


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


func pegar() -> void:
	main.terminou = true
	passo.stop()
	respiro.stop()
	voz.process_mode = Node.PROCESS_MODE_ALWAYS # o grito continua na tela de fim
	falar("grito")
	olhar_para(player.global_position)
	corpo.abrir_boca()
	main.get_node("MenuPausa").fim_de_run("Algo encontrou você.")
