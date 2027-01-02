extends CharacterBody3D

@export_group("Movimento")
@export var velocidade: float = 4.0
@export var velocidade_corrida: float = 7.0
@export var aceleracao: float = 12.0
@export var sensibilidade_mouse: float = 0.002

@export_group("Fôlego")
@export var folego_maximo: float = 100.0
@export var consumo_folego: float = 25.0
@export var recuperacao_folego: float = 20.0
@export var atraso_recuperacao: float = 1.0
@export var folego_minimo_apos_exaustao: float = 30.0

@export_group("Câmera")
@export var frequencia_passo: float = 1.8
@export var balanco_vertical: float = 0.06
@export var balanco_lateral: float = 0.03
@export var inclinacao_lateral: float = 1.5 # graus
@export var fov_extra_corrida: float = 8.0

@export_group("Arrasto da cabeça")
@export var suavidade_arrasto: float = 9.0 # menor = mais arrastado
@export var arrasto_maximo: float = 10.0 # graus
@export var inclinacao_giro: float = 0.3

const Personagem := preload("res://scripts/personagem.gd")
const MALHAS := [null, preload("res://modelos/fusivel.res"), preload("res://modelos/giz.res")]

var corpo: Node3D
# Furtividade
const VELOCIDADE_AGACHADO := 2.0
# Dentro do armário só dá para olhar pela fresta
const AR_NO_ARMARIO := 20.0 # segundos até o fôlego começar a cair
const FALTA_DE_AR := 6.0 # fôlego perdido por segundo depois disso
const GIRO_NO_ARMARIO := Vector2(0.6, 0.35)
var esconderijo: Node3D
var valvula: Node3D # segurando: A e D giram em vez de andar
var tempo_escondido: float = 0.0
var agachado: bool = false
var arrastando: bool = false
var agache: float = 0.0 # 0 em pé, 1 agachado (suavizado)
var batida: float = 0.0 # tempo restante do barulho de um esbarrão
var espera_batida: float = 0.0
var som_batida := AudioStreamPlayer.new()
var gravidade: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var rotacao_vertical: float = 0.0
var atraso: Vector2 = Vector2.ZERO
var folego: float
var exausto: bool = false
var correndo: bool = false
var tempo_sem_correr: float = 0.0
var fase_passo: float = 0.0
var posicao_camera: Vector3
var fov_base: float

@onready var camera: Camera3D = $Camera3D
@onready var barra_folego: ProgressBar = $"../HUD/VBoxContainer/BarraFolego"


func _ready() -> void:
	add_to_group("player")
	collision_mask |= 2 # móveis do cenário
	add_child(som_batida)
	folego = folego_maximo
	posicao_camera = camera.position
	fov_base = camera.fov
	# Barra fina e sem número
	barra_folego.show_percentage = false
	barra_folego.reparent(get_node("../HUD"))
	barra_folego.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	barra_folego.offset_left = -232
	barra_folego.offset_right = -28
	barra_folego.offset_top = -42
	barra_folego.offset_bottom = -30
	barra_folego.custom_minimum_size = Vector2(204, 12)
	barra_folego.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	barra_folego.modulate.a = 0.0
	barra_folego.max_value = folego_maximo
	barra_folego.value = folego
	criar_corpo()
	configurar_controles()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# Corpo visto ao olhar para baixo, um pouco recuado para não tapar a câmera
func criar_corpo() -> void:
	corpo = Personagem.new()
	corpo.primeira_pessoa = true
	corpo.scale = Vector3.ONE * 0.66
	corpo.position = Vector3(0, -1.0, 0.18)
	add_child(corpo)


func animar_corpo(delta: float) -> void:
	var inventario = $Inventario
	var mao: int = inventario.mao
	var tem: bool = (mao == inventario.GIZ and inventario.giz > 0) \
		or (mao == inventario.FUSIVEL and inventario.fusiveis > 0)
	corpo.item.mesh = MALHAS[mao] if tem else null
	var forca := clampf(Vector2(velocity.x, velocity.z).length() / velocidade, 0.0, 1.0)
	corpo.agachar = agache
	corpo.olhar = rotacao_vertical
	var local := global_basis.inverse() * velocity
	corpo.apontar(Vector2(local.x, -local.z) if forca > 0.1 else Vector2.ZERO, delta)
	corpo.animar(fase_passo, forca, tem, delta)


func configurar_controles() -> void:
	criar_acao_tecla("mover_cima", KEY_W)
	criar_acao_tecla("mover_baixo", KEY_S)
	criar_acao_tecla("mover_esquerda", KEY_A)
	criar_acao_tecla("mover_direita", KEY_D)
	criar_acao_tecla("correr", KEY_SHIFT)


func criar_acao_tecla(nome: String, tecla: Key) -> void:
	if not InputMap.has_action(nome):
		InputMap.add_action(nome)

	var evento := InputEventKey.new()
	evento.physical_keycode = tecla

	if not InputMap.action_has_event(nome, evento):
		InputMap.action_add_event(nome, evento)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C:
		alternar_agachar()
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		girar_visao(event.relative)

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func girar_visao(movimento: Vector2) -> void:
	var giro := -movimento.x * sensibilidade_mouse
	rotate_y(giro)
	var limite_vertical := 1.2
	if esconderijo:
		limite_vertical = GIRO_NO_ARMARIO.y
		var fora := esconderijo.global_rotation.y + PI
		rotation.y = fora + clampf(
			angle_difference(fora, rotation.y), -GIRO_NO_ARMARIO.x, GIRO_NO_ARMARIO.x
		)

	var antes := rotacao_vertical
	rotacao_vertical = clampf(
		rotacao_vertical - movimento.y * sensibilidade_mouse, -limite_vertical, limite_vertical
	)

	var limite := deg_to_rad(arrasto_maximo)
	atraso.x = clampf(atraso.x - giro, -limite, limite)
	atraso.y = clampf(atraso.y - (rotacao_vertical - antes), -limite, limite)


func _process(delta: float) -> void:
	animar_corpo(delta)
	atraso = atraso.lerp(Vector2.ZERO, 1.0 - exp(-suavidade_arrasto * delta))
	camera.rotation.x = rotacao_vertical + atraso.y
	camera.rotation.y = atraso.x


func esconder(armario: Node3D) -> void:
	esconderijo = armario
	agachado = false
	correndo = false
	velocity = Vector3.ZERO
	rotacao_vertical = 0.0
	$CollisionShape3D.set_deferred("disabled", true)
	corpo.hide()


func sair_do_esconderijo() -> void:
	esconderijo = null
	$CollisionShape3D.set_deferred("disabled", false)
	corpo.show()


func _physics_process(delta: float) -> void:
	if esconderijo:
		tempo_escondido += delta
		velocity = Vector3.ZERO
		correndo = false
		move_and_slide() # zera a velocidade real, que a criatura escuta
		atualizar_folego(delta, 0.0)
		atualizar_camera(delta, 0.0, Vector2.ZERO)
		return
	# Sair e entrar de novo não renova o ar na hora
	tempo_escondido = maxf(0.0, tempo_escondido - delta * 2.0)

	if not is_on_floor():
		velocity.y -= gravidade * delta

	var input_dir := Input.get_vector(
		"mover_esquerda", "mover_direita", "mover_cima", "mover_baixo"
	)
	if valvula:
		input_dir = Vector2.ZERO
	correndo = (
		Input.is_action_pressed("correr")
		and input_dir != Vector2.ZERO
		and not exausto
	)
	if arrastando:
		correndo = false # pesado demais para correr
	if correndo and agachado:
		alternar_agachar() # correr levanta
	var velocidade_alvo := velocidade_corrida if correndo else velocidade
	if agachado or arrastando:
		velocidade_alvo = VELOCIDADE_AGACHADO
	var direcao := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var alvo := direcao * velocidade_alvo * input_dir.length()

	velocity.x = move_toward(velocity.x, alvo.x, aceleracao * velocidade_alvo * delta / 2.0)
	velocity.z = move_toward(velocity.z, alvo.z, aceleracao * velocidade_alvo * delta / 2.0)

	var impulso := Vector2(velocity.x, velocity.z).length()
	move_and_slide()
	conferir_esbarrao(impulso, delta)

	var real := get_real_velocity()
	var rapidez := Vector2(real.x, real.z).length()

	atualizar_folego(delta, rapidez)
	atualizar_camera(delta, rapidez, input_dir)


func alternar_agachar() -> void:
	if esconderijo:
		return
	agachado = not agachado


# Bater num móvel em pé faz barulho; agachado você passa em silêncio
func conferir_esbarrao(impulso: float, delta: float) -> void:
	batida = maxf(0.0, batida - delta)
	espera_batida = maxf(0.0, espera_batida - delta)
	if agachado or impulso < 1.5 or espera_batida > 0.0:
		return
	for i in get_slide_collision_count():
		var alvo := get_slide_collision(i).get_collider() as CollisionObject3D
		if alvo and alvo.collision_layer & 2:
			var material: String = alvo.get_meta("material", "metal")
			som_batida.stream = preload("res://scripts/sons_colisao.gd").som(material)
			som_batida.pitch_scale = randf_range(0.88, 1.12)
			batida = 0.3
			espera_batida = 1.0
			som_batida.play()
			return


func atualizar_folego(delta: float, rapidez: float) -> void:
	if correndo and rapidez > 0.5:
		tempo_sem_correr = 0.0
		folego -= consumo_folego * delta
	elif esconderijo and tempo_escondido > AR_NO_ARMARIO:
		folego -= FALTA_DE_AR * delta
	else:
		tempo_sem_correr += delta
		if tempo_sem_correr >= atraso_recuperacao:
			folego += recuperacao_folego * delta

	folego = clampf(folego, 0.0, folego_maximo)

	if folego <= 0.0:
		exausto = true
	elif folego >= folego_minimo_apos_exaustao:
		exausto = false

	barra_folego.value = folego
	barra_folego.self_modulate = Color.RED if exausto else Color.WHITE
	# Some quando está cheia (por transparência, para o texto abaixo não pular)
	var alvo_alfa := 1.0 if folego < folego_maximo else 0.0
	barra_folego.modulate.a = move_toward(barra_folego.modulate.a, alvo_alfa, delta * 3.0)


func atualizar_camera(delta: float, rapidez: float, input_dir: Vector2) -> void:
	var suave := 1.0 - exp(-10.0 * delta)
	agache = lerpf(agache, 1.0 if agachado else 0.0, suave)
	var alvo := posicao_camera
	alvo.y -= 0.45 * agache

	if is_on_floor() and rapidez > 0.5:
		fase_passo += rapidez * frequencia_passo * delta
		alvo.y += sin(fase_passo * 2.0) * balanco_vertical
		alvo.x += cos(fase_passo) * balanco_lateral

	camera.position = camera.position.lerp(alvo, suave)

	var inclinacao := deg_to_rad(-input_dir.x * inclinacao_lateral)
	inclinacao -= atraso.x * inclinacao_giro
	camera.rotation.z = lerp_angle(camera.rotation.z, inclinacao, suave)

	var fov_alvo := fov_base
	if correndo and rapidez > velocidade:
		fov_alvo += fov_extra_corrida
	camera.fov = lerpf(camera.fov, fov_alvo, suave)
