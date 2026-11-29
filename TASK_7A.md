# TAREA 7A — Timbres de instrumento por zona

Objetivo: que cada zona del mundo tenga su propio timbre de instrumento, de modo que el jugador "escuche" la identidad de cada zona al tocar retos.

## Pasos exactos

1. **`scripts/audio/note_audio_player.gd`** — añade selección de timbre a la síntesis:
   - Añade `func set_timbre(timbre: String) -> bool` y `func get_timbre() -> String`.
   - Timbres válidos (nombres exactos): `"lira"` (actual, comportamiento por defecto, NO cambies su sonido), `"flauta"` (menos armónicos, ataque suave, decay corto), `"campana"` (armónicos ligeramente inarmónicos + decay largo).
   - Implementa cada timbre como un perfil de armónicos/envolvente usado por las voces sintetizadas (mira cómo `_voices` usa armonicos y envolvente hoy; guarda el perfil actual en una variable y úsalo al crear voces nuevas).
   - Timbre desconocido: `push_warning` y devuelve false, manteniendo el timbre anterior.

2. **`scripts/world/zone_data.gd`** — añade `@export var timbre: String = "lira"`.

3. **`resources/zones/*.tres`** — asigna:
   - `valle_adormecido.tres` → `"lira"`
   - `bosque_susurrante.tres` → `"flauta"`
   - `ruinas_del_sol.tres` → `"campana"`

4. **`scripts/main/game_main.gd`** — cuando el jugador entra a una zona (donde hoy se cambia de zona / se muestra el nombre de la zona), llama `note_player.set_timbre(zona.timbre)` en el `NoteAudioPlayer` que ya usa GameMain (busca la referencia existente; no cree un segundo reproductor).

5. **Nuevo test `tests/phase7a_smoke.tscn` + `tests/phase7a_smoke.gd`** (plantilla: mira `tests/map_smoke.tscn`):
   - Crea un `NoteAudioPlayer`, comprueba `set_timbre` con los 3 timbres válidos (true) y uno inválido (false), `get_timbre()` devuelve el correcto.
   - Llama `play_midi(60, 0.4)` con cada timbre sin crashear.
   - Carga los 3 `.tres` de zona y verifica que su campo `timbre` sea exactamente (lira/flauta/campana).
   - Imprime `SMOKE PASS=true` y `get_tree().quit(0)`.

6. **Verificación final obligatoria** (comandos exactos en AGENTS.md): `--import` y luego los 5 smokes (map, travel, phase4, phase5, phase7a) todos exit 0 y `PASS=true`.

7. **`PROGRESO.md`** — añade una línea "Fase 7A (timbres por zona): ..." bajo las fases completadas.

## Restricciones

- No toques las señales públicas de `SoundMagicController`.
- No renombres clases ni métodos existentes.
- Indentación con tabuladores. Comentarios en español.
