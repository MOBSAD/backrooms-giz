extends Node

# "static" mantém o giz de uma fase para a outra
static var giz: int = 0

var fusiveis: int = 0 # zera a cada fase

enum {NADA, FUSIVEL, GIZ}
var mao: int = NADA # item que está na mão


# Escolher o mesmo item de novo guarda
func equipar(item: int) -> void:
	mao = NADA if mao == item else item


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
