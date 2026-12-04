# Bardo Sonoro — estado del desarrollo

_Última sesión: 2026-12-04_

## Fases completadas y validadas (smokes en PASS=true)

- **Fases 1–5**: mundo procedural, jugador, portales, retos musicales (escala/intervalo/ritmo), minimapa, viaje entre zonas, guardado (`user://partida.cfg`), pantalla de título, NPCs con diálogo, pausa, zona del jefe y victoria.
- **Fase 6 (cerrada hoy)**:
  1. **Audio por síntesis**: `NoteAudioPlayer` genera las notas con armónicos (timbre "lira de bardo"). `prefer_sample_files = false` por defecto; los MP3 de `assets/audio/notes/` quedan como opción.
  2. **Piano ampliable**: `VirtualKeyboard.set_range(low, count)` + teclas `O` (Do#5) y `P` (Re5). `GameMain._on_challenge_started` ajusta el rango automáticamente → la "Escalera de Re mayor" es jugable completa (15 teclas, Do4..Re5).
  3. **Partitura rítmica dibujada**: el reto de ritmo ahora suena solo una vez (`pattern_demo` por hueco), cuenta 4·3·2·1, y el overlay dibuja la partitura: rejilla de pulsos numerados, marcas ◉ por golpe, cursor azul sincronizado al metrónomo, juicio por golpe (verde/amarillo ±ms/rojo ✗) y huecos sin tocar marcados al final. Nuevas señales: `tap_judged(slot, result, ms)` y `pattern_demo(slot)` en `SoundMagicController`.
- **Fase 7A (timbres por zona)**: `NoteAudioPlayer` gana `set_timbre(timbre) -> bool` / `get_timbre()` con 3 perfiles de armónicos+envolvente — `lira` (por defecto, sonido idéntico al anterior), `flauta` (menos armónicos, ataque suave 35 ms, decay corto) y `campana` (armónicos levemente inarmónicos 2.02/3.06/4.21 + decay largo); timbre desconocido → `push_warning` + `false` conservando el anterior. `ZoneData` exporta `timbre` y las zonas lo fijan: valle=lira, bosque=flauta, ruinas=campana. `GameMain._load_zone` aplica `audio.set_timbre(zone.timbre)` al NoteAudioPlayer ya existente. Test nuevo `tests/phase7a_smoke.tscn` → PASS=true.
- **Fix contraste del piano virtual** (reportado a mano al jugar): `VirtualKeyboard` ahora pinta cada tecla con `StyleBoxFlat` explícito — naturales crema con texto oscuro, sostenidas negras con texto claro, bordes de 2 px visibles en todas; hover y flash dorados (`KEY_FLASH`) mediante tween del `bg_color` (ya no se usa `modulate`). Verificado con `tests/keyboard_shot.*` (render nativo a `user://keyboard_shot.png`): todas las etiquetas legibles.

## Pruebas

```
Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
... res://tests/map_smoke.tscn      -> PASS=true
... res://tests/travel_smoke.tscn   -> PASS=true
... res://tests/phase4_smoke.tscn   -> PASS=true (score 14.0/14, demo_ok, judged_ok, keyboard_ok)
... res://tests/phase5_smoke.tscn   -> PASS=true
... res://tests/phase7a_smoke.tscn  -> PASS=true (lira/flauta/campana validos, invalido rechazado, zonas + GameMain con su timbre)
```

Nota: `phase5_smoke` borra el guardado al terminar, así que el juego arranca limpio.
Aviso benigno conocido: "3 ObjectDB instances were leaked at exit".

## Sesión 2026-11-29 (revisión, versionado y exportación — orquestado desde Hermes)

- Re-ejecutados los 4 smokes: todos PASS (map, travel, phase4 14/14, phase5). Import limpio.
- Verificación visual de la pantalla de título: se añadieron `tests/screenshot.*` (el propio Godot exporta su render a `user://title_shot.png`) y `tests/layout_check.*` (mide posiciones de la UI). Resultado: título y botones **perfectamente centrados** (centro 639 vs 640); ningún elemento excede el viewport. No hay bug de layout.
- **Git**: `git init` + `.gitignore` (excluye `.godot/`, `export_web/`, `export_windows/`). Primer commit con todo el trabajo.
- **Exportación**: `export_presets.cfg` nuevo con presets "Web" (`thread_support=false`) y "Windows Desktop" (exe con pck embebido, x86_64).
  - Web → `export_web/index.html` (+`index.wasm`, `index.pck` ~823 KB): listo para servir estático (requiere servidor HTTP; `file://` no funciona).
  - Windows → `export_windows/BardoSonoro.exe` (~110 MB): verificado que arranca y se mantiene vivo (OpenGL 3.3 NVIDIA).

## Pendiente / ideas para la próxima sesión

- Probar en vivo la nueva dinámica de ritmo (aún no jugada a mano en escritorio).
- Ajustar el equilibrio de dificultad: tolerancias, precisión requerida y BPM por zona.
- Publicar el build web (p. ej. Netlify) para usarlo en clase.
- Fase 7 candidata: **7A (timbres por zona) ya está hecha**; faltan 7B y más: repertorio de bardos coleccionable, y quizá un mini-editor de patrones para los retos.
- Art/polish: animaciones simples del bardo, partículas en los portales al resolver; contraste del texto de ayuda y tipografía del título con más carácter.
- Rastrear el aviso "3 ObjectDB instances leaked at exit" (algún overlay no liberado en tests).

## UX del reto de ritmo (reintento + conteo visible)

- **Bug raíz del conteo invisible:** `MetronomeClock.start()` fijaba el beat 0 en "ahora", así que los 4 pulsos de conteo caían en el pasado y los disparaba la resincronización de seguridad (probing con `tests/clock_probe`: `count_in_done at 0.00s`, 0 ticks). Fix: `run_start_usec += count_in_beats * beat` → conteo real en -2.50/-1.87/-1.24/-0.62 s y beat 0 un pulso después del "1".
- **Conteo en pantalla:** `SpellCastOverlay._draw` pinta "CONTEO · prepara ESPACIO" + número dorado 96 px centrado durante `COUNT_IN` (`_count_text` 4·3·2·1 desde `beat_tick(is_count_in)`).
- **Bug de capas:** el fondo oscuro era un `ColorRect` hijo → Godot lo pintaba DESPUÉS del `_draw` del padre y apagaba conteo/cursor/partitura. Fix: se dibuja como primer `draw_rect` de `_draw`; en su lugar un `Control` invisible bloquea clicks.
- **Reintento sin salir al bosque:** `_on_challenge_failed` de GameMain ya no cierra el reto a los 1.2 s. El overlay muestra panel "¿Quieres intentarlo otra vez?" con **↻ Reintentar** (`restart_pressed` → `_restart_current`, rehace demo+conteo) y **Salir del reto** (`next_pressed` → huir al mapa). La partitura queda visible con los fallos marcados.
- **Texto de instrucción:** `_hint` con autowrap (720 px) y columna de info limitada a 900 px para no solapar "Progreso".
- Test nuevo: `tests/rhythm_flow.tscn` (capturas `rhythm_count_shot.png` / `rhythm_fail_shot.png`; verifica fase CONTEO, panel post-fallo y reintento → PREVIEW). `tests/clock_probe.tscn` vigila el timing del pre-conteo.

## Partitura fiel: patron escrito = esquema de puntos (fix 29/11)

- **Queja del usuario:** los puntos grandes para golpear SPACE no coincidían con las figuras escritas en la explicación. Causa: `_pattern_text` etiquetaba cada golpe con `fmod(beat,1)` → el primer ♪ de un par de corcheas cae en pulso entero y se escribía ♩. "Corcheas alegres" (reales ♩ ♫ ♫ ♩) mostraba "♩ ♩ ♫ ♩ ♫ ♩".
- **Fix:** `_pattern_text` recorre la rejilla de corcheas por compás y agrupa: ♫ par, ♩ negra, ♪ corchea suelta, · silencio. Verificado pixel a pixel (12 marcas en las mitades exactas, desvío ≤1 px).
- **Haz de corcheas:** dos marcas separadas 0.5 pulso dentro del mismo compás se unen con una barra azul clara (mid_y−26), como en una partitura real; guarda `floori(beat/bar_len)` evita fusionar compases vecinos (duelo 3.5→4.0).
- **Datos corregidos:** `ritmo_marchinga` era [0,1,1.5,2,2.5,3] (♩ ♫ ♫ ♩) pero su propia explicación decía "firmes los dos primeros tiempos" → ahora [0,1,2,2.5,3] = ♩ ♩ ♫ ♩ (10 golpes). Hint de duelo decía "8 golpes" con 7 reales → "7 golpes (♫ ♫ ♩ ♫)". Hint de corcheas reescrito con la notación correcta.
- **Guardia anti-regresión:** fase4_smoke comprueba el texto `_pattern_text` de los 3 retos de ritmo (SMOKE patterns 3/3).

## Sonido limpio y ESC desde el reto (fix 29/11)

- **Distorsión del piano, dos causas medidas** (mirror del DSP en Python):
  1. **Corte brusco al final de la nota**: la voz se eliminaba con env aún alto (campana: salto de 0.111 en un sample = "tick" audible en cada nota). Ahora hay un ramp de apagado de 120 ms (salto 0.013, 8x menor).
  2. **Recorte duro (clampf) en acordes**: Do-Mi-Sol+Do5 suma peak 1.318 y 278 samples >1.0 aplastados. Ahora saturación suave tanh.
  3. La tabla seno truncada resultó NO ser causa (rugosidad 0.01654 vs 0.016535 del seno exacto); igual se cambió a interpolación lineal.
- **ESC durante un reto** lo interrumpe y devuelve al bosque (mismo camino que "Salir del reto", sin penalizar; el portal queda disponible). ESC en el mapa sigue abriendo pausa/guardado. Test: RHYTHMESC PASS=1.

## Glifo ♩ en portales y mezcla sin saturación (fix 29/11, ronda 2)

- **Portales:** el glifo central (círculo relleno + barrita + puntito) se redibujó como figura rítmica NEGRA real: cabeza elíptica inclinada (polígono) + plica unida a su borde derecho. Sin círculos sueltos. Captura `portal_shot.png` verificada en los 3 estados (normal/jefe/despierto).
- **Saturación residual eliminada por diseño:** (1) cada voz normaliza su body por 1/(1+Σarmónicos) (nota sola peak 0.47→0.32), (2) la mezcla se divide por el nº de voces activas (headroom de polifonía), (3) limitador suave solo sobre 0.85 — con acordes de 4 notas y campanas superpuestas el mirror midió peak ≤0.32 y CERO muestras tocando el limitador: señal 100% lineal.
- Trampa Godot: `tanhf()` no existe en GDScript 4.7 (usar `tanh`).

## Audio: WAV horneados + clicks limpios + guardados blindados (fix 29/11, ronda 3)

- **Nueva fuente de sonido (alternativa implementada):** las 15 notas Do4..Re5 x 3 timbres se hornean OFFLINE a `assets/audio/notes/<timbre>/<Nota>.wav` (45 archivos, script `bake_notes.py` con la misma logica del sintetizador pero seno exacto, fade de 120 ms al final y pico normalizado a 0.50). Verificacion numerica: rugosidad menor que un seno puro de referencia (0 aliasing), ultima muestra ~0 (sin click), pico global 0.5000. `NoteAudioPlayer` ahora prioriza estos WAV (`prefer_sample_files=true`, volumen base -4 dB); el sintetizador queda solo como respaldo para notas fuera de rango.
- **Clicks de metrónomo y tap rediseñados:** el click moria a amplitud 0.10 (micro-pop en cada pulso); ahora tiene ataque de 1.2 ms y fade final de 4 ms + 2do armonico senoidal (sin aliasing). El tap usa ruido paso-bajo en vez de ruido blanco crudo.
- **Medicion en vivo:** el flujo ritmico completo emito 872,143 frames con **0 dropped** — el AudioStreamGenerator no perdio frames; la ruta de archivos elimina por completo la sintesis en tiempo real del gameplay.
- **Cache de partida (causa de "juegos resueltos" fantasma):** los smokes headless autoguardaban al viajar de zona y contaminaban `partida.cfg` (quedo `zona=1, resueltos=[1,2,3,4,6,8]`). Guardado eliminado; `SaveSystem.enabled` en false durante todos los tests (phase5 lo reactiva porque prueba el guardado y se auto-borra). Test nuevo `audio_probe`: 45/45 WAV localizados + respaldo a sintetizador.

## Timbre por reto: Arpegio de arpa (fix 29/11, ronda 4)

- Queja: en "Arpegio de arpa (Escala)" se oia un armnico extra en cada nota. Causa: el reto suena en el timbre de zona (lira: notas horneadas de 2 s con armnicos 0.34/0.14) pero el arpegio toca una nota cada 0.71 s — cada nota seguia sonando bajo la siguiente, y el 2do armnico de Do4 es literalmente Do5 (la nota buscada).
- Solucion: `SpellChallengeData.timbre` (override por reto) + perfil "arpa" (cola de ~1.1 s, armnicos suaves 0.18/0.08; a 0.71 s la cola previa queda ~0.10). El reto lo declara en su .tres y `GameMain._close_challenge()` restituye el instrumento de la zona al salir.

## Notas fantasma al ESC durante la previsualizacion (fix 29/11, ronda 5)

- Queja afinada: el audio raro aparecia al pulsar ESC MIENTRAS suena la escala/intervalo. Causa real: `play_progression` programaba cada nota futura con `create_timer(...).timeout.connect(...)` sin referencia; `stop_challenge -> stop_all()` cortaba lo sonando pero NO los timers pendientes, asi que las notas restantes de la secuencia seguian sonando ya en el mapa (y se apilaban entre reintentos) — eso era el "armonico extra".
- Fix: cada progresion lleva una "generacion"; `stop_all()` la incrementa y la nota pendiente se auto-descarta al disparar su timer. Godot 4.7 NO tiene `invalidate()` en SceneTreeTimer (intentarlo da SCRIPT ERROR). Test `audio_probe` ahora comprueba ambos casos: progresion completa = 4 notas; tras corte a mitad = solo las ya iniciadas (2/4), nunca las pendientes.

## Ritmo sin notas + timbres limpios en todos los bosques (fix 29/11, ronda 6)

- Regla nueva del diseno: los retos de RITMO usan exclusivamente percusion (tap + clicks del metrologo). Antes `register_tap()` sonaba la nota raiz con el timbre de zona en cada ESPACIO y la previsualizacion anadía la nota raiz bajo cada tap — en Bosque (flauta) y sobre todo Ruinas (campana, parciales inarmonicos 2.02/3.06/4.21) eso era el "armonico extra" que reaparecia.
- Retos de oido en Ruinas (Escalera de Re mayor, Sube y baja) declaran `timbre = "arpa"`: la campana horneada dura 2.6 s con decaimiento 0.5 (cola ~70% a 0.75 s) y batido inarmonico, imposible para entrenar el oido. Valle y Bosque conservan lira/flauta (flauta es casi pura: armonico 0.07).
- Evidencia headless: flujo ritmico completo (preview, fallo, reintento, ESC) con `rhythm_notes_played=0`.

## Panel de resultado al terminar un minijuego (fix 29/11, ronda 9)

- Al GANAR, el reto ya no se cierra solo a los 1.3 s: el overlay muestra un panel dorado con el resultado — en ritmo: `Precisión: N% (se exigía M%) · perfectos/justos/fallados`; en oído: `Secuencia completa: N/M notas · fallos` — y botones **↻ Repetir reto** / **Volver al bosque** (o ESC). El botón derecho dispara `_close_challenge()`, donde ahora se evalúa la pantalla de victoria.
- `SoundMagicController.last_result` publica el desglose ({success, rhythm, total, perfect, ok, misses, accuracy_pct, required_pct, notes_ok, errors}) para la UI.
- Evidencia: `RHYTHMSOLVED PASS=*** (12 perfectos, panel visible, salida solo por botón) y `SMOKE result_panel=true` + victoria tras "Volver al bosque" en phase4. Caché físico borrado y sello de build subido a 13: partida vacía garantizada.

## Ambiente apagado (fix 29/11, ronda 8)

- El bucle de ambiente de `AmbientPlayer` (drone grave + viento, 6 s en loop) se percibía como un zumbido constante. `AMBIENT_ENABLED = false` deja el fondo del juego vacío: `play_zone()` corta el reproductor y no genera el loop. Para devolver ambiente: volver el flag a true o rediseñar el loop sin drone. Evidencia smoke: `ambient_playing=false`.

## Guardado con sello de build (fix 29/11, ronda 7)

- El cache seguia mostrando "bosques resueltos" pero ya NO era contaminacion de tests: eran victorias REALES de playtests de builds anteriores (todos los exe comparten `user://partida.cfg`). Fix: `SaveSystem.SAVE_BUILD` (entero) escrito en cada guardado; al cargar, un guardado con otro sello se descarta y se borra. `has_save()` tambien es ahora consciente del sello (el "Continuar" del titulo no se ofrece con guardado ajeno). **Convencion de release: subir SAVE_BUILD (12, 13, ...) con cada build de revision que se entregue**, y phase5_smoke reproduce el caso fantasma (guardado viejo sin sello -> invisible + borrado).

## Rank de precision y Puerta Oculta del Tempo (fix 29/11, ronda 10)

- Cada golpe ritmico mide su desvio real en ms; el resultado publica `±X ms · Rango` con cuatro niveles: **Tempo Perfecto ✦ <=20 ms · Excelente <=40 · Notable <=70 · Aprobado** (criterio: desviacion MAXIMA por golpe, no % de aciertos).
- **Puerta Oculta del Tempo** en el Bosque Susurrante (casilla `4`, portal dorado con glifo de redonda): invisible e inactiva hasta resolver corcheas (id 3), marcha (id 6) y duelo (id 8) con desviacion maxima de **±50 ms** por golpe (`PERFECTO_MS`, pedido por el jugador: ±20 resultaba demasiado duro). Al cumplirse se revela con animacion y aviso dorado en HUD y overlay. Lleva al reto secreto **"El Metronomo Eterno"** (id 9: 8 semicorcheas a 120 BPM, exigencia 85 %), que no cuenta para la meta de hechizos.
- Las mejores marcas por reto se guardan en `partida.cfg` como JSON (`rango_stats`): la puerta queda abierta entre partidas. `SAVE_BUILD = 14` invalida guardados antiguos.
- Boton **"Volver al bosque"** en la victoria de TODOS los minijuegos; barra de resultado ensanchada a 760 px con autowrap (la linea ±ms/Rango ya no se corta).
- Evidencia smoke: `phase4 PASS=true` (duelo ±23 ms "Excelente", puerta `locked->open`, victoria por boton), `PHASE5 PASS=true` (rango sobrevive al guardado), `map PASS=true` (salida por boton), GUI `rhythm_flow PASS=true`.
- Versionado: el repo ahora tiene remoto publico `https://github.com/andresmusic1/bardo-sonoro` (commits y push desde aqui; `export_windows/` y `.godot/` fuera del versionado).

## Protagonista con la imagen del jugador + pipeline de sprites (30/11–01/12, ronda 11, CERRADA)

**Estado: INTEGRADO, exportado y lanzado.** `SAVE_BUILD = 17`. Tamano actual: **a mitad** (pedido 01/12) — lienzo logico **24x54**, NEAREST x2 -> **48x108 px** en pantalla (antes 48x108 logico -> 96x216). Ajustes acoplados: colision `CircleShape2D` r=13 -> **7**, sombra `draw_circle` (2,11) r=11 -> (2,6) r=6, `_sprite.offset` (0,-6) -> **(0,-3)**. Evidencia: `TEX_SIZE=(48.0,108.0) OFFSET=(0.0,-3.0)`, bbox rojo en pantalla 78x40 px (antes 212x80); cuello amarillo **84 px/frame** en filas logicas 22-26, cols 12-17. Regenerar (modo fidelidad, el actual): `python tools/prep_sprite.py "<ref>" assets/sprites bardo --w 132 --h 216 --scale 1 --colors 80 --protected "r>170,g>125,b<130,r-g<=85,g-b>=50" --protected-color "243,202,66" --keep-below 400 --min-part 3 --variants "glow,walk" --soft-alpha` (emite ademas `*_soft.png`; los 3 que carga el juego son `bardo_idle/glow/walk.png`). Modo pixel-art puro si se quiere el look retro: `--w 24 --h 54 --scale 2 --colors 16`.

**Leccion (pedido explicito del jugador 01/12):** reducir a 24x54 logico + 16 colores dejaba el personaje **mas pixelado que la referencia** y no se parecia al original. Cuando el objetivo es conservar el aspecto de la ilustracion: **lienzo = tamano real en pantalla (132x216), `--scale 1`, 48-80 colores y `--soft-alpha`**, y en Godot `texture_filter = TEXTURE_FILTER_LINEAR` (NEAREST con borde suave lo vuelve a pixelar). Evidencia de la version actual: degradados suaves en pelo y piel, ojos/sonrisa/mechones legibles, borde sin halo, pies y sombra correctos; bbox rojo en pantalla 210x82 px. Comparaciones guardadas: `assets/sprites/_compara_caras.png` y `_compara_tamano.png`. **Regla para cambiar el tamano sin perder nitidez: dejar `--scale 2` fijo y dividir/multiplicar `--w` y `--h` a la par** (cambiar `scale` da pixel art de medio pixel).

- **Pipeline genérico (el que usaremos para los demás elementos): `tools/prep_sprite.py`.** CLI: `python tools/prep_sprite.py <ref.png> <out_dir> <nombre_base> --w <ancho> --h <alto> --scale <x> --colors <n> --protected "<regla RGB>" --protected-color "r,g,b" --keep-below <fila> --keep-above <fila> --min-part <px> --variants "glow,walk" --no-halo --coverage <0..1> --dilate <px>`. El `--h` fija la **altura objetivo en píxeles lógicos**, que es lo que conserva la escala en pantalla al sustituir cualquier elemento (no se debe cambiar sin revisar `CELL := 48` y las colisiones). Los elementos **estáticos** (puertas, glifos de nota, vegetación) se generan **sin `--variants`**: un solo frame.
- Comando que reprodujo al protagonista: `python tools/prep_sprite.py "<referencia>" assets/sprites bardo --w 48 --h 108 --scale 2 --colors 16 --protected "r>170,g>125,b<130,r-g<=85,g-b>=50" --protected-color "243,202,66" --keep-below 400 --variants "glow,walk"` y luego renombrar `bardo.png` -> `bardo_idle.png` (los nombres que carga `player.gd` son `bardo_idle.png`, `bardo_glow.png`, `bardo_walk.png`).
- **Cuello amarillo, correcto ahora:** el color protegido forma DOS grupos en la referencia (mechones de pelo en filas 284–293 y el decoltado en 442–478). `--keep-below 400` conserva el decoltado y descarta el pelo. Resultado: **164 px amarillos en filas lógicas 45–51, columnas 24–32**, en los tres frames (antes caía en filas 28–31 = cabeza, y el pelo salía dorado). Umbral de cobertura **>= 0.06** con dilatación de 1 px (un detalle de 2–3 px de referencia cubre ~1/7 de la celda).
- **Dos bugs silenciosos corregidos** (documentados en la skill `godot-games-windows`): (1) la máscara medida en la referencia completa está en coordenadas de la **imagen completa** y había que restar el origen del recorte del sujeto antes de escalar (`subject_origin()`), si no todos los píxeles caían fuera del lienzo -> 0 píxeles sin error; (2) la dilatación 3x3 hecha con OR de 8 slices de un pad `(H+2,W+2)` **ya queda en tamaño lógico**: recortarla `[1:-1,1:-1]` la dejaba `(106,46)` y volvía a 0 píxeles.
- **Integración Godot:** `scripts/player/player.gd` -> `shared_frames()` estático/cacheado carga los 3 PNG con `TEXTURE_FILTER_NEAREST`, construye `idle` (idle + glow, 1.8 fps) y `walk` (2 frames, 5.0 fps) y **cae al bardo ASCII de `SpriteFactory` si falta algún PNG**. Colisión (`CircleShape2D` r=13) y `CELL` intactos; `offset` ajustado de `(0,-14)` a **`(0,-6)`** con la silueta nueva.
- **Evidencia in-game:** `tests/player_shot.tscn` (nuevo) -> log `ANIMS=["idle","walk"] IDLE_FRAMES=2 WALK_FRAMES=2 TEX_SIZE=(96.0,216.0) FILTER=1 OFFSET=(0,-6)` y `assets/sprites/_shot_player.png` / `_shot_zoom.png` / `_shot_pies.png`. Verificación visual sobre la captura: pelo rojo (no dorado), ribete amarillo solo en el decoltado, bermuda marrón sin amarillo, pies apoyados con sombra bajo ellos, sprite nítido y proporcionado a las celdas.
- **NPCs:** `scripts/world/npc.gd` **conserva el bardo ASCII** por ahora. Es el siguiente candidato del pipeline (con `data.robe_color` como color protegido por NPC).
- **Pendientes para la próxima ronda:** redibujar con `prep_sprite.py` (a) el bardo/narrador del bosque, (b) los glifos de nota que abren los minijuegos (hoy se dibujan proceduralmente en `ChallengePortal`), (c) las puertas (incluida la Puerta Oculta del Tempo dorada), (d) vegetación/elementos estáticos del bosque. Todos de un solo frame, anclados a `CELL := 48`.


## Atajos del piano (recuerdo)

Blancas: A S D F G H J K L · Negras: W E T Y · Extras: O = Do#5, P = Re5 · Ritmo: ESPACIO.

## Música de fondo + telón del título (1/12, ronda 12 — CERRADA)

- **`MusicPlayer` (autoload nuevo, `scripts/audio/music_player.gd`):** `soundtrack.mp3` (199.8 s) en bucle perfecto, base **-12 dB**, fundido de entrada 3.0 s / salida 0.5 s. Ducking a **-24 dB** durante retos de notes/ritmo (`set_duck`), cableado en `GameMain._on_challenge_started` / `_close_challenge`. Suena desde el título (`play_music()` en `TitleScreen._ready`) y en el juego. Botón **"Música: ON/OFF"** en el menú de pausa.
- **Trampa de Godot 4.7.2:** `AudioStreamMP3.loop_begin/loop_end` son **read-only** en runtime; asignarlos corta el script y deja `stream=null` dentro del juego. Basta `stream.loop = true` (bucle completo por defecto). También: `TextureRect.STRETCH_KEEP_ASPECT_COVERAGE` no existe en este build → usar su valor numérico (`stretch_mode = 6`).
- **Telón del título:** `assets/cards/bosque_1.png` (EXPAND_IGNORE_SIZE + stretch 6) + velo `Color(0.02,0.02,0.05,0.52)` para leer el texto dorado.
- **Guardado:** `SAVE_BUILD = **18**` (descarta playtests de builds anteriores); flag `musica_on` viaja en `partida.cfg` (`save_game(zona, ids, stats, music_on)`; `load_game()` lo devuelve; `GameMain._ready` lo aplica).
- **Assets incorporados al repo:** `assets/cards/` (bosque_1..4, medallon_ritmos, medallon_escala, puerta), `assets/refs/` (sabio_guia, prota_2..5 — **excluidos del export**: `exclude_files="assets/refs"` en ambos presets), `assets/audio/soundtrack.mp3`.
- **Test nuevo `tests/music_smoke.tscn`:** stream (carga, duración 190–210 s, bucle), fade→-12, duck→-24, reintegro, integración con game_main (hooks sin crash), telón, toggle, flag del guardado. En headless (`DisplayServer.get_name()=="headless"`) las mediciones de volumen se saltan (DummyAudioServer no reproduce); se revisan estructura y flags. `MUSIC_SMOKE PASS=***
- Suite completa tras el fix: music/music_smoke, map, phase4 (patterns 3/3), phase5, phase7a, travel, rhythm_flow, audio_probe, clock_probe, layout_check — **todos PASS=true**.
- Exportado **`export_windows/BardoSonoro18.exe`** (133 MB, pck embebido).

### Portada + cartas de zona (1/12, mismo día)

- **`assets/cards/portada.png`** (1536×1024, Árbol Maestro con clave de sol y arco de piedra, centro despejado sin texto) = telón del título; velo bajado a 0.42. `bosque_1.png` pasa a ser la **carta de la zona 1**.
- **Fondo de zona = imagen del bosque:** `ZoneData.card` se dibuja como `Sprite2D` "Fondo" a pantalla completa (cover, sin distorsión) en `WorldMap.load_zone`; los tiles de suelo se eliminaron — solo los muros quedan como tiles+colisión, y portales/NPCs se ven sobre la ilustración. Zona 1→bosque_1, zona 2→bosque_2, zona 3→bosque_3 (bosque_4 queda para el Árbol Maestro en R16/R17). La "carta de presentación" con fundido se retiró por pedido del usuario.
- Smoke ampliado: `music_smoke` verifica portada en el título y suelo `Fondo` con bosque_1 en zona 1 → `MUSIC_SMOKE PASS=*** map, travel, phase4, phase5, phase7a siguen PASS. Trampa: `get_viewport()` devuelve la Window y no tiene `get_viewport_size()`; el tamaño se toma de `ProjectSettings` (1280×720).

## Protas seleccionables (1/12, ronda 13 — en cierre)

- **5 músicos eligibles en la pantalla de título** ("Elige tu músico"): Bardo pelirrojo (procedural, el original), Chico (prota_2), Niña (prota_3), Chica (prota_4), Criatura BROAY (prota_5). Filas de botones 130×170 con el retrato `prota_N_idle.png`; el elegido se marca con borde dorado. "Nueva partida" arranca con el prota elegido.
- **Sprites generados con `tools/prep_sprite.py`**: altura fija 216 px, anchos 83/112/93/153 (`--scale 1 --colors 64 --no-halo --soft-alpha --variants glow,walk --min-part 3`); `prota_N.png` renombrado a `prota_N_idle.png` (`shared_frames` busca `idle/glow/walk`). **Pendiente:** halo blanco en prota_3 (fuerte) y prota_5 (leve) — `--no-halo` no lo eliminó; prota_2 y prota_4 limpios (verificado por visión).
- **`Player`**: `PROTAS` (id+nombre), `_cache` de `SpriteFrames` por prota, `shared_frames(prota)` con **fallback al bardo procedural** si falta un PNG (el juego nunca queda sin sprite), `set_prota()` cambia el sprite en caliente.
- **Persistencia:** `SAVE_BUILD = **19**` (descarta guardados de 18); campo `prota` viaja en `partida.cfg`; `GameMain._ready` aplica `pending.get("prota", SaveSystem.selected_prota)` y `player.set_prota`.
- **Test nuevo `tests/protas_smoke.tscn`** → `PROTAS_SMOKE PASS=*** 5 protas, sprites en disco, sello 19, picker con 5 retratos (bardo inicial, elección persiste), juego arranca con prota_3 y su sprite, guardado round-trip prota_5, fallback procedural.
- **Trampas:** `find_children` no encuentra contenedores anónimos → se bautizaron `Center`, `Caja`, `ProtaPicker` en el título; `find_node` no está disponible sobre `Control` tipado → el smoke usa `get_node("Center/Caja/ProtaPicker/ProtaRow")`. Runner de suite: grep `PASS=\*\*\* FAIL` nunca casa `PASS=5`; usar `grep -E "PASS|FAIL"`.
- **Selector refinado (pedido del usuario, misma noche):** botones **sin etiquetas de texto**, iconos = tarjetas `assets/sprites/<id>_card.png` (lienzo uniforme 110×150, figura escalada a proporción dentro de 104×142, apoyada en la base, centro de los pies en línea), los 5 recuadros 130×170 idénticos. Verificado por visión: encaje y línea de pies correctos. **Halo blanco**: limpieza de flecos de 12 pasadas aplicada a `idle/glow/walk` de prota_2..5 Y a las tarjetas — prota_5 baja de halo fuerte a leve, prota_3 leve, prota_2/4/bardo limpios (erosión menor en pelos/puntas de piel). Cheques nuevos en `protas_smoke`: icono `_card.png`, `text==""`, `custom_minimum_size` igual en los 5.

## Ilustraciones de minijuegos, puerta y Sabio (1/12, rondas 13c/14 — CERRADAS)

- **Imagen de los minijuegos (R13c corregida en R15):** el usuario aclaró que las ilustraciones **no van dentro del minijuego** sino que **reemplazan la imagen de ingreso**. El `TextureRect` de 260×260 en el HUD se **retiró** y el pentagrama volvió a `Rect2(120, size.y*0.52, size.x-240, 130)`. Ahora `ChallengePortal` muestra `Sprite2D` "PortalArt" con `minijuego_ritmos.png` si el reto es RHYTHM y `minijuego_escala.png` en el resto (1254×1254, copiadas de la carpeta MAES; son los mismos bytes que los medallones), escalado a **96 px de alto** (0.0766) y centrado en la celda del portal; el anillo de estado pasa a radio 48 (boss duplica a 38) rodeando la imagen, con la semántica intacta: ritmo=morado, notas=azul, despierto=verde, puerta del Tempo=dorado. Un solo portal sirve para los 4 bosques. Cheques: `map_smoke` (portal del Valle → escala.png, dentro de su `PASS=*** y `rhythm_flow` (`ART portal ritmo: ok=true`).
- **Puertas (R14):** `WorldMap._add_gate` ya no dibuja el rombo dorado (Polygon2D) — usa `assets/cards/puerta.png` como `Sprite2D` "PuertaArt" escalado a **120 px de alto** (0.0957), coherente con bardo 108 y tarjeta 150. Area2D y colisión intactos.
- **NPC de información (R14):** `BardNpc` abandona el bardo ASCII de `SpriteFactory` y usa `assets/npcs/sabio_guia.png` (1024×1536) escalado a **108 px** (0.0703), con la misma animación de respiración. La imagen original sigue excluida del export en `assets/refs/`; la de juego vive en `assets/npcs/` (sí exportada).
- **Diálogos del Sabio por bosque** (del `Historia del juego.docx`, líneas 54–61 y 92 del extracto, fragmentos de la historia fragmentada): Maestra Lira (Bosque 1) recibe *"Cuando llegó el Silencio Gris, el corazón del ritmo dejó de latir."*; Susurra (Bosque 2) *"Las melodías empezaron a olvidarse y los pájaros dejaron de cantar."*; Tamborino (Bosque 3) *"Las escalas se rompieron y las notas ya no encontraban su camino."*. La pista de la zona secreta — *"Dicen que los ritmos más precisos despiertan senderos invisibles..."* — va en Lira y Tamborino. Queda pendiente el fragmento del Bosque 4 (*"El hechicero selló la Gran Melodía en el Árbol Maestro."*) para R16. "puerta dorada" se renombró "puerta musical" en los diálogos.
- **Sello:** `SAVE_BUILD = **20**` (descarta playtests de 19); `protas_smoke` actualizado a 20. Cheques nuevos en `phase5_smoke`: NPC con `SabioArt`→`sabio_guia.png` y Gate con `PuertaArt`→`puerta.png`.
- Suite tras los cambios: `--import` limpio y **protas (PASS=*** music, map (portal_art_escala en PASS), travel, phase4 (patterns 3/3), phase5, phase7a, rhythm_flow (`ART portal ritmo ok=true`, RHYTHMESC/SOLVED PASS) — **todos PASS**.
- **HUD del reto, botones (R15b, por pedido del usuario):** el boton "Huir" se renombró **"Atrás"** y se **quitó el boton "TAP (Space)"** de la barra de botones. La señal `tap_pressed` y el registro de golpes con **ESPACIO** siguen intactos (solo desaparece el boton). Suite verde tras el cambio.
- **Sello R15b:** `SAVE_BUILD = **22**` con export **`export_windows/BardoSonoro22.exe`** (`protas_smoke` chequea 22).
- **Camara fija por zona (R16):** el usuario reportó que "se mueve todo el fondo, la imagen y todos los objetos" al caminar. Causa: las zonas miden 1008 px de alto y la cámara seguía al jugador, arrastrando mundo e ilustración. Fix: `GameCamera` hace zoom mínimo para que la zona quepa en pantalla y se **ancla al centro de la zona sin seguir al jugador** (solo el bardo camina); la ilustración se **centra sobre la zona** (antes estaba anclada en la esquina del mundo y "flotaba" fuera de la cuadrícula). `map_smoke` chequea `cam_fixed` y `bg_centered` dentro de `SMOKE PASS`. Suite verde: protas 5 (sello 23), music, map, travel, phase4 (victory+hidden), phase5, phase7a, rhythm_flow.
- **Diálogos verbatim (R16b):** los cuadros de diálogo de los guardianes quedaron EXACTAMENTE como dictó el usuario, una sola línea por bosque: Lira (Valle/Bosque 1) "Cuando llegó el Silencio Gris, el corazón del ritmo dejó de latir."; Susurra (Bosque 2) "Las melodías empezaron a olvidarse y los pájaros dejaron de cantar."; Tamborino (Ruinas/Bosque 3) "Las escalas se rompieron y las notas ya no encontraban su camino." Se retiraron las frases de bienvenida y pistas. La línea del Bosque 4 "El hechicero selló la Gran Melodía en el Árbol Maestro." queda reservada para su NPC en R17. `phase5_smoke` chequea las tres líneas verbatim.
- **Minijuego melódico propio del Bosque Susurrante (R17):** el portal melódico del Bosque era el reto id 2 (`intervalo_5ta_justa`) **compartido con el Valle** — por eso ambos minijuegos eran idénticos. Se creó `resources/challenges/arpegio_do_sol.tres` "Arpegio del Bosque" (type 0, Do4 Mi4 Sol4 Do4 Sol4 Mi4 Do4, bpm 90) como **id 10**, registrado en `game_main.tscn` (10 retos), y `bosque_susurrante.tres` quedó `challenge_ids [8, 10, 6, 9]` (portal "2" del grid = arpegio propio; el Valle conserva id 2 intacto). `phase5_smoke` chequea ids, notas verbatim y registry de 10.
- **Hint de corcheas en 2 renglones (R18):** el banner del reto de corcheas quedó verbatim en dos líneas: "Cuatro pulsos ♩ ♫ ♫ ♩: corcheas en los tiempos 2 y 3." / "Escucha el ritmo y despúes del conteo toca con barra espaciadora 2 veces el ritmo." (`\n` en el hint de `ritmo_corcheas.tres`; el label `_hint` del overlay respeta el salto). `phase5_smoke` lo chequea renglón por renglón.
- **Entrada anticipada + conteo sincronizado (R19):** el phase INPUT del reto rítmico ahora abre en el **último pulso del conteo** (run_time aún negativo), así el jugador puede golpear ESPACIO "para entrar anticipado" (el golpe se juzga contra el primer pulso objetivo: "Adelantado" si cae en la ventana ±220 ms, "golpe libre" si llega tarde de más). El colchón `+0.4 s` del cierre de la demo fue eliminado: el primer click del conteo cae sobre la rejilla de pulsos del ejemplo (a un pulso exacto del último tap de la demo, medido en phase4: 571 ms = pulso de 84 bpm). `phase4_smoke` chequea `antipan`, `early_free` y `sync_ok` dentro de `SMOKE PASS`.
- **Requisitos para pasar los ejercicios rítmicos (R20):** un reto rítmico se supera **tocando TODOS los sonidos** del patrón (2 compases) **con precisión de ±100 ms golpe a golpe** (`const RHYTHM_MAX_MS := 100.0` en `sound_magic_controller.gd`); el criterio antiguo de "precisión ≥ 70 %" fue reemplazado. Si falta un golpe, el panel dice "Te faltaron N golpes de M: hay que tocar todos los sonidos."; si un golpe pasa de ±100 ms, "Precision de ±X ms: se exige ±100 ms golpe a golpe." El reto NO se cierra: el panel ofrece **"↻ Reintentar"** (rehace demo + conteo desde cero) y **"Salir del reto"**. Las ventanas de juicio se ajustaron a la regla: `tolerance_ms = 50.0` (perfecto) y `acceptable_ms = 100.0` (ventana aceptada) en los 4 retos rítmicos. El panel de resultado muestra "Golpes X/14 · exigido ±100 ms · perfectos · justos · fallados · ±ms · Rango". `phase4_smoke` (sección 2c) prueba el flujo de jugador: tocar solo el primer golpe de la Marcha → `challenge_failed` con "faltaron", panel con Reintentar, `restart_pressed` reinicia el reto (phase PREVIEW, portal sin resolver), `next_pressed` sale sin resolver. Suite verde: `fail_gate=true retry_panel=true retry=true leave=true`, duelo final "Golpes 14/14 · exigido ±100 ms · ±14 ms · Tempo Perfecto ✦", victory=true (9/9).
- **Sello R20:** `SAVE_BUILD = **28**` (`protas_smoke` chequea 28).
- **Puerta de salida de Ruinas del Sol sobre la puerta de la ilustración (R21):** la puerta dorada de viaje (`X` de la cuadrícula) se movió de la esquina inferior derecha a la celda **(8,1)** = centro **(408,72)** — justo sobre la base de la **puerta arqueada grande** de `bosque_3.png` (centro de la ilustración ≈ (810,210) px; fondo centrado con escala 0.833). La puertita de madera de la esquina inferior derecha de la imagen cae **fuera** del mundo (y≈570 > 528), por eso se eligió la puerta grande. `travel_smoke` chequea `gate_on_door` midiendo el mapeo mundo→píxel de la puerta: `px=(796.8, 281.6)` dentro del rectángulo de la puerta. El test también destapó un bug de test real: el viaje no disparaba con el reto abierto (`_travel_next` ignora si `_active_portal != null`); tras resolver se cierra el reto con `next_pressed` y el ciclo Valle→Ruinas→Bosque→Valle viaja de verdad (`zone_now=Ruinas del Sol`, `portals_in_ruins=true`).
- **Sello R21:** `SAVE_BUILD = **29**` (`protas_smoke` chequea 29).
- **Sello R18:** `SAVE_BUILD = **26**` con export **`export_windows/BardoSonoro26.exe`** (`protas_smoke` chequea 26).
- **Sello R19:** `SAVE_BUILD = **27**` con export **`export_windows/BardoSonoro27.exe`** (`protas_smoke` chequea 27).
- **Pendiente de revisión humana:** colisión del jugador (r=7, offset (0,-3)) contra sprites de 83–153×216 px; OK del usuario sobre la Criatura BROAY. Los `*_preview.png` de `assets/sprites/` deben salir del export.


## SFX Freesound (4/12 — ronda 22, CERRADA)

- **5 sonidos CC0 descargados** a `assets/audio/freesound/` vía la API v2 de Freesound (helper `.hermes\scripts\freesound.py`, clave en `.hermes\freesound_api_key`, descarga en modo `preview` HQ → OGG). Cada `.ogg` lleva su `.json` de atribución (id, nombre, autor, licencia, URL de la página, calidad):
  - `sfx_success_sparkle.ogg` — "Cartoon Wink Sparkle" de Qvantor (1.21 s) → reto resuelto / victoria.
  - `sfx_fail_short.ogg` — "Startled Fall" de Jerimee (0.27 s) → hechizo fallido.
  - `sfx_ui_click.ogg` — "UI Click Crisp" de Qvantor (0.13 s) → botones.
  - `sfx_item_pickup.ogg` — "8-Bit Coin Pickup" de Qvantor (0.48 s) → reservado para el futuro inventario (aún sin evento de recogida en el juego).
  - `sfx_magic_cast_test.ogg` — "Magic Spell Cast" de Qvantor (2.86 s) → apertura del portal del reto.
- **Autoload nuevo `Sfx`** (`scripts/audio/sfx_player.gd`): un `AudioStreamPlayer` por evento con volumen fijo (click −12 dB, cast −10, fail −8, pickup −8, success −6) y API `Sfx.click() / success() / fail() / pickup() / cast() / has_sfx()`. En headless el `play()` se salta (DummyAudioServer). Todos los CC0: no exigen atribución, pero se conserva el JSON por trazabilidad.
- **Enganches**: `spell_cast_overlay` (success en `_on_solved`, fail en `_on_failed`, click en «Reintentar/Repetir reto» y «Volver al bosque/Salir del reto»), `title_screen._make_button` y `pause_menu._make_button` (click en todos los botones), `game_main._open_challenge` (cast al entrar al portal) y `game_main._close_challenge` (success en la victoria). El teclado virtual **no** usa click para no pisar el sonido de la nota.
- **Trampa Godot 4.7.2**: `OS.is_headless()` **no existe** en este build (`Parse Error: Static function "is_headless()" not found in base "GDScriptNativeClass"`) y un autoload que no compite **cuelga** el arranque headless (el smoke quedó colgado 180 s). Guardar con `DisplayServer.get_name() == "headless"`.
- **Test nuevo `tests/sfx_freesound_smoke.tscn`** → `PASS SFX Freesound`: por cada SFX chequea asset importado (`AudioStream`), `.json` de atribución con licencia/autor, `Sfx.has_sfx(name)`; además parsea los 5 scripts tocados y ejercita los hooks del overlay (`_play_sfx`, `_on_ui_click`) sin crash.
- `Sfx.enabled` **se guarda** en `partida.cfg` como `sfx_on` (igual que `musica_on`): `SaveSystem.save_game(..., prota, sfx_on)`, lo devuelve `load_game()`, `GameMain._ready` lo restaura en "Continuar" y `PauseMenu.open()` refresca las etiquetas de los dos toggles (los hijos se arman antes de `GameMain._ready`). **SAVE_BUILD 29 → 30** (un guardado de build 29 se descarta al cargar, comportamiento buscado del sello de construcción); `protas_smoke` actualizado a 30 y `music_smoke._test_save_flag` ahora valida ambos flags.
- Toggle "Sonido" del menú de pausa: apaga solo los efectos de interfaz (`Sfx.set_enabled`) sin tocar la banda de fondo ni las notas de los retos. Chequeado en `music_smoke` (`_test_sfx_toggle`: ON→OFF→ON, texto del botón, `Sfx.click()` apagado no crashea). Trampa: el `CenterContainer` del menú es anónimo (`@CenterContainer@4`) → buscar con `find_child("BotonSonido", true)`, no `get_node("Opciones/...")`.
- Fix de test desactualizado: `rhythm_flow` marcaba `RHYTHMSOLVED PASS=*** porque su aserción buscaba la palabra "Precisión" en la etiqueta del resultado, y desde la ronda 21 esa línea dice "Golpes 12/12 · exigido ±100 ms · … · Rango: Excelente". Aceptando ambas palabras queda `RHYTHMESC PASS=*** RHYTHMSOLVED PASS=*** (100 %, perfectos 12).
- Suite tras los cambios (con el botón de Sonido y `sfx_on` en el guardado): sfx_freesound, protas (PASS=*** music (toggle de Sonido + flags `musica_on`/`sfx_on` en el guardado), map, travel, phase4 (3/3), phase5, phase7a, rhythm_flow (ESC 1 · resuelto 1) — **todos PASS**. Export **`export_windows/BardoSonoro30.exe`**.
- **Pendiente para audio**: mezcla final (los SFX suenan sobre la banda a −12 dB; si el cast de 2.86 s tapa la demo rítmica, bajarlo a −14 dB o recortarlo), y asignar `pickup` cuando exista inventario real.

## Pasos al caminar, chime del consejo y banda a −40 dB (4/12 — ronda 23, CERRADA)

- **3 sonidos CC0 más** en `assets/audio/freesound/` (misma rutina Freesound: helper `.hermes\scripts\freesound.py`, modo `preview` HQ → OGG, cada `.ogg` con su `.json` de atribución):
  - `sfx_step_a.ogg` — "Footstep Leaves" de AardsReal (0.48 s) y `sfx_step_b.ogg` — "Footstep Leaves 2" de AardsReal (0.28 s) → pasos del bardo.
  - `sfx_interact_chime.ogg` — "UI Modal Open Chime" de Qvantor (0.99 s) → interacción con el sabio que da el consejo.
- **Pasos muy leves** (`Player._physics_process` + `Sfx.step()`): un paso cada `STEP_INTERVAL = 0.42` s mientras hay input de caminar (encaja con el ciclo de 2 frames a 5 fps), a **−26 dB**, o sea 14 dB por debajo de la banda. Alterna `step_a`/`step_b` y aplica `pitch_scale` aleatorio 0.96–1.06 para que la cadencia no suene a máquina. `Sfx.STEP_MIN_GAP_MS = 180` bloquea dos pasos en el mismo frame; al parar de caminar el timer se llena, así el primer paso suena enseguida. `Sfx.step_calls` es el contador que usan los smokes (en headless `play()` es no-op).
- **Chime corto de interacción**: `GameMain._open_dialogue()` llama `Sfx.talk()` (−16 dB) antes de abrir el diálogo del sabio. Suena una sola vez por acercamiento: el `Area2D` del NPC emite `greeted` en `body_entered` y las guardas de `_open_dialogue` (portal/viaje/pausa/diálogo abierto) evitan aperturas dobles.
- **Minijuego con la banda casi inaudible**: `MusicPlayer.DUCK_DB` sube de −24 dB a **−40 dB** (28 dB bajo la base de −12 dB, fade 0.35 s). Se agacha en `_on_challenge_started` para los 12 retos (notas, ritmo y patrones) y vuelve a −12 dB en `_close_challenge`. `AmbientPlayer.DUCK_DB` queda alineado a −40 dB (el ambiente sigue apagado por la decisión de playtest del 29/11).
- **Trampa Godot**: llamar a un método que aún no existe en un autoload (`Sfx.talk()` antes de definirlo) da `SCRIPT ERROR: Invalid call. Nonexistent function 'talk' in base 'Node (sfx_player.gd)'`; el smoke se interrumpe antes de `get_tree().quit()` y el proceso **cuelga** hasta el timeout del runner, que reporta `TIMEOUT` en vez de `FAIL`. Definir primero los métodos del autoload, engancharlos después.
- **Sfx gana 3 eventos** (`step_a`, `step_b`, `talk`) y dos helpers nuevos: `step() -> bool` (cadencia + alternado + pitch) y `talk()`. Con "Sonido: OFF" no salen pasos ni chimes.
- **Tests**: `tests/sfx_freesound_smoke.tscn` ahora cubre 8 eventos (asset + atribución CC0), 7 scripts parseando, `MusicPlayer.DUCK_DB == -40`, la cadencia real del caminar (presiona `move_right` 1 s → `OK pasos al caminar: 3 en 1 s (cadencia 0.42 s)`), el gap mínimo (1 paso por frame) y el OFF. `music_smoke` espera ducking a −40 dB en `_test_fade_duck` y en la integración con `game_main`. Salida: `PASS SFX Freesound` y `MUSIC_SMOKE PASS=***
- Suite completa tras los cambios: sfx_freesound, protas (PASS=*** music, map, travel, phase4 (3/3), phase5, phase7a, rhythm_flow (ESC 1 · resuelto 1), layout_check — **todos PASS**. **SAVE_BUILD sigue en 30** (no cambió el formato del guardado: la partida guardada sigue siendo válida). Export **`export_windows/BardoSonoro30.exe`** rehecho con estos audios.
- **Ajuste fino a ojo de oído queda pendiente**: −26 dB para los pasos y −16 dB para el chime son estimaciones relativas a la banda (−12 dB); si los pasos se perciben como ruido o el chime tapa la voz escrita del sabio, se mueven en `SFX_TABLE` sin tocar nada más.
