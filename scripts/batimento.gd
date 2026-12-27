extends AudioStreamPlayer
# Coração do jogador: quanto mais perto a criatura, mais rápido e alto

const ALCANCE := 20.0

var espera: float = 0.0


func _ready() -> void:
	stream = preload("res://scripts/sons_tensao.gd").batimento()


func _process(delta: float) -> void:
	var criatura = get_parent()
	var main = criatura.main
	if not criatura.ativa or main.terminou or main.sistemas.alucinacao.ativa:
		return
	var distancia: float = criatura.global_position.distance_to(criatura.player.global_position)
	espera -= delta
	if distancia > ALCANCE or espera > 0.0:
		return
	var perto := 1.0 - distancia / ALCANCE
	espera = lerpf(1.4, 0.4, perto)
	volume_db = lerpf(-14.0, 6.0, perto)
	play()
