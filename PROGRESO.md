# Bardo Sonoro — estado del desarrollo

_Última sesión: 2026-11-29_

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

## Atajos del piano (recuerdo)

Blancas: A S D F G H J K L · Negras: W E T Y · Extras: O = Do#5, P = Re5 · Ritmo: ESPACIO.
