extends Control

@export var sensibilidade_toque: float = 2.0

const Hud := preload("res://scripts/hud.gd")
const FOLGA_JOYSTICK := 1.25
const FOLGA_TOQUE := 12.0 # o toque vale um pouco além do círculo
const ARRASTO_MINIMO := 14.0 # antes disso, o dedo no botão não gira a câmera

var dedo_mover: int = -1
var dedo_olhar: int = -1
var alavanca: Vector2 # de -1 a 1 em cada eixo
var botoes: Dictionary = {} # dedo -> nome do botão
var arrastos: Dictionary = {} # dedo no botão -> quanto já se moveu
var margem := Rect2()
var espera_margem: float = 0.0
var estado: Array = [] # o que está desenhado agora

@onready var player: CharacterBody3D = $"../Player"
@onready var itens: Control = $"../HUD/Itens"

func _ready() -> void:
	# No PC o nó fica desligado
	if not DisplayServer.is_touchscreen_available():
		hide()
		set_process_input(false)
		set_process(false)
		return

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Sem isso, todo toque contaria como clique e gastaria giz
	Input.emulate_mouse_from_touch = false
	margem = Config.margens()


# nome -> retângulo de cada botão disponível agora
func posicoes() -> Dictionary:
	var lista := {}
	for nome in Hud.BOTOES:
		lista[nome] = retangulo(nome)

	# "Usar" só aparece quando há algo para interagir
	var main := get_parent()
	if not (main.interacao and main.interacao.alvo):
		lista.erase("Usar")
	var arrastar := main.get_node_or_null("Arrastar")
	if not (arrastar and arrastar.pode()):
		lista.erase("Arrastar")
	if not (main.arremesso and main.arremesso.pode_jogar()):
		lista.erase("Jogar")
	return lista


# Só redesenha quando algum botão aparece, some ou muda de aparência
func _process(delta: float) -> void:
	# Girar o aparelho troca o lado do recorte sem mudar o tamanho da tela
	espera_margem -= delta
	if espera_margem <= 0.0:
		espera_margem = 1.0
		margem = Config.margens()
	var novo := [posicoes(), player.agachado, player.arrastando, player.exausto, pode_riscar(),
		retangulo("Joystick"), Config.hud, Config.hud_opacidade, itens.size]
	if novo != estado:
		estado = novo
		var tela := get_viewport_rect().size
		Hud.aplicar(itens, "Itens", tela, margem)
		Hud.aplicar(player.barra_folego, "Fôlego", tela, margem)
		queue_redraw()


func pode_riscar() -> bool:
	return player.get_node("Camera3D/RayCast3D").pode_riscar()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			tocar(event.index, event.position)
		else:
			soltar(event.index)
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == dedo_mover:
			mover(event.position)
		elif event.index == dedo_olhar:
			player.girar_visao(event.relative * sensibilidade_toque)
		elif botoes.has(event.index):
			arrastar_botao(event.index, event.relative)


# Permite olhar em volta sem soltar o Correr.
# "Usar" fica de fora, para a mira não sair do objeto enquanto segura.
func arrastar_botao(dedo: int, movimento: Vector2) -> void:
	if botoes[dedo] == "Usar":
		return
	arrastos[dedo] = arrastos.get(dedo, 0.0) + movimento.length()
	if arrastos[dedo] > ARRASTO_MINIMO:
		player.girar_visao(movimento * sensibilidade_toque)


func retangulo(nome: String) -> Rect2:
	return Hud.retangulo(nome, Config.hud, get_viewport_rect().size, margem)


func tocar(dedo: int, ponto: Vector2) -> void:
	# As folgas podem se cruzar: vale o botão mais próximo
	var lista := posicoes()
	var achado := ""
	var menor := FOLGA_TOQUE
	for nome: String in lista:
		var fora: float = ponto.distance_to(lista[nome].get_center()) - lista[nome].size.x / 2.0
		if fora <= menor:
			menor = fora
			achado = nome
	if achado != "":
		botoes[dedo] = achado
		apertar(achado)
		return

	var base := retangulo("Joystick")
	if ponto.distance_to(base.get_center()) <= base.size.x / 2.0 * FOLGA_JOYSTICK:
		# Um segundo dedo no joystick é ignorado, em vez de girar a câmera
		if dedo_mover == -1:
			dedo_mover = dedo
			mover(ponto)
	elif dedo_olhar == -1:
		dedo_olhar = dedo


func apertar(nome: String) -> void:
	var riscador = player.get_node("Camera3D/RayCast3D")
	match nome:
		"Agachar":
			get_tree().get_first_node_in_group("player").alternar_agachar()
		"Riscar":
			riscador.riscar()
		"Girar":
			riscador.angulo += PI / 4
		"Correr":
			Input.action_press("correr")
		"Usar":
			Input.action_press("interagir")
		"Arrastar":
			get_parent().get_node("Arrastar").alternar()
		"Jogar":
			get_parent().arremesso.jogar()


func soltar(dedo: int) -> void:
	var nome: String = botoes.get(dedo, "")
	botoes.erase(dedo)
	arrastos.erase(dedo)
	# Com dois dedos no mesmo botão, só o último solta a ação
	if not nome in botoes.values():
		if nome == "Correr":
			Input.action_release("correr")
		elif nome == "Usar":
			Input.action_release("interagir")

	if dedo == dedo_mover:
		dedo_mover = -1
		alavanca = Vector2.ZERO
		definir_direcao(Vector2.ZERO)
	elif dedo == dedo_olhar:
		dedo_olhar = -1


func mover(ponto: Vector2) -> void:
	var base := retangulo("Joystick")
	var raio := base.size.x / 2.0
	alavanca = (ponto - base.get_center()).limit_length(raio) / raio
	definir_direcao(alavanca)
	queue_redraw()


func definir_direcao(v: Vector2) -> void:
	var forcas := {
		"mover_direita": v.x, "mover_esquerda": -v.x,
		"mover_baixo": v.y, "mover_cima": -v.y,
	}
	for acao in forcas:
		if forcas[acao] > 0.0:
			Input.action_press(acao, forcas[acao])
		else:
			Input.action_release(acao)


func _draw() -> void:
	var fonte := get_theme_default_font()
	var opacidade: float = Config.hud_opacidade
	var lista := posicoes()
	for nome: String in lista:
		var r: Rect2 = lista[nome]
		var cor := cor_botao(nome)
		var letra := Color(1, 1, 1, minf((0.4 if cor.a < 0.2 else 1.0) * opacidade, 1.0))
		cor.a = minf(cor.a * opacidade, 1.0)
		var fonte_tamanho := roundi(22 * Hud.escala(nome, Config.hud))
		draw_circle(r.get_center(), r.size.x / 2.0, cor)
		draw_string(fonte, Vector2(r.position.x, r.get_center().y + fonte_tamanho * 0.36), nome,
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fonte_tamanho, letra)

	var base := retangulo("Joystick")
	var raio := base.size.x / 2.0
	draw_circle(base.get_center(), raio, Color(1, 1, 1, 0.12 * opacidade))
	draw_circle(base.get_center() + alavanca * raio, raio * 0.4, Color(1, 1, 1, 0.3 * opacidade))


# Claro: apertado. Amarelo: ligado. Vermelho: sem fôlego. Apagado: sem efeito agora.
func cor_botao(nome: String) -> Color:
	if nome == "Correr" and player.exausto:
		return Color(1, 0.25, 0.2, 0.35)
	if (nome == "Agachar" and player.agachado) or (nome == "Arrastar" and player.arrastando):
		return Color(1, 0.85, 0.3, 0.4)
	if nome in ["Riscar", "Girar"] and not pode_riscar():
		return Color(1, 1, 1, 0.08)
	return Color(1, 1, 1, 0.45 if nome in botoes.values() else 0.2)


# Ao sair do app o "soltar" do dedo pode não chegar, e o joystick travaria
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready() and is_processing_input():
			soltar_tudo()


func soltar_tudo() -> void:
	for dedo in botoes.keys():
		soltar(dedo)
	soltar(dedo_mover)
	soltar(dedo_olhar)
	queue_redraw()


# Não deixa ações presas quando a fase recarrega
func _exit_tree() -> void:
	for acao in ["mover_cima", "mover_baixo", "mover_esquerda", "mover_direita", "correr", "interagir"]:
		if InputMap.has_action(acao):
			Input.action_release(acao)
