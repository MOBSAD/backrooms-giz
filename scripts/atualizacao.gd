extends Button
# Botão que só aparece quando existe uma release mais nova no GitHub

const REPO := "https://github.com/MOBSAD/backrooms-giz"
const API := "https://api.github.com/repos/MOBSAD/backrooms-giz/releases/latest"
const ARQUIVOS := {"Android": "jogo.apk", "Windows": "jogo-windows.zip", "Linux": "jogo-linux.zip"}


func _ready() -> void:
	hide()
	custom_minimum_size = Vector2(320, 60)
	add_theme_color_override("font_color", Color(0.5, 1.0, 0.5))
	pressed.connect(baixar)

	var pedido := HTTPRequest.new()
	pedido.timeout = 8.0
	add_child(pedido)
	pedido.request_completed.connect(_respondeu)
	pedido.request(API) # sem internet, o botão apenas continua escondido


func _respondeu(resultado: int, codigo: int, _cabecalhos: PackedStringArray, corpo: PackedByteArray) -> void:
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200:
		return
	var dados = JSON.parse_string(corpo.get_string_from_utf8())
	if not dados is Dictionary:
		return
	var nova := str(dados.get("tag_name", "")).trim_prefix("v")
	var atual: String = ProjectSettings.get_setting("application/config/version")
	if mais_nova(nova, atual):
		text = "Nova versão disponível: v%s" % nova
		show()


# Compara número por número, para 0.10.0 ser maior que 0.9.1
static func mais_nova(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var n := int(x[i]) if i < x.size() else 0
		var m := int(y[i]) if i < y.size() else 0
		if n != m:
			return n > m
	return false


# Abre o navegador já baixando o arquivo do sistema atual
func baixar() -> void:
	var arquivo: String = ARQUIVOS.get(OS.get_name(), "")
	if arquivo.is_empty():
		OS.shell_open(REPO + "/releases/latest")
	else:
		OS.shell_open(REPO + "/releases/latest/download/" + arquivo)
