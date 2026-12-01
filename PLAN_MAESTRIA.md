# PLAN_MAESTRIA — Bardo Sonoro v2: "El Bosque de las Notas Perdidas"

Base: `Historia del juego.docx` (objetos/ de la maestría) + assets de
`C:\Users\ANDRES G. STUDIO\Mi unidad\MAESTRIA UNIR\CREACION DE CONTENIDOS MOBILE LEARNING\objetos`
(analizados 01/12/2026). Reglas del repo: AGENTS.md (smokes PASS + `--import` limpio
al cerrar cada ronda; español; tabuladores; PROGRESO.md al día; SAVE_BUILD se sube con cada build).

## Inventario de assets (verificado, con dimensiones reales)

| Archivo | Tamano | Que es | Rol en el juego |
|---|---|---|---|
| `prota 2.png` | 284×737 RGBA | chico pelo negro, camiseta gris-violeta, jeans, pose akimbo, render Pixar | prota seleccionable 2 |
| `prota 3.png` | 371×715 RGBA | nina coleta, camiseta amarilla+mangas rojas, overol denim, sonrisa | prota seleccionable 3 |
| `prota 4.png` | 307×714 RGBA | chica rubia coleta, abrigo gris con capucha verde, botas | prota seleccionable 4 |
| `prota 5.png` | 707×1000 RGBA | monstruo verde-rosa, camiseta "BROAY", cola, ojos saltones, humor | prota seleccionable 5 (el monstruo) |
| `sabio guia.png` | 1024×1536 RGBA | anciano elfo barba blanca, tunica con notas, cetro con nota luminosa, libro del que brotan notas, dedo de "enseno" | El Sabio de las Notas: NPC consejero + retrato en dialogos |
| `puerta.png` | 1254×1254 RGBA | puerta de arbol de madera, medallón con clave de sol, pentagrama con notas doradas, hiedra, musgo, hongos luminosos, llamador dorado | Puerta Oculta del Tempo + puerta final del Árbol Maestro |
| `minijuego ritmos.png` | 1254×1254 RGBA | medallon circular: elfa golpeando tambor, tarjetas de notas, ondas sonoras, marco de rama con frutos rojos | banner de retos de RITMO + icono de portal ritmico |
| `minijuego escala.png` | 1254×1254 RGBA | medallon circular: ogro verde con capucha de ciervo senala al jugador, pentagrama con escala ASCENDENTE de 7 notas ARCOIRIS (rojo..rosa), búho | banner de retos de ESCALA + **idea adoptada: escala de colores** |
| `bosque 1.png` | 1536×1024 RGBA | bosque crepuscular, sendero hacia arco con clave de sol, faroles con notas, niebla, tambores de piedra | **Bosque 1: Pulso Dormido** (carta de zona + paleta + fondo del titulo) |
| `bosque 2.png` | 1536×1024 RGB | arco de cristal azul con clave de sol, cascadas turquesa, pajaros y nidos, campanulas, campanas de viento | **Bosque 2: Melodias Perdidas** (carta de zona + paleta) |
| `Bosque 3.png` | 1536×1024 RGB | sendero con senal de madera Do-Re-Mi-Fa-Sol-La-Si, cristales luminosos, templo dorado al fondo | **Bosque 3: Escalas Encantadas** (carta de zona + paleta) |
| `Bosque 4.png` | 1536×1024 RGB | Gran Arbol con clave de sol dorada, arco de luz, escalinata, dos cristales con notas a los lados (esquirlas), islas flotantes | **Bosque 4: Gran Armonia** + **el Árbol Maestro del final** (carta + ceremonia) |
| `soundtrack.mp3` | 3:20, 189 kbps | instrumental; RMS 0.134, peak 0.846, energia dominada por 500-2000 Hz (27% en 120-500, 13% agudo, 9% grave); env. con valles en ~105 s y ~175 s | musica de fondo (loop). NO lo oy con oido: ver "Music" |

## Decisiones de diseno (adoptadas del doc + del inventario)

1. **Protagonsitas seleccionables** (pedido del usuario): el chico pelirrojo actual
   + protas 2,3,4,5. Pantalla de titulo: elegir con flechas sobre retratos.
   `SaveSystem.prota` guarda la eleccion; `player.gd` carga `frames/<prota>/`.
2. **Mascota**: se mantiene la nota luminosa del doc (pequena, sigue al jugador,
   cambia de color/brillo por bosque recuperado). El monstruo BROAY queda como
   prota seleccionable, no como mascota.
3. **Escala de colores** (del minijuego escala.png): teclas y notas del piano
   virtual + partitura del reto codificadas en arcoiris Do=rojo, Re=naranja,
   Mi=amarillo, Fa=verde, Sol=azul, La=morado, Si=rosa (metodo Kodaly). Mejora
   pedagogica barata: pintar `VirtualKeyboard` y las marcas de la partitura con
   esta paleta.
4. **Los fondos de bosque NO se usan como suelo top-down** (perspectiva frontal,
   colisionaria con la vista cenital). Se usan como:
   - **carta de zona**: al viajar, fundido a pantalla completa con el fondo +
     nombre del bosque + frase del Sabio (1.5 s) y luego fade al mapa.
   - **fondo del titulo**: bosque 1 (atmosfera de pulso dormido es ideal).
   - **paleta de tiles**: cada zona tine su hierba/arboles con la paleta de su
     carta (extraer colores Dominantes de cada PNG).
5. **Puerta.png** reemplaza los glifos procedurales de `ChallengePortal` (icono
   del portal) y es el arte de la Puerta Oculta y de la ceremonia final.
6. **Medallones** (ritmos/escala): banner en el `spell_cast_overlay` al abrir un
   reto (esquina superior, recortado al marco circular) e iconos en el HUD de
   esquirlas.
7. **Sabio**: NPC en Valle con `dialogue_overlay`; da las 4 piezas de la historia
   y pistas de la puerta secreta ("Dicen que los ritmos mas precisos despiertan
   senderos invisibles..."). Retrato (sabio guia.png recortado) en el cuadro de
   dialogo.
8. **Silencio Gris**: solo narracion, nunca aparece (recomendacion del doc, adoptada).
9. **El Eco Perdido**: se renombra la zona secreta actual (Puerta Oculta +
   Metrofono Eterno, condicion ±50 ms en los 3 retos de ritmo — ya coincide con
   el doc). El label en HUD pasa a `??? · Puerta misteriosa` ANTES de cumplirse
   la condicion; el Sabio da pistas; al abrirse, revelado con animacion + carta
   de zona dedicada.
10. **Victoria final**: ceremonia frente al Arbol Maestro (Bosque 4): las 8
    esquirlas se unen, el arbol "explota" en color y musica (fundido
    arbol_gris -> arbol_100), el Sabio revela la moraleja. El concepto de "zona
    del jefe" desaparece; Ruinas del Sol se convierte en Bosque 3.

## Nueva estructura de zonas (4 bosques, 2 esquirlas c/u)

- **Bosque 1 · El Pulso Dormido** (ex Valle, timbre lira): corcheas (id 3),
  marcha (id 6). Guardian: Tamborino.
- **Bosque 2 · Melodias Perdidas** (nueva, timbre flauta): 5ta justa (id 5),
  Sube y baja (id 7). Guardian: Susurra.
- **Bosque 3 · Escalas Encantadas** (ex Ruinas, timbre arpa): escala de Do (id 1),
  Escalera de Re mayor (id 4). Guardian: Maestra Lira.
- **Bosque 4 · La Gran Armonia** (nueva, timbre campana): Arpegio de arpa (id 2)
  y Duelo del Bardo Oscuro (id 8) como retos de integracion. Guardian: el Sabio.
- **Zona secreta · El Eco Perdido**: El Metrofono Eterno (id 9), final ampliado
  (esquirla de oro + epilogo extra en la ceremonia).

Cada reto de los 8 vive en UN solo bosque (hoy ids 2 y 6 estan en dos zonas).
Al resolver, se anade la esquirla a la barra superior `♪ 0..7`.

## Musica (soundtrack.mp3)

- Nuevo `scripts/audio/music_player.gd` (AudioStreamPlayer, loop, volumen -12 dB,
  fundido de entrada 3 s al cargar zona y al titulo).
- Suena: titulo, mapa, y en el reto solo la percusion/teclas (la musica se
  atenua a -24 dB durante el reto para no contaminar el entrenamiento de oido —
  regla heredada de la ronda 6: ritmo = solo percusion).
- Boton "Musica: ON/OFF" en pausa (el playtest encontro molesto el drone; este
  track es MAS energetico, RMS 0.134, hay que validar con ninos en clase).
- Medido: 199.8 s, sin cliping (peak 0.846), energia en banda media, valles de
  energia en ~105 y ~175 s -> buen punto de loop es el final completo.
  **Pendiente: escucharlo con oido y confirmar que es instrumental y que el
  caracter combina con los 4 bosques** (yo no puedo oir; si tiene voz/cantos,
  separar para el titulo solo).
- `AMBIENT_ENABLED` queda false; MusicPlayer es la unica fuente de fondo.

## Arte: pipeline `tools/prep_sprite.py` (modo fidelidad, el del protagonista)

Regla aprendida: `--scale 1`, lienzo = tamano en pantalla, 48-80 colores,
`--soft-alpha`, `TEXTURE_FILTER_LINEAR` en Godot. Altura logica fija `h=54`
(CELL=48); ancho por relacion de aspecto de cada PNG.

- Protas: `python tools/prep_sprite.py "<png>" assets/sprites/frames/<id> bardo --w <w> --h 54 --scale 1 --colors 80 --keep-below <fila del torso> --variants "glow,walk" --soft-alpha --no-halo`
  (w aprox: prota2=21, prota3=28, prota4=23, prota5=38; los protas tienen halo
  blanco de recorte -> `--no-halo` obligatorio; el pelo/ropa del bardo actual tenia
  `--protected` de color, aqui no hace falta regla especial).
- Sabio: un solo frame (NPC estatico), `--w 40 --h 68 --scale 1 --colors 80 --soft-alpha`.
- Puerta: `--w 44 --h 44 --scale 1 --colors 64 --soft-alpha` (cuadrada; encaja
  celda+cella). Variante dorada para la Oculta.
- Arbol Maestro: 5 estados (0/25/50/75/100%). Recortar el arbol de Bosque 4 y
  generar variantes por desaturacion/brillo en un script `tools/tree_stages.py`
  (PIL); states se pintan como fondo de ceremonia (grande) y miniatura en el titulo.
- Cartas de zona y medallones: se copian tal cual a `assets/cards/` (sin pipeline);
  se recortan a 1536x864 para carta, medallones a marco circular.
- Escala de colores: paleta Do=#E5484D rojo, Re=#F77F00 naranja, Mi=#FCBF49
  amarillo, Fa=#4CAF50 verde, Sol=#2196F3 azul, La=#7E3FF2 morado, Si=#EC4899 rosa.

## Rondas de ejecucion (cada una: --import + TODOS los smokes PASS + commit/push + PROGRESO.md)

- **R12 Assets + musica**: copiar refs a `assets/refs/`, `assets/cards/`;
  MusicPlayer + toggle en pausa + fundidos; fondo del titulo con bosque 1;
  smoke `music_smoke` (loop, volumen, ducking en reto). SAVE_BUILD 18.
- **R13 Protas seleccionables**: pipeline x4, selector en titulo, `SaveSystem.prota`,
  `player.gd` carga frames por id; colision r=7 y offset verificados por prota
  (`walk_probe` ya existe). Smoke `protas_smoke` (4 conjuntos de frames, anims idle/walk).
- **R14 Sabio + puertas + medallones**: sprite del Sabio, dialogo con retrato,
  pistas de la puerta; arte de portal y puerta oculta; banners en overlay de retos;
  smoke `door_smoke` (condicion ±50 ms intacta, label ??? antes, revelado despues).
- **R15 Narrativa**: renombrar 4 bosques, guardianes con la frase de su pieza
  (4 dialogos cortos), barra superior `♪ 0..7` de esquirlas, escala de colores en
  teclado+partitura, carta de zona al viajar. Smoke `esquirlas_smoke` (8=meta,
  barra coherente con guardado).
- **R16 Bosque 4 + re-asignacion**: nueva zona con grid y guardian, retos 2 y 8
  movidos, `travel_smoke` y `phase4_smoke` adaptados; zona secreta renombrada
  Eco Perdido con final ampliado.
- **R17 Arbol Maestro + ceremonia**: 5 etapas visibles (titulo: mini-arbol;
  final: ceremonia completa con esquirlas unidas + moraleja del Sabio + musica
  a pleno). Smoke `tree_smoke` (0/25/50/75/100% segun resueltos, persiste).

## Pendientes abiertos

- Escuchar el soundtrack con oido (el usuario) y probarlo en clase; decidir
  si suena en los minijuegos (propuesta: no, solo atenuado).
- Confirmara el usuario que prota 5 (monstruo) es aceptable como prota seleccionable
  para ninos (estilo grotesco-cohinico, encaja con el doc "criaturas del lugar").
- Los PNG de protas tienen una sola pose: los frames walk/glow derivados del
  pipeline seran variaciones de color/dilatacion, no animacion real de caminata
  (igual que el bardo actual). Animacion de caminar real requerira poses
  extra generadas por el usuario.
