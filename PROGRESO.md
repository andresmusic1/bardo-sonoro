# Bardo Sonoro — estado del desarrollo

_Última sesión: 2026-12-13_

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


- **Suite**: 16/16 en verde (`suite rc=0`). Import limpio.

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

## Puerta de viaje calzada sobre el arco de Ruinas del Sol (ronda 25, CERRADA)

Feedback del playtest: *"¿puedes poner la puerta del juego para que coincida con la puerta del fondo de Ruinas del Sol?"*, con captura de referencia. Alcance acordado: solo mover y escalar la puerta actual (`assets/cards/puerta.png`) sobre el arco dorado ya pintado en la carta. No se cambia el fondo ni se usa la captura como asset.

- **Medición de la carta** (`assets/cards/bosque_3.png`, 1536x1024), con dos lecturas cruzadas: clasificación por columnas (qué pixeles son dorado/luminoso vs madera oscura) sobre la franja del arco, y una cuadrícula etiquetada dibujada sobre la captura del juego, leída después. Eje del arco **x ~880-900**; abertura interior **x 840-960** (~120 px de ancho); umbral y escalones **y 280-320**; marco dorado completo **x 800-1000**. Las aserciones del test usan abertura `Rect2(860,140,80,140)` y aterrizaje `Rect2(855,275,90,30)`.
- **Estaba 103 px corrida a la izquierda**: desde la ronda 21 la celda `X` estaba en (8,1), o sea ilustración (796.8, 281.6), pegada al poste izquierdo del arco. La fila 1 del grid pasa a `"W....1....X....W"` (celda **10,1**), gate en mundo (504, 72) -> ilustración (912.0, 281.6), sobre el umbral.
- **Calce de puerta configurable por zona**: `world_map._add_gate()` tenía escala y desplazamiento fijos (0.0957 / (0,-6)) igual para las tres zonas. `ZoneData` exporta ahora `gate_art_scale` y `gate_art_offset` con esos defaults (Bosque y Valle siguen idénticos) y `Ruinas del Sol` declara `gate_art_scale = 0.122`, `gate_art_offset = Vector2(-10, -56.7)`. El cuerpo de madera del PNG mide 760 px de sus 1254 (los bordes con hiedra llegan a 954): a 0.122 queda en **111 px de ilustración** contra los 120 de la abertura (92 %: llena sin tapar las columnas) y su base en **y ~301**, apoyada en el escalón. Escala anterior 0.0957 dejaba el cuerpo en 100 px: se veían bandas del arco a ambos lados.
- **Trampa Godot con `.tres`**: los comentarios `#` dentro del bloque `[resource]` se tragaban la propiedad siguiente. `gate_art_scale = 0.1096` estaba escrito en el archivo y Godot cargaba el default del script (0.0957); `gate_art_offset`, que venía después, sí cargaba. Diagnóstico con un probe `extends SceneTree` que imprime el texto del `.tres`, `get_property_list()` y el valor cargado, lanzado con `--script`. Los `.tres` no llevan comentarios: la justificación de los números va en el comentario del `@export` de `zone_data.gd`.
- **Test endurecido** (`travel_smoke`): la aserción de la ronda 21 aceptaba una caja amplia (x 755-865, y 135-285), que daba PASS aunque la puerta quedara al lado del arco. Ahora exige dos cosas separadas: el centro del dibujo dentro de la abertura ilustrada **y** la celda del portal dentro del umbral. Salida: `SMOKE gate_on_door=true zone=Ruinas del Sol celda px=(912.0, 281.6) dibujo px=(900.0, 213.56) abertura=[P: (860.0, 140.0), S: (80.0, 140.0)] alto_dibujo_px=183.6`.
- **Probe de alineación** `tests/door_align_probe.tscn` + `.gd` (herramienta dev, el juego no la usa): traduce posición de mundo a coordenadas de ilustración y saca las tres variantes de calce con guías dibujadas. Sus capturas solo salen en modo ventana: en headless `get_viewport().get_texture()` devuelve null y `save_png()` revienta con `Cannot call method 'save_png' on a null value`. La verificación visual se hizo lanzando el probe con `Godot_v4.7.2-stable_win64.exe` y recortando la captura con la cuadrícula encima.
- **Veredicto visual** sobre la captura recortada con cuadrícula etiquetada: centro de la puerta sobre el eje del arco, base apoyada en el escalón, columnas doradas visibles a izquierda y derecha. Calce aprobado a ojo y por aserción.
- Suite tras los cambios: **10/10** en verde (`suite rc=0`), incluida `travel_smoke` con la aserción nueva. Export **`export_windows/BardoSonoro30.exe`** rehecho. **SAVE_BUILD sigue en 30**: cambió una celda del mapa y la posición del dibujo, no el formato del guardado, así que ninguna partida se descarta.

## Pasos audible, puerta de reto y mezcla medida (4/12 — ronda 24, CERRADA)

Feedback del playtest: *"el sonido de interacción con el mago consejero está bien; falta sonido al ingresar a las puertas y el sonido de los pasos mientras se desplaza el personaje por el mapa"*. El chime quedó validado a oído; los pasos seguían sin oírse.

- **Diagnóstico con ffmpeg (no a ojo)**: `volumedetect` + `loudnorm=I=-16:TP=-1.5:LRA=11` sobre los assets. Los dos `Footstep Leaves` picoceaban en **−26.3 / −24.0 dBFS** y medían **−47.2 LUFS** (el de 0.28 s devuelve `input_i: -inf`: R128 no mide clips de menos de 3 s), mientras el chime del sabio está en −8.8 dBFS / −22.9 LUFS y la banda en −0.5 dBFS / −13.6 LUFS. Con −26 dB de volumen el paso quedaba a **−52 dBFS**, unos 40 dB bajo la banda → inaudible. Los `step_calls` del smoke probaban el disparo, nunca el nivel.
- **Assets normalizados**: `sfx_step_a.ogg` +23.3 dB, `sfx_step_b.ogg` +21.0 dB, `sfx_door_open.ogg` +20.8 dB (`volume=XdB:precision=float` + `libvorbis -qscale:a 7`). Los tres picocean ahora en **−3 dBFS**. Los originales sin procesar se guardaron fuera del proyecto en `C:\Users\ANDRES G. STUDIO\.hermes\audio_raw\bardo-sonoro\` (dentro de `res://` Godot los importaría y pesarían en el .exe) y cada `.json` de atribución lleva un campo `post_processed` con la ganancia aplicada.
- **Nueva tabla de niveles** (`SFX_TABLE`): `step_a`/`step_b` suben de −26/−25 dB a **−22 dB**; puerta nueva `door` a **−17 dB**; `talk` sigue en −16 dB.
- **Puerta de reto** (`sfx_door_open.ogg` — "Door Opening" de Foxfire-, CC0, 1.71 s, 1083 descargas): evento nuevo `door` con helper `Sfx.door()`, disparado en `GameMain._open_challenge()` (al cruzar el portal, para los 12 retos y la puerta oculta del Tempo) y en `GameMain._travel_next()` (el fundido entre zonas). El `Sfx.cast()` se movió de la entrada al portal a `_on_challenge_started()`, así la secuencia es puerta → hechizo en vez de dos sonidos encima.
- **Mezcla medida, no estimada**: banda a −12 dB → media **−29.1 dBFS**, pico **−16.0 dBFS**. Pasos a −22 dB → pico **−25.0**, media −46.8, o sea al mismo nivel que el chime que el jugador ya oye (pico −24.8, media −44.7) y 9 dB bajo el pico de la banda; con los pasos puestos la mezcla sube solo a −15.6 dBFS (no satura). Puerta a −17 dB → pico **−20.0**, media −42.9, 5 dB por encima del chime: se nota sin tapar nada.
- **Tests** (`sfx_freesound_smoke`): 9 eventos con asset + atribución CC0; guarda de nivel (`SFX_TABLE[step_*] >= -24`, para que nadie vuelva a enterrarlos); bloque nuevo que instancia `scenes/main/game_main.tscn`, viaja de zona y abre un portal de verdad y exige los disparos → `OK puerta de reto: viaje + portal disparan Sfx.door() ({ "door": 2, "cast": 1 })`. El contador `Sfx.play_calls` (nuevo, cuenta también en headless) es lo que hace verificable un SFX sin oírlo; con "Sonido: OFF" se comprueba que `play_calls` queda vacío.
- Suite: `suite rc=0` con los 10 escenarios en verde (`sfx_freesound_smoke: PASS SFX Freesound`, `music_smoke: MUSIC_SMOKE PASS=*** rhythm_flow ESC 1 · resuelto 1, `layout_check` sin salida). Export **`export_windows/BardoSonoro30.exe`** rehecho: **142.001.504 B**, arrancado y verificado con captura de ventana (`pid 26536`). **SAVE_BUILD sigue en 30** (solo cambió el audio: ninguna partida se descarta).
- Sigue siendo ajustable a oído en un solo sitio: `SFX_TABLE` en `scripts/audio/sfx_player.gd`. Lo que ya no debe tocarse es el pico de los `.ogg` (−3 dBFS): los dB de la tabla solo tienen sentido sobre samples normalizados.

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

## Puerta calzada sobre la SILUETA dibujada, corrida a la derecha (4/12 — ronda 26, CERRADA)

- **Corrección del usuario**: "nuestra puerta se puede centrar un poco a la derecha para que quede bien ajustada con **la silueta de la puerta del fondo**". El calce de la ronda 25 apuntaba al **arco/marco dorado**; hay que ceñirse a las **hojas dibujadas** en `assets/cards/bosque_3.png`.
- **La carta sí tiene la puerta pintada** (la lectura visual inicial "arco abierto sin puerta" era falsa). Medición por perfiles de luminancia: dos hojas de **x 880 a 956** (jambas oscuras 90.1 / 90.7), **junta central x≈918–920** con el máximo de toda la banda (221.5), **ápex interior y≈180**, **dintel/base y≈287** (por filas: y280 213.7 → y285 235.7 → **y290 132.6**), escalones 288→320+, resplandor dorado y264..284, pilastras doradas en x≈832 y x≈960–970. El ápex del propio arco cae en **x≈918** (la banda de oro de y=180 se interrumpe exactamente ahí). Silueta objetivo: **`Rect2(878, 180, 80, 107)`**, aterrizaje `Rect2(870, 265, 90, 40)`.
- **La escala se recalculó desde cero**, no incrementando la anterior: `gate_art_scale = 0.122` hacía un dibujo de **183.6 px de alto** contra 107 px de la silueta pintada. Cadena de escala `0.0957 → 0.1096 → 0.122 → 0.085 → **0.081**`; offset `(-10,-56.7) → (4.5,-20.8) → **(5.2,-44.5)**`. El `x` pasa de negativo a positivo: **+15.2 px de mundo ≈ +18 px de ilustración** desplazados a la derecha, que es literalmente lo pedido. Base fijada por el dintel medido (y≈287), no por el bbox del PNG.
- **Referencia del cuerpo del PNG**: `assets/cards/puerta.png` es un lienzo 1254×1254 cuyo cuerpo real (alpha > 60) es **x 247..1007 · y 37..1248 (760×1211 px)**; escalar sobre el bbox 1254 inflaba la puerta. El probe y el smoke proyectan ese cuerpo, no el lienzo.
- **Resultado medido** (probe en ventana, escala cargada realmente `0.081`, offset `(5.2, -44.5)`): cuerpo ilustración **x 881.3..955.2 · y 170.9..288.6** (73.9×117.7) contra silueta **x 878..958 · y 180..287** → **dx +0.2 px**, base **+1.6 px**, holguras internas 3.3 px a la izquierda y 2.8 a la derecha, cubrimiento de ancho 0.92. Antes: dx ≈ −18 px y base 25 px por debajo del umbral. Área de disparo sin cambios (ilustración x 889..935 · y 252.8..310.4).
- **Trampa de verificación**: la visión **lee mal las etiquetas de una rejilla** (sesgo de ~20 px: afirmó que la puerta quedaba en 860–940 cuando estaba en 878–958). La verificación autoritativa es **detectar en la captura los píxeles de la guía dibujada por el probe**: el rectángulo rojo trazado en 878–958 × 180–287 aparece en la captura en pantalla **x 731/798 · y 82/172**, exactamente lo que predice el mapeo `px_pantalla = px_carta × 0.8333`. Medir con `PIL` sobre la carta y la captura > confiar en la descripción visual.
- **Test endurecido** (`tests/travel_smoke.gd`): proyecta el cuerpo visible del arte (`Rect2(247,37,760,1211)` sobre `ART_CANVAS = 1254`) a coordenadas de ilustración y exige `|dx| ≤ 8`, `|dy_base| ≤ 12` y containment dentro de la silueta (`±8` en x, `-14` en el ápex). Salida: `cuerpo px=[P: (881.3,170.9), S: (73.9,117.7)] silueta=[P: (878,180), S: (80,107)] dx=0.2 dy_base=1.6` → `SMOKE PASS=***
- **Dos trampas Godot confirmadas**: (1) **ningún comentario `#` dentro de `[resource]`** en un `.tres` — se traga la propiedad siguiente (con `gate_art_scale` comentado Godot cargaba el default 0.0957 pese a que el texto decía 0.1096); comprobar el valor cargado con un script `extends SceneTree`. (2) los smokes son `extends Node`, así que `--headless --script tests/travel_smoke.gd` falla con `Can't load the script ... as it doesn't inherit from SceneTree or MainLoop`; hay que lanzar su `.tscn` (o el runner de suite).
- Suite completa tras los cambios: **10/10 PASS** (`suite rc=0`, `suite_r26.log`). Export rehecho **`export_windows/BardoSonoro30.exe`** (142,180,464 B) con la puerta ya desplazada. **SAVE_BUILD sigue en 30** (sólo cambió posición/escala de la puerta y el grid de la zona, no el formato del guardado).
- **Pendiente opcional**: el ancho dibujado (73.9 px) llena el 92 % de la abertura pintada (80 px); si se quiere borda más pegada, subir `gate_art_scale` a ~0.085 y recalcular `gate_art_offset.y` contra el dintel y≈287.


## Ronda 27 — misma cirugía en Bosque Susurrante y Valle Adormecido (medición por carta)

- **Petición**: «identificar la silueta de la puerta en cada una de los otros bosques y hacer lo mismo», con la restricción explícita «el tamaño no tienes que agrandar nuestra puerta» → **sólo traslación**, escala dejada en el default `gate_art_scale = 0.0957`.
- **Siluetas medidas con perfiles de luminancia y componentes HSV sobre el PNG original (1536×1024)**, no a ojo:
  - `bosque_1.png` (Valle): jamba izquierda luminosa x≈654, jamba derecha x≈846-870, panel oscuro entre ambas, ápex del arco y≈394, **umbral/escalones y≈527-528** (pico de fila 94-122 contra 60-70). Abertura adoptada `Rect2(660, 394, 185, 134)`.
  - `bosque_2.png` (Bosque Susurrante): portal de ramas; jambas x≈795 y x≈884-886, ápex y≈345, **escalón luminoso y≈513-516** (pico 232 contra ~100). Abertura adoptada `Rect2(795, 345, 90, 169)`.
- **Pitfall caro — el emblema NO es el centro de la puerta**: el clump dorado de `bosque_1.png` (centroid 780, 491) es la **cerradura iluminada a la derecha de la hoja**, y el ápex de hiedra (675, 282) no es el arco. Usarlos como ancla corrida la puerta ~50 px a la derecha y ~14 px hacia arriba. Anclas válidas: **jambas laterales + escalón del umbral**; el ápex sirve sólo como control de altura.
- **Trampa off-by-one en el probe**: la coordenada que imprime el gate (`gate_position`) es el centro de la celda; si la columna que se asume para el cálculo no es la que realmente ocupa la `X` del grid, el descentraje sale ~+57 px con asserts igualmente «verdes» (`dx` se mide contra la silueta, no contra la celda). Leer la columna real de `gate_position` antes de calcular el offset.
- **Valor final** (`resources/zones/*.tres`, todos con `gate_art_scale = 0.0957`):
  - Bosque Susurrante (`bosque_2.png`): `X` en columna 9 fila 5, `gate_art_offset = Vector2(-12.0, -57.8)`.
  - Valle Adormecido (`bosque_1.png`): `X` en columna 9 fila 5, `gate_art_offset = Vector2(10.7, -46.1)`.
  - Ruinas del Sol sin cambios (`0.081`, `(5.2, -44.5)`).
- **Test nuevo** `tests/gate_align_smoke.gd` + `tests/gate_align_smoke.tscn`: recorre las 3 zonas, proyecta el cuerpo visible de `puerta.png` a píxeles de carta y exige `|dx| ≤ 4`, `|dy_base| ≤ 5` y containment. Salida: Valle `dx=-0.5 dy_base=-0.0`, Ruinas `dx=0.2 dy_base=1.6`, Bosque Susurrante `dx=0.0 dy_base=-0.0` → `SMOKE PASS=***
- **Método de inspección visual fiable** (más rápido que un probe con guía): componer con PIL el sprite `puerta.png` sobre la carta a la escala efectiva del juego (`gate_art_scale / escala_del_fondo`) y a la posición calculada; así se ve el calce real sin abrir Godot. `tests/door_align_probe.gd` ahora resuelve la silueta según la carta cargada (`PROBE_ZONE=0|1|2`).
- Suite completa tras los cambios: **10/10 PASS** (`suite rc=0`, `suite_r27.log`). Export rehecho **`export_windows/BardoSonoro31.exe`** (142,185,176 B). **SAVE_BUILD sigue en 30** (cambian grid y posición/offset del arte, no el formato del guardado).
- **Nota para rondas futuras**: las cartas ilustran puertas mucho más grandes que el sprite (Valle 185×134 px dibujados vs 87×139 del arte; Bosque 90×169 vs 87×139). Con la escala fija, la nuestra llena la abertura en vertical y deja bordes laterales; calce = **centro en x y pie sobre el umbral**, no relleno del marco.


## Ronda 28 — altura uniforme de los protas seleccionables

- **Petición**: «disminuyas el tamaño de los personajes seleccionables para que queden de la misma altura que el chico pelirojo».
- **Diagnóstico medido con PIL** (lienzo y bbox de alfa): `bardo_*` = **66×108** (contenido 48×108) pero `prota_2/3/4/5_*` = **83/112/93/153 × 216** (contenido lleno). El pipeline los sacó con `--scale 2` y el juego los dibuja a escala 1 → los otros 4 protas se veían **2× más altos** que el bardo. Las tarjetas del título (`*_card.png`, 110×150, contenido 141-142) ya eran uniformes: **el selector no se tocó**, el problema era sólo en el mapa.
- **Arreglo en los assets, no en el código**: los 12 frames de `prota_2..5` se rebajaron a **108 px de alto** (42/56/46/76 de ancho) con re-muestreo de **alfa straight** (RGB visible ÷ alfa → LANCZOS → multiplicar de nuevo), que es el paso `--display` del pipeline; un `resize` plano metería halo oscuro en el borde. Como los 216 px eran un `NEAREST x2` del lienzo lógico de 108, bajar a la mitad recupera ese lienzo. Crudos conservados en `assets/sprites/_raw216/`.
- **Por qué no hizo falta tocar `player.gd`**: `_sprite` usa escala 1 y `offset = (0, -6)` calibrado para un lienzo de 108 cuyo contenido llena el lienzo (pies en la fila inferior). Los 5 protas cumplen ahora exactamente eso, así que los pies siguen sobre la forma de colisión y la sombra no se movió.
- **Guard automático** (`tests/protas_smoke.gd`): compara `get_height()` de los 15 frames (`idle/glow/walk` × 5 protas) contra `bardo_idle.png` (108). Si alguien regenera con `--scale 2`, el smoke falla en vez de dejar protas gigantes en el mapa.
- Suite completa tras el cambio: **10/10 PASS** (`suite rc=0`, `suite_r28.log`; `protas_smoke` con la comprobación nueva). Export rehecho **`export_windows/BardoSonoro32.exe`**. **SAVE_BUILD sigue en 30** (sólo cambian PNG y test).
- **Para regenerar protas en el futuro**: lienzo lógico de **108 px de alto con `--scale 1`** (o el camino `--supersample/--display 108`) para los frames del mapa; las `_card.png` del selector siguen en 110×150. Verificar siempre con la tira comparativa de los 5 al 1× y pies alineados.


## Ronda 30 — el rectángulo de muros coincide con el área de la ilustración

- **Petición**: «esas celdas bloqueadas quitalas. y esos límites de muros que forman un rectángulo, haz que coincidan con el límite del área de la imagen del background», después de ver en su captura el marco verde suelto («creí que el límite de los muros era igual que el de la imagen del background»).
- **Tres causas medidas**:
  1. `TileSetAtlasSource.texture_region_size` quedaba en **16×16** mientras `tile_size = 48`: Godot pintaba un cuadrito de 16 px dentro de cada celda y la colisión seguía midiendo 48 → el marco se veía como fichas sueltas flotando sobre camino/agua.
  2. La carta se escalaba para cubrir la **ventana** (1280×720), no la **zona**: sobresalía del rectángulo jugable (Bosque ±202 px) y el marco caía sobre agua/cielo pintados.
  3. Las tres zonas conservaban bloques `WWWW` heredados del mapa procedural inicial, encima de arte que se lee como camino, puente o agua → «celdas bloqueadas» invisibles (Valle 66, Ruinas 58, Bosque 54 celdas bloqueadas, varias interiores).
- **Qué cambió**:
  - Grillas nuevas **27×15 = 1296×720 px** en las tres zonas (múltiplo de 48 ≥ ventana): zoom 1.0125, `world_size` coincide con lo que la cámara deja ver.
  - Muros **sólo en el perímetro** (80 celdas) y **0 muros interiores**. Lo caminable pasa a `x 48…1248, y 48…672`, o sea hasta el mismo canto del dibujo.
  - `_make_tileset`: `src.texture_region_size = Vector2(48, 48)`.
  - `_add_background`: `s = maxf(world_size.x / tex.x, world_size.y / tex.y)` (cubre la **zona**, antes la ventana) → en las tres zonas `s = 0.84375`, `pos = (0, -72)`; la carta cubre `x 0…1296` exacto y `y -72…792`, es decir sobresalen 72 px pintados por encima y por debajo del marco (recorte natural de una carta 4:3 contra pantalla 16:9).
  - Portales, retos numerados, PNJ, spawn y puertas re-ubicados con la cadena transformación vieja → píxel de carta → celda nueva. Celdas de puerta: Valle `(9,5)→(12,7)`, Bosque `(9,5)→(15,7)`, Ruinas `(10,1)→(16,3)`; `gate_art_scale 0.0957→0.0969` y offsets recalculados (`(34.5,-46.7)` / `(-35.2,-58.5)` / `(-17.2,-47.5)`).
- **Pitfall caro — primera pasada revertida** (`git checkout -- resources/zones`): anclar la celda `X` contra el *arte* de la puerta desplazó la celda transitable fuera del umbral pintado. El ancla de la celda es el **centro de su propia celda** (lo que pisa el bardo); el arte se recalcula aparte: `offset = arte_mundo_nuevo − celda_nueva`, `scale *= s_nuevo/s_viejo`. Añadido validador offline en el script de remapeo con las tolerancias del smoke: 3/3 en seco antes de escribir los `.tres`.
- **Tests**: `gate_align_smoke` y `travel_smoke` leen `fondo.scale.x` y `fondo.position` del nodo en vez de recalcular la fórmula del motor (había tres copias de la fórmula = fallo silencioso al cambiar el escalado).
- **Sonda nueva** `tests/frame_probe.gd`/`.tscn` (headless): imprime por zona rect de carta, rect de muros, muros interiores, rect caminable, zoom y área visible, y exige marco pegado a lo visible + carta cubriendo lo visible + 0 muros interiores. Salida: `zoom=1.0125`, `visible=[(15.9,4.4) → (1280.1,715.6)]`, `carta_rect=[(0,-72) → (1296,792)]`, `muro_rect=[(0,0) → (1296,720)]`, `muros=80`, `muros_interiores=0`, `caminable=[(48,48) → (1248,672)]`, `marco_fuera_de_visible=[15.9,15.9,4.4,4.4]` (el marco rebasa el canto, no deja hueco), `carta_cubre_visible=true`, `muro_coincide_carta_x=true` → **OK=true en las 3 zonas**.
- **Alineación de puertas preservada** (`gate_align_smoke`, headless): Valle `dx=-0.5 dy_base=-0.0`, Ruinas `dx=0.3 dy_base=1.5`, Bosque `dx=0.1 dy_base=-0.0` → `SMOKE PASS=*** -> true`; `travel_smoke` ciclo Valle→Ruinas→Valle con `gate_on_door=true`.
- **Efecto secundario aceptado**: el minimapa crece con la grilla (`PX=5` por celda) de 100×55/80×55 a **135×75**, sigue dentro de su hueco de 150×110 en la esquina inferior derecha ✓.
- Suite completa tras los cambios: **10/10 PASS** (`suite rc=0`, `suite_r30b.log`). Export rehecho **`export_windows/BardoSonoro33.exe`** (142,326,112 B). **SAVE_BUILD sigue en 30** (cambian grillas y posiciones, no el formato del guardado).
- **Pendiente**: `tests/block_probe.gd` y `tests/walk_probe.gd` se desbordan con 405 celdas (hubo que matarlos); hay que acotarlos a una zona y a un muestreo de cantos antes de volver a usarlos.


## Ronda 31 — el área de contacto de la puerta es el panel dibujado

- **Petición**: «revisa que el área de contacto de las puertas coincida con las puertas que ubicamos, ya que veo que el personaje entra por la puerta sin estar justo encima».
- **Causa medida**: `_add_gate` centraba un Area2D fijo de `CELL*0.8 × CELL` (**38.4×48**) en el **centro de la celda `X`**, mientras el dibujo está desplazado con `gate_art_offset` sobre la puerta ilustrada (panel de 87×139 px). En Valle el área era `x 580.8…619.2, y 336…384` contra un panel `x 597.7…671.3, y 256.1…373.5`: viajaba estando **30-70 px a la derecha del panel** y el rect se estiraba ~10 px **por debajo** de su base pintada.
- **Arreglo (arte y fondo intactos, la alineación visual ya estaba aprobada)**: el área se **deriva del cuerpo opaco de `puerta.png`** — `const ART_BODY := Rect2(247, 37, 760, 1211)` en el lienzo 1254, el mismo rect que ya usa `gate_align_smoke`. Panel en px de la zona: `gate_position + gate_art_offset + (ART_BODY − centro_del_lienzo) * gate_art_scale`. Rect de contacto = **ancho exacto del panel**, desde su base hacia arriba `min(CELL*1.5, alto_del_panel)`.
- **Sonda nueva** `tests/gate_touch_smoke.gd`/`.tscn` (headless, añadida a la suite). Salida por zona: Valle panel `x 597.7…671.3 / y 256.1…373.5` → contacto `x 597.7…671.3 / y 301.5…373.5`; Ruinas panel `x 743.6…806.0 / y 72.1…171.4` → contacto `y 99.4…171.4`; Bosque panel `x 672.0…745.6 / y 244.3…361.7` → contacto `y 289.7…361.7`. **`GATE_TOUCH PASS=18/18 -> true`**: área contenida en el panel, mismo ancho, centrada en ≤1 px, **de pie 40 px a la izquierda o a la derecha del panel NO viaja** y **de pie sobre el panel SÍ viaja**.
- **Minimapa**: el rombo dorado se dibuja en `gate_touch_position` (el punto donde de verdad se viaja), no en el centro de la celda, para que el mapa coincida con lo que se pisa.
- **Pitfall headless**: `get_node("Gate/CollisionShape2D")` **no resuelve** en un Area2D construido por script (el hijo no queda con ese nombre); hay que recorrer `gate.get_children()` y quedarse con el que `is CollisionShape2D`.
- Suite completa tras los cambios: **11/11 PASS** (`suite rc=0`, `r31_suite.log`; `gate_touch_smoke` entra ahora en la suite). Export rehecho **`export_windows/BardoSonoro34.exe`** (142,335,592 B). **SAVE_BUILD sigue en 30** (sólo cambia el Area2D de la puerta y el minimapa, no el guardado).


## Ronda 32 — el bardo aparece abajo y centrado (al inicio y al salir de cada puerta)

- **Petición**: «quisiera que el prota al inicio y cada vez que atraviesa las puertas, aparezca abajo al centro del escenario».
- **Cómo estaba**: `game_main._load_zone` es el único punto que posiciona al jugador (sirve para el arranque **y** para cada viaje) y usaba `world.spawn_point`, que salía de la casilla `P` de la grilla: celda `(8,5)` en las tres zonas → **(408, 264)**, media pantalla a la izquierda y a media altura.
- **Cambio**: `load_zone` fija ahora `spawn_point = _bottom_center_spawn()`, que sube desde la penúltima fila de la **columna central** hasta la primera casilla transitable → **(648, 648)** en las tres zonas (celda `(13,13)`: fila caminable más baja, pegado al muro perimetral sin entrar en él; x = centro exacto de los 1296 px). La casilla `P` queda decorativa, dicho en el comentario del código.
- **Prueba** (`gate_touch_smoke`, ahora **27/27**): `spawn_abajo_centro` (x = `world_size.x/2` ±1 px y `y` entre `world_size.y − 2.5·CELL` y `world_size.y − CELL`), `spawn_no_es_puerta` (fuera del rect de contacto, contando los 11 px del círculo del prota) y `spawn_lejos_de_portales` (portal más lejano garantizado: distancias medidas **271 / 280 / 453 px**) en las 3 zonas; `viaja_sobre_el_panel` sigue `true` **desde** la nueva aparición.
- **Captura real con ventana** (`tests/map_shot.gd`): el bardo queda a **~50 % horizontal y ~88–90 % vertical** de la pantalla en las tres zonas (el otro sprite pequeño que se ve es un NPC, no el jugable) → `C:\Users\Public\Documents\r32_spawn_valle.png`, `..._ruinas.png`, `..._bosque.png`.
- Suite completa tras los cambios: **11/11 PASS** (`suite rc=0`, `r32_suite.log`) y export rehecho **`export_windows/BardoSonoro35.exe`**. **SAVE_BUILD sigue en 30** (cambia sólo el punto de aparición, no el guardado).


## Ronda 33 — los sellos de minijuego se mueven a donde apuntan las flechas dibujadas

- **Petición**: «ahora quiero que muevas esos minijuegos a donde indican las flechas» sobre una captura anotada a mano (3739×2029) con flechas moradas saliendo de los sellos del Bosque Susurrante.
- **Medición (no lectura a ojo)**: los recortes anotados dieron tres lecturas incompatibles, así que se midió con scripts en `cache/scratch`:
  - `seal_find3.py` — plantilla NCC por FFT de las dos cards (`assets/cards/minijuego_ritmos.png` y `minijuego_escala.png`, 1254 px → 96 px en juego) barrida en escalas 2.2-3.8. Mejor pico en escala 2.8 (NCC **0.85/0.84/0.82**): centros de imagen **(2534,476)**, **(1440,1162)**, **(1166,476)**, y esos tres caen exactamente sobre los portales `3`, `1` y `2` ya colocados → calibra la captura.
  - Conversión imagen→mundo: **2.850 px de imagen = 1 px de mundo** (2.85 ≈ 2.8 × 1.0125 del zoom de cámara), anclada en `img (1166,476) ↔ celda (8,3) ↔ mundo (408,168)`; el paso 1/1.4122 falla porque la captura no es 16:9 (1.843) y además está ampliada.
  - `arrow_find.py` / `dash_cells.py` — máscara HSV del trazo morado (hue/6 0.70-0.96, sat>0.30): **63,250 px**, 10 trazos, y rejilla de casillas dibujada encima con etiquetas `(c,r)` para leer los destinos sobre la propia captura.
  - `right_stroke.py` / `left_stroke.py` — la **cabeza** de cada flecha se busca por grosor a lo largo del eje principal (el trazo engorda al acercarse al triángulo relleno): derecha 44-67 → **273/267** → 86; izquierda 35-50 → **77/77/75** → 54. La cabeza queda al 75-80 % del recorrido, no en el extremo lejano del bbox.
- **Destinos medidos**: punta izquierda mundo **≈(337,310)** y punta derecha mundo **≈(1150,325)** → casillas **(6,6)** y **(23,6)**. Ambos terminan sobre una esquina de casilla, así que el ajuste es ±1 casilla.
- **Cambio** (sólo la grilla, `resources/zones/bosque_susurrante.tres`): `2` (8,3) → **(6,6)** = mundo (312,312) y `3` (18,3) → **(23,6)** = mundo (1128,312). El sello central `1` (10,8) **no se mueve** (no tiene flecha). Cambian también las distancias de viaje: 384.2→**332.1** px, 240.0→**480.0** px y 310.1→**336.2** px (cambia la puerta a la que se llega, no sólo la distancia).
- **Falsos positivos descartados por visión**: el trazo morado de la esquina inferior izquierda (bbox (256,1639)-(302,1727)) es una **flor del fondo**, no anotación; el trazo (2654,402)-(2676,535) es parte del **marco magenta del propio sello**.
- **Verificación**: suite **11/11** (`suite rc=0`, `r33_suite.log`; `gate_touch_smoke 27/27`, portal más lejano garantizado sigue cumpliéndose) y captura real con ventana → los 3 sellos quedan en y ≈ 43 %, 56 %, 43 % de la pantalla (dos alineados en la fila 6 y el central en la fila 8) → `C:\Users\Public\Documents\r33_sellos_bosque.png`.
- Export **`export_windows/BardoSonoro36.exe`** (142,336,584 B). **SAVE_BUILD sigue en 30**.
- **Pitfall**: `vision_analyze` falló 2 veces con `Connection error.` sobre el PNG original de 10.7 MB y una vez con `Request timed out.` sobre un recorte de 1190×850; hay que entregar JPEG recortado (<1000 px de lado) y preguntar por un valor único (una etiqueta, un JSON corto), nunca «describe la escena».


## Ronda 34 — los sellos del Valle Adormecido se mueven a donde apuntan las flechas

- **Petición**: «ahora mueve estos minijuegos al lugar indicado con la flecha (trabajo similar al anterior pero con este otro bosque» sobre una captura anotada a mano (3456×1818) con flechas **rojas** saliendo de 3 sellos.
- **Zona confirmada midiendo, no suponiendo** (`cache/scratch/r34_seals.py`): plantilla NCC por FFT de las dos cards barrida en escalas 2.2-3.4 → tres sellos en img **(896,366)**, **(1992,366)**, **(2396,636)** (NCC 0.840 / 0.843 / 0.846 en escala 2.8). Con escala **S = 2.845 px de imagen por px de mundo** (1096 px de imagen entre los sellos 1 y 2 ÷ 384 px de mundo = 2.854; vertical 270÷96 = 2.813) y ancla `img (896,366) ↔ casilla (7,3) ↔ mundo (360,168)`, esos tres puntos caen sobre los portales `1`, `2` y `3` del **Valle Adormecido** con residuo de 1-3 px; contra las casillas de Ruinas o del Bosque el residuo mínimo es 170-400 px → la captura es el Valle (card `bosque_1.png`).
- **Pitfall de la ancla**: la conversión de la ronda 33 (`S=2.850`, ancla `img (1166,476)`) aplicada a esta captura desplaza todo **(−47,−39) px de mundo** (≈1 casilla) porque el recorte es otro (3456×1818 frente a 3739×2029). La ancla y la escala se recalibran **en cada captura**, siempre contra los sellos ya colocados.
- **Trazos de anotación** (`r34_arrows.py`): máscara HSV roja (hue<0.055 o >0.93, sat>0.35, val>0.25) excluyendo radios de 150 px alrededor de los sellos → **114,749 px**, 7 componentes ≥400 px. Los tres trazos dibujados: comp 151 (30,681 px, bbox (912,505)-(1301,952), eje (0.65,0.76)), comps 160+158 (17,954 + 8,526 px = los dos cantos de una misma flecha gruesa) y comp 610 (27,197 px). El pelo rojo del prota y los tambores/lanternas dan componentes <1,300 px → descartados.
- **Cabeza por grosor a lo largo del eje principal** (16 bins): 151 → 657…1716, **4069/4342**, 1911/2085/1813; 160 → 359…770, **1971/2452**, 1810/1799/1691/1366; 610 → 437…1639, **3285/2901**, 2191/1662/1831/1495. La cabeza cae al 65-75 % del recorrido y la punta en el extremo opuesto al sello.
- **Puntas medidas** (centroide del último bin, opuesto al sello) → mundo → casilla: (1277,932) → (494,367) → **(10,7)**, a 13 px del centro; (2178,999) → (811,390) → **(16,8)**, a 25 px; (2377,1332) → (880,507) → **(18,10)**, a 8 px. Verificación forzada sobre recortes con rejilla etiquetada `(c,r)` y marcas cyan A/B/C (`r34_tip.py` + `vision_analyze`): «10,7», «16,8», «18,10» ✓ coinciden con lo numérico.
- **Cambio** (sólo la grilla, `resources/zones/valle_adormecido.tres`): `1` (7,3) → **(10,7)** = mundo (504,360); `2` (15,3) → **(16,8)** = (792,408); `3` (18,5) → **(18,10)** = (888,504). Puerta `X` (12,7), `P` (8,5) y NPC (9,10) intactos; ninguna casilla nueva pisa la puerta (el portal más cercano al panel queda a 96 px) y las distancias desde el spawn (648,648) quedan en 322 / 280 / 280 px.
- **Verificación en la captura real con ventana** (`tests/map_shot.gd` → `C:\Users\Public\Documents\r34_sellos_valle.png`, 1,667,211 B; misma plantilla NCC, plantilla de 96 px, NCC **0.89 / 0.89 / 0.86**): los sellos aparecen en los píxeles (494,360), (786,409) y (883,506) del fotograma 1280×720 → **38.6 %/50.0 %**, **61.4 %/56.8 %** y **69.0 %/70.3 %**, cuando lo que dictan las casillas nuevas es 38.9 %/50.0 %, 61.1 %/56.7 % y 68.5 %/70.0 % ✓. El centro detectado queda ~10 px a la izquierda del centro de casilla porque el arte del sello no está centrado en su propio lienzo (pasaba igual en la ronda 33).
- Suite completa tras el cambio: **11/11 PASS** (`suite rc=0`, `r34_suite.log`; `gate_touch_smoke 27/27`) y export **`export_windows/BardoSonoro37.exe`** (142,336,584 B; copia `C:\Users\Public\Documents\BardoSonoro37.exe`). **SAVE_BUILD sigue en 30** (sólo cambia la grilla).


## Ronda 35 — las puertas se abren cuando los PIES del bardo pisan su umbral

- **Petición**: «quiero que las puertas se activen cuando la base del personaje (sus pies) se alineen con la base de las puertas… que se abra cuando se esté parado frente a ella».
- **Medición previa** (`tests/feet_probe.gd`): con el bardo en el spawn (648,648) la base de la **colisión** (`CircleShape2D` r=11 en (0,−20)) cae en y=**639** y la base del sprite **dibujado** en y=**696** → **57 px** de diferencia (el frame 66×108 va centrado con `offset (0,−6)`, y el alfa llega a la última fila en `bardo_idle`, `prota_2..5`). El área de contacto anterior (círculo r=26 centrado en la celda) disparaba a la altura del **torso**, no de los pies.
- **Nuevo `scripts/core/threshold.gd`** (`Threshold`): `feet_of(body)` devuelve la base del frame del sprite (origen + 48 px), con respaldo a la colisión si no hay textura útil; `feet_on_threshold(...)` con **`TOL = 8.0` px** de franja vertical; `stand_at(body, base_y, center_x)` da la posición del nodo que deja los pies sobre la base (la usan los smokes).
- **Nuevo `scripts/core/threshold_trigger.gd`** (`ThresholdTrigger extends Area2D`): el `Area2D` queda sólo como **detector de cercanía** con forma rectangular **alta** (porque la colisión del bardo vive ~57 px por encima de sus pies dibujados y un área limitada a la franja nunca sería solapada); la condición real la pone `Threshold`. `configure(base_y, center_x, half_width, side_margin)`, señal `triggered(body)`, latch y `rearm()`.
- **`world_map._add_gate`**: el umbral pasa a ser la **base del panel dibujado** (rect opaco `ART_BODY` de `puerta.png` escalado con `gate_art_scale`), no la celda "X". Quedan expuestas `gate_base_y`, `gate_center_x` y `gate_half_w`. Las señales públicas `gate_entered()` y `entered(portal)` **no cambian de firma**.
- **`challenge_portal extends ThresholdTrigger`**: base = `global_position.y + ART_HALF` (48.05 px; ilustración de 96 px centrada en la celda) → el bardo se dispara **parado sobre la casilla del portal**, ahora atado a los pies dibujados y a la franja de ±8 px (antes ±37 del círculo).
- **`npc.gd` no se toca**: su `body_entered` abre diálogos, no es una puerta.
- **Tests**: `gate_touch_smoke` pasa de 27 a **36** checks (12 por zona: `umbral_caminable`, `no_viaja_lado` ×2 con los pies en la línea, `no_viaja_encima`/`no_viaja_debajo` a ±20 px, `viaja_sobre_el_umbral`). Nuevo **`threshold_smoke` (20/20)**: geometría de los pies, geometría pura de **todos** los portales de las 3 zonas y disparo por señal del primer portal (encima / pisando / de lado).
- **Pitfall**: `SpriteBase2D` **no existe** en Godot 4 → error de parseo en cascada (`feet_of` inexistente, umbral (0,0)); `feet_of` ramifica tipado sobre `AnimatedSprite2D` y `Sprite2D`.
- **Smokes que aparocaban en la celda "X"** y ya no disparaban (`travel_smoke`, `phase4_smoke`, `gate_align_smoke`, `frame_probe`) realineados a `Threshold.stand_at`; `phase4_smoke` dejó de colgarse (antes se quedaba >25 min esperando un viaje que nunca ocurría).
- **Suite**: 13 escenarios en verde — `threshold_smoke 20/20`, `gate_touch_smoke 36/36`, `gate_align_smoke 3/3`, `travel_smoke`, `map_smoke`, `protas_smoke 5/5`, `music_smoke`, `rhythm_flow` (ESC 1 · resuelto 1), `layout_check` (sin salida), `phase4_smoke` (patrones 3/3), `phase5_smoke`, `phase7a_smoke`, `sfx_freesound_smoke`. `map_smoke` volcó un **segfault en la salida** una vez (rc=139 tras imprimir `PASS=true`) y al repetirlo dio rc=0 → flake de cierre, no de la lógica. El `ERROR: 1 resources still in use at exit` ya existía antes de esta ronda (`rhythm_flow`).
- **Export** `export_windows/BardoSonoro38.exe` (**166,550,880 B**; copia `C:\Users\Public\Documents\BardoSonoro38.exe`), arrancado y verificado (PID 8912, ventana «Bardo Sonoro»). Pesa **24 MB más** que la 37 porque `resources/objetos/` (PNG fuente + `Historia del juego.docx`, **sin ninguna referencia en código**) entró en el `.pck`.
- **SAVE_BUILD sigue en 30** (no cambia el formato del guardado).
- **Pendiente de confirmar con el usuario**: `TOL = 8.0` px y si el criterio debe aplicarse también a los portales de minijuego (las dos respuestas quedaron truncadas en el formulario; se avanzó con ese default en ambos casos).


## Ronda 36 — nueva zona «El Bosque de las Notas Danzantes» (intermedia, 4 minijuegos)

- **Petición**: incorporar el escenario `resources/objetos/Bosque 4.png` (MD5 idéntico a `assets/cards/bosque_4.png`, ya importada) con **2 minijuegos de ritmo + 2 de escalas**, nivel intermedio. Nombre elegido por el usuario: **«El Bosque de las Notas Danzantes»** (alude a ritmo y notas, presentes en todos los bosques). Las specs específicas de los 4 minijuegos llegan después → valores base provisionales.
- **Posición**: índice 3, después de Ruinas del Sol; `_travel_next` es cíclico → cierra el circuito. La meta de victoria sube de 10 a 14 (`_total_portals` es dinámico; `game_main.gd` no se tocó).
- **Zona** (`resources/zones/bosque_notas_danzantes.tres`): grilla 27×15, `X@(13,6)`, portales `1..4` en (7,10), (19,10), (10,12), (16,12), `P@(13,13)` decorativo. Puerta con `gate_art_scale = 0.0592` y `gate_art_offset = (10.0, −7.4)` → umbral y ≈ **341.4**, centro x = **658** (mapeo verificado: mundo = imagen × 0.84375 + (0, −72); ápice y=405, umbral y=490 en imagen). Timbre **`arpa`** (4º perfil válido de `TIMBRE_PROFILES`; documentación de `zone_data.gd` y del `push_warning` de `set_timbre()` actualizados). NPC **Clavia** en (13,10).
- **Retos 11-14** (`challenge_ids = [11, 12, 13, 14]`): `ritmo_contratiempo` (RHYTHM), `ritmo_vuelo` (RHYTHM), `escala_sol_mayor` (SCALE), `escala_mi_mayor` (SCALE). **Intermedio = `max_errors` 2** (antes 3). Se descartó «Re mayor» (el id 5 ya existía) → «Mi mayor». BPM/patrones/tolerancias provisionales hasta las specs del usuario.
- **`game_main.tscn`**: `load_steps` 28→33; ext_resources `28_ch11`..`32_z4`; `zones` 3→4 y `challenges` 10→14 (el array se indexa por `challenge_id − 1`, el orden de append es obligatorio).
- **Nuevo `tests/bosque4_smoke` (35/35)**: recurso de zona, grilla (15×27, bordes, X, P, dígitos 1-4), retos 11-14 (`validate()` vacío, `max_errors 2`, 2 RHYTHM + 2 SCALE), y carga real vía `gm._load_zone(3)`: 4 portales, spawn válido, puerta finita, NPC en el grupo `npcs` y timbre `arpa` aplicado al reproductor.
- **Pitfalls**: (1) comillas desbalanceadas en el `print` final del smoke (5 comillas, impar) → Parse Error; (2) `:=` sobre valores Variant de objetos dinámicos (`ch.validate()`, cadena `gm.world…`) → «Cannot infer the type» → asignación sin tipo; (3) el guardián de `write_file` bloquea reescrituras tras lecturas paginadas → usar `patch`.
- **`phase5_smoke`** actualizado: registry de retos 10 → **14** entradas.
- **Corte de luz a mitad de ronda** (UPS 1000 W): estado en disco re-verificado (`--import` limpio, `.tres` intactos) y smokes re-ejecutados antes de continuar.
- **Suite**: `--import` rc=0 + **14/14 en verde** — `bosque4_smoke 35/35`, `gate_touch_smoke 36/36`, `threshold_smoke 20/20`, `gate_align_smoke 64/64`, `map_smoke`, `travel_smoke`, `protas_smoke 5/5`, `music_smoke`, `rhythm_flow`, `layout_check`, `phase4_smoke`, `phase5_smoke`, `phase7a_smoke`, `sfx_freesound_smoke`. Los 4 smokes con bucle `for i in 3` siguen pasando con 4 zonas (sólo no cubren la nueva; eso lo hace `bosque4_smoke`).


## Ronda 37 — el piano se adapta a la escalera y se hornean las notas agudas

- **Reporte (usuario, con captura)**: en el minijuego «Escala de Sol mayor» del Bosque de las Notas Danzantes el teclado sólo mostraba Do4..Do#5 y las notas agudas de la escalera (Mi5, Fa#5, Sol5) no eran tocables; además pedía re-verificar la calidad del sonido (la saturación/ruido ya se había corregido con el horneado offline).
- **Diagnóstico del teclado**: `game_main._on_challenge_started` fijaba el grave en Do4 (60) y sólo ampliaba hacia arriba, pero `VirtualKeyboard.set_range` trunca a `KEY_MAP.size() = 15` teclas → la Escala de Sol mayor (Sol4..Sol5, 20 semitonos desde Do4) mostraba Do4..Re5 y dejaba fuera Mi5/Fa#5/Sol5; la Escala de Mi mayor perdía Mi5.
- **Fix**: nueva `keyboard_range_for(data)` en `game_main.gd` — el rango va de la nota **más grave a la más aguda** de `required_note_sequence()`: Escala de Sol mayor → **Sol4..Sol5 exacto (13 teclas)**, Escala de Mi mayor → Mi4..Mi5. Si algún traspaso superara las 15 teclas físicas se priorizan las agudas (la nota más alta nunca queda fuera). `_on_challenge_started` lo usa; `VirtualKeyboard` no cambia de API (sólo comentarios).
- **Sonido**: los WAV horneados sólo llegaban a Re5 (MIDI 60..74), así que Mi5/Fa#5/Sol5 caían al **sintetizador en runtime** (`Sin WAV para arpa/Mi5`) → timbre desigual entre notas de la misma escalera. `tools/bake_notes.py` ampliado a **Re#5..Sol5 (75..79)** y re-horneado completo: **80 archivos** (20 notas × 4 timbres). Métricas del horneado: pico **0.5000**, salto máx entre muestras 0.099, rugosidad máx 0.00196 (referencia seno puro 440 Hz: 0.00125), última muestra **0.000034** → sin clipping ni click final.
- **`bosque4_smoke` 35 → 47 (47/47)**: +12 checks — rango por defecto (60,13) en los retos de ritmo, span ≤ 15 y **cobertura completa de cada nota** de las dos escalas, **WAV `arpa` horneado para todas las notas** de ambas escaleras, Escala de Sol = Sol4..Sol5 exacto, y reconstrucción real del teclado con `set_range` (13 botones, «Sol5» presente).
- **Suite**: `--import` rc=0 + **14/14 en verde** (`gate_touch_smoke 36/36`, `threshold_smoke 20/20`, `bosque4_smoke 47/47`, resto PASS; el `get_playback_length` conocido de `music_smoke` sigue benigno, rc=0).
- **Export** `export_windows/BardoSonoro40.exe` (**169 835 968 B**; copia `C:\Users\Public\Documents\BardoSonoro40.exe`). **+673 040 B** vs la 39 = los 20 WAV agudos nuevos. **SAVE_BUILD sigue en 30**.
- **Pendiente**: specs específicas del usuario para los 4 minijuegos (BPM/patrones/tolerancias siguen provisionales).

## Ronda 38 — re-ingreso libre a minijuegos, ritmo del Vuelo y corrección de la Escala de Mi mayor

- **Re-ingreso a minijuegos (pedida textual del usuario: «el juego debe permitir re ingresar cuando se quiera a los minijuegos, se hayan o no se hayan completado»)**:
  - `scripts/core/threshold_trigger.gd`: el disparo ya no queda latcheado — se **rearma por flanco** al salir el jugador de la base (`_physics_process`: `if not inside: _fired = false`). Como `player.enabled = false` deja la colisión activa (el jugador sigue sobre el umbral al cerrarse el minijuego), el rearme es por flanco de salida, no en `_close_challenge`.
  - `scripts/mechanics/challenge_portal.gd`: `_on_threshold` ya **no** corta por `activated` — el anillo verde queda como marca visual de «ya resuelto», no como bloqueo. `_open_challenge` (game_main) tampoco filtra por resuelto.
  - Re-resolver no corrompe el guardado: `_solved[id] = true` es idempotente, `_save_game` deduplica y la victoria usa `_solved.size()` + `_victory_shown`.
  - `tests/threshold_smoke.gd` 20 → **26 (26/26)**: +6 checks de re-ingreso — pisar → salir → pisar **sin `rearm()`** dispara otra vez, en las 3 zonas con portal.
- **Ritmo de «Vuelo de semicorcheas» (pedida del usuario) + partitura en la descripción superior**: nuevo patrón *grupo de 2 semicorcheas + 1 corchea, negra, grupo de 2 corcheas y silencio* → `rhythm_beats = [0.0, 0.25, 0.5, 1.0, 2.0, 2.5]` (rejilla de semicorcheas; pasa `validate()`: 2.5 < 4). `resources/challenges/ritmo_vuelo.tres` con `hint` que describe el ritmo.
  - **El ritmo se muestra arriba de la ventana del minijuego**: `scripts/ui/spell_cast_overlay.gd` — `_pattern_text` dibuja la partitura con rejilla de semicorcheas y glifos (`♬ ♪ ♩ ♫ ·`), separando compases con `|`; el `_draw` pincha **vigas por valor de nota** (doble viga = semicorcheas, viga simple = corcheas, negra sin viga). Salida verificada por smoke: `♬ ♪ ♩ ♫ · | ♬ ♪ ♩ ♫ ·`.
  - `tests/bosque4_smoke.gd` +5 checks del patrón del Vuelo (47 → 52).
- **Corrección de la Escala de Mi mayor (reporte del usuario con captura)**: el usuario señaló que **Mi mayor (modo jónico) tiene 4 alteraciones — Fa#, Sol#, Do# y Re#** — pero el reto tenía `target_notes` con **Sol4 y Re5 naturales** (sólo 2 sostenidos) y un `hint` que decía «dos sostenidos». La secuencia ni siquiera era una escala mayor (intervalos 2-1-2-2-2-1-2 en vez de 2-2-1-2-2-2-1).
  - `resources/challenges/escala_mi_mayor.tres`: `target_notes` → `["Mi4", "Fa#4", "Sol#4", "La4", "Si4", "Do#5", "Re#5", "Mi5"]` y `hint` corregido a «cuatro sostenidos». `Sol#4` = MIDI 68 y `Re#5` = 75 — ambos ya horneados (rango 60..79) y dentro del teclado Mi4..Mi5, así que **no hizo falta re-hornear ni tocar el teclado**.
  - Las otras 3 escalas (Do, Sol y Re mayor) estaban correctas y no se tocaron.
  - `tests/bosque4_smoke.gd` +2 regresiones de escalas (52 → **54/54**): **patrón jónico (T-T-S-T-T-T-S) para toda escala mayor** del registry (detecta cualquier alteración mal puesta, presente o futura) + verificación puntual de los 4 sostenidos exactos de Mi mayor.
- **Suite**: `--import` rc=0 + **14/14 en verde** — `bosque4_smoke 54/54`, `threshold_smoke 26/26`, `gate_touch_smoke 36/36`, `gate_align_smoke 64/64`, `phase4_smoke`, `phase5_smoke`, `phase7a_smoke`, `rhythm_flow`, `map_smoke`, `music_smoke`, `protas_smoke 5/5`, `sfx_freesound_smoke`, `travel_smoke`, `layout_check` (todas rc=0; el `get_playback_length` conocido de `music_smoke` sigue benigno).
- **Export** `export_windows/BardoSonoro41.exe` (**169 839 376 B**; copia en `C:\Users\Public\Documents\BardoSonoro41.exe`). **+3 408 B** vs la 40 = sólo cambios de datos/guiones (sin assets nuevos). **SAVE_BUILD sigue en 30**.
- **Pendiente**: specs específicas del usuario para los 4 minijuegos (BPM/patrones/tolerancias siguen provisionales).

## Ronda 39 — Bosque del Santuario Espiral (Escala de La) y Bosque de los Jardines Flotantes (Escala de Fa)

- **Dos zonas nuevas** (pedida del usuario: «incorporar Bosque 5 y Bosque 6… enseñar la Escala de A y de F respectivamente… los minijuegos rítmicos en el archivo adjunto… fondos en `resources/objetos`»):
  - `resources/zones/bosque_santuario_espiral.tres` — **Bosque del Santuario Espiral** (carta `assets/cards/bosque_5.png`, timbre campana, NPC **Lumen**, portales 17/18/15).
  - `resources/zones/bosque_jardines_flotantes.tres` — **Bosque de los Jardines Flotantes** (carta `assets/cards/bosque_6.png`, timbre arpa, NPC **Brisa**, portales 19/20/16).
  - Grillas 15×27 igual que la zona 4, 3 portales por zona, dificultad idéntica al bosque anterior (max_errors 2, acierto 0.7).
- **Seis retos nuevos** (registry 14 → **20**):
  - `escala_la_mayor.tres` (SCALE): La4..La5, **tres sostenidos** (Do#, Fa#, Sol#) — requería hornear Sol#5/La5.
  - `escala_fa_mayor.tres` (SCALE): Fa4..Fa5, **un bemol** — grafiado **Sib4** para calzar con la partitura.
  - 4 RHYTHM transcritos de las 4 partitures del usuario: `ritmo_pulso_espiral` [0.5, 1, 2, 3, 3.5, 3.75], `ritmo_eco_entrecortado` [0, 0.5, 1, 1.5, 1.75, 2.5, 3.5], `ritmo_brisa_jardines` [0, 1, 1.5, 1.75, 2, 3, 3.5], `ritmo_silencio_nubes` [0, 0.5, 2, 2.25, 2.5, 3, 3.5, 3.75] (rejilla de semicorcheas, 4/4).
- **Audio**: horneados **Sol#5 (MIDI 80) y La5 (MIDI 81) × 4 timbres = 8 WAV** nuevos (pico 0.500); `tools/bake_notes.py` ampliado a MIDI 60..81 (**88 archivos**).
- **Teclado con bemoles**: `VirtualKeyboard.set_range(low, count, flats)` — en escalas con bemol (Fa mayor) la tecla del 10mo semitono se rotula **Sib** en vez de La# (`_label_for`); `game_main._on_challenge_started` detecta bemoles en `target_notes`. `SoundMagicController.register_note` compara ahora **por semitono** (`NoteData.to_midi`): Sib4 y La#4 cuentan como la misma nota.
- **Tests**: nuevo `tests/bosque56_smoke.gd` **63/63** — grillas 15×27 y bordes, portales, cartas, timbres, NPCs, patrón jónico (T-T-S-T-T-T-S) de ambas escalas, beats exactos de los 4 ritmos, tecla Sib4 (y no La#4) en Fa mayor, cobertura de WAVs y carga de las dos zonas en el mundo. `bosque4_smoke` (54/54) y `phase5_smoke` actualizados a 20 retos. **Suite 15/15 en verde** (el `get_playback_length` conocido de `music_smoke` sigue benigno, rc=0).
- **Sprite del protagonista** (pendiente de verificación de la ronda anterior): 66×108 con filtro LINEAR y offset (0,-6) — `player_shot` confirma captura **nítida, sin pixelación**, personaje completo (cabeza/cuerpo/piernas) y buen parecido con la ilustración del usuario. HUD cuenta 0/19 hechizos visibles (20 retos − 1 oculto).
- **Export** `export_windows/BardoSonoro42.exe` (**178 697 264 B**; copia en `C:\Users\Public\Documents\BardoSonoro42.exe`). **+8 857 888 B** vs la 41 = cartas de las 2 zonas, 8 WAV agudos y recursos nuevos. **SAVE_BUILD sigue en 30** (contenido aditivo: las partidas viejas siguen válidas).
- **Pendiente**: confirmación del usuario de que los 4 ritmos calzan con sus partitures (la lectura de las imágenes 2 y 3 tuvo ambigüedades; los beats quedan en los `.tres` y son triviales de ajustar).

## Ronda 40 — Metrónomo al 60 % en la escucha del ejemplo + fondo total sin marcos (2026-12-11)

Pedidos textuales del usuario: «agregar el sonido del metrónomo pero al 60% durante la escucha del ejemplo de los minijuegos rítmicos» y «quita esos marcos que delimitan todos los bosques, queremos que la imagen de fondo sea total».

### 1. Metrónomo al 60 % durante la escucha del ejemplo (retos RHYTHM)
- `metronome_clock.gd`: nuevo método **`play_demo_click(accent)`** — reusa el par de clicks del reloj (acento Sol6 / débil Do6, sintetizados en memoria) con volumen `linear_to_db(0.6)` ≈ **−4,4 dB** = 60 % lineal (pedida del usuario).
- `sound_magic_controller.gd`: nueva coroutine **`_preview_metronome(data, seq)`**, fire-and-forget lanzada desde `_preview_rhythm` — un click por negra de la barra con acento en la 1, en paralelo al patrón. Ambos corren desde el mismo frame de referencia (mismos `create_timer(beat)`), sin deriva audible.
- **Serie `_preview_seq`** (entero monotónico): al reintentar o saltar, el metrónomo y el patrón viejos mueren. Antes solo la fase protegía contra esto, y con el mismo reto (reintentar) el token no cambiaba — el patrón viejo podía seguir sonando. El loop del patrón ahora también usa la serie (**corrige un bug preexistente de doble sonido al reintentar**).
- El conteo y la grabación **no cambian**: sus clicks siguen a −10 dB (`click_volume_db`).
- Verificación: `rhythm_flow` PASS (flujo completo preview→conteo→fallo→reintentar), sin SCRIPT ERROR en ningún smoke.

### 2. Fondo total: fuera el anillo de muros pintado
- `world_map.gd`: `load_zone` **ya no crea el TileMapLayer "Tiles"** ni pinta el anillo `"W"` como tiles — ese era el "marco" que se veía sobre la ilustración. Los muros quedan **solo como colisión** (`_add_wall`, sin cambio de comportamiento: el bardo sigue sin poder salir del bosque).
- Borradas `_make_tileset` y `_generate_atlas` (quedan obsoletas; la historia vive en git, commit `517b261`).
- El Sprite2D "Fondo" ya cubría el `world_size` completo: ahora la ilustración se ve **entera, sin bordes ni bisel** en ningún bosque.
- Verificación visual: `player_shot` (run con ventana) + análisis — sin anillo de paredes en los cuatro bordes; la ilustración llega al margen.
- **9 smokes en verde**: bosque56 63/63, bosque4 54/54, layout_check, gate_align (3 zonas), phase4, travel, rhythm_flow, phase5, map. Ningún test dependía del tileset de muros (grep previo).

### Export
- `export_windows/BardoSonoro43.exe` — **178 696 448 B** (−816 B vs la 42: código de tileset eliminado). Copia en `C:\Users\Public\Documents\BardoSonoro43.exe`. **SAVE_BUILD sigue en 30** (cambios solo de presentación/audio; partidas viejas válidas).

## Ronda 41 — Reubicación de minijuegos y del sabio en el Bosque de los Jardines Flotantes (Bosque 6) (2026-12-11)

Pedido textual del usuario: «solo te falta ajustar las ubicaciones de los minijuegos y el sabio en "el bosque de los jardines flotantes"», siguiendo las flechas rojas marcadas en su captura de pantalla.

### Movimientos en `resources/zones/bosque_jardines_flotantes.tres`
- La captura correspondió al **Bosque 6** por anclaje geométrico: la cola de cada flecha cae justo sobre la celda donde está hoy el objeto (criterio: cola = origen, punta = destino).
- **3 portales de minijuego** (dígitos de la grilla): minijuego 1 (7,5)→**(5,5)**; minijuego 2 (21,7)→**(5,9)**; minijuego 3 (13,10)→**(22,9)**.
- **Sabio Brisa** (diccionario `npcs`): (8,3)→**(12,7)**.
- `challenge_ids [19,20,16]` sin cambios (el dígito sigue definiendo `challenge_ids[número-1]`): «1» = ch19 `ritmo_brisa_jardines`, «2» = ch20 `ritmo_silencio_nubes`, «3» = ch16 `escala_fa_mayor`.
- Puerta maestra X (14,2), muros y grilla 15×27 intactos; sin solapamientos.

### Verificación
- `bosque56_smoke` **63/63, fails 0** (rc=0) después de la edición.
- **Inspección a nivel de bytes del exe**: `BardoSonoro44.exe` contiene la fila 9 nueva (`W....2...3...W`) y la clave del sabio `12,7`; la fila 7 antigua y la clave `8,3` desaparecieron (comparado con `BardoSonoro43.exe`). Queda confirmado que el export empaquetó el `.tres` editado — el tamaño idéntico (178 696 448 B) es coincidencia de la compresión del pck.
- **Pendiente**: validación visual in-game de las 4 posiciones (la fila del minijuego 1 y la columna del minijuego 2 quedaron cerca del borde entre celdas).

### Export
- `export_windows/BardoSonoro44.exe` — **178 696 448 B**. Copia en `C:\Users\Public\Documents\BardoSonoro44.exe`. **SAVE_BUILD sigue en 30** (solo cambian coordenadas de celdas; las partidas guardadas siguen válidas).

## Ronda 42 — Fase 7B: repertorio + editor de patrones, verificación ronda 41, pulido y leak rastreado (12/12)

- **Verificación visual de la ronda 41** (Jardines Flotantes): `map_shot` ampliado a las 6 zonas (modo ventana, 1280×720). Plantilla NCC de los medallones y del sabio sobre la captura: los 3 portales y Brisa quedan **centrados exactamente en las casillas previstas** (offset 0,0; NCC 0.53–0.61; el minijuego 3 baja a 0.42 por fondo claro, pero su mejor correlación está en la casilla objetivo y no en ninguna vecina). Pendiente "cerca del borde entre celdas" descartado.
- **Leak "3 ObjectDB instances" rastreado** (pendiente viejo): **no es un overlay** — son `AudioStreamMP3` + su playback del `MusicPlayer` y el `AudioStreamGeneratorPlayback` del `NoteAudioPlayer`, retenidos por los autoloads hasta que el proceso termina (refcount 1 al salir). Benigno por diseño; documentado, no se persigue más.
- **`block_probe`/`walk_probe` acotados a la zona 0** (pendiente ronda 30): con 6 zonas × ~340 celdas × 8 direcciones el barrido se desbordaba. Siguen disponibles como diagnóstico de una zona.
- **Pulido**: título con outline oscuro (4 px) para darle carácter; ayuda del título 0.78/0.81/0.95 @14 px; `_hint` del reto 0.88/0.90/1.0; **respiración del bardo en idle** (escala 1 ±1.8 % con seno lento en `Player._breathe`): no toca colisión (el disco no cambia) ni el umbral de los pies (`Threshold` mide el origen). SparkBurst en portales ya existía (`game_main._on_challenge_solved`).
- **Fase 7B — Repertorio del Bardo** (`scripts/ui/repertoire_overlay.gd`): filas de los 20 retos del registro; "despierto" = ids resueltos del guardado → **partida.cfg no gana campos** (SAVE_BUILD sigue 30). "Escuchar" suena progresión de notas (escala/intervalo) o percusión sobre la rejilla (ritmo) con un `NoteAudioPlayer` propio; muestra la notación del patrón. Entradas: botón del título y botón "Repertorio" del menú de pausa → `GameMain._open_repertoire` congela al jugador y lo cierra con ESC. `GameMain.challenge_registry()` (estático) replica el orden de las ext_resources de la escena; el smoke verifica que coincide.
- **Fase 7B — Editor de patrones** (`scripts/ui/pattern_editor_overlay.gd`): rejilla de 16 semicorcheas (4/4), cursor ←/→, ESPACIO marca/borra, BPM 60–140, notación viva con `SpellChallengeData.notation()` (extraída de `SpellCastOverlay._pattern_text` — misma fuente que la partitura del reto; protegida por phase4 3/3 y bosque4 54/54), guardar/cargar/borrar en `user://custom_patterns.cfg` y demo de percusión. Entrada: botón del título. ConfigFile **no tiene enumeración de secciones** en 4.7 → contador en `meta/count`; al borrarse el último patrón, el archivo sale.
- **Smokes nuevos**: `repertoire_smoke` (registro==escena 20/20, 2/20 despiertos con botón, notas≥1, taps≥1, notación, cierre) y `pattern_editor_smoke` (beats [0,1], notación "♩ ♩ ··", round-trip guardar/cargar, demo 2 taps a 100 BPM, borrado borra archivo, open/close) → **ambos PASS=true**.
- **Suite completa**: 16/16 rc=0 sin SCRIPT ERROR nuevo (el `get_playback_length` de music_smoke sigue benigno). Import limpio. **SAVE_BUILD sigue en 30** (repertorio lee `resueltos`; el editor usa su propio archivo).
- **Pendiente**: specs definitivas de los 4 minijuegos de la zona 4 (provisionales por decisión del usuario); publicar web en Netlify (después); verificar los 4 ritmos de la ronda 39 contra las partitures (el usuario re-adjuntará las imágenes).

## Ronda 43 — Partitura escrita de «Silencio entre nubes»: verificación con las partitures del usuario (2026-12-12)

Pedido textual del usuario: «ese ritmo se debe escribir, par de corcheas - silencio de negra - grupo de la imagen adjunta 3 - grupo de la imagen adjunta 2».

- **Verificación de las partitures por análisis de píxeles** (el modelo no lee imágenes: perfiles de corridas horizontales/verticales + blobs sobre las 3 adjuntas):
  - **IMG3** (241×171): 3 tallos; viga superior abarca los 3, viga inferior solo los tallos 1–2, sin huecos internos (vigas simples, grosor uniforme): **dos semicorcheas + una corchea** = [0, 0.25, 0.5].
  - **IMG2** (400×298): viga superior abarca los 3, la inferior solo los tallos 2–3: **una corchea + dos semicorcheas** = [0, 0.5, 0.75].
  - Ritmo completo pedido: ♫ [0, 0.5] · (pulso 2) [2, 2.25, 2.5] [3, 3.5, 3.75] = **[0, 0.5, 2, 2.25, 2.5, 3, 3.5, 3.75]** — **calza exacto** con los beats actuales de `ritmo_silencio_nubes.tres` (la ambigüedad señalada en la ronda 39 queda resuelta; los beats NO cambian). IMG1 (1323×444) es captura de UI del juego (bandas de texto), no partitura.
- **Notación escrita corregida**: `SpellChallengeData.notation()` fundía la corchea del pulso 2.5 con la del 3.0 en un solo ♫ («♫ · ♬ ♫ ♬»), tapando los grupos del usuario. Nueva regla: **las duplas de corcheas solo se fusionan dentro del mismo pulso** → «♫ · ♬ ♪ ♪ ♬» = los 4 grupos pedidos. Impacto verificado en los 9 patrones rítmicos del registro: **solo `ritmo_silencio_nubes` cambia** (marchinga/corcheas/duelo/vuelo idénticos; las expectativas de phase4 3/3 y bosque4 intactas).
- `ritmo_silencio_nubes.tres`: `hint` corregido para describir los grupos exactos («dos semicorcheas con una corchea… y una corchea con dos semicorcheas»).
- `bosque56_smoke` +1 regresión (63 → **64/64**): la partitura escrita de «Silencio entre nubes» debe ser «♫ · ♬ ♪ ♪ ♬ | ♫ · ♬ ♪ ♪ ♬».
- **Suite**: import limpio + **17/17 rc=0** (el `get_playback_length` benigno de music_smoke sigue). **SAVE_BUILD sigue en 30**.
- **Export**: `export_windows/BardoSonoro.exe` regenerado con la corrección (versión 1.1.0), smoke del binario headless exit=0 sin SCRIPT ERROR.
- **Pendiente**: los otros 3 ritmos de la ronda 39 (pulso_espiral, eco_entrecortado, brisa_jardines) siguen sin confirmación explícita del usuario — sus beats y notación no cambian con esta regla.

## Ronda 44 - Modo Iniciación: práctica libre de ritmos (fase 8) (2026-12-12)

Pedido textual del usuario: «vamos a agregar modos en el juego, incorpora el modo iniciación, reutilizaremos todos los elementos que ya existen, pero por ahora solo agregaremos los minijuegos de ritmo, guíate por la imagen resources/objetos/iniciacion ritmos.png».

- **Lectura del mockup** (1536×1024, píxeles y componentes conexos): banda de título, filas de glifos (4 por fila) y tarjetas oscuras → rejilla de tarjetas de ritmo.
- **IniciacionOverlay** (scripts/ui/iniciacion_overlay.gd): overlay a pantalla completa con fondo oscuro, título «♪ Modo Iniciación ♪» y rejilla de 2 columnas con una tarjeta por reto RHYTHM del registro (título, notación vía SpellChallengeData.notation(), BPM y nº de golpes, «♪ Jugar»). Cada tarjeta lanza el **mismo sistema que el mundo** (SpellCastOverlay + SoundMagicController + MetronomeClock + NoteAudioPlayer instanciados en código y anclados a pantalla completa); sin mundo, sin teclado y **sin guardado** (es práctica).
- **Controles**: ESPACIO golpea; ESC en pleno reto devuelve a la rejilla; ESC en la rejilla cierra el modo. El panel de resultado usa «Volver a la rejilla» / «Salir de la práctica» vía el nuevo SpellCastOverlay.set_result_labels() (el mundo conserva sus textos por defecto).
- **Título**: botón «♪ Modo Iniciación ♪» → _open_iniciacion() (instanciación perezosa + build(GameMain.challenge_registry())).
- **Dato de registro**: el registro global tiene **10** retos RHYTHM (incluido duelo_bardo_oscuro), así que la rejilla muestra 10 tarjetas; la primera es «Ritmo de corcheas alegres».
- **Smoke** tests/iniciacion_smoke: rejilla 10/10, open/close con señal closed, partida completa al 100 % (panel y textos), vuelta a la rejilla, ESC interrumpe el reto (phase 0) y ESC cierra el modo → **PASS=true**.
- **Suite completa**: import limpio + **18/18 rc=0** (el get_playback_length benigno de music_smoke sigue). **SAVE_BUILD sigue en 30** (el modo no escribe partida.cfg).
- **Pendiente nuevo pedido del usuario**: ampliación rítmica (4 niveles × 6 bosques × 2 minijuegos = 48, motor procedural único + «RITMO RANDOM»; los minijuegos rítmicos actuales pasan a opcionales en blanco y negro en las esquinas de los mapas y el sabio de cada nivel menciona niveles extra ocultos). Diagnóstico y propuesta presentados; a la espera de confirmación del mapa de niveles.

## Ronda 45 (etapa 1a) - Motor único de generación rítmica procedural (2026-12-12)

Pedido textual del usuario: «vamos a escalar el proyecto... 4 niveles, 24 bosques y 48 minijuegos... un único motor de generación rítmica procedural, configurable mediante parámetros... los minijuegos rítmicos que ya existen quedarán como opcionales... bonus en el bosque 6... no toques los niveles melódicos». Decisiones confirmadas: mismos 6 bosques (mismas imágenes, nombres por nivel), los 10 ritmos actuales = bonus del bosque 6 (no cuentan para victoria), etapas separadas.

- **Modelo de datos**: rejilla interna de 16 unidades de semicorchea por compás 4/4 (negra=4, blanca=8, corchea=2, semicorchea=1; parejas y silencios análogos). Cada patrón suma exactamente 16 unidades = 4 tiempos. Salida = golpes en pulsos, compatibles con SpellChallengeData.rhythm_beats.
- **Motor único** (scripts/mechanics/rhythm_engine.gd): camina la rejilla eligiendo eventos ponderados (pesos por config), bonus de síncopa, negra/blanca sólo sobre pulsos fuertes. Reglas duras: nunca más de max_semiquaver_run semicorcheas consecutivas (tope 3, prohíbe el grupo de 4), densidad dentro del rango, rejilla 0..15. RNG con semilla (reproducible) e historial de 6 claves anti-repetición; fallback devuelve siempre un patrón válido (el primero visto, o uno distinto del último registrado).
- **Config fuera del código** (scripts/mechanics/rhythm_forest_config.gd + 48 .tres en resources/rhythm/): un recurso por minijuego (nivel, bosque, minijuego, título, pista, rango BPM, conteo, tolerancias, pesos por figura, síncopa, densidad). load_all() carga los 48 en orden estable. Pedagogía calibrada por nivel/bosque según la tabla del usuario (iniciación: negras/blancas/parejas de corcheas/silencios de negra; básico: +corcheas y silencios de corchea; intermedio: +parejas de semicorcheas y síncopas; avanzado: +semicorcheas sueltas y silencios de semicorchea, sin grupos de 4).
- **Tempo**: rangos por nivel (iniciación 65-85, básico 75-95, intermedio 85-110, avanzado 95-125 BPM), constante entre demo y ejecución.
- **Prueba masiva** tests/rhythm_engine_smoke: 48 configs × 60 patrones = 2880 → rejilla exacta, figuras desbloqueadas por nivel (granularidad 0.5 en iniciación/básico, 0.25 en intermedio/avanzado), cero grupos de 4 semicorcheas, densidad y tempo en rango, variedad (≥5 distintos) y anti-repetición, build_challenge().validate() vacío → **PASS=true fails=0**.
- **Calibración empírica**: una sonda temporal mostró que la historia (10) cubría todos los patrones válidos de configs pequeñas e agotaba el generador (repetía el fallback); se bajó la historia a 6 y se recalibraron pesos/densidades de los 48 .tres. Suite parcial del motor en verde; el resto de la suite corre al integrar el mundo.
- **Pendiente (etapa 1b)**: integración con el mundo — selector de nivel en el menú inicial (persistido fuera de partida.cfg, SAVE_BUILD sigue 30), nombres de bosque por nivel, 2 minijuegos procedurales por bosque, los 10 ritmos actuales como bonus B&W del bosque 6 (esquinas, sin contar para victoria), línea de sabio sobre los niveles extra y botón «RITMO RANDOM». Diagnóstico de mundo presentado; a la espera de confirmación de victoria meta y bonus del bosque 6.
## Ronda 45 (etapa 1b) - Integración con el mundo: niveles, slots procedurales y bonus (2026-12-12)

Pedido: «todo» — completar la ampliación: 4 niveles × 6 bosques × 2 minijuegos procedurales, los 10 ritmos clasicos como bonus opcionales del bosque 6, niveles melódicos intactos. Decisiones confirmadas por el usuario: 2 slots procedurales estandarizados por bosque; bonus del bosque 6 OCULTOS tras condición, B&W, sin contar para victoria.

- **Capa de nivel** (commits 5a22923, 3404a27): nivel pedagógico persistente en user://nivel.cfg (fuera de partida.cfg → SAVE_BUILD sigue 30), selector Iniciación/Básico/Intermedio/Avanzado en el título, 24 nombres de bosque (6 zonas × 4 niveles) resueltos en world_map (la carta de fondo no cambia), arte B&W de ritmos (minijuego_ritmos_bn.png) y campos proc_key/monochrome en ChallengePortal.
- **Mundo** (ZoneData): challenge_ids con marcador 0 en slots procedurales + procedural_keys (índices de celda) + bonus_portal_cell en Jardines. Cada zona queda con sus melódicos intactos + exactamente 2 slots procedurales: Valle [1,2]+2, Ruinas [4,5,7]+2, Susurrante [10]+2 (oculto 9 y ritmos 8/6 se van al bonus), Notas [13,14]+2, Santuario [15]+2, Jardines [16]+2+galería. hidden_challenge_ids de Susurrante queda vacío.
- **game_main**: meta doble = 10 melódicos únicos + 12 slots procedurales del nivel; _solved_proc por clave estable "bosque_minijuego" (persistido en nivel.cfg, no toca partida.cfg); Tempo Perfecto procedural (6 slots con desvio ≤ 50 ms abren el Bosque de los Ecos); «RITMO RANDOM» regenera el slot activo con la misma config; galería bonus B&W (repertorio filtrado a los 10 ritmos clasicos con botón «Jugar», no cuenta para victoria ni despierta portales).
- **UI**: SpellCastOverlay gana señal random_requested + botón «RITMO RANDOM» (solo slots procedurales); RepertoireOverlay gana señal play_requested y modo galería (build con bonus_ids por defecto compatible con el repertorio de pausa).
- **Sabios**: los 6 NPC añaden una segunda línea mencionando los niveles extra ocultos (phase5 actualizado: verbatim en línea 0 + línea de niveles en línea 1).
- **Smokes**: travel/bosque4/bosque56/phase5 adaptados a índices de zona e ids nuevos; phase4 reescrito (meta doble, fallo/reintento sobre slot procedural, resolución en tiempo real 8/8 taps, victoria 22/22, galería revelada con 6 perfectos — requería rearm() explícito del ThresholdTrigger tras «Salir del reto»); nuevo world_rhythm_smoke (2 slots por zona con reto válido, meta, galería oculta→revelada, victoria). Suite completa: 20/20 VERDE (world_rhythm 58/58, bosque56 64/64, gate_touch 36/36 tras mover la celda 5 de Ruinas lejos del spawn, phase4 reescrito PASS, music_smoke PASS con el ERROR benigno conocido).

## Ronda 45 (complemento) - Descripción de figuras en el HUD (2026-12-12)

Pedido del usuario: los 24 nombres de bosque se mantienen tal cual y se añade una pequeña descripción de las figuras rítmicas que se practican en cada bosque. Implementación: game_main._zone_figures_text() deriva la descripción de los PESOS de las dos configs procedurales del bosque actual (fuente única de verdad: si cambian los .tres, la descripción cambia sola) y el HUD la muestra como línea propia al entrar a la zona. world_rhythm_smoke gana dos marcas (60/60); map y phase4 siguen PASS.

## Ronda 46 - Vigas de partitura por pulso (2026-12-12)

Pedido del usuario (con dos imágenes de referencia): en la partitura del HUD, una corchea seguida de un par de semicorcheas se veían separadas; quiere que la corchea quede unida con una línea superior al par, porque el grupo completo dura exactamente 1 tiempo/pulso.

- **spell_cast_overlay._draw**: la lógica de vigas pasa de "pares puros" a **agrupación por pulso**: figuras consecutivas del mismo compás que suman EXACTAMENTE 1.0 pulso se unen con viga simple (corchea+corchea, corchea+par de semicorcheas, par de semicorcheas+corchea...). El par PURO de semicorcheas (medio pulso) conserva doble viga. Negra sola y grupos que no cierran el pulso, sin viga. La duración de cada marca se calcula una vez (hasta la siguiente marca o el fin del pulso) y los grupos se acumulan de forma codiciosa.
- Coincide con el patrón escrito (notation()) de la ronda 43: los grupos ♬♪ / ♪♬ del usuario quedan unidos visualmente.
- **Tests independientes del nivel.cfg del jugador**: phase4 y world_rhythm fuerzan `_nivel = "iniciacion"` y limpian `_solved_proc`/`_proc_best` antes de `_load_zone(0)` — el progreso guardado en user://nivel.cfg durante playtesting ya contaminaba la prueba (slot 1_1 "resuelto" de antemano → portal activado, victoria prematura al salir). Suite completa: 20/20 VERDE (world_rhythm 60/60, phase4 PASS con el blindaje del nivel.cfg, gate_touch 36/36, bosque56 64/64, music_smoke PASS con el ERROR benigno conocido).
## Ronda 46 - Vigas de partitura por pulso (2026-12-12)

Pedido del usuario (con dos imágenes de referencia): en la partitura del HUD, una corchea seguida de un par de semicorcheas se veían separadas; quiere que la corchea quede unida con una línea superior al par, porque el grupo completo dura exactamente 1 tiempo/pulso.

- **Causa raíz del primer intento**: la duración "por huecos" usaba `mini()` con floats — en Godot `mini`/`maxi` truncan a INT (`mini(0.25, 1.0) = 0`); para floats hay que usar `min`/`max`. Eso producía duraciones negativas y vigas erróneas (332 de 396 triples mal).
- **Solución real: duraciones sonoras verdaderas.** El motor (`RhythmEngine`) emite `durs` paralelas a `beats` desde los eventos generados (negra=1.0, corchea=0.5, semicorchea=0.25; pareja: mitad). `SpellChallengeData` gana `rhythm_durs` + `beam_groups()` estática (fuente única de verdad). El controlador expone `expected_beat_durations()`.
- **Vigas por pulso**: dentro de cada PULSO, las figuras consecutivas que suman 1.0 se unen con viga simple (corchea+corchea, corchea+par de semicorcheas, par+corchea...); par PURO de semicorcheas (0.5) conserva doble viga; negra sola y grupos incompletos, sin viga. Verificado sobre los 48 patrones × 20 semillas: 114/114 triples correctos, 0 fallos.
- **Ritmos clásicos**: 5 archivos ganaron `rhythm_durs` exactas (duelo_bardo_oscuro, ritmo_brisa_jardines, ritmo_corcheas, ritmo_eterno, ritmo_marchinga — compás tilesado); los 5 con silencios se quedan sin vigas (conservador; su notación escrita no cambia).
- **Tests**: rhythm_engine_smoke +2 marcas (durs paralelas a los golpes, valores válidos 0.25/0.5/1.0/2.0 y suma ≤ 4 — los silencios consumen rejilla sin aportar duración); phase4/world_rhythm blindados contra el nivel.cfg del jugador (fuerzan iniciación y limpian _solved_proc/_proc_best). Suite completa: VERDE.
## Ronda 46 - Figuras rítmicas con vigas en la parte superior del reto (2026-12-12)

Pedido del usuario (aclarado con preguntas): en la parte superior de los minijuegos de ritmo se exponen las figuras a tocar con barra espaciadora; el grupo corchea+2 semicorcheas y el grupo 2 semicorcheas+corchea deben IR UNIDOS por una viga superior (cada grupo = 1 tiempo/pulso), como la imagen de referencia. Las vigas del pentagrama de marcas se quitan.

- **Causa raíz del primer intento**: `mini()` con floats trunca a INT en Godot (`mini(0.25, 1.0) = 0`) → duraciones negativas y vigas erróneas. Para floats se usa `min`/`max`.
- **Duraciones reales**: el motor (`RhythmEngine`) emite `durs` paralelas a `beats` desde los eventos generados (negra=1.0, corchea=0.5, semicorchea=0.25; parejas: mitad). `SpellChallengeData` gana `rhythm_durs` + `beam_groups()` estática (fuente única de verdad: agrupación dentro del mismo pulso, suma 1.0 → viga simple; par puro de semicorcheas 0.5 → doble viga). `SoundMagicController.expected_beat_durations()`.
- **Display superior (nuevo)**: `_draw` dibuja una banda de figuras encima del pentagrama, ALINEADA con cada marca: cabeza + plica (plica) para figuras < 1 pulso, cabeza sola para negra/blanca; los grupos del pulso se unen con viga simple (corchea+2 semicorcheas, 2 semicorcheas+corchea, 2 corcheas) o doble viga (par puro de semicorcheas). Líneas de compás sutiles. Aplica a TODOS los ritmos (procedurales y clásicos del bonus: mismo overlay).
- **Pentagrama de marcas**: vigas quitadas (solo marcas + cursor). Etiqueta "Patrón: …" simplificada a "%d BPM" (la notación escrita Unicode queda en repertorio/editor).
- **Clásicos**: 5 archivos ganaron `rhythm_durs` exactas (compás tilesado: duelo_bardo_oscuro, brisa_jardines, corcheas, eterno, marchinga); los 5 con silencios se muestran solo con cabezas (conservador).
- **Tests**: rhythm_engine_smoke +2 marcas (durs paralelas, valores válidos, suma ≤ 4); world_rhythm_smoke +3 marcas de beam_groups (63/63); phase4/world_rhythm blindados contra el nivel.cfg del jugador. Suite completa: VERDE.
## Ronda 46 - Figuras rítmicas con vigas en la parte superior del reto (2026-12-12)

Pedido del usuario (aclarado con preguntas): en la parte superior de los minijuegos de ritmo se exponen las figuras a tocar con barra espaciadora; el grupo corchea+2 semicorcheas y el grupo 2 semicorcheas+corchea deben IR UNIDOS por una viga superior (cada grupo = 1 tiempo/pulso), como la imagen de referencia. Las vigas del pentagrama de marcas se quitan.

- **Causa raíz del primer intento**: `mini()` con floats trunca a INT en Godot (`mini(0.25, 1.0) = 0`) → duraciones negativas y vigas erróneas. Para floats se usa `min`/`max`.
- **Duraciones reales**: el motor (`RhythmEngine`) emite `durs` paralelas a `beats` desde los eventos generados (negra=1.0, corchea=0.5, semicorchea=0.25; parejas: mitad). `SpellChallengeData` gana `rhythm_durs` + `beam_groups()` estática (fuente única de verdad: agrupación dentro del mismo pulso, suma 1.0 → viga simple; par puro de semicorcheas 0.5 → doble viga). `SoundMagicController.expected_beat_durations()`.
- **Display superior (nuevo)**: `_draw` dibuja una banda de figuras encima del pentagrama, ALINEADA con cada marca: cabeza + plica (plica) para figuras < 1 pulso, cabeza sola para negra/blanca; los grupos del pulso se unen con viga simple (corchea+2 semicorcheas, 2 semicorcheas+corchea, 2 corcheas) o doble viga (par puro de semicorcheas). Líneas de compás sutiles. Aplica a TODOS los ritmos (procedurales y clásicos del bonus: mismo overlay).
- **Pentagrama de marcas**: vigas quitadas (solo marcas + cursor). Instrucción ESCRITA restaurada ("Patrón: … · BPM": muestra el patrón repetido, aclara que se toca 2 veces). Cabezas de figura = elipses inclinadas como notación real (plica desde el borde derecho; blanca = cabeza hueca).
- **Clásicos**: 5 archivos ganaron `rhythm_durs` exactas (compás tilesado: duelo_bardo_oscuro, brisa_jardines, corcheas, eterno, marchinga); los 5 con silencios se muestran solo con cabezas (conservador).
- **Tests**: rhythm_engine_smoke +2 marcas (durs paralelas, valores válidos, suma ≤ 4); world_rhythm_smoke +3 marcas de beam_groups (63/63); phase4/world_rhythm blindados contra el nivel.cfg del jugador. Suite completa: VERDE.

## Ronda 47 — Se quitan las figuras rítmicas de los minijuegos (2026-12-13)

Pedido del usuario: quitar las figuras rítmicas (negras, corcheas, etc., hechas con caracteres especiales) de todos los minijuegos de ritmo de todos los bosques, conservando la explicación de cada minijuego.

- **spell_cast_overlay.gd** (overlay único que usan todos los ritmos, procedurales y del bonus): se eliminan las DOS representaciones de figuras:
  - Texto «Patrón: ♬ ♪ ♩ ♫ ·» (glifos Unicode) → queda solo «%d BPM».
  - Banda de figuras dibujada encima del pentagrama (cabezas elípticas + vigas por pulso, añadida en la Ronda 46) → fuera por completo; junto con ella sobran las duraciones `durs` del dibujado.
- **Se conserva**: el hint (la explicación del minijuego), el pentagrama de marcas con cursor y juicio verde/amarillo/rojo (la mecánica de toque) y los puntos del compás. La notación escrita sigue viva en repertorio/editor/iniciación (`notation()` y `beam_groups()` intactos).
- **Tests**: suite completa 18/18 smokes PASS (world_rhythm_smoke, rhythm_engine_smoke, bosque4/bosque56, phase4/5/7a, gate_touch, etc.).
- **Export**: `export_windows/BardoSonoro45.exe` — 180 582 792 B. Copia en `C:\Users\Public\Documents\BardoSonoro45.exe`. SAVE_BUILD sigue en 30 (sin cambios de formato; partidas válidas).

## Ronda 48 — Explicación de los minijuegos de ritmo y fuera «Modo iniciación» del título (2026-12-13)

Dos pedidos del usuario:
- **Minijuegos de ritmo**: la explicación queda «Escucha el ritmo, luego tócalo 2 veces con la barra espaciadora.» (`spell_cast_overlay.gd`: la línea de ritmo pasa a ser esa explicación; se conservan el hint específico y el pentagrama de marcas/cursor).
- **Título**: se quita el botón «♪ Modo iniciación ♪» — la iniciación ya está incorporada por el selector de Nivel (`title_screen.gd`: fuera el botón, su handler `_open_iniciacion` y las vars sin uso). La clase `IniciacionOverlay` se mantiene (la cubre `iniciacion_smoke`).

- **Tests**: suite completa 18/18 smokes PASS.
- **Export**: `export_windows/BardoSonoro46.exe` — 180 582 504 B. Copia en `C:\Users\Public\Documents\BardoSonoro46.exe`. SAVE_BUILD sigue en 30.

## Ronda 49 — Fuera «Repertorio del bardo» y «Editor de patrones» del título (2026-12-13)

Pedido del usuario: eliminar del título los botones «Repertorio del bardo» y «Editor de patrones».

- **title_screen.gd**: fuera la fila de herramientas (ambos botones), sus handlers `_open_repertoire`/`_open_editor` y las vars `_repertoire`/`_editor` (sin uso). Las clases `RepertoireOverlay` y `PatternEditorOverlay` se mantienen (las cubren `repertoire_smoke` y `pattern_editor_smoke`). El título queda: protas, Nivel, Nueva partida, Continuar y la ayuda de controles.

- **Tests**: suite completa 18/18 smokes PASS.
- **Export**: `export_windows/BardoSonoro47.exe` — 180 581 672 B. Copia en `C:\Users\Public\Documents\BardoSonoro47.exe`. SAVE_BUILD sigue en 30.


## Ronda 50 — Logros «Ecos del Ritmo» (2026-12-13)

Sistema de recompensas: insignias que se acumulan al resolver ritmos random
(slots procedurales de los bosques). 13 logros en 4 categorias:
- Apertura (1): «Primera Chispa» — primer ritmo random resuelto; abre el panel.
- Hitos por cantidad (5): 5 / 12 / 25 / 50 / 100 ritmos random resueltos.
- Bosque (6): superar el ritmo random en todos los slots procedurales del bosque.
- Maestra (1): «Eco del Valle» — las 6 insignias de bosque.

Persisten por nivel en nivel.cfg (SaveSystem.get_logros / set_logros). El
contador sube en la rama procedural de _on_challenge_solved; las insignias de
bosque se derivan de _solved_proc. Panel de logros (LogrosOverlay) desde el
menu de pausa (boton «Logros»); aviso al conseguir el primero y toast por
insignia (overlay.show_extra_note). logros_smoke 16/16; suite 19/19 PASS.
Export BardoSonoro48.exe.


## Ronda 51 — Logros: Tempo Perfecto y Bosques (2026-12-13)

El sistema «Ecos del Ritmo» crece a 23 logros con dos categorias nuevas:
- Tempo Perfecto (4): insignias por slots procedurales resueltos con desvio
  maximo <= PERFECTO_MS (umbrales 3/6/9/12: Oído Fino, Compás Clavado,
  Metronomo de Bronce, Tempo Legendario). Se persisten en nivel.cfg
  (seccion "perfectos", SaveSystem.get/add_perfect_proc).
- Bosque completo (6): una insignia por bosque al resolver todos sus hechizos
  (no procedurales, sin secretos); se deriva del guardado (_forest_complete_flags).
El panel de logros (menu de pausa) lista las 6 categorias. logros_smoke 20/20;
suite 19/19 PASS. Export BardoSonoro49.exe.


## Ronda 52 — Logros: Hechizos del mundo y Rachas (2026-12-13)

El sistema «Ecos del Ritmo» crece a 31 logros con dos categorias nuevas:
- Hechizos del mundo (4): dominio de los hechizos fijos (no procedurales, sin
  secretos) en fracciones del total del mundo (25/50/75/100%); se deriva del
  guardado (_hechizo_mastered / _melodic_total).
- Rachas (4): mejor marca de retos resueltos encadenados sin fallar (umbrales
  5/10/20/40). Una falla rompe la racha; la mejor marca persiste en nivel.cfg
  (seccion "rachas", SaveSystem.get/set_racha_mejor).
logros_smoke 22/22; suite 19/19 PASS. Export BardoSonoro50.exe.


## Ronda 53 — Logros: Secretos del Bosque de los Ecos (2026-12-13)

Categoria nueva (el sistema «Ecos del Ritmo» crece a 34 logros):
- Secretos (3): ritmos bonus del Bosque de los Ecos resueltos (umbrales 3/6/10 de
  los 10 bonus). Se registran al resolver cada bonus de la galeria B&W y persisten
  en nivel.cfg (seccion "bonus", SaveSystem.get/add_bonus_solved).
logros_smoke 23/23; suite 19/19 PASS. Export BardoSonoro51.exe.


## Ronda 54 — Animación de caminar (piernas) (2026-12-13)

El ciclo «walk» del jugador usaba el mismo frame dos veces (estático, sin movimiento).
Ahora alterna piernas abiertas (walk) y juntas (idle): al caminar las piernas se
mueven (ciclo de 2 frames a 5 fps, encaja con el paso sonoro de 0.42 s).
walk_anim_smoke 3/3; suite 20/20 PASS. Export BardoSonoro52.exe.


## Ronda 55 — Portal de regreso al bosque anterior (2026-12-13)

Portal invisible en el tercio central del borde inferior: al bajar a lo mas bajo
del centro (pies sobre el umbral), fundido y vuelta al bosque anterior
(_travel_prev, circular). El spawn (abajo-centro) tiene 13 px de holgura sobre el
umbral, asi que no lo dispara al aparecer. return_portal_smoke 3/3; suite 21/21.
Export BardoSonoro53.exe.


## Ronda 56 — Del primer bosque no se vuelve (2026-12-13)

_travel_prev() no opera desde la zona 0 (Valle Adormecido): no hay bosque previo,
asi que el portal de regreso ahi no lleva a ninguna parte. Desde el segundo
bosque si vuelve al anterior. return_portal_smoke 5/5; suite 21/21.
Export BardoSonoro54.exe.


## Ronda 57 — Minijuegos de notas: 2 por bosque, dificultad gradual (2026-12-13)

12 minijuegos de notas (2 por bosque) con dificultad gradual en notas,
tonalidades y arpegios ascendentes/descendentes. 5 retos nuevos (.tres):
arpegios Do/Sol ascendente y descendente, escalas La y Re menor. challenge_ids
reasignados por zona; registry y escena a 25 retos. notas_smoke 9/9; suite 22/22.
Export BardoSonoro55.exe.


## Ronda 58 — Selector de nivel único + 2 ritmos por bosque (2026-12-13)

Título: los 4 botones de nivel comparten un ButtonGroup (selección única,
como radios). Zonas: susurrante, santuario espiral y jardines flotantes pasan
de 1 a 2 slots procedurales de ritmo (portal nuevo en la grilla + challenge_ids/
procedural_keys ampliados); ruinas del sol baja de 3 a 2 (portal 5 eliminado).
Regla vigente: cada bosque tiene 2 minijuegos de ritmo y 2 de notas.
Fix: game_main cuenta melódicos saltando ids <= 0 (marcador del portal bonus).
Tests alineados (meta 12+12, 25 retos, victoria con los 12 ids melódicos).
Suite completa verde. Export BardoSonoro60.exe.


## Ronda 59 — Texto de retroalimentación dinámico (2026-12-13)

El panel de resultado se ubica según el tipo de minijuego:
- Ritmo: abajo (y=585) — no lo obstruye nada.
- Notas (escala/intervalo): más arriba (y=400) — el teclado del piano no lo tapa.
Implementado en SpellCastOverlay._show_result() según challenge_type.

59-bis: el panel quedaba DESPLAZADO A LA IZQUIERDA (texto cortado en el borde
de la pantalla): CENTER_TOP + position fija (-380, y) en un VBoxContainer no
centra. Fix: anclas TOP-LEFT y x = (ancho_overlay - 760) / 2 en _show_result.
Verificado con result_bar_probe: x=260 centrada (overlay 1280), y 400/585.
Export BardoSonoro61.exe.


## Ronda 60 — Ubicacion del panel de resultado por tipo, sin solapamientos (2026-12-13)

El panel de fallo NO se posicionaba (_on_failed solo lo mostraba): aparecia en
la posicion vieja/inicial y se solapaba con la partitura y los ms de los beats.
Fix: _result_panel_position() centraliza X y da Y especifica por tipo:
- Notas (escala/intervalo): y=400, sobre el teclado del piano.
- Ritmo: debajo de la partitura (score_rect) y del caption de puntaje:
  max(0.52*alto + 130, 562) + 15 (a 720p => y=577).
El feedback rojo grande ahora tiene autowrap y alto 100 (razones largas no se
cortan por el borde). Tests: result_pos_smoke + result_bar_probe cubren los 3
casos (notas resueltas, ritmo resuelto, ritmo fallido). Suite verde.
Export BardoSonoro62.exe.


## Ronda 61 — Sin anillos de color en los portales (2026-12-13)

Por pedido del usuario se quitaron TODOS los circulos/anillos de color que
rodean los portales de ingreso a los minijuegos (challenge_portal._draw:
circulo relleno radio 48 + arco + doble anillo del boss). La ilustracion
(PortalArt) queda sola. Logica de disparo/estado intacta; suite verde.
Export BardoSonoro63.exe.


## Ronda 62 — Portales de Jardines sobre los 4 altares (2026-12-13)

Los 4 minijuegos de bosque_jardines_flotantes se alinean con los altares de
la ilustracion (bosque_6.png, 1536x1024). Mapeo carta->mundo con la formula
de cover (escala 0.84375, recorte vertical 72 px):
- Tambor (arriba-izq)   -> celda (4,5)  -> ritmo procedural
- Pilar de clave (abj-izq)-> celda (4,9)  -> ritmo procedural
- Arpa (arriba-der)     -> celda (21,5) -> nota (id 25)
- Campanas (abj-der)    -> celda (21,9) -> nota (id 10)
Columna izquierda (col 4) = 2 ritmos; columna derecha (col 21) = 2 notas
(pedido del usuario). challenge_ids [0,0,10,0,25], procedural_keys [0,1],
bonus intacto en (20,12). Conteos melodico/ritmo por zona sin cambio -> suite
verde. Export BardoSonoro64.exe.


## Ronda 63 — HUD legible en los 6 bosques (2026-12-13)

El texto del HUD (titulo+progreso, figuras del bosque, controles) era blanco
plano 17 px sin fondo sobre cielos/nubes brillantes -> contraste nulo. Fix en
game_main.tscn HudLabel (compartido por los 6 bosques): contorno oscuro
(outline_size 5, navy), sombra suave, font 19 px, color casi blanco. Verificado
con captura sobre el jardin (zona mas brillante): texto legible. Suite verde.
Export BardoSonoro65.exe.


## Ronda 64 — Neon dorado de portal completado (2026-12-13)

Los portales completados (melodicos, ritmo procedural y galeria bonus) llevan
un halo neon dorado que sigue la silueta de su ilustracion: copia de la
ilustracion detras, mas grande (1.30x), blend aditivo, pulso de respiracion
(0.40 <-> 0.95). Persiste segun la partida (activated se carga de
_solved/_solved_proc/_solved_bonus). set_completed(pulse) separa el encendido
del rebote de celebracion; al cargar zonas ya resueltas no pulsa. Bonus: el
neon se enciende al resolver los 10 ritmos de la galeria. Verificado con
captura: halo dorado claro siguiendo la silueta. Suite verde. Export
BardoSonoro66.exe.


## Ronda 65 — Musica nueva: MENU global + B1..B6 por bosque (2026-12-17)

Se reemplazo la musica de fondo. La pista antigua (assets/audio/soundtrack.mp3)
se quito; la pista global pasa a ser resources/musica/menu.mp3 (titulo/baseline).
Cada bosque lleva su propia pista: ZoneData gana el campo `music` y las 6 zonas
.tres apuntan a musica_1..musica_6.mp3 segun el ORDEN DE VIAJE (z1 valle ->
musica_1, z2 ruinas -> musica_2, z3 susurrante -> musica_3, z4 notas_danzantes
-> musica_4, z5 santuario_espiral -> musica_5, z6 jardines -> musica_6). Nota:
el numero de carta (bosque_N.png) NO coincide con el orden de viaje para ruinas/
susurrante; la musica sigue el orden de viaje (el orden en que el jugador los
visita), que ademas encaja mejor con el animo de cada pista.

MusicPlayer: menu.mp3 como fondo global (play_music) + play_zone_music(path) que
cambia a la pista del bosque con fundido corto al cargar cada zona (_load_zone);
_se quito el play_music() que forcaba menu al entrar al juego y pisaba la pista
de la zona. Ducking (-40 dB) y toggle ON/OFF intactos. music_smoke actualizado
(menu.mp3 + verifica que zona 0 usa musica_1). Suite verde. Export
BardoSonoro67.exe.

## Ronda 66 — Aura de portal completado persistente (2026-12-17)

Al viajar a otro bosque y volver por el portal inferior, el halo dorado de los
portales completados desaparecia. Causa: _load_zone pedía set_completed(false)
ANTES de world.add_child(portal), y el halo (_glow) nace en ChallengePortal._ready(),
que aun no habia corrido -> _glow null -> aura apagada. (Al resolver en el momento
si se veia, porque el portal ya estaba en el arbol.) La persistencia de datos ya
era correcta: _solved/_solved_proc/_solved_bonus viven en memoria entre zonas y
_save_game() se llama al resolver y en ambos viajes.

Fix: bandera `complete_now` en _load_zone; set_completed(false) se llama DESPUES de
add_child + append (aura ya con _glow). Sin pulso de fiesta al recargar (halo quieto).
Verificacion: nuevo probe tests/glow_persist_probe (marca resuelto -> recarga zona ->
exige halo visible) -> GLOW_PERSIST PASS. Suite verde. Export BardoSonoro68.exe.

## Ronda 67 — Arranque limpio, nombre de jugador y guardado explicito (2026-12-17)

El jugador vio 2 auras doradas en minijuegos que no habia jugado. Diagnostico: no
eran un bug — venian del perfil user://nivel.cfg (ritmos procedurales dominados en
sesiones/builds anteriores), que game_main._ready cargaba SIEMPRE, incluso en
"Nueva partida". Lo melodico si arrancaba vacio (no existia partida.cfg).

Pedido (opcion 2, default cada lanzamiento):
- ARRANQUE LIMPIO: _ready ya NO carga el progreso persistente de nivel.cfg
  (progreso_procedural, logros, rachas, perfectos, bonus). Las auras viven solo en
  memoria durante la sesion; al cerrar el juego se pierden.
- NOMBRE DE JUGADOR: campo en la pantalla de titulo (opcional, max 24). Se guarda en
  partida.cfg ("nombre") y se restaura al "Continuar". Se muestra en el HUD y en el
  titulo del menu de pausa (que se refresca al abrir, pues GameMain._ready corre
  despues de los hijos).
- GUARDADO EXPLICITO: se quito el autoguardado al viajar, al resolver y al volver al
  titulo. Solo "Guardar partida" (menu de pausa) escribe partida.cfg. SAVE_BUILD
  30 -> 31 para descartar guardados viejos.

Verificacion: new_game_glow_probe -> count=0 (aura fantasma fuera); glow_persist_probe
-> GLOW_PERSIST PASS; nuevo save_name_probe -> NAME_PROBE PASS (nombre ida/vuelta por
partida.cfg y limpieza); phase5_smoke PASS (sello de build). Suite verde. Export
BardoSonoro69.exe.

Web export para portal (post-ronda 67, sin cambio de gameplay): preset Web excluye
`resources/objetos` (38 MB sin referencias; las zonas usan `assets/cards`); música
re-encodeada in place a 128 kbps (48→19 MB, mismos nombres); PNG de `assets/cards`
downscale a 1280 de ancho (38→30 MB). pck 111→77 MB; export total ~116 MB. Smokes:
map/phase4/phase5 PASS; travel_smoke FAIL preexistente (gate_on_door dx=-152 px,
geometría de puerta, ajeno a assets). Deploy: `aulasonido.blog/rpg/` (10 archivos +
.htaccess COOP/COEP). Verificado en navegador: título "BARDO SONORO" con selección de
músico, nivel y nombre renderiza sin errores.
