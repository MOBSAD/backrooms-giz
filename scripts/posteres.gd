extends RefCounted


static func espalhar(main: Node3D) -> void:
	var paredes: Array = main.paredes.values()
	paredes.shuffle()
	var mensagens := [
		"RISQUE A PAREDE\nO giz a trava por 2 mudanças.",
		"ARREMESSE O GIZ\nO impacto pode distrair a criatura.",
	]
	for i in mini(mensagens.size(), paredes.size()):
		criar_poster(paredes[i], mensagens[i], main.altura_parede)


static func criar_poster(parede: Node3D, mensagem: String, altura: float) -> void:
	var suporte := Node3D.new()
	suporte.name = "PosterMecanica"
	suporte.position.y = clampf(altura * 0.58, 1.4, altura - 0.6) - altura / 2.0
	parede.add_child(suporte)
	for lado in [-1.0, 1.0]:
		var papel := BoxMesh.new()
		papel.size = Vector3(1.8, 1.15, 0.035)
		var tinta_papel := StandardMaterial3D.new()
		tinta_papel.albedo_color = Color(0.82, 0.78, 0.63)
		tinta_papel.roughness = 1.0
		papel.material = tinta_papel
		var painel := MeshInstance3D.new()
		painel.mesh = papel
		painel.position.z = lado * 0.145
		suporte.add_child(painel)

		var texto := Label3D.new()
		texto.text = mensagem
		texto.font_size = 22
		texto.pixel_size = 0.005
		# Label3D.width é expresso em pixels; use o equivalente ao papel de 1,65 m.
		texto.width = 330.0
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD
		texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		texto.modulate = Color(0.12, 0.09, 0.06)
		texto.outline_size = 0
		texto.position = Vector3(0, 0, lado * 0.17)
		texto.rotation.y = PI if lado < 0.0 else 0.0
		suporte.add_child(texto)
