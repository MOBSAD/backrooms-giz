extends RefCounted

# Cada regra vale da sua fase em diante. Edite só esta tabela.
const REGRAS := [
	{"fase": 3, "piscada_min": 18.0, "piscada_max": 30.0},
	{"fase": 4, "chance_apagao": 0.15, "intervalo": 0.85},
	{"fase": 6, "giz": 0.6},
	{"fase": 7, "marcas": 3, "intervalo_marcas": 0.7},
	{"fase": 9, "piscada_min": 9.0, "piscada_max": 16.0},
	{"fase": 12, "chance_apagao": 0.35, "intervalo": 0.7, "giz": 0.4},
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
	}
	for regra in REGRAS:
		if fase >= regra["fase"]:
			m.merge(regra, true)
	return m
