extends RefCounted

# Cada regra vale da sua fase em diante. Edite só esta tabela.
const REGRAS := [
	{"fase": 3, "aviso": "Seus olhos pesam", "piscada_min": 30.0, "piscada_max": 50.0},
	{"fase": 4, "aviso": "A energia está instável", "chance_apagao": 0.15, "intervalo": 0.85},
	{"fase": 6, "aviso": "Há menos giz", "giz": 0.6},
	{"fase": 7, "aviso": "Alguém anda riscando mais", "marcas": 3, "intervalo_marcas": 0.7},
	{"fase": 9, "aviso": "Difícil manter os olhos abertos", "piscada_min": 18.0, "piscada_max": 30.0},
	{"fase": 12, "aviso": "O lugar está inquieto", "chance_apagao": 0.35, "intervalo": 0.7, "giz": 0.4},
]


static func para_fase(fase: int) -> Dictionary:
	var m := {
		"chance_apagao": 0.0, # somado à chance base
		"intervalo": 1.0, # multiplica o tempo entre mudanças
		"giz": 1.0, # multiplica o giz no chão
		"marcas": 0, # marcas falsas a mais
		"intervalo_marcas": 1.0,
		"piscada_min": 0.0, # 0 = sem piscada forçada
		"piscada_max": 0.0,
		"aviso": "", # só quando a regra estreia
	}
	for regra in REGRAS:
		if fase >= regra["fase"]:
			m.merge(regra, true)
		if fase == regra["fase"]:
			m["aviso"] = regra["aviso"]
		elif fase > regra["fase"]:
			m["aviso"] = ""
	return m
