class_name SpriteFactory
extends RefCounted
## Fabrica de sprites del bardo 100% por codigo: patrones ASCII de 12x16
## que se pintan pixel a pixel y se escalan x3. Sin assets externos.
## Cada fila debe medir exactamente 12 caracteres.

const SCALE := 3

## Paleta: cada letra es un color; "." queda transparente.
const PALETTE: Dictionary = {
	"D": Color(0.16, 0.14, 0.22),  # contorno oscuro
	"H": Color(0.42, 0.29, 0.18),  # cabello
	"S": Color(0.91, 0.73, 0.55),  # piel
	"E": Color(0.15, 0.13, 0.18),  # ojos
	"B": Color(0.24, 0.46, 0.75),  # tunica
	"b": Color(0.17, 0.34, 0.55),  # tunica en sombra
	"G": Color(0.95, 0.76, 0.31),  # arpa dorada
	"L": Color(1.0, 0.95, 0.75),   # arpa brillando
}

const ART_IDLE: Array[String] = [
	"............",
	"....HHHH....",
	"...HHHHHH...",
	"...HSSSSH...",
	"...HESSEH...",
	"...HHSSHH...",
	"....BBBB....",
	"...BBBBBb...",
	"..BBBGBBb...",
	"..BBBGBBb...",
	"..BbBGBbB...",
	"..BbBBBbB...",
	"...BBBBBB...",
	"...BB..BB...",
	"...BB..BB...",
	"...DD..DD...",
]

## Mismo dibujo, pero el arpa brilla (parpadeo suave del idle).
const ART_IDLE_GLOW: Array[String] = [
	"............",
	"....HHHH....",
	"...HHHHHH...",
	"...HSSSSH...",
	"...HESSEH...",
	"...HHSSHH...",
	"....BBBB....",
	"...BBBBBb...",
	"..BBBLBBb...",
	"..BBBLBBb...",
	"..BbBLBbB...",
	"..BbBBBbB...",
	"...BBBBBB...",
	"...BB..BB...",
	"...BB..BB...",
	"...DD..DD...",
]

## Caminar A: piernas abiertas.
const ART_WALK_A: Array[String] = [
	"............",
	"....HHHH....",
	"...HHHHHH...",
	"...HSSSSH...",
	"...HESSEH...",
	"...HHSSHH...",
	"....BBBB....",
	"...BBBBBb...",
	"..BBBGBBb...",
	"..BBBGBBb...",
	"..BbBGBbB...",
	"..BbBBBbB...",
	"...BBBBBB...",
	"..BB....BB..",
	"..BB....BB..",
	"..DD....DD..",
]

## Caminar B: piernas juntas (como idle, pero alterna con A).
const ART_WALK_B: Array[String] = ART_IDLE


## Crea las animaciones "idle" y "walk" listas para un AnimatedSprite2D.
## `pal` permite tunas de otro color (NPCs); por defecto la del bardo.
static func make_bard_frames(pal: Dictionary = PALETTE) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")

	sf.add_animation("idle")
	sf.add_frame("idle", make_texture(ART_IDLE, pal))
	sf.add_frame("idle", make_texture(ART_IDLE_GLOW, pal))
	sf.set_animation_loop("idle", true)
	sf.set_animation_speed("idle", 1.8)

	sf.add_animation("walk")
	sf.add_frame("walk", make_texture(ART_WALK_A, pal))
	sf.add_frame("walk", make_texture(ART_WALK_B, pal))
	sf.set_animation_loop("walk", true)
	sf.set_animation_speed("walk", 5.0)
	return sf


## Convierte un patron ASCII en una ImageTexture escalada x3.
static func make_texture(art: Array[String], pal: Dictionary = PALETTE) -> ImageTexture:
	var h := art.size()
	var w := 12
	var img := Image.create(w * SCALE, h * SCALE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var row: String = art[y]
		for x in row.length():
			var col: Variant = pal.get(row[x])
			if col == null:
				continue  # "." y desconocidos: transparente
			for dy in SCALE:
				for dx in SCALE:
					img.set_pixel(x * SCALE + dx, y * SCALE + dy, col)
	return ImageTexture.create_from_image(img)
