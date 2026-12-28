extends Control

@export var raio_joystick: float = 100.0
@export var raio_botao: float = 60.0
@export var sensibilidade_toque: float = 2.0

var dedo_mover: int = -1
var dedo_olhar: int = -1
var origem: Vector2
var alavanca: Vector2
var botoes: Dictionary = {} # dedo -> nome do botão

@onready var player: CharacterBody3D = $"../Player"

func _ready() -> void:
	# No PC o nó fica desligado
	if not DisplayServer.is_touchscreen_available():
		hide()
		set_process_input(false)
		return

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Sem isso, todo toque contaria como clique e gastaria giz
	Input.emulate_mouse_from_touch = false


func posicoes() -> Dictionary:
	var t := get_viewport_rect().size
	# Grade lateral: duas colunas com espaço para toques simultâneos.
	var lista := {
		"Riscar": t - Vector2(105, 105),
		"Correr": t - Vector2(255, 105),
		"Agachar": t - Vector2(105, 255),
		"Girar": t - Vector2(255, 255),
		"Usar": t - Vector2(105, 405),
		"Arrastar": t - Vector2(255, 405),
		"Jogar": t - Vector2(105, 555),
	}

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


var tinha_alvo: bool = false
var podia_jogar: bool = false
var podia_arrastar: bool = false


# Só redesenha quando "Usar" ou "Jogar" precisam aparecer ou sumir
func _process(_delta: float) -> void:
	var main := get_parent()
	var tem_alvo: bool = main.interacao != null and main.interacao.alvo != null
	var pode: bool = main.arremesso != null and main.arremesso.pode_jogar()
	var arrastar := main.get_node_or_null("Arrastar")
	var movel: bool = arrastar != null and arrastar.pode()
	if tem_alvo != tinha_alvo or pode != podia_jogar or movel != podia_arrastar:
		podia_arrastar = movel
		tinha_alvo = tem_alvo
		podia_jogar = pode
		queue_redraw()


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


func tocar(dedo: int, ponto: Vector2) -> void:
	var lista := posicoes()
	for nome in lista:
		if ponto.distance_to(lista[nome]) <= raio_botao:
			botoes[dedo] = nome
			apertar(nome)
			return

	if ponto.x < get_viewport_rect().size.x / 2.0 and dedo_mover == -1:
		dedo_mover = dedo
		origem = ponto
		alavanca = ponto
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
	if botoes.get(dedo) == "Correr":
		Input.action_release("correr")
	elif botoes.get(dedo) == "Usar":
		Input.action_release("interagir")
	botoes.erase(dedo)

	if dedo == dedo_mover:
		dedo_mover = -1
		definir_direcao(Vector2.ZERO)
	elif dedo == dedo_olhar:
		dedo_olhar = -1


func mover(ponto: Vector2) -> void:
	var v := (ponto - origem).limit_length(raio_joystick)
	alavanca = origem + v
	definir_direcao(v / raio_joystick)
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
	var lista := posicoes()
	for nome in lista:
		draw_circle(lista[nome], raio_botao, Color(1, 1, 1, 0.2))
		draw_string(fonte, lista[nome] + Vector2(-raio_botao, 8), nome,
			HORIZONTAL_ALIGNMENT_CENTER, raio_botao * 2, 22)

	if dedo_mover != -1:
		draw_circle(origem, raio_joystick, Color(1, 1, 1, 0.12))
		draw_circle(alavanca, 40, Color(1, 1, 1, 0.35))


# Não deixa ações presas quando a fase recarrega
func _exit_tree() -> void:
	for acao in ["mover_cima", "mover_baixo", "mover_esquerda", "mover_direita", "correr", "interagir"]:
		if InputMap.has_action(acao):
			Input.action_release(acao)
