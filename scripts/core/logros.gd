class_name Logros
extends RefCounted
## Logros «Ecos del Ritmo»: insignias que se acumulan al resolver ritmos random
## (slots procedurales), al lograr Tempo Perfecto y al dominar el mundo.
## Persisten por nivel en nivel.cfg (SaveSystem). Categorias: apertura (1),
## hitos por cantidad (5), bosque-ritmo (6), Tempo Perfecto (4), bosque
## completo (6) y maestra (1) = 23 en total.

const HITOS_UMBRALES := [5, 12, 25, 50, 100]
const HITOS_NOMBRES := ["Aprendiz de Eco", "Bailarín de Compases", "Maestro de Semicorcheas", "Conjurador del Pulso", "Bardo Virtuoso"]

const APERTURA_ID := "chispa"
const APERTURA_NOMBRE := "Primera Chispa"
const MAESTRA_ID := "maestra"
const MAESTRA_NOMBRE := "Eco del Valle"

## Insignias de bosque por ritmo (resolver el random en todos sus slots).
const BOSQUES_NOMBRES := ["Pulso Despierto", "Susurro en Compás", "Danza de Notas", "Sol Parenético", "Espiral del Santuario", "Jardines en Ritmo"]

## Tempo Perfecto: slots procedurales con desvio maximo <= PERFECTO_MS.
const PERFECTO_UMBRALES := [3, 6, 9, 12]
const PERFECTO_NOMBRES := ["Oído Fino", "Compás Clavado", "Metronomo de Bronce", "Tempo Legendario"]

## Dominio de hechizos fijos (no procedurales): fraccion del total del mundo.
const HECHIZOS_FRACCIONES := [0.25, 0.5, 0.75, 1.0]
const HECHIZOS_NOMBRES := ["Aprendiz del Registro", "Bardo de Hechizos", "Maestro del Registro", "Registro Completado"]
## Racha: retos resueltos encadenados sin fallar (mejor marca persistida).
const RACHA_UMBRALES := [5, 10, 20, 40]
const RACHA_NOMBRES := ["Racha en Marcha", "Racha Firme", "Racha Imparable", "Racha Legendaria"]

## Secretos: ritmos bonus del Bosque de los Ecos resueltos (de 10).
const SECRETOS_UMBRALES := [3, 6, 10]
const SECRETOS_NOMBRES := ["Ecos Recolectadas", "Ecos en Armonía", "Bosque de los Ecos"]

## Evalua que logros estan desbloqueados.
## `solves` = total ritmos random resueltos; `solved_proc` = claves resueltas;
## `forest_counts` = slots procedurales por bosque; `perfect_count` = slots en
## Tempo Perfecto; `forest_complete` = bool por bosque (todos sus hechizos).
static func evaluar(solves: int, solved_proc: Dictionary, forest_counts: Array,
		perfect_count: int = 0, forest_complete: Array = [],
		hechizos_mastered: int = -1, hechizos_total: int = 0, racha_mejor: int = 0,
		secretos_solved: int = 0) -> Array[String]:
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
	for i in PERFECTO_UMBRALES.size():
		if perfect_count >= PERFECTO_UMBRALES[i]:
			ids.append("perfecto_%d" % (i + 1))
	for f in forest_complete.size():
		if bool(forest_complete[f]):
			ids.append("completo_%d" % (f + 1))
	if hechizos_total > 0 and hechizos_mastered >= 0:
		for i in HECHIZOS_FRACCIONES.size():
			if hechizos_mastered >= int(ceil(float(hechizos_total) * HECHIZOS_FRACCIONES[i])):
				ids.append("hechizo_%d" % (i + 1))
	for i in RACHA_UMBRALES.size():
		if racha_mejor >= RACHA_UMBRALES[i]:
			ids.append("racha_%d" % (i + 1))
	for i in SECRETOS_UMBRALES.size():
		if secretos_solved >= SECRETOS_UMBRALES[i]:
			ids.append("secreto_%d" % (i + 1))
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
	if id.begins_with("perfecto_"):
		return PERFECTO_NOMBRES[int(id.get_slice("_", 1)) - 1]
	if id.begins_with("completo_"):
		return "Bosque completado"
	if id.begins_with("hechizo_"):
		return HECHIZOS_NOMBRES[int(id.get_slice("_", 1)) - 1]
	if id.begins_with("racha_"):
		return RACHA_NOMBRES[int(id.get_slice("_", 1)) - 1]
	if id.begins_with("secreto_"):
		return SECRETOS_NOMBRES[int(id.get_slice("_", 1)) - 1]
	return id


## Lista completa para el panel: [{id, nombre, categoria, desc, conseguido}].
static func listar(solves: int, desbloqueados: Array, forest_names: Array) -> Array[Dictionary]:
	var salida: Array[Dictionary] = []
	salida.append({"id": APERTURA_ID, "nombre": APERTURA_NOMBRE, "categoria": "Apertura",
		"desc": "Resuelve tu primer ritmo random.", "conseguido": desbloqueados.has(APERTURA_ID)})
	for i in HITOS_UMBRALES.size():
		salida.append({"id": "hito_%d" % (i + 1), "nombre": HITOS_NOMBRES[i], "categoria": "Hito",
			"desc": "Resuelve %d ritmos random en total." % HITOS_UMBRALES[i],
			"conseguido": desbloqueados.has("hito_%d" % (i + 1))})
	for f in forest_names.size():
		salida.append({"id": "bosque_%d" % (f + 1), "nombre": BOSQUES_NOMBRES[f], "categoria": "Ritmo de bosque",
			"desc": "Supera el ritmo random en todos los minijuegos de %s." % forest_names[f],
			"conseguido": desbloqueados.has("bosque_%d" % (f + 1))})
	for i in PERFECTO_UMBRALES.size():
		salida.append({"id": "perfecto_%d" % (i + 1), "nombre": PERFECTO_NOMBRES[i], "categoria": "Tempo Perfecto",
			"desc": "Logra %d ritmos en Tempo Perfecto." % PERFECTO_UMBRALES[i],
			"conseguido": desbloqueados.has("perfecto_%d" % (i + 1))})
	for f in forest_names.size():
		salida.append({"id": "completo_%d" % (f + 1), "nombre": String(forest_names[f]), "categoria": "Bosque completo",
			"desc": "Completa todos los hechizos de %s." % forest_names[f],
			"conseguido": desbloqueados.has("completo_%d" % (f + 1))})
	for i in HECHIZOS_FRACCIONES.size():
		var pct := int(HECHIZOS_FRACCIONES[i] * 100)
		salida.append({"id": "hechizo_%d" % (i + 1), "nombre": HECHIZOS_NOMBRES[i], "categoria": "Hechizos del mundo",
			"desc": "Domina el %d%% de los hechizos fijos del mundo." % pct,
			"conseguido": desbloqueados.has("hechizo_%d" % (i + 1))})
	for i in RACHA_UMBRALES.size():
		salida.append({"id": "racha_%d" % (i + 1), "nombre": RACHA_NOMBRES[i], "categoria": "Racha",
			"desc": "Encadena %d retos resueltos sin fallar." % RACHA_UMBRALES[i],
			"conseguido": desbloqueados.has("racha_%d" % (i + 1))})
	for i in SECRETOS_UMBRALES.size():
		salida.append({"id": "secreto_%d" % (i + 1), "nombre": SECRETOS_NOMBRES[i], "categoria": "Secretos",
			"desc": "Resuelve %d ritmos bonus del Bosque de los Ecos." % SECRETOS_UMBRALES[i],
			"conseguido": desbloqueados.has("secreto_%d" % (i + 1))})
	salida.append({"id": MAESTRA_ID, "nombre": MAESTRA_NOMBRE, "categoria": "Maestra",
		"desc": "Consigue las 6 insignias de bosque-ritmo.", "conseguido": desbloqueados.has(MAESTRA_ID)})
	return salida
