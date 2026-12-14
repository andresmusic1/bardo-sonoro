class_name Logros
extends RefCounted
## Logros «Ecos del Ritmo»: insignias que se acumulan al resolver ritmos random
## (slots procedurales de los bosques). Persisten por nivel en nivel.cfg
## (SaveSystem.get_logros / set_logros). Categorias: apertura (1), hitos por
## cantidad (5), bosque (6) y maestra (1) = 13 en total.

## Hitos por cantidad total de ritmos random resueltos (acumulativo: se
## re-juegan con «RITMO RANDOM»). Umbral i-nesimo -> insignia i-nesima.
const HITOS_UMBRALES := [5, 12, 25, 50, 100]
const HITOS_NOMBRES := ["Aprendiz de Eco", "Bailarín de Compases", "Maestro de Semicorcheas", "Conjurador del Pulso", "Bardo Virtuoso"]

const APERTURA_ID := "chispa"
const APERTURA_NOMBRE := "Primera Chispa"
const MAESTRA_ID := "maestra"
const MAESTRA_NOMBRE := "Eco del Valle"

## Nombres de las insignias de bosque (indice = bosque 1-based - 1).
const BOSQUES_NOMBRES := ["Pulso Despierto", "Susurro en Compás", "Danza de Notas", "Sol Parenético", "Espiral del Santuario", "Jardines en Ritmo"]

## Evalua que logros estan desbloqueados. `solves` = total de ritmos random
## resueltos; `solved_proc` = claves procedurales resueltas ("bosque_minijuego");
## `forest_counts` = numero de slots procedurales de cada bosque. Devuelve ids.
static func evaluar(solves: int, solved_proc: Dictionary, forest_counts: Array) -> Array[String]:
	var ids: Array[String] = []
	if solves >= 1:
		ids.append(APERTURA_ID)
	for i in HITOS_UMBRALES.size():
		if solves >= HITOS_UMBRALES[i]:
			ids.append("hito_%d" % (i + 1))
	var bosques_ok := 0
	var bosques_con_slots := 0
	for f in forest_counts.size():
		if int(forest_counts[f]) <= 0:
			continue
		bosques_con_slots += 1
		var completo := true
		for o in range(1, int(forest_counts[f]) + 1):
			if not solved_proc.has("%d_%d" % [f + 1, o]):
				completo = false
		if completo:
			bosques_ok += 1
			ids.append("bosque_%d" % (f + 1))
	if bosques_con_slots > 0 and bosques_ok == bosques_con_slots:
		ids.append(MAESTRA_ID)
	return ids


## Nombre visible de un id de logro.
static func nombre(id: String) -> String:
	if id == APERTURA_ID:
		return APERTURA_NOMBRE
	if id == MAESTRA_ID:
		return MAESTRA_NOMBRE
	if id.begins_with("hito_"):
		return HITOS_NOMBRES[int(id.get_slice("_", 1)) - 1]
	if id.begins_with("bosque_"):
		return BOSQUES_NOMBRES[int(id.get_slice("_", 1)) - 1]
	return id


## Lista completa para el panel: [{id, nombre, categoria, desc, conseguido}].
## `forest_names` = nombre de cada bosque (para la descripcion de su insignia).
static func listar(solves: int, desbloqueados: Array, forest_names: Array) -> Array[Dictionary]:
	var salida: Array[Dictionary] = []
	salida.append({
		"id": APERTURA_ID, "nombre": APERTURA_NOMBRE, "categoria": "Apertura",
		"desc": "Resuelve tu primer ritmo random.",
		"conseguido": desbloqueados.has(APERTURA_ID),
	})
	for i in HITOS_UMBRALES.size():
		salida.append({
			"id": "hito_%d" % (i + 1), "nombre": HITOS_NOMBRES[i], "categoria": "Hito",
			"desc": "Resuelve %d ritmos random en total." % HITOS_UMBRALES[i],
			"conseguido": desbloqueados.has("hito_%d" % (i + 1)),
	})
	for f in forest_names.size():
		salida.append({
			"id": "bosque_%d" % (f + 1), "nombre": BOSQUES_NOMBRES[f], "categoria": "Bosque",
			"desc": "Supera el ritmo random en todos los minijuegos de %s." % forest_names[f],
			"conseguido": desbloqueados.has("bosque_%d" % (f + 1)),
	})
	salida.append({
		"id": MAESTRA_ID, "nombre": MAESTRA_NOMBRE, "categoria": "Maestra",
		"desc": "Consigue las 6 insignias de bosque.",
		"conseguido": desbloqueados.has(MAESTRA_ID),
	})
	return salida
