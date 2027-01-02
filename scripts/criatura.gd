extends Node3D
# Ronda, desconfia, caça, procura e faz emboscadas. Aprende com o seu jeito de jogar.

const Corpo := preload("res://scripts/criatura_corpo.gd")
const Sentidos := preload("res://scripts/criatura_sentidos.gd")
const Memoria := preload("res://scripts/criatura_memoria.gd")
const Sons := preload("res://scripts/criatura_sons.gd")

enum Estado { RONDA, DESCONFIADA, CACANDO, PROCURANDO, EMBOSCADA, ESPREITA, CONFERINDO }

const FASE_MINIMA := 2
# Na ordem dos estados. O jogador anda a 4 e corre a 7
const VELOCIDADES := [2.5, 4.0, 5.8, 3.8, 0.0, 2.6, 4.0]
const VELOCIDADE_MAXIMA := 6.6 # abaixo da sua corrida (7): dá para escapar
const DISTANCIA_PEGAR := 1.1
const TEMPO_GRITO := 0.45 # parada antes de disparar: é a sua chance de reagir
const TEMPO_PARA_VER := 0.35
const TEMPO_ESCUTA := 3.0 # parada na frente do armário, sem saber se você está lá
const CHANCE_ABRIR := 0.5
const OUVE_ARREMESSO := 26.0
const PALPITES := 48 # lugares imaginados onde você pode estar
const BUSCAS := 6 # células conferidas antes de desistir

var espera_inicial: float = 8.0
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
var buscas: int = 0
# Cada palpite é um "você" imaginado: posições e para onde cada um seguia
var palpites: Array[Vector2i] = []
var palpites_rumo: Array[Vector2i] = []
var relogio_palpites: float = 0.0
var marcas_lidas: Dictionary = {}
var relogio_sentidos: float = 0.0

var indo_emboscar: bool = false
var foco_emboscada: Vector3
var tempo_emboscada: float = 0.0
var relogio_emboscada: float = 15.0

var relogio_espreita: float = 30.0
var tempo_espreita: float = 0.0
var fugindo: bool = false # flagrada espreitando
var relogio_isca: float = 4.0
var emboscadas: Array[Vector2i] = [] # onde já esperou, para variar

var impacto_antes := Vector3.INF # onde caiu o último giz que a enganou
var armarios_usados: Dictionary = {} # armário -> fugas suas nele, nesta fase
var ultimas_celulas: Array[Vector2i] = [] # para notar que está dando voltas
var visitadas: Dictionary = {} # célula -> quando passou
var relogio_voltas: float = 0.0
var vida: float = 0.0
var relogio_corte: float = 0.0
var corte := Vector2i(-1, -1)

var armario: Node3D # o que ela foi conferir
var armario_certo: bool = false # viu você entrar ou ouviu um grito
var tempo_armario: float = 0.0
var descanso_armario: float = 0.0 # não confere outro por palpite logo em seguida

var celula_jogador := Vector2i(-1, -1)
var direcao_jogador := Vector2i.ZERO

@onready var main = get_parent()
@onready var player: CharacterBody3D = main.get_node("Player")


func _ready() -> void:
	visible = false
	Memoria.carregar()
	if main.fase < FASE_MINIMA:
		Memoria.zerar_run() # a fase 1 é sempre o começo de uma run
		set_physics_process(false)
		return
	Memoria.envelhecer()
	add_to_group("criatura")
	corpo = Corpo.new()
	add_child(corpo)
	# Parede mudou: a rota antiga pode atravessá-la, então calcula de novo
	main.get_node("Mudança").labirinto_mudou.connect(func(_abertas): rota.clear())
	criar_sons()
	add_child(preload("res://scripts/batimento.gd").new())


# Fim de fase, nova run, menu e fechar o jogo passam todos por aqui
func _exit_tree() -> void:
	Memoria.salvar()


func _notification(what: int) -> void:
	# No Android o app em segundo plano pode ser encerrado sem aviso
	if what == NOTIFICATION_APPLICATION_PAUSED:
		Memoria.salvar()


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
	sons = {
		"grito": Sons.grito(), "estalos": Sons.estalos(), "lamento": Sons.lamento(),
		"risada": Sons.risada(),
		# Imita os seus próprios sons para te atrair
		"giz": preload("res://sons/giz.ogg"), "item": preload("res://sons/collect.ogg"),
	}


func _physics_process(delta: float) -> void:
	# Espera a transição de fase e não age com o jogador parado.
	if main.terminou or not player.is_physics_processing():
		return

	var real := player.get_real_velocity()
	Memoria.observar(delta, player.correndo, Vector2(real.x, real.z).length())
	estudar_jogador()

	if not ativa:
		espera_inicial -= delta
		if espera_inicial <= 0.0:
			aparecer()
		return

	var antes := global_position
	sem_pista += delta
	surda = maxf(0.0, surda - delta)
	descanso_armario = maxf(0.0, descanso_armario - delta)
	relogio_sentidos -= delta
	if relogio_sentidos <= 0.0:
		relogio_sentidos = 0.2
		sentir(0.2)
	manter_sons()
	pensar(delta)

	var alvo := sentidos.plano(player.global_position)
	var distancia := global_position.distance_to(alvo)
	if player.esconderijo == null and distancia < DISTANCIA_PEGAR and sentidos.linha_livre(alvo):
		pegar()
		return

	var sabe_onde: bool = player.esconderijo == null and estado == Estado.CACANDO and (vendo or (sem_pista < 0.3 and distancia < main.tamanho_celula))
	if parada > 0.0:
		parada -= delta
		if estado == Estado.CACANDO:
			olhar_para(pista)
	elif estado == Estado.EMBOSCADA:
		esperar(delta)
	elif estado == Estado.ESPREITA:
		espreitar(delta, alvo, distancia)
	elif estado == Estado.CONFERINDO:
		conferindo(delta)
	elif sabe_onde and sentidos.caminho_largo(alvo):
		rota.clear()
		andar(alvo, delta)
	else:
		seguir_rota(delta)

	if estado == Estado.RONDA and not indo_emboscar:
		var pressa := 1.0 + Memoria.raiva(main.fase)
		relogio_emboscada -= delta * pressa
		relogio_espreita -= delta * pressa
		if relogio_emboscada <= 0.0:
			relogio_emboscada = randf_range(20.0, 35.0)
			planejar_emboscada()
		elif relogio_espreita <= 0.0 and distancia > main.tamanho_celula * 2.0:
			comecar_espreita()

	corpo.animar(
		global_position.distance_to(antes), delta, estado == Estado.CACANDO,
		parada > 0.0 or (estado == Estado.CONFERINDO and tempo_armario > 0.0),
		estado == Estado.EMBOSCADA
	)


func aparecer() -> void:
	ativa = true
	visible = true
	global_position = main.posicao_centro(celula_longe())
	sentidos = Sentidos.new(self, main)
	destino = sortear_celula()


func celula_longe() -> Vector2i:
	var melhor := Vector2i.ZERO
	for celula in main.passagens:
		var daqui: float = main.posicao_centro(celula).distance_to(player.global_position)
		if daqui > main.posicao_centro(melhor).distance_to(player.global_position):
			melhor = celula
	return melhor


# ---------- percepção ----------

func sentir(delta: float) -> void:
	# Espreitando, só a sua corrida tira ela do jogo
	if estado == Estado.ESPREITA:
		if player.correndo and sentidos.distancia_sonora(player.global_position, Sentidos.OUVE_CORRIDA) <= Sentidos.OUVE_CORRIDA:
			cacar(player.global_position)
		return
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
	if player.esconderijo:
		escutar_armario(alcance)
		alcance = 0.0
	var fraco := alcance < Sentidos.OUVE_OFEGO and alcance > Sentidos.OUVE_PARADO
	# Na emboscada ela deixa você chegar; distraída, só ouve o que é alto ou colado
	var ignora := fraco and (surda > 0.0 or estado == Estado.EMBOSCADA)
	if alcance > 0.0 and not ignora and sentidos.distancia_sonora(player.global_position, alcance) <= alcance:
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
	if not ativa or (estado == Estado.CACANDO and vendo) or (estado == Estado.CONFERINDO and armario_certo):
		return
	if sentidos.distancia_sonora(onde, OUVE_ARREMESSO) > OUVE_ARREMESSO:
		return
	# Repetir no mesmo lugar convence menos
	var repetido: bool = impacto_antes.distance_to(onde) < main.tamanho_celula * 1.5
	if randf() > Memoria.chance_de_cair() * (0.6 if repetido else 1.0):
		if estado == Estado.RONDA or estado == Estado.PROCURANDO:
			falar("risada") # você fica sabendo que não colou
		return

	impacto_antes = onde
	Memoria.anotar_distracao()
	ir_ao_barulho(onde)


# Alarme de carro: alto demais para desconfiar, ela sempre vai ver
func ouvir_alarme(onde: Vector3) -> void:
	if not ativa or (estado == Estado.CACANDO and vendo) or (estado == Estado.CONFERINDO and armario_certo):
		return
	if estado == Estado.DESCONFIADA and destino == celula_de(onde):
		return # já está indo
	if global_position.distance_to(onde) < main.tamanho_celula:
		return # já chegou
	ir_ao_barulho(onde)


func ir_ao_barulho(onde: Vector3) -> void:
	mudar_estado(Estado.DESCONFIADA)
	indo_emboscar = false
	buscas = 0
	rota.clear()
	destino = celula_de(onde)
	pista = onde
	sem_pista = 2.0
	surda = 4.0
	parada = 0.4


# ---------- armários ----------

# Chamada quando você entra num armário, antes de sumir
func jogador_escondeu(qual: Node3D) -> void:
	if ativa and (vendo or sentidos.ve_jogador(estado == Estado.CACANDO, estado == Estado.EMBOSCADA)):
		vendo = false
		certeza = 0.0
		conferir(qual, true)


# Você está escondido e fez barulho: voz no microfone ou respiração ofegante
func escutar_armario(alcance: float) -> void:
	if alcance <= 0.0 or (surda > 0.0 and alcance < Sentidos.OUVE_OFEGO):
		return
	if sentidos.distancia_sonora(player.global_position, alcance) > alcance:
		return
	var gritou: bool = alcance >= Config.microfone.OUVE_GRITO
	if estado != Estado.CONFERINDO or armario != player.esconderijo:
		conferir(player.esconderijo, gritou)
	elif gritou or tempo_armario > 0.0: # já está na frente, escutando
		armario_certo = true


func conferir(qual: Node3D, certo: bool) -> void:
	armario = qual
	armario_certo = certo
	tempo_armario = 0.0
	indo_emboscar = false
	fugindo = false
	buscas = 0
	rota.clear()
	pista = qual.frente()
	sem_pista = 0.0
	destino = celula_de(pista)
	if estado != Estado.CONFERINDO:
		parada = TEMPO_GRITO
		mudar_estado(Estado.CONFERINDO)
		falar("grito" if certo else "estalos")


func conferindo(delta: float) -> void:
	var frente: Vector3 = armario.frente()
	if global_position.distance_to(frente) > 0.1:
		if celula_de(global_position) == destino and sentidos.linha_livre(frente):
			rota.clear()
			andar(frente, delta)
		else:
			seguir_rota(delta)
		return

	# Parada diante da porta. Se fizer barulho agora, ela tem certeza
	olhar_para(sentidos.plano(armario.global_position))
	tempo_armario += delta
	if tempo_armario < (0.5 if armario_certo else TEMPO_ESCUTA):
		return
	tempo_armario = 0.0
	descanso_armario = 12.0
	if armario_certo or randf() < CHANCE_ABRIR + minf(0.3, armarios_usados.get(armario, 0) * 0.15):
		abrir_armario()
	else:
		ir_embora()


func abrir_armario() -> void:
	if player.esconderijo == armario:
		armario.revelar()
		pegar()
		return
	armario.abrir_vazio()
	comecar_busca()


func ir_embora() -> void:
	falar("lamento")
	mudar_estado(Estado.RONDA)
	sem_pista = 0.0
	parada = 0.6
	rota.clear()
	destino = sortear_celula()


# Um armário perto de onde você sumiu, se ela já desconfia deles.
# O que você já usou nesta fase chama mais atenção
func armario_suspeito() -> Node3D:
	if descanso_armario > 0.0:
		return null
	var escolhido: Node3D = null
	var menor: float = main.tamanho_celula * 2.5
	for opcao in get_tree().get_nodes_in_group("esconderijo"):
		var distancia: float = sentidos.plano(opcao.global_position).distance_to(sentidos.plano(pista))
		if distancia >= main.tamanho_celula * 2.5:
			continue
		distancia -= armarios_usados.get(opcao, 0) * main.tamanho_celula
		if distancia < menor:
			menor = distancia
			escolhido = opcao
	if escolhido and randf() > minf(0.85, Memoria.chance_armario() + armarios_usados.get(escolhido, 0) * 0.2):
		return null
	return escolhido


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
	buscas = 0
	atualizar_pista(onde)


func desconfiar(onde: Vector3) -> void:
	if estado == Estado.CACANDO:
		return
	if estado != Estado.DESCONFIADA:
		parada = 0.5
		mudar_estado(Estado.DESCONFIADA)
	indo_emboscar = false
	buscas = 0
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
		Estado.DESCONFIADA:
			falar("estalos")
		Estado.RONDA:
			if antes == Estado.PROCURANDO:
				falar("lamento")


func falar(nome: String) -> void:
	voz.stream = sons[nome]
	voz.play()


# Na emboscada ela fica em silêncio absoluto
func manter_sons() -> void:
	if estado == Estado.EMBOSCADA or estado == Estado.ESPREITA:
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
				anotar_fuga()
				comecar_busca()
		Estado.ESPREITA:
			if fugindo:
				voltar_a_rondar()
			else:
				parada = 0.3
		Estado.DESCONFIADA:
			comecar_busca()
		Estado.CONFERINDO:
			rota = [armario.frente()]
		Estado.PROCURANDO:
			buscas -= 1
			var palpite := melhor_palpite()
			if buscas <= 0 or palpite == celula_de(global_position):
				voltar_a_rondar()
			else:
				parada = 0.9 # para e escuta
				destino = palpite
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
	var suspeito := armario_suspeito()
	if suspeito:
		conferir(suspeito, false)
		return
	mudar_estado(Estado.PROCURANDO)
	buscas = BUSCAS + int(Memoria.raiva(main.fase) * 5.0 + Memoria.familiaridade() * 2.0)
	parada = 1.0
	imaginar()
	destino = melhor_palpite()


func voltar_a_rondar() -> void:
	# Às vezes só finge que desistiu: lamenta e fica esperando em silêncio
	if estado == Estado.PROCURANDO and randf() < 0.25 + Memoria.raiva(main.fase) * 0.35:
		falar("lamento")
		tempo_emboscada = randf_range(7.0, 12.0)
		mudar_estado(Estado.EMBOSCADA)
		olhar_para(pista)
		return
	fugindo = false
	mudar_estado(Estado.RONDA)
	parada = 1.0
	destino = escolher_ronda()


# Adivinha o seu próximo objetivo e espera no caminho até ele, sem repetir o
# lugar e só onde dá para chegar a tempo
func planejar_emboscada() -> void:
	var item := proximo_objetivo()
	if item == null:
		return
	var caminho := caminho_entre(celula_de(player.global_position), celula_de(item.global_position))
	var aqui := sentidos.plano(player.global_position)
	var minha := distancias(celula_de(global_position))
	var opcoes: Array[int] = []
	for i in range(1, caminho.size()):
		# Nunca bem do seu lado
		if main.posicao_centro(caminho[i]).distance_to(aqui) <= main.tamanho_celula * 2.0:
			continue
		if emboscadas.has(caminho[i]) or minha.get(caminho[i], 999) > i * 1.5:
			continue
		opcoes.append(i)
		if opcoes.size() == 4:
			break
	if opcoes.is_empty():
		return
	var i: int = opcoes.pick_random()
	destino = caminho[i]
	foco_emboscada = main.posicao_centro(caminho[i - 1])
	indo_emboscar = true
	emboscadas.append(destino)
	if emboscadas.size() > 3:
		emboscadas.pop_front()


# O fusível mais perto de você; com todos na mão, o painel
func proximo_objetivo() -> Node3D:
	var painel: Node3D = null
	var perto: Node3D = null
	for ponto in get_tree().get_nodes_in_group("interagivel"):
		if "colocados" in ponto:
			painel = ponto
		elif ponto.scene_file_path.ends_with("fusivel.tscn"):
			if perto == null or ponto.global_position.distance_to(player.global_position) < perto.global_position.distance_to(player.global_position):
				perto = ponto
	if perto == null or main.fusiveis_coletados >= main.quantidade_fusiveis:
		return painel
	return perto


func caminho_entre(de: Vector2i, ate: Vector2i) -> Array[Vector2i]:
	var veio := {de: de}
	var fila: Array[Vector2i] = [de]
	while not fila.is_empty() and not veio.has(ate):
		var atual: Vector2i = fila.pop_front()
		for direcao in main.passagens[atual]:
			if not veio.has(atual + direcao):
				veio[atual + direcao] = atual
				fila.append(atual + direcao)
	var caminho: Array[Vector2i] = []
	if veio.has(ate):
		var celula := ate
		while celula != de:
			caminho.push_front(celula)
			celula = veio[celula]
		caminho.push_front(de)
	return caminho


func esperar(delta: float) -> void:
	tempo_emboscada -= delta
	relogio_isca -= delta
	if relogio_isca <= 0.0:
		relogio_isca = randf_range(5.0, 9.0)
		if main.fase >= 3 or Memoria.raiva(main.fase) > 0.0:
			falar("giz" if randf() < 0.5 else "item")
	if tempo_emboscada <= 0.0:
		voltar_a_rondar()


# ---------- crueldade ----------

# Segue você em silêncio e fica olhando
func comecar_espreita() -> void:
	relogio_espreita = randf_range(35.0, 55.0)
	tempo_espreita = randf_range(18.0, 28.0)
	fugindo = false
	indo_emboscar = false
	rota.clear()
	mudar_estado(Estado.ESPREITA)


func espreitar(delta: float, alvo: Vector3, distancia: float) -> void:
	if fugindo:
		seguir_rota(delta)
		return
	if player.esconderijo: # perdeu você de vista
		voltar_a_rondar()
		return
	tempo_espreita -= delta
	var camera := get_viewport().get_camera_3d()
	var ate := global_position + Vector3(0, 1.5, 0) - camera.global_position
	var angulo := (-camera.global_basis.z).angle_to(ate)

	# Flagrada: ri na sua cara e some
	if angulo < deg_to_rad(35.0) and distancia < 20.0 and sentidos.linha_livre(alvo):
		falar("risada")
		fugindo = true
		parada = 0.9
		rota.clear()
		destino = celula_longe()
		return

	# De costas e perto: bote
	var de_costas := angulo > deg_to_rad(110.0)
	if distancia < main.tamanho_celula * 1.4 and de_costas and sentidos.linha_livre(alvo):
		cacar(player.global_position)
	elif tempo_espreita <= 0.0:
		voltar_a_rondar()
	elif distancia < main.tamanho_celula * 1.7 and sentidos.linha_livre(alvo):
		olhar_para(alvo)
	else:
		destino = celula_de(player.global_position)
		seguir_rota(delta)


# ---------- aprendizado ----------

# Anota para onde você vira e por onde costuma andar
func estudar_jogador() -> void:
	var celula := celula_de(player.global_position)
	if celula == celula_jogador:
		return
	var passo := celula - celula_jogador
	celula_jogador = celula
	if passo.length_squared() != 1: # começo da fase ou portal
		direcao_jogador = Vector2i.ZERO
		return
	if direcao_jogador != Vector2i.ZERO:
		Memoria.anotar_virada(direcao_jogador, passo)
	direcao_jogador = passo
	suspeita[celula] = suspeita.get(celula, 0.0) + 0.08


func anotar_fuga() -> void:
	var como := "longe"
	if player.esconderijo:
		como = "armario"
		armarios_usados[player.esconderijo] = armarios_usados.get(player.esconderijo, 0) + 1
	elif player.agachado:
		como = "agachado"
	elif player.correndo or player.exausto:
		como = "correndo"
	Memoria.anotar_fuga(como)


func velocidade() -> float:
	var raiva := Memoria.raiva(main.fase)
	if estado == Estado.CACANDO or (estado == Estado.CONFERINDO and armario_certo):
		return minf(VELOCIDADE_MAXIMA, VELOCIDADES[Estado.CACANDO] + Memoria.fugas["correndo"] * 0.25 + raiva * 0.3)
	if estado == Estado.ESPREITA:
		return 5.5 if fugindo else VELOCIDADES[estado]
	return VELOCIDADES[estado] * (1.0 + raiva * 0.2)


# Caçando de longe, mira à frente para cortar o caminho
func prever() -> Vector2i:
	var celula := celula_de(pista)
	var longe: bool = global_position.distance_to(pista) > main.tamanho_celula * 1.5
	if estado != Estado.CACANDO or not longe or Vector2(rumo.x, rumo.z).length() < 2.0:
		return celula

	var direcao := Vector2i(0, 1 if rumo.z > 0.0 else -1)
	if absf(rumo.x) > absf(rumo.z):
		direcao = Vector2i(1 if rumo.x > 0.0 else -1, 0)

	if relogio_corte > 0.0 and corte.x >= 0:
		return corte

	# Segue o seu costume: a curva favorita primeiro, depois reto
	var caminho: Array[Vector2i] = []
	var favorita := Memoria.virada_favorita()
	for i in 2 + int(Memoria.raiva(main.fase) * 2.0 + Memoria.familiaridade() * 2.0) + (1 if Memoria.corredor() else 0):
		var achou := false
		for virada in [favorita, 0, 1, -1]:
			var proxima := direcao
			if virada != 0:
				proxima = Vector2i(-direcao.y, direcao.x) * virada
			if main.passagens[celula].has(proxima):
				direcao = proxima
				celula += proxima
				caminho.append(celula)
				achou = true
				break
		if not achou:
			break
	relogio_corte = 0.6
	corte = ponto_de_corte(caminho, celula)
	return corte


# O primeiro ponto do seu caminho em que ela chega antes de você
func ponto_de_corte(caminho: Array[Vector2i], padrao: Vector2i) -> Vector2i:
	var minha := distancias(celula_de(global_position))
	var ritmo := velocidade() / maxf(2.0, Vector2(rumo.x, rumo.z).length())
	for i in caminho.size():
		if minha.get(caminho[i], 999) <= (i + 1) * ritmo:
			return caminho[i]
	return padrao


# Quantas células até cada lugar, pelas passagens
func distancias(origem: Vector2i) -> Dictionary:
	var passos := {origem: 0}
	var fila: Array[Vector2i] = [origem]
	var i := 0
	while i < fila.size():
		var atual := fila[i]
		i += 1
		for direcao in main.passagens[atual]:
			if not passos.has(atual + direcao):
				passos[atual + direcao] = passos[atual] + 1
				fila.append(atual + direcao)
	return passos


# ---------- onde você pode ter ido ----------

# Espalha os palpites a partir da última pista, só com o que ela percebeu
func imaginar() -> void:
	palpites.clear()
	palpites_rumo.clear()
	var direcao := Vector2i.ZERO
	if Vector2(rumo.x, rumo.z).length() > 1.0:
		direcao = Vector2i(0, 1 if rumo.z > 0.0 else -1)
		if absf(rumo.x) > absf(rumo.z):
			direcao = Vector2i(1 if rumo.x > 0.0 else -1, 0)
	var origem := celula_de(pista)
	for i in PALPITES:
		palpites.append(origem)
		palpites_rumo.append(direcao)
	for i in clampi(roundi(sem_pista * 4.0 / main.tamanho_celula), 1, 5):
		mover_palpites(0.85)
	relogio_palpites = 0.5


# Cada palpite anda uma célula, virando como você costuma virar
func mover_palpites(chance: float) -> void:
	var pesos := [
		1.0 + Memoria.viradas[-1] * 0.1, 2.0 + Memoria.viradas[0] * 0.1, 1.0 + Memoria.viradas[1] * 0.1
	]
	for i in palpites.size():
		if randf() > chance:
			continue
		var abertas: Dictionary = main.passagens[palpites[i]]
		var direcao := palpites_rumo[i]
		var escolhida := Vector2i.ZERO
		if direcao == Vector2i.ZERO:
			escolhida = abertas.keys().pick_random()
		else:
			var total := 0.0
			for lado in 3: # sorteio com peso, numa passada só
				var opcao := direcao if lado == 1 else Vector2i(-direcao.y, direcao.x) * (lado - 1)
				if abertas.has(opcao):
					total += pesos[lado]
					if randf() * total < pesos[lado]:
						escolhida = opcao
			if total == 0.0:
				escolhida = -direcao # beco: volta
		if abertas.has(escolhida):
			palpites[i] += escolhida
			palpites_rumo[i] = escolhida


# Lugares à vista dela e vazios saem da lista
func descartar_vistos() -> void:
	var vistas := {celula_de(global_position): true}
	var restam: Array[Vector2i] = []
	var rumos: Array[Vector2i] = []
	for i in palpites.size():
		var celula := palpites[i]
		if not vistas.has(celula):
			var centro: Vector3 = main.posicao_centro(celula)
			var ate := centro - global_position
			vistas[celula] = (
				ate.length() < Sentidos.VISAO
				and sentidos.plano(global_basis.z).angle_to(ate) < deg_to_rad(65.0)
				and sentidos.linha_livre(centro)
			)
		if not vistas[celula]:
			restam.append(celula)
			rumos.append(palpites_rumo[i])
	palpites = restam
	palpites_rumo = rumos


# A célula com mais palpites, com desconto para as distantes
func melhor_palpite() -> Vector2i:
	var aqui := celula_de(global_position)
	var quantos := {}
	for celula in palpites:
		quantos[celula] = quantos.get(celula, 0) + 1
	quantos.erase(aqui)
	if quantos.is_empty():
		return aqui
	var longe := distancias(aqui)
	var melhor := aqui
	var nota := 0.0
	for celula in quantos:
		var valor: float = quantos[celula] / (2.0 + longe.get(celula, 99))
		if valor > nota:
			nota = valor
			melhor = celula
	return melhor


# Contas mais pesadas, poucas vezes por segundo
func pensar(delta: float) -> void:
	relogio_corte -= delta
	if estado == Estado.PROCURANDO:
		relogio_palpites -= delta
		if relogio_palpites <= 0.0:
			relogio_palpites = 0.5
			# Você já não está correndo tanto: uns 3 metros por segundo
			mover_palpites(minf(1.0, 1.5 / main.tamanho_celula))
			descartar_vistos()

	relogio_voltas -= delta
	if relogio_voltas > 0.0:
		return
	relogio_voltas = 0.5
	vida += 0.5
	var celula := celula_de(global_position)
	visitadas[celula] = vida
	if vendo or estado in [Estado.EMBOSCADA, Estado.ESPREITA, Estado.CONFERINDO]:
		ultimas_celulas.clear()
		return
	ultimas_celulas.append(celula)
	if ultimas_celulas.size() < 16:
		return
	ultimas_celulas.pop_front()
	if ultimas_celulas.all(func(c): return c == ultimas_celulas[0] or c == celula):
		sair_da_volta()


# Oito segundos entre as mesmas duas células: muda de ideia
func sair_da_volta() -> void:
	ultimas_celulas.clear()
	rota.clear()
	indo_emboscar = false
	if estado == Estado.RONDA:
		destino = escolher_ronda()
	elif estado == Estado.PROCURANDO:
		voltar_a_rondar()
	else:
		comecar_busca()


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

	var pontos := get_tree().get_nodes_in_group("interagivel").filter(
		func(p): return not p.is_in_group("esconderijo"))
	if not pontos.is_empty() and randf() < 0.6:
		return celula_de(pontos.pick_random().global_position)
	# Prefere onde não esteve há pouco
	var escolhida := sortear_celula()
	for i in 4:
		if vida - visitadas.get(escolhida, -99.0) > 30.0:
			break
		escolhida = sortear_celula()
	return escolhida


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
	global_position = antes.move_toward(ponto, velocidade() * delta)
	if estado == Estado.ESPREITA:
		return # pés silenciosos

	andado += global_position.distance_to(antes)
	if andado > 1.3:
		andado = 0.0
		preload("res://scripts/sons_passos.gd").tocar(passo, main.tema, "criatura", 4.0)
		get_tree().call_group("vazio", "pisar", global_position, true)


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
	Memoria.salvar()
	passo.stop()
	respiro.stop()
	voz.process_mode = Node.PROCESS_MODE_ALWAYS # o grito continua no escuro
	falar("grito")
	corpo.abrir_boca()
	var morte := preload("res://scripts/morte.gd").new()
	main.add_child(morte)
	morte.comecar(self)
