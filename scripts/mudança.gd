extends Node

@export var intervalo_min: float = 25.0
@export var intervalo_max: float = 45.0
@export var duracao_aviso: float = 3.0
@export var trocas_base: int = 2

var avisando: bool = false

signal labirinto_mudou(abertas: Array)
signal apagao_comecou

var abertas: Array = [] # paredes abertas na mudança atual

@onready var main = get_parent()
@onready var intervalo: Timer = $Intervalo
@onready var som: AudioStreamPlayer3D = $SomArrasto

@export var chance_apagao: float = 0.2
@export var fase_minima_apagao: int = 2
@export var duracao_apagao: float = 10.0
@export var trocas_apagao: int = 6

func _ready() -> void:
	intervalo.one_shot = true
	intervalo.timeout.connect(_ao_acabar_intervalo)
	agendar()


func agendar() -> void:
	avisando = false
	var fator: float = main.Modificadores.para_fase(main.fase)["intervalo"]
	intervalo.start(randf_range(intervalo_min, intervalo_max) * fator)


func _ao_acabar_intervalo() -> void:
	if not avisando:
		avisando = true
		get_tree().call_group("lampadas", "piscar", duracao_aviso)
		intervalo.start(duracao_aviso)
		return

	await mudar()
	if main.fase >= fase_minima_apagao and randf() < chance_apagao + main.mods["chance_apagao"]:
		await apagao()
	agendar()


func apagao() -> void:
	var ambiente: Environment = get_viewport().get_camera_3d().get_world_3d().environment
	var energia := ambiente.ambient_light_energy
	var neblina := ambiente.fog_light_energy

	ambiente.ambient_light_energy = 0.12
	ambiente.fog_light_energy = neblina * 0.5
	get_tree().call_group("lampadas", "ligar", false)
	apagao_comecou.emit()

	# "false" faz o tempo parar junto com a pausa
	await get_tree().create_timer(duracao_apagao / 2.0, false).timeout

	envelhecer_marcas()
	var mudou := false
	for i in range(trocas_apagao):
		if trocar_parede(get_viewport().get_camera_3d()):
			mudou = true
			# A rota antiga da criatura pode atravessar a parede nova
			for criatura in get_tree().get_nodes_in_group("criatura"):
				criatura.rota.clear()
		# Uma troca por vez, para não travar o quadro
		await get_tree().create_timer(0.05, false).timeout
	if mudou and som.stream:
		som.play()
	avisar_mudanca()

	await get_tree().create_timer(duracao_apagao / 2.0, false).timeout

	ambiente.ambient_light_energy = energia
	ambiente.fog_light_energy = neblina
	get_tree().call_group("lampadas", "ligar", true)
	main.mensagem.text = ""

# Cada mudança "gasta" um pouco do giz
func envelhecer_marcas() -> void:
	for marca in get_tree().get_nodes_in_group("marca_jogador"):
		marca.set_meta("mudancas", marca.get_meta("mudancas", 0) + 1)


func travada(bloco: Node) -> bool:
	for filho in bloco.get_children():
		if filho.is_in_group("marca_jogador") and filho.get_meta("mudancas", 0) <= 2:
			return true
	return false


# Chamada com os olhos fechados: até paredes na frente podem mudar
func mudar_no_escuro() -> void:
	if trocar_parede(get_viewport().get_camera_3d(), true):
		if som.stream:
			som.play()
		avisar_mudanca()


func avisar_mudanca() -> void:
	if not abertas.is_empty():
		labirinto_mudou.emit(abertas.duplicate())
		abertas.clear()


func mudar() -> void:
	envelhecer_marcas()
	var mudou := false

	# Cada fusível coletado deixa o lugar mais agitado
	for i in range(trocas_base + main.fusiveis_coletados):
		if trocar_parede(get_viewport().get_camera_3d()):
			mudou = true
			# A rota antiga da criatura pode atravessar a parede nova
			for criatura in get_tree().get_nodes_in_group("criatura"):
				criatura.rota.clear()
		# Uma troca por vez, para não travar o quadro
		await get_tree().create_timer(0.05, false).timeout

	if mudou and som.stream:
		som.play()
	avisar_mudanca()


# Abre uma parede e a leva para outra passagem
func trocar_parede(camera: Camera3D, no_escuro: bool = false) -> bool:
	# Em ordem sorteada, a primeira que serve: não precisa conferir todas
	var fechadas: Array = main.paredes.keys()
	fechadas.shuffle()
	var escolha := fechadas.find_custom(
		func(c): return not visivel(camera, c, no_escuro) and not travada(main.paredes[c])
	)
	if escolha == -1:
		return false

	var antiga: Vector3i = fechadas[escolha]
	ligar(antiga, true)

	var candidatas := passagens_abertas()
	candidatas.shuffle()

	for nova in candidatas:
		if nova == antiga or visivel(camera, nova, no_escuro) or em_cima_da_criatura(nova):
			continue

		ligar(nova, false)
		if tudo_alcancavel():
			var bloco: Node3D = main.paredes[antiga]
			main.paredes.erase(antiga)
			main.paredes[nova] = bloco
			main.posicionar_parede(bloco, nova)
			som.global_position = bloco.global_position
			abertas.append(antiga)
			return true
		ligar(nova, true) # isolaria alguma área, desfaz

	ligar(antiga, false)
	return false


# chave: x, y = célula; z = 0 (leste) ou 1 (sul)
func direcao_de(chave: Vector3i) -> Vector2i:
	return Vector2i(1, 0) if chave.z == 0 else Vector2i(0, 1)


func ligar(chave: Vector3i, aberta: bool) -> void:
	var celula := Vector2i(chave.x, chave.y)
	var direcao := direcao_de(chave)

	if aberta:
		main.abrir(celula, direcao)
	else:
		main.passagens[celula].erase(direcao)
		main.passagens[celula + direcao].erase(-direcao)


func passagens_abertas() -> Array:
	var lista := []
	for celula in main.passagens:
		for z in 2:
			var chave := Vector3i(celula.x, celula.y, z)
			if main.passagens[celula].has(direcao_de(chave)):
				lista.append(chave)
	return lista


func tudo_alcancavel() -> bool:
	var visitadas := {Vector2i.ZERO: true}
	var fila: Array[Vector2i] = [Vector2i.ZERO]

	while not fila.is_empty():
		var atual: Vector2i = fila.pop_back()
		for direcao in main.passagens[atual]:
			if not visitadas.has(atual + direcao):
				visitadas[atual + direcao] = true
				fila.append(atual + direcao)

	return visitadas.size() == main.passagens.size()


# Uma parede nunca cai em cima da criatura
func em_cima_da_criatura(chave: Vector3i) -> bool:
	var lados: Array = main.pontas(chave)
	for criatura in get_tree().get_nodes_in_group("criatura"):
		if not criatura.ativa:
			continue
		var ponto: Vector3 = criatura.global_position
		ponto.y = 0.0
		if ponto.distance_to(Geometry3D.get_closest_point_to_segment(ponto, lados[0], lados[1])) < 0.8:
			return true
	return false


func visivel(camera: Camera3D, chave: Vector3i, no_escuro: bool = false) -> bool:
	var centro: Vector3 = main.posicao_parede(chave)
	if camera.global_position.distance_to(centro) < main.tamanho_celula * 1.2:
		return true

	if no_escuro: # só protege as paredes coladas no jogador
		return false

	# Testa o meio e as duas pontas da parede, já no ângulo certo
	var lados: Array = main.pontas(chave)
	var altura := Vector3(0, centro.y, 0)

	for ponto in [lados[0] + altura, centro, lados[1] + altura]:
		if camera.is_position_in_frustum(ponto):
			return true
	return false
