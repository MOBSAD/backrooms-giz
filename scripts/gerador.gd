extends RefCounted
# Desenha o labirinto de cada layout em main.passagens.
# 1) estruturar: salas e corredores próprios do layout
# 2) preencher: liga todo o resto em corredores sinuosos
# 3) dar_voltas: nenhum trecho fica com uma entrada só

const LESTE := Vector2i(1, 0)
const SUL := Vector2i(0, 1)
const BECOS := 0.04 # parte das células que pode ser beco, sempre de uma célula

var main: Node3D
var largura: int
var altura: int
var progresso: float # 0 na fase 1, 1 da fase 16 em diante
var ocupadas: Dictionary = {} # células que já têm uma estrutura
var firmeza: Dictionary = {} # canto da grade: 1 = totalmente reto
var pilares: Dictionary = {} # cantos da grade com pilar


func _init(dono: Node3D) -> void:
	main = dono
	largura = main.largura
	altura = main.altura
	progresso = clampf(float(main.fase - 1) / 15.0, 0.0, 1.0)


# ---------- peças ----------

func area_total() -> Rect2i:
	return Rect2i(0, 0, largura, altura)


func fechar(celula: Vector2i, direcao: Vector2i) -> void:
	main.passagens[celula].erase(direcao)
	main.passagens[celula + direcao].erase(-direcao)


func aberta(celula: Vector2i, direcao: Vector2i) -> bool:
	return main.passagens[celula].has(direcao)


# Abre tudo dentro da área e endireita os cantos dela
func abrir_area(area: Rect2i, reto: float = 0.85) -> void:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var celula := Vector2i(x, y)
			ocupadas[celula] = true
			if x < area.end.x - 1:
				main.abrir(celula, LESTE)
			if y < area.end.y - 1:
				main.abrir(celula, SUL)
	firmar(area, reto)


func firmar(area: Rect2i, reto: float) -> void:
	for y in range(area.position.y, area.end.y + 1):
		for x in range(area.position.x, area.end.x + 1):
			var canto := Vector2i(x, y)
			firmeza[canto] = maxf(firmeza.get(canto, 0.0), reto)


# Colunas alinhadas nos cantos internos. Passo 2 pula uma sim, outra não
func por_pilares(area: Rect2i, passo: int = 1) -> void:
	for y in range(area.position.y + 1, area.end.y, passo):
		for x in range(area.position.x + 1, area.end.x, passo):
			pilares[Vector2i(x, y)] = true


# Meia parede no meio da sala, com passagem em um dos lados
func por_divisoria(area: Rect2i) -> void:
	var deitada := area.size.y >= area.size.x
	var comprimento := area.size.x if deitada else area.size.y
	var linha := randi_range(1, (area.size.y if deitada else area.size.x) - 1) - 1
	var pular := 0 if randf() < 0.5 else comprimento - 1
	for i in range(comprimento):
		if i == pular:
			continue
		if deitada:
			fechar(area.position + Vector2i(i, linha), SUL)
		else:
			fechar(area.position + Vector2i(linha, i), LESTE)


func livre(area: Rect2i) -> bool:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if ocupadas.has(Vector2i(x, y)):
				return false
	return true


# ---------- estruturas de cada layout ----------

func estruturar() -> void:
	match main.layout:
		"corredores":
			criar_salas(randi_range(1, 2), 2)
		"salas":
			var base := clampi(int(largura * altura / 45.0), 3, 12)
			criar_salas(randi_range(base + 1, base + 3), 3 + mini(int((main.fase - 1) / 5), 2))
		"salão":
			criar_salao()
		"avenidas":
			var base := 2 + int(progresso * 2.0)
			criar_avenidas(randi_range(base, base + 2))
		"apertado":
			criar_salas(randi_range(1, 3), 2)
		"galpão":
			criar_baias(area_total())
		"átrio":
			criar_atrio()
		"escritórios":
			criar_escritorios()
		"fileiras":
			criar_fileiras()


# Salas que não se misturam: vazias, com colunas ou com divisória
func criar_salas(quantidade: int, maior: int) -> void:
	for i in range(quantidade):
		for tentativa in 12:
			# As primeiras tentam ser grandes, enquanto há espaço
			var menor := maior if i < 2 and tentativa < 6 else 2
			var tam := Vector2i(randi_range(menor, maior), randi_range(menor, maior))
			var area := Rect2i(
				Vector2i(randi() % (largura - tam.x + 1), randi() % (altura - tam.y + 1)), tam
			)
			if not livre(area):
				continue
			abrir_area(area)
			if mini(tam.x, tam.y) >= 3 and (i == 0 or randf() < 0.6):
				por_pilares(area)
			elif maxi(tam.x, tam.y) >= 3 and randf() < 0.5:
				por_divisoria(area)
			break


# Um salão de colunas com paredes soltas, cercado de corredores
func criar_salao() -> void:
	var tam := Vector2i(
		maxi(4, roundi(largura * randf_range(0.6, 0.8))),
		maxi(4, roundi(altura * randf_range(0.6, 0.8)))
	)
	var area := Rect2i(
		Vector2i(randi() % (largura - tam.x + 1), randi() % (altura - tam.y + 1)), tam
	)
	abrir_area(area, 1.0)
	por_pilares(area, 1 if tam.x * tam.y < 36 else 2)

	# Paredes de duas células quebram a vista e servem de abrigo
	for i in range(tam.x * tam.y / 7):
		var deitada := randf() < 0.5
		var passo := LESTE if deitada else SUL
		var celula := area.position + Vector2i(
			randi() % (tam.x - 1), randi() % (tam.y - 1)
		)
		for j in 2:
			fechar(celula + passo * j if area.has_point(celula + passo * j + LESTE + SUL) else celula,
				SUL if deitada else LESTE)


# Corredores retos que atravessam o mapa, com uma praça num cruzamento
func criar_avenidas(quantidade: int) -> void:
	var linhas := separadas(altura, ceili(quantidade / 2.0))
	var colunas := separadas(largura, maxi(1, quantidade / 2))
	var cruzamento := Vector2i(colunas.pick_random(), linhas.pick_random())
	var canto := (cruzamento - Vector2i.ONE).clamp(Vector2i.ZERO, Vector2i(largura - 3, altura - 3))
	var praca := Rect2i(canto, Vector2i(3, 3))
	abrir_area(praca, 1.0)
	por_pilares(praca)
	for linha in linhas:
		abrir_area(Rect2i(0, linha, largura, 1), 0.85)
	for coluna in colunas:
		abrir_area(Rect2i(coluna, 0, 1, altura), 0.85)


# Posições sorteadas que nunca ficam lado a lado
func separadas(total: int, quantidade: int) -> Array[int]:
	var opcoes := range(total)
	opcoes.shuffle()
	var lista: Array[int] = []
	for opcao in opcoes:
		if lista.size() < quantidade and lista.all(func(outra): return absi(outra - opcao) > 1):
			lista.append(opcao)
	return lista


# Divide o galpão em baias abertas, ligadas por vãos
func criar_baias(area: Rect2i) -> void:
	var em_x := area.size.x > area.size.y or (area.size.x == area.size.y and randf() < 0.5)
	var lado := area.size.x if em_x else area.size.y
	if lado <= 3 or (lado == 4 and randf() < 0.5):
		abrir_area(area, 0.8)
		if randf() < 0.6:
			por_pilares(area)
		return

	var corte := randi_range(2, lado - 2)
	var a := area
	var b := area
	if em_x:
		a.size.x = corte
		b.position.x += corte
		b.size.x -= corte
	else:
		a.size.y = corte
		b.position.y += corte
		b.size.y -= corte
	criar_baias(a)
	criar_baias(b)

	# Um vão a cada três células da divisa
	var comprimento := area.size.y if em_x else area.size.x
	var vao := randi() % 3
	for i in range(comprimento):
		if (i + vao) % 3 == 0:
			if em_x:
				main.abrir(Vector2i(b.position.x - 1, b.position.y + i), LESTE)
			else:
				main.abrir(Vector2i(b.position.x + i, b.position.y - 1), SUL)


# Átrio de colunas no centro, com um corredor em volta
func criar_atrio() -> void:
	var tam := Vector2i(
		clampi(roundi(largura * 0.4), 3, 6), clampi(roundi(altura * 0.4), 3, 6)
	)
	var centro := Rect2i((Vector2i(largura, altura) - tam) / 2, tam)
	abrir_area(centro, 1.0)
	por_pilares(centro)

	var volta := centro.grow(1)
	firmar(volta, 1.0)
	for x in range(volta.position.x, volta.end.x - 1):
		main.abrir(Vector2i(x, volta.position.y), LESTE)
		main.abrir(Vector2i(x, volta.end.y - 1), LESTE)
	for y in range(volta.position.y, volta.end.y - 1):
		main.abrir(Vector2i(volta.position.x, y), SUL)
		main.abrir(Vector2i(volta.end.x - 1, y), SUL)
	for y in range(volta.position.y, volta.end.y):
		for x in range(volta.position.x, volta.end.x):
			ocupadas[Vector2i(x, y)] = true

	# Uma entrada por lado
	var meio := centro.position + tam / 2
	main.abrir(Vector2i(meio.x, centro.position.y), -SUL)
	main.abrir(Vector2i(meio.x, centro.end.y - 1), SUL)
	main.abrir(Vector2i(centro.position.x, meio.y), -LESTE)
	main.abrir(Vector2i(centro.end.x - 1, meio.y), LESTE)
	criar_salas(1 + int(largura * altura / 60.0), 2)


# Corredor comprido com salas dos dois lados, cada uma com a sua porta
func criar_escritorios() -> void:
	var em_pe := altura > largura or (altura == largura and randf() < 0.5)
	var comprimento := altura if em_pe else largura
	var fundo := largura if em_pe else altura
	var eixos: Array[int] = []
	if fundo >= 10:
		eixos = [fundo / 4, fundo - 1 - fundo / 4]
	else:
		eixos = [randi_range(fundo / 2 - 1, fundo / 2)]
	for eixo in eixos:
		abrir_area(virar(Rect2i(0, eixo, comprimento, 1), em_pe), 1.0)
	for eixo in eixos:
		for lado in [-1, 1]:
			var i := randi() % 2
			while i < comprimento - 1:
				var tam := Vector2i(mini(randi_range(2, 3), comprimento - i), 2)
				var sala := virar(
					Rect2i(i, eixo + 1 if lado == 1 else eixo - tam.y, tam.x, tam.y), em_pe
				)
				if area_total().encloses(sala) and livre(sala):
					abrir_area(sala, 0.9)
					if tam.x == 3 and randf() < 0.3:
						por_divisoria(sala)
					var porta := virar(Rect2i(i + randi() % tam.x, eixo, 1, 1), em_pe).position
					main.abrir(porta, (LESTE if em_pe else SUL) * lado)
				i += tam.x + (1 if randf() < 0.2 else 0)


func virar(area: Rect2i, em_pe: bool) -> Rect2i:
	if not em_pe:
		return area
	return Rect2i(area.position.y, area.position.x, area.size.y, area.size.x)


# Corredores paralelos, como estantes, com travessas desencontradas
func criar_fileiras() -> void:
	var em_pe := randf() < 0.5
	var comprimento := altura if em_pe else largura
	var fundo := largura if em_pe else altura
	var ao_longo := SUL if em_pe else LESTE
	var travessa := LESTE if em_pe else SUL
	firmar(area_total(), 0.9)
	for j in range(fundo):
		for i in range(comprimento):
			var celula := virar(Rect2i(i, j, 1, 1), em_pe).position
			ocupadas[celula] = true
			if i < comprimento - 1 and randf() > 0.12:
				main.abrir(celula, ao_longo)
		if j == fundo - 1:
			break
		var i := randi() % 3
		while i < comprimento:
			main.abrir(virar(Rect2i(i, j, 1, 1), em_pe).position, travessa)
			i += randi_range(3, 4)


# ---------- ligação ----------

# Busca em profundidade. O que já estava aberto entra de uma vez só
func preencher() -> void:
	var visitadas := {}
	var pilha: Array[Vector2i] = []
	visitar(Vector2i(randi() % largura, randi() % altura), visitadas, pilha)

	while not pilha.is_empty():
		var atual: Vector2i = pilha.back()
		var livres: Array[Vector2i] = []
		for direcao in main.DIRECOES:
			if main.dentro(atual + direcao) and not visitadas.has(atual + direcao):
				livres.append(direcao)

		if livres.is_empty():
			pilha.pop_back()
			continue

		var escolhida: Vector2i = livres.pick_random()
		main.abrir(atual, escolhida)
		visitar(atual + escolhida, visitadas, pilha)


func visitar(celula: Vector2i, visitadas: Dictionary, pilha: Array[Vector2i]) -> void:
	visitadas[celula] = true
	var grupo: Array[Vector2i] = [celula]
	var i := 0
	while i < grupo.size():
		for direcao in main.passagens[grupo[i]]:
			var vizinha: Vector2i = grupo[i] + direcao
			if not visitadas.has(vizinha):
				visitadas[vizinha] = true
				grupo.append(vizinha)
		i += 1
	grupo.shuffle()
	pilha.append_array(grupo)


# Algumas passagens a mais, que aumentam com a fase
func abrir_extras() -> void:
	var chance: float = {
		"corredores": 0.06, "apertado": 0.05, "galpão": 0.08, "salão": 0.08
	}.get(main.layout, 0.03) + progresso * 0.05
	for celula in main.passagens:
		for direcao in [LESTE, SUL]:
			if randf() < chance:
				main.abrir(celula, direcao)


# Toda passagem que é o único acesso a um trecho ganha uma segunda rota.
# Sobram só alguns becos de uma célula
func dar_voltas() -> void:
	var total: int = main.passagens.size()
	for rodada in 20:
		var ordem: Array[Vector2i] = []
		var numero := {} # posição de cada célula na busca
		var tamanho: Array[int] = [] # células penduradas em cada uma
		var pontes := achar_pontes(ordem, numero, tamanho)
		var becos := int(total * BECOS)
		var mudou := false
		var ultima := total # início do último trecho corrigido
		pontes.sort()
		pontes.reverse() # de dentro para fora
		for n in pontes:
			var fim: int = n + tamanho[n]
			if tamanho[n] == 1 or tamanho[n] == total - 1:
				if becos > 0:
					becos -= 1
					continue
			if ultima < fim: # já ganhou uma rota lá dentro: confere na próxima
				continue
			var opcoes := []
			for i in range(n, fim):
				for direcao in main.DIRECOES:
					var vizinha: Vector2i = ordem[i] + direcao
					if main.dentro(vizinha) and not aberta(ordem[i], direcao) \
							and (numero[vizinha] < n or numero[vizinha] >= fim):
						opcoes.append([ordem[i], direcao])
			if opcoes.is_empty():
				continue
			var escolha: Array = opcoes.pick_random()
			main.abrir(escolha[0], escolha[1])
			ultima = n
			mudou = true
		if not mudou:
			return


# Passagens sem alternativa: devolve o número da célula do lado de dentro
func achar_pontes(ordem: Array[Vector2i], numero: Dictionary, tamanho: Array[int]) -> Array[int]:
	var pai: Array[int] = [-1]
	var baixo: Array[int] = [0]
	var faltam: Array = [main.passagens[Vector2i.ZERO].keys()]
	var pilha: Array[int] = [0]
	var pontes: Array[int] = []
	ordem.append(Vector2i.ZERO)
	numero[Vector2i.ZERO] = 0
	tamanho.append(1)

	while not pilha.is_empty():
		var n: int = pilha.back()
		if faltam[n].is_empty():
			pilha.pop_back()
			var p := pai[n]
			if p >= 0:
				tamanho[p] += tamanho[n]
				baixo[p] = mini(baixo[p], baixo[n])
				if baixo[n] == n:
					pontes.append(n)
			continue
		var vizinha: Vector2i = ordem[n] + faltam[n].pop_back()
		if numero.has(vizinha):
			if numero[vizinha] != pai[n]:
				baixo[n] = mini(baixo[n], numero[vizinha])
			continue
		var novo := ordem.size()
		ordem.append(vizinha)
		numero[vizinha] = novo
		tamanho.append(1)
		pai.append(n)
		baixo.append(novo)
		faltam.append(main.passagens[vizinha].keys())
		pilha.append(novo)
	return pontes


# ---------- acabamento ----------

# Só ficam pilares soltos, longe de paredes, e sempre em cantos retos
func conferir_pilares() -> void:
	for y in range(1, altura):
		for x in range(1, largura):
			var canto := Vector2i(x, y)
			var solto := aberta(canto - Vector2i.ONE, LESTE) and aberta(canto - Vector2i.ONE, SUL) \
				and aberta(canto, -LESTE) and aberta(canto, -SUL)
			if not solto:
				pilares.erase(canto)
			elif not pilares.has(canto) and randf() < 0.2:
				pilares[canto] = true
			if pilares.has(canto):
				firmeza[canto] = 1.0


# Quanto o canto pode sair do lugar: 0 = nada, 1 = o normal
func folga(canto: Vector2i) -> float:
	return 1.0 - firmeza.get(canto, 0.0)


# Entre algumas células sorteadas, a que deixa a saída mais longe
func escolher_inicio() -> Vector2i:
	var melhor := Vector2i.ZERO
	var maior := -1
	for i in 6:
		var celula := Vector2i(randi() % largura, randi() % altura)
		var distancia: int = main.saida_mais_longe(celula)[1]
		if distancia > maior:
			maior = distancia
			melhor = celula
	return melhor
