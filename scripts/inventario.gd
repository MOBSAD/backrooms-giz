extends Node

# "static" mantém o giz de uma fase para a outra
static var giz: int = 0

@onready var texto: Label = $"../../HUD/VBoxContainer/LabelGiz"


func _ready() -> void:
	atualizar()


func adicionar_giz(quantidade: int) -> void:
	giz += quantidade
	$SomGiz.play()
	atualizar()


func usar_giz() -> bool:
	if giz <= 0:
		return false
	giz -= 1
	atualizar()
	return true


func atualizar() -> void:
	texto.text = "Giz: %d" % giz
