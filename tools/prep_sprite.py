"""Pipeline reusable de pixel-art: ilustracion/foto -> sprite del juego.

Derivado de tools/prep_player_sprite.py (que queda como referencia del caso
del protagonista). Sirve para los demas elementos que se van a redibujar con
el mismo lenguaje visual: el bardo que cuenta el bosque, las notas-glicos de
entrada a los minijuegos, las puertas, vegetacion estatica, etc.

Uso:
  python tools/prep_sprite.py <ref.png> <out_dir> <nombre_base> \
         [--w 48] [--h 108] [--scale 2] [--colors 16] \
         [--protected "r>170,g>125,b<130,r-g<=85,g-b>=35"] \
         [--protected-color "243,202,66"] \
         [--keep-above 560] [--min-part 5] [--no-halo] [--variants "walk,glow"]

Reglas de oro (por qué existe cada paso):
  1. El fondo se elimina por flood-fill desde los bordes, no por umbral global:
     asi los negros INTERNOS del dibujo (contornos, ojos) sobreviven.
  2. La resolucion LOGICA se fija por ALTURA objetivo (h) para que el sprite
     ocupe en pantalla lo mismo que el elemento que reemplaza; el ancho se
     deriva manteniendo relacion de aspecto.
  3. Los detalles finos (ribetes, brillos de 2-3 px) DESAPARECEN al reducir,
     y k-means los saca de la paleta. Se detectan con una regla RGB sobre la
     REFERENCIA COMPLETA, se filtran por componente conexa (ruido) y por zona
     (--keep-above: filas de la referencia donde tiene sentido ese color) y se
     proyectan al lienzo logico por cobertura (umbral bajo + dilatacion 1 px).
  4. CRITICO: la mascara se mide en coordenadas de la imagen COMPLETA y el
     lienzo logico nace del sujeto RECCORTADO. Siempre se resta el origen del
     recorte antes de escalar; si no, el detalle cae fuera del lienzo y
     desaparece sin error (0 pixeles).
  5. Halo: los PNG exportados desde herramientas de imagen traen un borde
     blanco-crema por feathering; se pela desde el exterior (claro+desaturado
     y pegado a transparencia) para no contaminar paleta ni silueta.
  6. Alfa binario + escalado NEAREST: el pixel-art no usa semitransparencia.
"""
from __future__ import annotations

import argparse
import re
import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

BG_THRESHOLD = 30


# ------------------------------------------------------------------ utilidades
def _dilating(mask: np.ndarray, iters: int = 1) -> np.ndarray:
    """Dilatacion 8-vECINOS por sllices de numpy (sin scipy). OJO: el OR de
    los 8 slices de un pad (H+2,W+2) ya devuelve tamano (H,W) -> no volver a
    recortar [1:-1,1:-1] o el array se encoge y rompe el broadcast."""
    out = mask.copy()
    for _ in range(iters):
        p = np.zeros((out.shape[0] + 2, out.shape[1] + 2), dtype=bool)
        p[1:-1, 1:-1] = out
        out = (p[:-2, :-2] | p[:-2, 1:-1] | p[:-2, 2:]
               | p[1:-1, :-2] | p[1:-1, 2:]
               | p[2:, :-2] | p[2:, 1:-1] | p[2:, 2:])
    return out


def rule_mask(rgb: np.ndarray, rule: str) -> np.ndarray:
    """Regla RGB escrita a mano: 'r>170,g>125,b<130,r-g<=85,g-b>=35'."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    env = {"r": r, "g": g, "b": b, "r-g": r - g, "r-b": r - b, "g-b": g - b,
           "g-r": g - r, "b-r": b - r, "b-g": b - g, "max": rgb.max(axis=2),
           "min": rgb.min(axis=2)}
    expr = " & ".join(f"({c.strip()})" for c in rule.split(","))
    return eval(expr, {"__builtins__": {}}, env)  # noqa: S307 (formula propia)


def color_components(mask: np.ndarray, min_part: int = 5,
                     keep_above_row: int | None = None,
                     keep_below_row: int | None = None) -> np.ndarray:
    """Componentes conexas de la mascara; descarta ruido y zonas imposibles
    (p. ej. el 'amarillo' que en realidad es rodilla o pantalón)."""
    h_px, w_px = mask.shape
    lab = np.zeros(mask.shape, dtype=np.int32)
    keep = np.zeros(mask.shape, dtype=bool)
    cur = 0
    for y in range(h_px):
        for x in range(w_px):
            if mask[y, x] and lab[y, x] == 0:
                cur += 1
                dq = deque([(y, x)])
                lab[y, x] = cur
                px: list[tuple[int, int]] = []
                while dq:
                    cy, cx = dq.popleft()
                    px.append((cy, cx))
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                        if 0 <= ny < h_px and 0 <= nx < w_px and mask[ny, nx] and lab[ny, nx] == 0:
                            lab[ny, nx] = cur
                            dq.append((ny, nx))
                ys = [p[0] for p in px]
                if len(px) <= min_part:
                    continue
                if keep_above_row is not None and min(ys) > keep_above_row:
                    continue
                if keep_below_row is not None and max(ys) < keep_below_row:
                    continue
                keep[ys, [p[1] for p in px]] = True
    return keep


# -------------------------------------------------------------------- pipeline
def load_subject(path: Path) -> tuple[Image.Image, tuple[int, int]]:
    """Fondo negro -> alfa 0 por flood desde los bordes; devuelve el sujeto
    recortado y el ORIGEN (col, fila) del recorte en la imagen completa."""
    im = Image.open(path).convert("RGBA")
    a = np.array(im)
    lum = a[..., :3].astype(int).max(axis=2)
    h, w = lum.shape
    visited = np.zeros((h, w), dtype=bool)
    dq: deque[tuple[int, int]] = deque()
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
    origin = (int(xs.min()), int(ys.min()))
    im = im.crop((origin[0], origin[1], int(xs.max()) + 1, int(ys.max()) + 1))
    return im, origin


def strip_halo(im: Image.Image, passes: int = 3) -> Image.Image:
    a = np.array(im)
    op = a[..., 3] > 0
    rgb = a[..., :3].astype(np.int32)
    lum = rgb.max(axis=2)
    sat = lum - rgb.min(axis=2)
    halo = np.zeros(op.shape, dtype=bool)
    for _ in range(passes):
        near = _dilating(halo | (~op))
        new = op & ~halo & near & (lum > 190) & (sat < 55)
        if not new.any():
            break
        halo |= new
    a[halo] = (0, 0, 0, 0)
    return Image.fromarray(a, "RGBA")


def to_logical(im: Image.Image, logical_w: int, logical_h: int):
    w, h = im.size
    scale = logical_h / h
    tw = max(1, min(logical_w, round(w * scale)))
    resized = im.resize((tw, logical_h), Image.LANCZOS)
    canvas = Image.new("RGBA", (logical_w, logical_h), (0, 0, 0, 0))
    off_x = (logical_w - tw) // 2
    canvas.paste(resized, (off_x, 0), resized)
    return canvas, scale, off_x


def project_full_mask(full_mask: np.ndarray, subject: Image.Image,
                      crop_origin: tuple[int, int], logical_w: int, logical_h: int,
                      scale: float, off_x: int, coverage: float = 0.06,
                      dilate: int = 1) -> np.ndarray:
    """Proyecta una mascara medida en la REFERENCIA COMPLETA al lienzo logico.
    Se resta el origen del recorte ANTES de escalar (bug clasico: sin esto el
    detalle cae fuera del lienzo y desaparece en silencio). El denominador de
    la cobertura son los pixeles OPACOS del sujeto que caen en cada celda."""
    w, h = subject.size
    cov = np.zeros((logical_h, logical_w), dtype=np.float32)
    cnt = np.zeros((logical_h, logical_w), dtype=np.float32)
    ys_full, xs_full = np.nonzero(full_mask)
    ys = ys_full - crop_origin[1]
    xs = xs_full - crop_origin[0]
    inside = (ys >= 0) & (xs >= 0) & (ys < h) & (xs < w)
    ys, xs = ys[inside], xs[inside]
    ly = np.clip((ys * scale).astype(np.int32), 0, logical_h - 1)
    lx = np.clip((xs * scale).astype(np.int32) + off_x, 0, logical_w - 1)
    np.add.at(cov, (ly, lx), 1.0)
    sa = np.array(subject)
    ys2, xs2 = np.nonzero(sa[..., 3] > 40)
    ly2 = np.clip((ys2 * scale).astype(np.int32), 0, logical_h - 1)
    lx2 = np.clip((xs2 * scale).astype(np.int32) + off_x, 0, logical_w - 1)
    np.add.at(cnt, (ly2, lx2), 1.0)
    with np.errstate(divide="ignore", invalid="ignore"):
        ratio = np.where(cnt > 0, cov / np.maximum(cnt, 1.0), 0.0)
    seed = ratio >= coverage
    return _dilating(seed, dilate) if dilate else seed


def harden_alpha(im: Image.Image) -> Image.Image:
    a = np.array(im)
    a[..., 3] = np.where(a[..., 3] > 0, 255, 0).astype(np.uint8)
    return Image.fromarray(a, "RGBA")


def median_cut(pixels: np.ndarray, n_colors: int) -> list[np.ndarray]:
    """MEDIANCUT propio sobre la muestra dada (PIL no admite mascara de region,
    y aqui necesitamos excluir fondo y pixeles protegidos de la paleta)."""
    boxes = [pixels]
    while len(boxes) < n_colors:
        # partir la caja con mayor rango, por la mediana de su canal mas ancho
        best, best_range, best_ch = None, -1, 0
        for i, box in enumerate(boxes):
            if box.shape[0] < 2:
                continue
            rng = box.max(axis=0) - box.min(axis=0)
            ch = int(np.argmax(rng))
            if rng[ch] > best_range:
                best, best_range, best_ch = i, int(rng[ch]), ch
        if best is None or best_range <= 0:
            break
        box = boxes[best]
        med = np.median(box[:, best_ch])
        left = box[box[:, best_ch] <= med]
        right = box[box[:, best_ch] > med]
        if left.shape[0] == 0 or right.shape[0] == 0:
            break
        boxes[best] = left
        boxes.append(right)
    return [b.mean(axis=0) for b in boxes if b.shape[0] > 0]


def quantize(im: Image.Image, protected: np.ndarray | None,
             protected_colors: list[tuple[int, int, int]], n_colors: int) -> Image.Image:
    """Paleta MEDIANCUT sobre pixeles OPACOS y no protegidos, luego snap al
    color mas cercano. Los pixeles protegidos se excluyen del k-means Y del
    snap (si no, el cuello amarillo vuelve a tragarse por el rojo dominante)."""
    a = np.array(im)
    out = a.copy()
    op = a[..., 3] > 0
    forced = [np.array(c, dtype=np.float64) for c in protected_colors]
    usable = op.copy()
    if protected is not None:
        usable &= ~protected
    n_pal = max(1, n_colors - len(forced))
    sample = a[usable][:, :3].astype(np.float64)
    if sample.shape[0] > 40000:      # submuestreo determinista (mismo resultado)
        sample = sample[:: max(1, sample.shape[0] // 40000)]
    palette = median_cut(sample, n_pal)
    if not palette:
        return Image.fromarray(out, "RGBA")
    stack = np.stack(palette)
    rgb = a[..., :3].astype(np.float64)
    idx = np.argmin(((rgb[..., None, :] - stack[None, None, :, :]) ** 2).sum(axis=3), axis=2)
    chosen = stack[idx]
    out[usable, :3] = chosen[usable].astype(np.uint8)
    if protected is not None and forced:
        out[protected & op, :3] = forced[0].astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def upscale(im: Image.Image, factor: int) -> Image.Image:
    return im.resize((im.width * factor, im.height * factor), Image.NEAREST)


def walk_variant(idle: Image.Image, start_frac: float = 0.70) -> Image.Image:
    """Ciclo de marcha sin asset nuevo: las filas inferiores se abren en
    abanico + un bob de 2 px. Preserva cualquier pixel protegido que ya este
    en esas filas."""
    a = np.array(idle)
    h, w = a.shape[:2]
    start = int(h * start_frac)
    span = h - start
    max_shift = max(2, w // 9)
    shifted = np.zeros_like(a[start:])
    for i in range(span):
        shift = int(round(max_shift * (i + 1) / max(1, span)))
        row = a[start + i]
        mask = row[:, 3] > 0
        for x in np.flatnonzero(mask):
            dx = 0
            if x < w // 2:
                dx = -shift
            elif x > w // 2:
                dx = shift
            nx = x + dx
            if 0 <= nx < w:
                shifted[i, nx] = row[x]
    out = a.copy()
    bob = 2
    out[bob:, :, :] = a[: h - bob, :, :]
    leg_rows = min(span, h - (bob + start))       # el bob recorta la ultima fila
    out[bob + start: bob + start + leg_rows, :, :] = shifted[:leg_rows]
    return harden_alpha(Image.fromarray(out, "RGBA"))


def glow_variant(idle: Image.Image, protected: np.ndarray | None = None,
                 boost: int = 26) -> Image.Image:
    """Idle realzado (parpadeo). Los pixeles protegidos NO se realzan: un boost
    sobre 'rojizos' convierte el amarillo en rojo y el detalle desaparece en
    ese frame mientras sus hermanos lo conservan."""
    a = np.array(idle).copy()
    rgb = a[..., :3].astype(np.int32)
    is_warm = (rgb[..., 0] > 120) & (rgb[..., 0] - rgb[..., 1] > 45)
    if protected is not None:
        is_warm &= ~protected
    for c in range(3):
        chan = rgb[..., c]
        chan[is_warm] = np.clip(chan[is_warm] + boost - c * 6, 0, 255)
    a[..., :3] = rgb.astype(np.uint8)
    return Image.fromarray(a, "RGBA")


def resize_straight(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    """Downscale de RGBA tratando el alfa como straight (no premultiplied).

    resize() plano mezcla los pixeles transparentes con los visibles y oscurece
    el borde. Se reescriben los RGB visibles divididos por el alfa antes de
    filtrar y se revierte despues."""
    im = im.convert("RGBA")
    a = np.array(im).astype(np.float64)
    alpha = a[..., 3] / 255.0
    vis = alpha > 1e-4
    rgb = a[..., :3].copy()
    for k in range(3):
        ch = rgb[..., k]
        ch[vis] = ch[vis] / alpha[vis]
    work = np.dstack([rgb, a[..., 3]]).astype(np.uint8)
    out = Image.fromarray(work, "RGBA").resize(size, Image.LANCZOS)
    b = np.array(out).astype(np.float64)
    oa = b[..., 3] / 255.0
    ov = oa > 1e-4
    for k in range(3):
        ch = b[..., k]
        ch[ov] = np.clip(ch[ov] * oa[ov], 0, 255)
    return Image.fromarray(np.clip(b, 0, 255).astype(np.uint8), "RGBA")


def fit_size(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    if im.size == size:
        return im
    if im.width > size[0] or im.height > size[1]:
        return resize_straight(im, size)
    return im.resize(size, Image.LANCZOS)


def build(src: Path, out_dir: Path, base: str, logical_w: int, logical_h: int,
          scale_out: int, n_colors: int, rule: str | None,
          protected_colors: list[tuple[int, int, int]], keep_above: int | None,
          min_part: int, variants: list[str], halo: bool = True,
          keep_below: int | None = None,
          coverage: float = 0.06, dilate: int = 1, soft_alpha: bool = False,
          supersample: int = 1, display: tuple[int, int] | None = None) -> list[Path]:
    full_ref = Image.open(src).convert("RGBA")
    subject, origin = load_subject(src)
    if halo:
        subject = strip_halo(subject)
    lw, lh = logical_w, logical_h
    if supersample > 1:
        # render interno supersample x mas grande y downsampling LANCZOS a
        # display: mitad de tamano en pantalla SIN perder nitidez ni detalle
        lw = int(round(logical_w * supersample))
        lh = int(round(logical_h * supersample))
    logical, scale, off_x = to_logical(subject, lw, lh)
    soft_a = np.array(logical)[..., 3]   # alfa original (antialiased) para --soft-alpha

    protected = None
    if rule:
        full_mask = color_components(
            color_mask_full(full_ref, rule), min_part=min_part,
            keep_above_row=keep_above, keep_below_row=keep_below)
        protected = project_full_mask(
            full_mask, subject, origin, lw, lh, scale, off_x,
            coverage, dilate)
        print(f"protegidos en referencia: {int(full_mask.sum())} -> lienzo: {int(protected.sum())}")

    img = harden_alpha(quantize(logical, protected, protected_colors, n_colors))
    if protected is not None:
        la = np.array(img)
        la[protected & (la[..., 3] > 0), :3] = np.array(protected_colors[0], dtype=np.uint8)
        img = Image.fromarray(la, "RGBA")

    outs: list[Path] = []
    imgs = {"": img}
    for v in variants:
        if v == "walk":
            imgs["_walk"] = walk_variant(img)
        elif v == "glow":
            imgs["_glow"] = glow_variant(img, protected)
    soft_ref = None
    soft_tiles = None
    disp = display
    if supersample > 1 and disp is None:
        disp = (logical_w, logical_h)
    if soft_alpha:
        fa = Image.fromarray(soft_a, "L")
        soft_ref = upscale(fa, scale_out)
        soft_tiles = upscale(fa, 1)
        if disp is not None:
            soft_ref = fit_size(soft_ref, disp)
            soft_tiles = fit_size(soft_tiles, disp)
        if soft_ref.mode != "L":
            soft_ref = soft_ref.convert("L")
        if soft_tiles.mode != "L":
            soft_tiles = soft_tiles.convert("L")
    for suffix, im in imgs.items():
        up = upscale(im, scale_out)
        if disp is not None and up.size != disp:
            up = fit_size(up, disp)
        p = out_dir / f"{base}{suffix}.png"
        up.save(p)
        outs.append(p)
        print("wrote", p, up.size)
        if soft_alpha:
            # RGB cuantizado + alfa original (antialiased): se lee como la
            # ilustracion, no como pixel art de 8 bits
            sa = np.array(up)
            sa[..., 3] = np.array(soft_ref)
            sp = out_dir / f"{base}{suffix}_soft.png"
            Image.fromarray(sa, "RGBA").save(sp)
            outs.append(sp)
            print("wrote", sp, up.size)
    # preview multi-frame sobre fondo de mapa
    def _tile(i: Image.Image) -> Image.Image:
        t = upscale(i, 1)
        if disp is not None:
            t = fit_size(t, disp)
        return t
    tiles = [_tile(i) for i in imgs.values()]
    if soft_alpha:
        tiles = []
        for im in imgs.values():
            sa = np.array(_tile(im))
            sa[..., 3] = np.array(soft_tiles)
            tiles.append(Image.fromarray(sa, "RGBA"))
    prev = Image.new("RGBA", (sum(t.width for t in tiles) + 32 * (len(tiles) + 1),
                             max(t.height for t in tiles) + 64), (40, 60, 42, 255))
    x = 32
    for t in tiles:
        prev.alpha_composite(t, (x, 32))
        x += t.width + 32
    pp = out_dir / f"{base}_preview.png"
    prev.save(pp)
    outs.append(pp)
    print("preview:", pp)
    return outs


def color_mask_full(im: Image.Image, rule: str) -> np.ndarray:
    a = np.array(im)
    rgb = a[..., :3].astype(np.int32)
    return (a[..., 3] > 40) & rule_mask(rgb, rule)


def _parse_size(text: str | None) -> tuple[int, int] | None:
    if not text:
        return None
    vals = [int(v) for v in re.split(r"[x,\s]+", text) if v != ""]
    if len(vals) != 2:
        raise SystemExit("--display necesita dos numeros, ej. '66x108'")
    return (vals[0], vals[1])


def _parse_colors(text: str) -> list[tuple[int, int, int]]:
    out = []
    for chunk in text.split(";"):
        chunk = chunk.strip()
        if not chunk:
            continue
        vals = tuple(int(v) for v in re.split(r"[,\s]+", chunk) if v != "")
        out.append(vals[:3])  # type: ignore[arg-type]
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description="Ilustracion -> sprite pixel-art (pipeline reutilizable)")
    ap.add_argument("src")
    ap.add_argument("out_dir")
    ap.add_argument("base")
    ap.add_argument("--w", type=int, default=48)
    ap.add_argument("--h", type=int, default=108)
    ap.add_argument("--scale", type=int, default=2)
    ap.add_argument("--colors", type=int, default=16)
    ap.add_argument("--protected", default=None,
                    help="regla RGB, ej. 'r>170,g>125,b<130,r-g<=85,g-b>=35'")
    ap.add_argument("--protected-color", default="243,202,66")
    ap.add_argument("--keep-above", type=int, default=None,
                    help="descarta componentes que empiecen POR DEBAJO de esta fila de la REFERENCIA")
    ap.add_argument("--keep-below", type=int, default=None,
                    help="descarta componentes que terminen POR ENCIMA de esta fila de la REFERENCIA")
    ap.add_argument("--min-part", type=int, default=5)
    ap.add_argument("--variants", default="")
    ap.add_argument("--no-halo", action="store_true")
    ap.add_argument("--soft-alpha", action="store_true",
                    help="ademas del sprite de alfa binario, emite <base>_soft.png con el borde antialiased original")
    ap.add_argument("--supersample", type=int, default=1,
                    help="renderiza internamente N x mas grande y baja a --display con LANCZOS (nitidez al reducir)")
    ap.add_argument("--display", default=None,
                    help="tamano final del PNG, ej. '66x108' o '66,108' (por defecto igual a --w/--h)")
    ap.add_argument("--coverage", type=float, default=0.06)
    ap.add_argument("--dilate", type=int, default=1)
    ap.add_argument("--from-full", action="store_true",
                    help="usar la imagen completa sin recortar (elemento ya encuadrado)")
    a = ap.parse_args()
    out_dir = Path(a.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    src = Path(a.src)
    if a.from_full:
        # elemento ya recortado/encuadrado: se copia a un temporal con recorte
        # identidad para reutilizar el mismo codigo
        im = Image.open(src).convert("RGBA")
        tmp = out_dir / f"__{a.base}_full.png"
        im.save(tmp)
        src = tmp
    build(src, out_dir, a.base, a.w, a.h, a.scale, a.colors, a.protected,
          _parse_colors(a.protected_color), a.keep_above, a.min_part,
          [v for v in a.variants.split(",") if v], halo=not a.no_halo,
          coverage=a.coverage, dilate=a.dilate, keep_below=a.keep_below, soft_alpha=a.soft_alpha,
          supersample=a.supersample,
          display=_parse_size(a.display))


if __name__ == "__main__":
    main()
