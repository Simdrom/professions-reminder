# Genera el icono del addon: reloj de arena dorado sobre fondo azul noche con
# luna creciente. TGA 64x64 RGBA sin comprimir (WoW lo lee directamente).
import math, struct, sys

N, SS = 64, 4  # tamaño y supermuestreo para antialias
out = sys.argv[1]

def lerp(a, b, t): return a + (b - a) * t
def mix(c1, c2, t): return tuple(lerp(a, b, t) for a, b in zip(c1, c2))

def over(dst, src, a):
    return tuple(d * (1 - a) + s * a for d, s in zip(dst, src))

def sample(x, y):
    # coordenadas normalizadas -1..1, y hacia arriba
    u, v = (x / N) * 2 - 1, 1 - (y / N) * 2
    r = math.hypot(u, v)
    # Fondo: degradado radial azul noche -> violeta oscuro
    col = mix((0.16, 0.20, 0.42), (0.04, 0.04, 0.10), min(r / 1.3, 1))
    # Estrellas pequeñas
    for sx, sy in ((-0.72, 0.30), (0.72, -0.30), (-0.72, -0.55), (0.72, 0.55)):
        if math.hypot(u - sx, v - sy) < 0.045: col = (0.85, 0.88, 1.0)

    # Reloj de arena: dos triángulos unidos por el cuello
    ax = abs(u)
    gold, dark_gold, sand = (1.0, 0.80, 0.25), (0.62, 0.42, 0.10), (0.55, 0.82, 1.0)
    if -0.62 <= v <= 0.62:
        half = 0.06 + 0.40 * (abs(v) / 0.62)  # ancho del vidrio
        if ax <= half + 0.07:
            col = dark_gold if ax > half else col  # marco del vidrio
            if ax <= half:
                glass = mix((0.20, 0.26, 0.45), (0.30, 0.38, 0.60), 0.5)
                col = over(col, glass, 0.55)
                # arena: abajo llena hasta v=-0.25, arriba un resto y el hilo
                if v < -0.22 or (v > 0.38) or ax < 0.025:
                    col = mix(sand, (0.95, 0.98, 1.0), max(0, 0.6 - abs(v)))
    # Tapas superior e inferior
    if 0.62 <= abs(v) <= 0.78 and ax <= 0.58:
        col = mix(gold, dark_gold, (abs(v) - 0.62) / 0.16)
    # Columnas laterales
    if 0.50 <= ax <= 0.58 and abs(v) <= 0.62:
        col = mix(gold, dark_gold, (ax - 0.50) / 0.08)

    # Borde biselado del icono
    edge = max(abs(u), abs(v))
    if edge > 0.92: col = mix(col, (0.0, 0.0, 0.0), 0.7)
    elif edge > 0.86: col = mix(col, gold, 0.45)
    return col

pixels = bytearray()
for y in range(N - 1, -1, -1):  # TGA: de abajo arriba
    for x in range(N):
        acc = [0.0, 0.0, 0.0]
        for i in range(SS):
            for j in range(SS):
                c = sample(x + (i + 0.5) / SS, y + (j + 0.5) / SS)
                for k in range(3): acc[k] += c[k]
        r, g, b = (min(255, int(a / (SS * SS) * 255)) for a in acc)
        pixels += bytes((b, g, r, 255))

header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, N, N, 32, 8)
with open(out, "wb") as f:
    f.write(header + pixels)
print("ok", out)
