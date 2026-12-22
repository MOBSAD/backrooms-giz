extends CanvasLayer

const SHADER := preload("res://shaders/piscar.gdshader")

var material_olho := ShaderMaterial.new()
var ocupado: bool = false


func _ready() -> void:
	layer = 5 # acima do HUD, abaixo do menu de pausa (10)
	material_olho.shader = SHADER
	var tela := ColorRect.new()
	tela.material = material_olho
	tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tela)
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func piscar(duracao_fechada: float = 0.15, no_escuro: Callable = Callable()) -> void:
	if ocupado:
		return
	ocupado = true
	visible = true

	var tween := create_tween() # para junto com a pausa
	tween.tween_method(definir, 0.0, 1.0, 0.09).set_ease(Tween.EASE_IN)
	if no_escuro.is_valid():
		tween.tween_callback(no_escuro) # tela 100% fechada
	tween.tween_interval(duracao_fechada)
	tween.tween_method(definir, 1.0, 0.0, 0.22).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		visible = false
		ocupado = false
	)


func definir(valor: float) -> void:
	material_olho.set_shader_parameter("fechamento", valor)
