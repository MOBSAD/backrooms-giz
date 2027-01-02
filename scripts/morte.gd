extends Node
# A câmera vira para a criatura, ela dá o bote, a tela fica preta e a mesma fase recomeça

var criatura: Node3D
var camera: Camera3D
var inicio: Quaternion
var tremor: float = 0.0
var encarando: bool = false # durante o bote, a mira segue o rosto


func comecar(quem: Node3D) -> void:
	criatura = quem
	var main = criatura.main
	var player: CharacterBody3D = criatura.player
	var menu = main.get_node("MenuPausa")
	menu.morrendo = true
	menu.botao_toque.hide()
	if menu.controles:
		menu.soltar_controles()
		menu.controles.hide()
		menu.controles.set_process_input(false)
	player.set_process(false)
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.corpo.hide()
	main.get_node("HUD").hide()

	camera = player.get_node("Camera3D")
	inicio = camera.global_basis.get_rotation_quaternion()
	var frente := criatura.global_position - player.global_position
	frente.y = 0.0
	frente = frente.normalized() if frente.length() > 0.05 else -player.global_basis.z
	var chao := criatura.global_position.y
	criatura.global_position = Vector3(player.global_position.x, chao, player.global_position.z) + frente * 1.0
	criatura.olhar_para(Vector3(player.global_position.x, chao, player.global_position.z))

	var luz := OmniLight3D.new() # para o rosto aparecer até no escuro
	luz.light_color = Color(1.0, 0.55, 0.45)
	luz.omni_range = 3.0
	camera.add_child(luz)

	var camada := CanvasLayer.new()
	camada.layer = 30
	add_child(camada)
	var tinta := ColorRect.new()
	tinta.color = Color(0.5, 0, 0, 0)
	tinta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(tinta)
	tinta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var susto := AudioStreamPlayer.new()
	susto.stream = preload("res://scripts/sons_tensao.gd").susto()
	add_child(susto)

	var tween := create_tween()
	tween.tween_method(_virar, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	tween.tween_interval(0.35)
	tween.tween_callback(func():
		susto.play()
		tremor = 1.0
		encarando = true
		tinta.color.a = 0.35
		var alvo := _rosto() - frente * 0.5
		create_tween().tween_property(camera, "global_position", alvo, 0.12))
	tween.tween_interval(0.7)
	tween.tween_property(tinta, "color", Color(0, 0, 0, 1), 0.3)
	tween.tween_callback(func():
		tremor = 0.0
		encarando = false)
	tween.tween_interval(1.8)
	tween.tween_callback(main.tentar_fase)


func _rosto() -> Vector3:
	return criatura.corpo.pescoco.global_position + Vector3(0, 0.14, 0)


func _virar(peso: float) -> void:
	var alvo := Basis.looking_at(_rosto() - camera.global_position).get_rotation_quaternion()
	camera.global_basis = Basis(inicio.slerp(alvo, peso))


func _process(delta: float) -> void:
	if criatura == null:
		return
	criatura.corpo.animar(0.0, delta, true, true, false)
	criatura.corpo.abrir_boca()
	if encarando:
		camera.look_at(_rosto())
	camera.h_offset = randf_range(-0.03, 0.03) * tremor
	camera.v_offset = randf_range(-0.03, 0.03) * tremor
