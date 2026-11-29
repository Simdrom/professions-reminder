# Genera los iconos del addon: reloj de arena dorado, grueso y sin detalles
# finos, sobre fondo azul noche. Formas pensadas para leerse a 16-20 px.
#
#   python tools/make_icon.py            -> Media/Icon.tga (64) y Media/IconSmall.tga (32)
#   python tools/make_icon.py --preview  -> además PNG ampliados en Media/preview_*.png
#
# TGA 32 bits sin comprimir, que WoW lee directamente. Cada tamaño se dibuja
# con supermuestreo (8x8) para que el juego no tenga que reducirlo.
import math, os, struct, sys, zlib

SS = 8
GOLD = (1.00, 0.80, 0.22)
GOLD_DARK = (0.55, 0.36, 0.06)
SAND = (1.00, 0.93, 0.62)
GLASS = (0.10, 0.16, 0.34)
BG_IN, BG_OUT = (0.13, 0.22, 0.48), (0.03, 0.05, 0.14)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def sample(u, v):
    """u, v en -1..1 (v hacia arriba). Devuelve RGB."""
    col = mix(BG_IN, BG_OUT, math.hypot(u, v * 0.9) / 1.35)
    ax, av = abs(u), abs(v)

    # Tapas: barras gruesas arriba y abajo
    if 0.58 <= av <= 0.82 and ax <= 0.62:
        return mix(GOLD, GOLD_DARK, (av - 0.58) / 0.24 * 0.8)

    # Ampolla: ancho que crece del cuello (0.10) a los extremos (0.50)
    if av < 0.58:
        half = 0.10 + 0.40 * (av / 0.58) ** 0.9
        if ax <= half:
            # Interior: arena abajo (montón) y un poco arriba, el resto cristal
            inner = half - 0.12
            if ax <= inner:
                if v < -0.12 or (v > 0.30 and ax < inner) or ax < 0.05:
                    return SAND
                return GLASS
            return GOLD  # borde del cristal, grueso

    return col


def render(n):
    rows = []
    for y in range(n):
        row = []
        for x in range(n):
            acc = [0.0, 0.0, 0.0]
            for i in range(SS):
                for j in range(SS):
                    u = (x + (i + 0.5) / SS) / n * 2 - 1
                    v = 1 - (y + (j + 0.5) / SS) / n * 2
                    c = sample(u, v)
                    for k in range(3):
                        acc[k] += c[k]
            row.append(tuple(min(255, int(a / (SS * SS) * 255 + 0.5)) for a in acc))
        rows.append(row)
    return rows  # de arriba abajo


def write_tga(path, rows):
    n = len(rows)
    data = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, n, n, 32, 8))
    for row in reversed(rows):  # TGA: de abajo arriba
        for r, g, b in row:
            data += bytes((b, g, r, 255))
    with open(path, "wb") as f:
        f.write(data)


def write_png(path, rows, scale):
    n = len(rows) * scale
    raw = bytearray()
    for row in rows:
        line = b"".join(bytes(px) * scale for px in row)
        for _ in range(scale):
            raw += b"\x00" + line

    def chunk(t, c):
        return struct.pack(">I", len(c)) + t + c + struct.pack(">I", zlib.crc32(t + c) & 0xFFFFFFFF)

    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", n, n, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(bytes(raw))) + chunk(b"IEND", b""))


if __name__ == "__main__":
    media = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Media")
    preview = "--preview" in sys.argv
    for name, size in (("Icon", 64), ("IconSmall", 32), ("IconTiny", 20)):
        rows = render(size)
        if name != "IconTiny":
            write_tga(os.path.join(media, name + ".tga"), rows)
        if preview:
            write_png(os.path.join(media, "preview_%s.png" % name), rows, 256 // size)
    print("ok")
