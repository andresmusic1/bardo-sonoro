# AGENTS.md — Bardo Sonoro (Godot 4.7)

RPG musical educativo. Todo el texto de código/comentarios en español.
`PROGRESO.md` es la fuente de verdad del estado del proyecto; actualízalo al final de cada tarea.

## Binario Godot (usa SIEMPRE la versión console para automatizar)

```
D:\Tools\GODOT\Godot_v4.7.2-stable_win64_console.exe
```

Comandos (cwd = raíz del proyecto; en bash MSYS escríbelo como "D:/Tools/GODOT/..."):

```sh
# importar recursos tras añadir archivos nuevos
"D:/Tools/GODOT/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --import

# correr una prueba headless (los tests SIEMPRE deben terminar con get_tree().quit(0))
"D:/Tools/GODOT/Godot_v4.7.2-stable_win64_console.exe" --headless --path . res://tests/map_smoke.tscn
"D:/Tools/GODOT/Godot_v4.7.2-stable_win64_console.exe" --headless --path . res://tests/travel_smoke.tscn
"D:/Tools/GODOT/Godot_v4.7.2-stable_win64_console.exe" --headless --path . res://tests/phase4_smoke.tscn
"D:/Tools/GODOT/Godot_v4.7.2-stable_win64_console.exe" --headless --path . res://tests/phase5_smoke.tscn
```

Cada smoke imprime líneas `SMOKE ...` y debe terminar en exit 0 con `PASS=true`.
Nota benigna conocida: "3 ObjectDB instances were leaked at exit".

## Reglas del proyecto

- GDScript con **tabuladores** para indentar.
- NO cambiar firmas de señales públicas ni nombres de clases `class_name` existentes.
- En headless no hay audio device: cualquier reproducción debe poder ejecutarse sin crashear.
- Autoloads: `MusicPlayer` y `Sfx`. `SaveSystem` es una clase estática (`class_name`), no autoload (guardado en `user://partida.cfg`).
- Estructura: `scripts/{core,audio,world,mechanics,player,ui,main}`, `scenes/`, `resources/{zones,challenges,npcs}`, `tests/` (escenas `.tscn` + `.gd` que imprimen `SMOKE ... PASS=true`).
- El audio de notas es sintetizado en `scripts/audio/note_audio_player.gd` (`NoteAudioPlayer`, armonicos + envolvente; `prefer_sample_files=false` por defecto).
- Antes de dar una tarea por terminada: `--import` limpio + TODOS los smokes (incluido el nuevo) en PASS=true.

## Datos de zonas

`resources/zones/*.tres` son instancias de `ZoneData` (`scripts/world/zone_data.gd`).
Zonas: `valle_adormecido`, `bosque_susurrante`, `ruinas_del_sol` (esta última es la del jefe).
