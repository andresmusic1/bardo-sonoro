"""Genera el sprite del protagonista a partir de la referencia del usuario.

Pipeline:
  1. Recorta la referencia (fondo negro -> alfa 0) a su bounding box real.
  2. Reduce a resolucion logica de sprite (LANCZOS para fidelidad de color).
  3. Cuantiza a una paleta pequena (MEDIANCUT) + ordena colores.
  4. Escala xSCALE con NEAREST -> look pixel-art coherente con el resto del juego.
  5. Variante 'walk': las piernas (filas inferiores) se separan/juntan.

Escribe assets/sprites/bardo_idle.png, bardo_glow.png y bardo_walk.png
(frames logicos; el escalado xSCALE lo aplica SpriteFactory al cargarlos).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

SRC = Path(sys.argv[1])
OUT_DIR = Path(sys.argv[2]) if len(sys.argv) > 2 else Path("assets/sprites")

LOGICAL_W = 48          # ancho logico del sprite
LOGICAL_H = 108         # alto logico: mantiene la estatura en pantalla (~216 px)
N_COLORS = 16
BG_THRESHOLD = 30       # luminancia maxima por debajo de la cual es fondo

SCALE_OUT = 2           # escalado nearest final (estatura igual que el bardo x3)

# Amarillo del cuello de la camisa: se FIJA en la paleta porque ocupa pocos
# pixels y el k-means lo descarta (quedaba invisible en el sprite).
FORCED_COLORS = [(243, 202, 66), (212, 168, 40)]


def subject_origin(path: Path) -> tuple[int, int]:
    """Origen (col, fila) del recorte del sujeto dentro de la referencia
    completa: hay que restarlo para proyectar mascaras medidas a resolución
    completa sobre el lienzo logico."""
    a = np.array(Image.open(path).convert("RGBA"))
    lum = a[..., :3].astype(int).max(axis=2)
    opaque = (lum >= BG_THRESHOLD) & (a[..., 3] > 0)
    ys, xs = np.nonzero(opaque)
    return int(xs.min()), int(ys.min())

## Cuello amarillo de la camisa: ocupa ~55 px en la referencia (0.02% del
## cuerpo), el k-means lo ignora. Se clasifica por color en la imagen LOGICA
## (ya reducida) y se pinta con el amarillo forzado mas claro.
YELLOW_RULE = dict(r_min=170, g_min=125, b_max=130, rg_max=85, gb_min=35)
# En la REFERENCIA completa: el cuello cae en las filas ~280-500; por debajo
# de 560 lo que se detecta "amarillo" es rodilla/pantalon, no cuello.
CUELLO_Y_MAX = 560


def load_subject(path: Path) -> Image.Image:
    im = Image.open(path).convert("RGBA")
    a = np.array(im)
    lum = a[..., :3].astype(int).max(axis=2)
    # Fondo negro: flood desde los bordes, solo pixels oscuros conectados al borde.
    from collections import deque

    h, w = lum.shape
    visited = np.zeros((h, w), dtype=bool)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if not visited[y, x] and lum[y, x] < BG_THRESHOLD:
                visited[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y, x] and lum[y, x] < BG_THRESHOLD:
                visited[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and lum[ny, nx] < BG_THRESHOLD:
                visited[ny, nx] = True
                dq.append((ny, nx))
    a[visited] = (0, 0, 0, 0)
    im = Image.fromarray(a, "RGBA")
    ys, xs = np.where(~visited)
    im = im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    return im


def to_logical(im: Image.Image) -> Image.Image:
    w, h = im.size
    scale = LOGICAL_H / h
    tw = max(1, min(LOGICAL_W, round(w * scale)))
    resized = im.resize((tw, LOGICAL_H), Image.LANCZOS)
    canvas = Image.new("RGBA", (LOGICAL_W, LOGICAL_H), (0, 0, 0, 0))
    canvas.paste(resized, ((LOGICAL_W - tw) // 2, 0), resized)
    return canvas


def strip_halo(im: Image.Image) -> Image.Image:
    """Quita el halo blanco-crema del recorte original (borde de seleccion del
    PNG del usuario). Es piel/camisa deslavada por el feathering: contamina la
    paleta y ensucia la silueta. Se pela desde el exterior solo el material
    claro y desaturado; los blancos reales (dientes) quedan porque no tocan el
    borde transparente."""
    a = np.array(im)
    op = a[..., 3] > 0
    rgb = a[..., :3].astype(np.int32)
    lum = rgb.max(axis=2)
    sat = lum - rgb.min(axis=2)
    halo = np.zeros(op.shape, dtype=bool)
    for _ in range(3):
        padded_h = np.zeros((op.shape[0] + 2, op.shape[1] + 2), dtype=bool)
        padded_h[1:-1, 1:-1] = halo
        padded_t = np.zeros((op.shape[0] + 2, op.shape[1] + 2), dtype=bool)
        padded_t[1:-1, 1:-1] = ~op
        near = (padded_h[:-2, :-2] | padded_h[:-2, 1:-1] | padded_h[:-2, 2:]
                | padded_h[1:-1, :-2] | padded_h[1:-1, 2:]
                | padded_h[2:, :-2] | padded_h[2:, 1:-1] | padded_h[2:, 2:]
                | padded_t[:-2, :-2] | padded_t[:-2, 1:-1] | padded_t[:-2, 2:]
                | padded_t[1:-1, :-2] | padded_t[1:-1, 2:]
                | padded_t[2:, :-2] | padded_t[2:, 1:-1] | padded_t[2:, 2:])
        new = op & ~halo & near & (lum > 190) & (sat < 55)
        if not new.any():
            break
        halo |= new
    a[halo] = (0, 0, 0, 0)
    return Image.fromarray(a, "RGBA")


def yellow_mask_full(im: Image.Image) -> np.ndarray:
    """Detecta el amarillo del cuello en la REFERENCIA completa (a resolucion
    logica desaparece: el cuello mide 2-3 px y el reescalado lo mezcla con la
    camisa roja). Filtra por componentes conexas: se descarta ruido (<=4 px) y
    las manchas que caen por debajo del pecho (pantalón/piernas)."""
    from collections import deque

    a = np.array(im)
    rgb = a[..., :3].astype(np.int32)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    opaque = a[..., 3] > 40
    m = opaque & (r > YELLOW_RULE["r_min"]) & (g > YELLOW_RULE["g_min"]) \
        & (b < YELLOW_RULE["b_max"]) & ((r - g) <= YELLOW_RULE["rg_max"]) \
        & ((g - b) >= YELLOW_RULE["gb_min"])
    h_px, w_px = m.shape
    lab = np.zeros(m.shape, dtype=np.int32)
    keep = np.zeros(m.shape, dtype=bool)
    cur = 0
    for y in range(h_px):
        for x in range(w_px):
            if m[y, x] and lab[y, x] == 0:
                cur += 1
                dq = deque([(y, x)])
                lab[y, x] = cur
                px = []
                while dq:
                    cy, cx = dq.popleft()
                    px.append((cy, cx))
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                        if 0 <= ny < h_px and 0 <= nx < w_px and m[ny, nx] and lab[ny, nx] == 0:
                            lab[ny, nx] = cur
                            dq.append((ny, nx))
                ys = [p[0] for p in px]
                if len(px) <= 4:
                    continue                      # ruido
                if min(ys) > CUELLO_Y_MAX:
                    continue                      # rodilla/pantalon detectados como "amarillo"
                keep[np.array(ys), np.array([p[1] for p in px])] = True
    return keep


def to_logical(im: Image.Image, yellow_full: np.ndarray | None = None,
               crop_origin: tuple[int, int] = (0, 0)) -> tuple[Image.Image, np.ndarray]:
    w, h = im.size
    scale = LOGICAL_H / h
    tw = max(1, min(LOGICAL_W, round(w * scale)))
    resized = im.resize((tw, LOGICAL_H), Image.LANCZOS)
    canvas = Image.new("RGBA", (LOGICAL_W, LOGICAL_H), (0, 0, 0, 0))
    off_x = (LOGICAL_W - tw) // 2
    canvas.paste(resized, (off_x, 0), resized)
    logical_yellow = np.zeros((LOGICAL_H, LOGICAL_W), dtype=bool)
    if yellow_full is not None:
        # IMPORTANTE: yellow_full esta en coordenadas de la REFERENCIA COMPLETA
        # y el sujeto esta recortado en (CROP_X0, CROP_Y0): hay que restar el
        # origen del recorte antes de escalar (si no, cae fuera del lienzo).
        cov = np.zeros((LOGICAL_H, LOGICAL_W), dtype=np.float32)
        cnt = np.zeros((LOGICAL_H, LOGICAL_W), dtype=np.float32)
        ys_full, xs_full = np.nonzero(yellow_full)
        crop_x0, crop_y0 = crop_origin
        ys = ys_full - crop_y0
        xs = xs_full - crop_x0
        inside = (ys >= 0) & (xs >= 0) & (ys < h) & (xs < w)
        ys, xs = ys[inside], xs[inside]
        ly = np.clip((ys * scale).astype(np.int32), 0, LOGICAL_H - 1)
        lx = np.clip((xs * scale).astype(np.int32) + off_x, 0, LOGICAL_W - 1)
        np.add.at(cov, (ly, lx), 1.0)
        ys2, xs2 = np.nonzero(np.array(im)[..., 3] > 40)
        ly2 = np.clip((ys2 * scale).astype(np.int32), 0, LOGICAL_H - 1)
        lx2 = np.clip((xs2 * scale).astype(np.int32) + off_x, 0, LOGICAL_W - 1)
        np.add.at(cnt, (ly2, lx2), 1.0)
        with np.errstate(divide="ignore", invalid="ignore"):
            ratio = np.where(cnt > 0, cov / np.maximum(cnt, 1.0), 0.0)
        # El cuello mide 2-3 px de referencia por pixel logico (~1/7 de la
        # celda): umbral bajo + dilatacion de 1 px para que la banda quede
        # continua. El filtro por region (CUELLO_Y_MAX) evita manchar el resto.
        seed = ratio >= 0.06
        padded = np.zeros((LOGICAL_H + 2, LOGICAL_W + 2), dtype=bool)
        padded[1:-1, 1:-1] = seed
        dil = (padded[:-2, :-2] | padded[:-2, 1:-1] | padded[:-2, 2:]
               | padded[1:-1, :-2] | padded[1:-1, 2:]
               | padded[2:, :-2] | padded[2:, 1:-1] | padded[2:, 2:])
        logical_yellow = dil                     # dil ya tiene tamano logico
    return canvas, logical_yellow


def quantize(im: Image.Image, yellow: np.ndarray) -> Image.Image:
    """Cuantiza RGB a paleta pequena conservando el alfa.

    La paleta se calcula SOLO sobre pixels opacos (si entra el negro del fondo,
    MEDIANCUT gasta una entrada en el fondo y mancha los bordes).
    """
    a = np.array(im)
    opaque = a[..., 3] > 40
    rgb = a[..., :3].astype(np.int32)
    yellow = yellow & opaque

    rest = opaque & ~yellow
    palette_lut = np.array(FORCED_COLORS, dtype=np.int32)
    if rest.any():
        strip = Image.fromarray(rgb[rest].reshape(1, -1, 3).astype(np.uint8), "RGB")
        pal = strip.quantize(colors=max(2, N_COLORS - len(FORCED_COLORS)),
                             method=Image.MEDIANCUT, kmeans=3)
        palette = pal.getpalette()[: (N_COLORS - len(FORCED_COLORS)) * 3]
        palette_lut = np.vstack([palette_lut, np.array(palette, dtype=np.int32).reshape(-1, 3)])

    out = a.copy()
    out[~opaque] = 0

    def nearest(mask: np.ndarray, lut: np.ndarray) -> None:
        src = rgb[mask]
        d = ((src[:, None, :] - lut[None, :, :]) ** 2).sum(axis=2)
        out[mask, :3] = lut[d.argmin(axis=1)]

    nearest(yellow, palette_lut[: len(FORCED_COLORS)])
    nearest(rest, palette_lut[len(FORCED_COLORS):])
    # Ojos/cejas/pupilas: negro plano para que la cara sea legible a esta escala.
    dark = opaque & (rgb.max(axis=2) < 70) & ~yellow
    out[dark, :3] = np.array([22, 18, 20], dtype=np.int32)
    return Image.fromarray(out, "RGBA")


def upscale(im: Image.Image) -> Image.Image:
    return im.resize((im.width * SCALE_OUT, im.height * SCALE_OUT), Image.NEAREST)


def clean_edges(im: Image.Image) -> Image.Image:
    """Limpia la silueta: quita pixels sueltos (ruido de LANCZOS) y rellena
    huecos de 1 px. Se aplica sobre el alfa ya endurecido."""
    a = np.array(im)
    m = a[..., 3] > 0
    # 1) Rellena huecos de 1 px rodeados por >=5 vecinos opacos.
    for _ in range(2):
        padded = np.zeros((m.shape[0] + 2, m.shape[1] + 2), dtype=bool)
        padded[1:-1, 1:-1] = m
        n = (padded[:-2, :-2].astype(np.int8) + padded[:-2, 1:-1] + padded[:-2, 2:]
             + padded[1:-1, :-2] + padded[1:-1, 2:]
             + padded[2:, :-2] + padded[2:, 1:-1] + padded[2:, 2:])
        fill = (~m) & (n >= 5)
        if not fill.any():
            break
        m = m | fill
    # 2) Quita pixels sueltos (<=1 vecino opaco) y componentes de tamano 1-2.
    for _ in range(3):
        padded = np.zeros((m.shape[0] + 2, m.shape[1] + 2), dtype=bool)
        padded[1:-1, 1:-1] = m
        n = (padded[:-2, :-2].astype(np.int8) + padded[:-2, 1:-1] + padded[:-2, 2:]
             + padded[1:-1, :-2] + padded[1:-1, 2:]
             + padded[2:, :-2] + padded[2:, 1:-1] + padded[2:, 2:])
        drop = m & (n <= 1)
        if not drop.any():
            break
        m = m & ~drop
    a[~m] = 0
    return Image.fromarray(a, "RGBA")


def harden_alpha(im: Image.Image) -> Image.Image:
    """Alfa binario: el pixel-art no usa semitransparencia (evita halos)."""
    a = np.array(im)
    a[..., 3] = np.where(a[..., 3] > 40, 255, 0)
    a[a[..., 3] == 0] = 0
    return Image.fromarray(a, "RGBA")


def walk_variant(idle: Image.Image, yellow: np.ndarray) -> Image.Image:
    """Piernas abiertas: la zona de piernas (ultima ~30% de filas) se desplaza
    horizontalmente de forma progresiva hacia afuera, y el conjunto sube 2 px
    (el paso levanta al personaje)."""
    a = np.array(idle)
    h, w, _ = a.shape
    start = int(h * 0.70)
    region = a[start:, :, :]
    mask = region[..., 3] > 40
    ymask = yellow[start:, :]
    shifted = np.zeros_like(region)
    shifted_mask = np.zeros_like(mask)
    shifted_yellow = np.zeros_like(ymask)
    max_shift = max(2, w // 9)
    span = h - start
    for i in range(span):
        xs = np.where(mask[i])[0]
        if not xs.size:
            continue
        t = i / max(1, span - 1)          # 0 arriba -> 1 abajo
        shift = int(round(max_shift * t))
        row = region[i]
        for x in xs:
            dx = 0
            if x < w // 2:
                dx = -shift
            elif x > w // 2:
                dx = shift
            nx = x + dx
            if 0 <= nx < w:
                shifted[i, nx] = row[x]
                shifted_mask[i, nx] = True
                shifted_yellow[i, nx] = ymask[i, x]
    out = np.zeros_like(a)
    bob = 2                                # levanta el cuerpo en el paso
    out[bob:, :, :] = a[: h - bob, :, :]
    leg_rows = min(span, h - (bob + start))   # el paso recorta la fila inferior
    out[bob + start : bob + start + leg_rows, :, :] = shifted[:leg_rows]
    return harden_alpha(Image.fromarray(out, "RGBA"))


def glow_variant(idle: Image.Image, yellow: np.ndarray) -> Image.Image:
    """Idle con la camisa ligeramente mas luminosa (parpadeo suave). El
    amarillo del cuello se preserva tal cual (si no, el realce lo convierte
    en rojo y el cuello desaparece en ese frame)."""
    a = np.array(idle).copy()
    rgb = a[..., :3].astype(np.int32)
    # Solo los rojos (camisa/pelo): realce modesto, nunca el cuello amarillo.
    is_red = (rgb[..., 0] > 120) & (rgb[..., 0] - rgb[..., 1] > 45) & ~yellow
    for c in range(3):
        chan = rgb[..., c]
        chan[is_red] = np.clip(chan[is_red] + 26 - c * 6, 0, 255)
    a[..., :3] = rgb.astype(np.uint8)
    return Image.fromarray(a, "RGBA")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    subject = load_subject(SRC)
    full_ref = Image.open(SRC).convert("RGBA")
    subject = strip_halo(subject)          # quita el borde de seleccion del PNG
    print("subject crop:", subject.size)
    yfull = yellow_mask_full(full_ref)     # referencia completa, filtrada
    print("amarillo cuello en referencia:", int(yfull.sum()))
    origin = subject_origin(SRC)
    print("origen del recorte del sujeto:", origin)
    logical, yellow = to_logical(subject, yfull, origin)
    print("pixeles amarillos (logicos):", int(yellow.sum()))
    logical = harden_alpha(quantize(logical, yellow))
    logical = clean_edges(logical)
    la = np.array(logical)
    yellow = yellow & (la[..., 3] > 0)
    la[yellow, :3] = np.array(FORCED_COLORS[0], dtype=np.uint8)   # cuello uniforme
    logical = Image.fromarray(la, "RGBA")
    idle = upscale(logical)
    walk = upscale(walk_variant(logical, yellow))
    glow = upscale(glow_variant(logical, yellow))
    for name, img in (("bardo_idle", idle), ("bardo_glow", glow), ("bardo_walk", walk)):
        p = OUT_DIR / f"{name}.png"
        img.save(p)
        print("wrote", p, img.size)
    # Muestra de inspeccion: los 3 frames sobre fondo parecido al del juego
    demo = Image.new("RGBA", (idle.width * 3 + 80, idle.height + 40), (40, 56, 40, 255))
    for i, img in enumerate((idle, glow, walk)):
        demo.paste(img, (20 + i * (idle.width + 20), 20), img)
    demo_path = OUT_DIR / "bardo_preview.png"
    demo.save(demo_path)
    print("wrote", demo_path, demo.size)
    cols, counts = np.unique(la[la[..., 3] > 0][:, :3], axis=0, return_counts=True)
    order = np.argsort(-counts)
    print("paleta final:", [tuple(int(v) for v in cols[i]) for i in order])


if __name__ == "__main__":
    main()
