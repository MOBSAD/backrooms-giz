extends RefCounted
# Onde fica cada peça do HUD no celular, com as mudanças feitas no editor

# nome: [canto da tela, distância do canto até o centro, tamanho, é redondo]
const ITENS := {
	"Joystick": [Vector2(0, 1), Vector2(190, -170), Vector2(272, 272), true],
	"Jogar": [Vector2(1, 1), Vector2(-82, -387), Vector2(136, 136), true],
	"Riscar": [Vector2(1, 1), Vector2(-82, -250), Vector2(136, 136), true],
	"Girar": [Vector2(1, 1), Vector2(-82, -113), Vector2(136, 136), true],
	"Correr": [Vector2(1, 1), Vector2(-235, -267), Vector2(102, 102), true],
	"Agachar": [Vector2(1, 1), Vector2(-235, -113), Vector2(136, 136), true],
	"Usar": [Vector2(1, 1), Vector2(-235, -390), Vector2(120, 120), true],
	"Arrastar": [Vector2(1, 1), Vector2(-82, -524), Vector2(120, 120), true],
	"Pausa": [Vector2(0.5, 0), Vector2(0, 60), Vector2(120, 100), false],
	"Itens": [Vector2(0.5, 1), Vector2(0, -50), Vector2(260, 76), false],
	"Fôlego": [Vector2(1, 1), Vector2(-130, -36), Vector2(204, 12), false],
	"Microfone": [Vector2(0, 1), Vector2(44, -410), Vector2(40, 180), false],
}
const BOTOES := ["Jogar", "Riscar", "Girar", "Correr", "Agachar", "Usar", "Arrastar"]
const ESCALA_MINIMA := 0.6
const ESCALA_MAXIMA := 2.0


# Parte da tela livre do recorte da câmera
static func area(tela: Vector2, margem: Rect2) -> Rect2:
	var folga := Vector2(24, 16) # margem mínima, já contada nas distâncias
	var inicio := (margem.position - folga).max(Vector2.ZERO)
	var fim := (margem.size - folga).max(Vector2.ZERO)
	return Rect2(inicio, tela - inicio - fim)


static func escala(nome: String, hud: Dictionary) -> float:
	return clampf(hud[nome].escala, ESCALA_MINIMA, ESCALA_MAXIMA) if hud.has(nome) else 1.0


# Retângulo final da peça, sempre inteiro dentro da tela
static func retangulo(nome: String, hud: Dictionary, tela: Vector2, margem: Rect2) -> Rect2:
	var item: Array = ITENS[nome]
	var livre := area(tela, margem)
	var centro: Vector2 = livre.position + livre.size * item[0] + item[1]
	if hud.has(nome):
		centro = livre.position + livre.size * hud[nome].centro
	var tamanho: Vector2 = item[2] * escala(nome, hud)
	var canto := (centro - tamanho / 2.0).min(livre.end - tamanho).max(livre.position)
	return Rect2(canto, tamanho)


# Centraliza um Control do HUD no lugar escolhido
static func aplicar(peca: Control, nome: String, tela: Vector2, margem: Rect2) -> void:
	var fator := escala(nome, Config.hud)
	peca.scale = Vector2.ONE * fator
	peca.position = retangulo(nome, Config.hud, tela, margem).get_center() - peca.size * fator / 2.0
