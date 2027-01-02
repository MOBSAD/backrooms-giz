extends OmniLight3D

var acesa: bool = true # falso só no apagão
var energia: float = 1.0 # força normal desta lâmpada
var proximidade: float = 0.0 # longe ela é desligada, mas continua "acesa" para o jogo
var alvo: float = 0.0
var oscilacao: float = 1.0
var sombra: float = 0.0 # só as mais próximas têm; também entra aos poucos
var alvo_sombra: float = 0.0
var piscando: bool = false
var resto_piscada: float = 0.0
var luminarias: MultiMesh # painéis visíveis no teto
var indice: int = 0

@onready var zumbido: AudioStreamPlayer3D = $Zumbido


func _ready() -> void:
	add_to_group("lampadas")
	# Começa em ponto aleatório para as lâmpadas não soarem iguais
	if zumbido.stream:
		zumbido.play(randf() * zumbido.stream.get_length())

	# Quem chama atualizar_zumbido() é o relógio único do Main
	zumbido.stream_paused = true
	set_process(false)
	atualizar_brilho()


func atualizar_zumbido() -> void:
	var camera := get_viewport().get_camera_3d()
	var audivel := camera != null and global_position.distance_to(camera.global_position) < 12.0
	zumbido.stream_paused = not (acesa and audivel) # o silêncio faz parte do susto


# Chamar de novo durante uma piscada só a prolonga
func piscar(duracao: float = 3.0) -> void:
	resto_piscada = maxf(resto_piscada, duracao)
	if piscando:
		return
	piscando = true
	while resto_piscada > 0.0:
		var espera := randf_range(0.05, 0.2)
		oscilacao = randf_range(0.05, 1.0)
		atualizar_brilho()
		await get_tree().create_timer(espera, false).timeout # para junto com a pausa
		resto_piscada -= espera
	piscando = false
	oscilacao = 1.0
	atualizar_brilho()


func ligar(ligada: bool) -> void:
	acesa = ligada
	atualizar_brilho()
	atualizar_zumbido()


# De 0 (longe, desligada) a 1. Muda aos poucos para a luz não surgir do nada
func aproximar(novo_alvo: float, na_hora: bool = false, nova_sombra: float = 0.0) -> void:
	alvo = novo_alvo
	alvo_sombra = nova_sombra
	if na_hora:
		proximidade = alvo
		sombra = alvo_sombra
		atualizar_brilho()
	set_process(proximidade != alvo or sombra != alvo_sombra)


func _process(delta: float) -> void:
	proximidade = move_toward(proximidade, alvo, delta * 2.5)
	sombra = move_toward(sombra, alvo_sombra, delta * 2.5)
	atualizar_brilho()
	set_process(proximidade != alvo or sombra != alvo_sombra)


# A energia sai sempre da conta inteira, nunca do valor que estava na luz
func atualizar_brilho() -> void:
	light_energy = energia * oscilacao * proximidade
	visible = acesa and proximidade > 0.0 # invisível, não custa nada para a placa de vídeo
	shadow_enabled = sombra > 0.0
	shadow_opacity = sombra
	if luminarias: # o painel continua aceso mesmo com a luz longe
		luminarias.set_instance_custom_data(indice, Color(oscilacao if acesa else 0.0, 0, 0))
