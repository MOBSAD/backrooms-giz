extends Node

enum { FUSIVEL, GIZ }

# "static" mantém de uma fase para a outra
static var giz: int = 0
static var selecionado: int = GIZ

var fusiveis: int = 0 # zera a cada fase

@onready var texto: Label = $"../../HUD/VBoxContainer/LabelGiz"


func _ready() -> void:
	texto.hide() # o giz agora aparece na barra de itens
	criar_acao("item_1", KEY_1)
	criar_acao("item_2", KEY_2)


func criar_acao(nome: String, tecla: Key) -> void:
	if InputMap.has_action(nome):
		return
	InputMap.add_action(nome)
	var evento := InputEventKey.new()
	evento.physical_keycode = tecla
	InputMap.action_add_event(nome, evento)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("item_1"):
		selecionado = FUSIVEL
	elif event.is_action_pressed("item_2"):
		selecionado = GIZ


func alternar_item() -> void:
	selecionado = GIZ if selecionado == FUSIVEL else FUSIVEL


func adicionar_fusivel() -> void:
	fusiveis += 1


func entregar_fusiveis() -> int:
	var total := fusiveis
	fusiveis = 0
	return total


func adicionar_giz(quantidade: int) -> void:
	giz += quantidade
	$SomGiz.play()


func usar_giz() -> bool:
	if giz <= 0:
		return false
	giz -= 1
	return true
