extends RefCounted
# O que ela percebe: barulho (que dá a volta pelas paredes) e visão curta

const Memoria := preload("res://scripts/criatura_memoria.gd")

# Alcance em metros para cada barulho
const OUVE_CORRIDA := 26.0
const OUVE_OFEGO := 14.0
const OUVE_PAINEL := 20.0
const OUVE_GIZ := 11.0
const OUVE_ITEM := 10.0
const OUVE_PASSO := 8.0
const OUVE_PARADO := 1.6
const OUVE_MOVEL := 16.0 # esbarrão em móvel

const VISAO := 13.0
const VISAO_CACANDO := 15.0
const VISAO_EMBOSCADA := 6.0
const MEIA_LARGURA := 0.35 # do corpo dela, para não raspar em quinas

var eu: Node3D
var main: Node3D
var player: CharacterBody3D
var giz_antes: int = 0
var fusiveis_antes: int = 0
var riscava: bool = false


func _init(criatura: Node3D, cena: Node3D) -> void:
	eu = criatura
	main = cena
	player = main.get_node("Player")
	var inventario := player.get_node("Inventario")
	giz_antes = inventario.giz
	fusiveis_antes = inventario.fusiveis


# Até onde o que você está fazendo agora pode ser ouvido
func barulho() -> float:
	var real := player.get_real_velocity()
	var rapidez := Vector2(real.x, real.z).length()
	# Quieto no armário, nem de perto ela ouve
	var alcance := 0.0 if player.esconderijo else OUVE_PARADO
	if player.correndo and rapidez > 0.5:
		alcance = OUVE_CORRIDA * (1.2 if Memoria.corredor() else 1.0)
	elif player.exausto:
		alcance = OUVE_OFEGO
	elif rapidez > 2.0 and not player.agachado:
		alcance = OUVE_PASSO

	var riscando: bool = (player.get_node("SomRiscar") as AudioStreamPlayer).playing
	if riscando:
		alcance = maxf(alcance, OUVE_GIZ * (0.5 if player.agachado else 1.0))
		if not riscava:
			Memoria.riscos += 1
	riscava = riscando

	if player.batida > 0.0:
		alcance = maxf(alcance, OUVE_MOVEL)

	var inventario := player.get_node("Inventario")
	if inventario.giz > giz_antes or inventario.fusiveis > fusiveis_antes:
		alcance = maxf(alcance, OUVE_ITEM)
	giz_antes = inventario.giz
	fusiveis_antes = inventario.fusiveis
	alcance = maxf(alcance, Config.microfone.alcance()) # a sua voz de verdade
	if main.interacao.progresso > 0.0:
		alcance = maxf(alcance, OUVE_PAINEL)
	return alcance


# Em linha reta se não houver parede; senão, o caminho pelos corredores
func distancia_sonora(onde: Vector3, limite: float) -> float:
	var reta := plano(eu.global_position).distance_to(plano(onde))
	if reta > limite or linha_livre(onde):
		return reta
	var maximo := int(limite / main.tamanho_celula) + 1
	return maxf(reta, passos_ate(eu.celula_de(onde), maximo) * main.tamanho_celula)


func passos_ate(alvo: Vector2i, maximo: int) -> int:
	var origem: Vector2i = eu.celula_de(eu.global_position)
	var passos := {origem: 0}
	var fila: Array[Vector2i] = [origem]
	while not fila.is_empty():
		var atual: Vector2i = fila.pop_front()
		if atual == alvo:
			return passos[atual]
		if passos[atual] >= maximo:
			continue
		for direcao in main.passagens[atual]:
			if not passos.has(atual + direcao):
				passos[atual + direcao] = passos[atual] + 1
				fila.append(atual + direcao)
	return maximo + 1


func ve_jogador(cacando: bool, emboscada: bool) -> bool:
	if player.esconderijo:
		return false
	var olho := eu.global_position + Vector3(0, 1.7, 0)
	var alvo := player.global_position + Vector3(0, -0.2 if player.agachado else 0.4, 0)
	var alcance := VISAO_CACANDO if cacando else VISAO
	if emboscada:
		alcance = VISAO_EMBOSCADA
	var lampada := eu.get_tree().get_first_node_in_group("lampadas")
	if lampada and not lampada.acesa:
		alcance *= 0.5 # no apagão ela enxerga menos

	if player.agachado:
		# Cada fuga agachado ensina a procurar melhor
		alcance *= minf(0.9, 0.6 + Memoria.fugas["agachado"] * 0.1)

	if plano(olho).distance_to(plano(alvo)) > alcance:
		return false
	if not emboscada: # só o que está na frente
		var abertura := deg_to_rad(100.0 if cacando else 65.0)
		if plano(eu.global_basis.z).angle_to(plano(alvo - olho)) > abertura:
			return false
	# Agachado, os móveis escondem você
	return raio_livre(olho, alvo, 3 if player.agachado else 1)


func linha_livre(ponto: Vector3) -> bool:
	return raio_livre(plano(eu.global_position) + Vector3.UP, plano(ponto) + Vector3.UP)


# Cabe o corpo inteiro até lá?
func caminho_largo(ponto: Vector3) -> bool:
	var de := plano(eu.global_position) + Vector3.UP
	var ate := plano(ponto) + Vector3.UP
	var lado := (ate - de).cross(Vector3.UP).normalized() * MEIA_LARGURA
	return raio_livre(de, ate) and raio_livre(de + lado, ate + lado) and raio_livre(de - lado, ate - lado)


func raio_livre(de: Vector3, ate: Vector3, mascara: int = 1) -> bool:
	var raio := PhysicsRayQueryParameters3D.create(de, ate)
	raio.exclude = [player.get_rid()]
	raio.collision_mask = mascara # 1: paredes e pilares; 2: móveis
	return eu.get_world_3d().direct_space_state.intersect_ray(raio).is_empty()


func plano(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
