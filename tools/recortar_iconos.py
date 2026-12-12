#!/usr/bin/env python3
"""Recorta las hojas de íconos hechas con Gemini en PNG sueltos de 512x512.

Cada hoja es una grilla de 4x4 sobre fondo blanco, con separación despareja.
El script:
  1. detecta la tinta (todo lo que no es fondo blanco) y sus figuras sueltas;
  2. ubica la grilla con las figuras grandes y asigna cada figura (también
     chispas, rayos, espirales y líneas de movimiento) a la celda más cercana;
  3. quita el fondo blanco rellenando desde los bordes, con borde suave y sin
     halo (se "desmultiplica" el blanco en la franja del contorno); los huecos
     cerrados grandes (anillo, antifaz, arco) también se vuelven transparentes;
  4. centra cada ícono en un PNG de 512x512 con el mismo margen.
Además arma una hoja de contacto con cada recorte y su id debajo.

Uso (necesita Pillow, numpy y scipy):
  python3 tools/recortar_iconos.py <carpeta_con_las_hojas> <hoja_de_contacto_dir>
Se corre una sola vez; los PNG quedan en assets/icons/.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
OUT_SIZE = 512
# Margen alrededor del ícono dentro del PNG, en píxeles.
MARGIN = 28
# Un píxel es fondo si su canal más oscuro pasa de esto (fondo de JPEG ~250).
WHITE_MIN = 232
# Diferencia máxima entre canales para contar como blanco (no un pastel).
WHITE_SPREAD = 18
# Área mínima (px) de una figura para ubicar la grilla.
BIG_AREA = 6000
# Área mínima (px) de una mancha para no ser ruido de JPEG.
NOISE_AREA = 12
# Área mínima (px) de un hueco blanco cerrado para volverlo transparente.
HOLE_AREA = 2500

# Hojas: archivo, ids en orden de la grilla (fila por fila) y carpeta destino.
# "fallback" es el escudo de reserva (va a assets/icons/fallback.png).
SHEETS = [
    ("iconos_armas.jpg", "weapons", [
        "shortsword", "dart_pistol", "ember_wand", "hunting_bow",
        "boomerang", "twin_daggers", "spirit_orbs", "storm_rod",
        "blood_vial", "slime_trail", "aura", "stench",
        "kamehameha", "fallback"]),
    # Orden de EVOLUTION_LIBRARY (no el de las armas: blood_vial va antes).
    ("iconos_evoluciones.jpg", "evolutions", [
        "shortsword", "dart_pistol", "ember_wand", "hunting_bow",
        "boomerang", "twin_daggers", "blood_vial", "spirit_orbs",
        "storm_rod", "slime_trail", "aura", "stench",
        "kamehameha"]),
    ("iconos_objetos.jpg", "items", [
        "whetstone", "iron_rations", "lucky_coin", "swift_boots",
        "spring_boots", "magnet", "fart_bag", "keen_eye",
        "titan_blood", "demon_blood", "master_key", "superhero_mask",
        "saiyan_blood", "zenkai", "cosmic_worm"]),
]
# Ícono que reemplaza a uno de la hoja: (carpeta, id) -> archivo suelto.
SINGLES = {("weapons", "dart_pistol"): "icono_dart_pistol.jpg"}
# Huecos más chicos que también se vacían (las espiras de los resortes).
HOLE_AREA_BY_ICON = {("items", "spring_boots"): 120}
# Íconos cuyos blancos cerrados son parte del dibujo (ala, ojo, brillo).
KEEP_WHITE = {
    ("items", "swift_boots"), ("items", "keen_eye"), ("items", "iron_rations"),
    ("evolutions", "kamehameha"), ("weapons", "kamehameha"),
    ("evolutions", "spirit_orbs"), ("weapons", "spirit_orbs"),
}


def white_mask(rgb: np.ndarray) -> np.ndarray:
    lo = rgb.min(axis=2)
    hi = rgb.max(axis=2)
    return (lo >= WHITE_MIN) & ((hi - lo) <= WHITE_SPREAD)


def cluster_1d(values: list[float], count: int) -> list[float]:
    """Centros de `count` grupos en una dimensión (cortes en los saltos más grandes)."""
    vals = sorted(values)
    if len(vals) <= count:
        return vals
    gaps = sorted(range(len(vals) - 1), key=lambda i: vals[i + 1] - vals[i])[-(count - 1):]
    cuts = sorted(gaps)
    groups, start = [], 0
    for c in cuts:
        groups.append(vals[start:c + 1])
        start = c + 1
    groups.append(vals[start:])
    return [sum(g) / len(g) for g in groups]


def split_sheet(rgb: np.ndarray, ids: list[str]) -> dict[str, np.ndarray]:
    """Devuelve, por id, la máscara de las figuras de su celda."""
    ink = ~white_mask(rgb)
    ink = ndimage.binary_opening(ink, iterations=1)
    labels, n = ndimage.label(ink, structure=np.ones((3, 3)))
    objs = ndimage.find_objects(labels)
    areas = ndimage.sum(np.ones_like(labels), labels, range(1, n + 1))
    big = [i for i in range(n) if areas[i] >= BIG_AREA]
    cx = [(objs[i][1].start + objs[i][1].stop) / 2 for i in big]
    cy = [(objs[i][0].start + objs[i][0].stop) / 2 for i in big]
    rows = cluster_1d(cy, 4)
    cols = cluster_1d(cx, 4)
    # Cada figura grande va a su celda (fila, columna más cercanas).
    cell_of: dict[int, tuple[int, int]] = {}
    for i, x, y in zip(big, cx, cy):
        r = min(range(len(rows)), key=lambda k: abs(rows[k] - y))
        c = min(range(len(cols)), key=lambda k: abs(cols[k] - x))
        cell_of[i] = (r, c)
    # Caja de lo grande de cada celda, para asignar lo chico por cercanía.
    boxes: dict[tuple[int, int], list[int]] = {}
    for i, cell in cell_of.items():
        sl = objs[i]
        b = [sl[1].start, sl[0].start, sl[1].stop, sl[0].stop]
        if cell in boxes:
            o = boxes[cell]
            boxes[cell] = [min(o[0], b[0]), min(o[1], b[1]), max(o[2], b[2]), max(o[3], b[3])]
        else:
            boxes[cell] = b
    for i in range(n):
        if i in cell_of or areas[i] < NOISE_AREA:
            continue
        sl = objs[i]
        x = (sl[1].start + sl[1].stop) / 2
        y = (sl[0].start + sl[0].stop) / 2

        def dist(b):
            dx = max(b[0] - x, 0, x - b[2])
            dy = max(b[1] - y, 0, y - b[3])
            return dx * dx + dy * dy
        cell_of[i] = min(boxes, key=lambda k: dist(boxes[k]))
    ordered = sorted(boxes, key=lambda rc: (rc[0], rc[1]))
    if len(ordered) != len(ids):
        raise SystemExit(f"se esperaban {len(ids)} íconos y se hallaron {len(ordered)}")
    masks: dict[str, np.ndarray] = {}
    for icon_id, cell in zip(ids, ordered):
        parts = [i + 1 for i, c in cell_of.items() if c == cell]
        masks[icon_id] = np.isin(labels, parts)
    return masks


def cut_icon(rgb: np.ndarray, region: np.ndarray, keep_white: bool,
             hole_area: int = HOLE_AREA) -> Image.Image:
    """El ícono de `region` sobre fondo transparente, recortado a su borde."""
    ys, xs = np.nonzero(region)
    pad = 12
    y0, y1 = max(ys.min() - pad, 0), min(ys.max() + pad + 1, rgb.shape[0])
    x0, x1 = max(xs.min() - pad, 0), min(xs.max() + pad + 1, rgb.shape[1])
    sub = rgb[y0:y1, x0:x1].astype(np.float32)
    own = ndimage.binary_fill_holes(ndimage.binary_dilation(region[y0:y1, x0:x1], iterations=4))
    white = white_mask(sub.astype(np.uint8))
    # Fondo: blanco unido al borde del recorte, más todo lo que no es de este ícono.
    seed = white.copy()
    seed[1:-1, 1:-1] = False
    labels, _ = ndimage.label(white)
    outside = np.isin(labels, np.unique(labels[seed & white])) & white
    if not keep_white:
        sizes = ndimage.sum(white, labels, range(1, labels.max() + 1))
        for k, s in enumerate(sizes, start=1):
            if s >= hole_area:
                outside |= labels == k
    background = outside | ~own
    # Franja del contorno: alfa desde cuánto se aleja del blanco, color sin blanco.
    band = ndimage.binary_dilation(background, iterations=3) & ~background
    diff = (255.0 - sub).max(axis=2) / 255.0
    alpha = np.ones(sub.shape[:2], np.float32)
    alpha[background] = 0.0
    edge = np.clip((diff - 0.04) / 0.6, 0.0, 1.0)
    alpha[band] = edge[band]
    color = sub.copy()
    a = np.maximum(alpha, 1e-3)[..., None]
    unmixed = (sub - 255.0 * (1.0 - a)) / a
    color[band] = np.clip(unmixed[band], 0, 255)
    rgba = np.dstack([color, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    img = Image.fromarray(rgba, "RGBA")
    return img.crop(img.getbbox())


def place(icon: Image.Image) -> Image.Image:
    room = OUT_SIZE - 2 * MARGIN
    scale = room / max(icon.size)
    size = (max(1, round(icon.width * scale)), max(1, round(icon.height * scale)))
    # Se escala en alfa premultiplicado: el borde no arrastra color del fondo.
    arr = np.asarray(icon).astype(np.float32) / 255.0
    pre = arr.copy()
    pre[..., :3] *= pre[..., 3:4]
    big = Image.fromarray((pre * 255).astype(np.uint8), "RGBA").resize(size, Image.LANCZOS)
    out = np.asarray(big).astype(np.float32) / 255.0
    a = np.maximum(out[..., 3:4], 1e-4)
    out[..., :3] = np.where(out[..., 3:4] > 0, out[..., :3] / a, 0)
    scaled = Image.fromarray((out.clip(0, 1) * 255).astype(np.uint8), "RGBA")
    canvas = Image.new("RGBA", (OUT_SIZE, OUT_SIZE), (0, 0, 0, 0))
    canvas.paste(scaled, ((OUT_SIZE - size[0]) // 2, (OUT_SIZE - size[1]) // 2), scaled)
    return canvas


def contact_sheet(tiles: list[tuple[str, Image.Image]], path: Path) -> None:
    cell, label_h, cols = 200, 34, 8
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell, rows * (cell + label_h)), (40, 44, 52))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial.ttf", 15)
    except OSError:
        font = ImageFont.load_default()
    for k, (name, img) in enumerate(tiles):
        x, y = (k % cols) * cell, (k // cols) * (cell + label_h)
        # Damero: deja ver la transparencia y cualquier halo blanco.
        for cy in range(0, cell, 20):
            for cx in range(0, cell, 20):
                shade = (70, 74, 84) if (cx + cy) // 20 % 2 else (52, 56, 66)
                draw.rectangle([x + cx, y + cy, x + cx + 19, y + cy + 19], fill=shade)
        thumb = img.resize((cell - 8, cell - 8), Image.LANCZOS)
        sheet.paste(thumb, (x + 4, y + 4), thumb)
        draw.text((x + 6, y + cell + 6), name, fill=(240, 240, 240), font=font)
    sheet.save(path)


def main() -> None:
    src = Path(sys.argv[1]).expanduser()
    contact_dir = Path(sys.argv[2]).expanduser()
    tiles = []
    for sheet_name, folder, ids in SHEETS:
        rgb = np.asarray(Image.open(src / sheet_name).convert("RGB"))
        masks = split_sheet(rgb, ids)
        for icon_id in ids:
            keep = (folder, icon_id) in KEEP_WHITE
            single = SINGLES.get((folder, icon_id))
            if single:
                one = np.asarray(Image.open(src / single).convert("RGB"))
                region = ~white_mask(one)
                region = ndimage.binary_opening(region, iterations=1)
                icon = cut_icon(one, region, keep)
            else:
                holes = HOLE_AREA_BY_ICON.get((folder, icon_id), HOLE_AREA)
                icon = cut_icon(rgb, masks[icon_id], keep, holes)
            out = place(icon)
            if icon_id == "fallback":
                dest = ROOT / "assets/icons/fallback.png"
            else:
                dest = ROOT / "assets/icons" / folder / f"{icon_id}.png"
            dest.parent.mkdir(parents=True, exist_ok=True)
            out.save(dest)
            tiles.append((f"{folder}/{icon_id}", out))
    contact_dir.mkdir(parents=True, exist_ok=True)
    contact_sheet(tiles, contact_dir / "hoja_de_contacto_iconos.png")
    print(f"{len(tiles)} iconos")


if __name__ == "__main__":
    main()
