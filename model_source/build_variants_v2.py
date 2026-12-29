"""PyWire ??? build 4 DIFFERENT chip model variants (same footprint, different silhouettes).

Each variant is a genuinely different 3D shape, not just a different material pack:
  v1 CYAN CORE    ??? standard chip (current look)
  v2 AMBER VAULT  ??? low, wide vault block (short profile)
  v3 GOLD EDGE    ??? thin plaque (slim, flat)
  v4 SILVER WHITE ??? tall tower (high totem)

All variants share the same 45 x 45 footprint (2.25 x 2.25 world units) so the
uniform SetModelScale(2.25/45) in init.lua keeps the in-game footprint consistent.
Heights and internal features differ, so the silhouettes read as genuinely different.

Run:  python build_variants_v2.py
"""
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "model_source"
OUT.mkdir(parents=True, exist_ok=True)


# --- reuse the same mesh machinery as build_models.py ---
class Mesh:
    def __init__(self): self.tris = []

    def tri(self, mat, a, b, c):
        u = tuple(b[i] - a[i] for i in range(3))
        v = tuple(c[i] - a[i] for i in range(3))
        n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        d = math.sqrt(sum(x * x for x in n))
        if d < 1e-8: return
        self.tris.append((mat, (a, b, c), tuple(x / d for x in n)))

    def quad(self, mat, a, b, c, d):
        self.tri(mat, a, b, c); self.tri(mat, a, c, d)

    def prism(self, mat, polygon, z0, z1):
        bottom = [(x, y, z0) for x, y in polygon]
        top = [(x, y, z1) for x, y in polygon]
        for i in range(1, len(polygon) - 1):
            self.tri(mat, top[0], top[i], top[i + 1])
            self.tri(mat, bottom[0], bottom[i + 1], bottom[i])
        for i in range(len(polygon)):
            j = (i + 1) % len(polygon)
            self.quad(mat, bottom[i], bottom[j], top[j], top[i])

    def box(self, mat, x, y, w, h, z0, z1, chamfer=0):
        a, b = w / 2, h / 2
        c = min(chamfer, a * .95, b * .95)
        if c:
            poly = [(-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c),
                    (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c)]
        else:
            poly = [(-a, -b), (a, -b), (a, b), (-a, b)]
        self.prism(mat, [(x + i, y + j) for i, j in poly], z0, z1)

    def circle(self, mat, x, y, r, z0, z1, n=16):
        self.prism(mat, [(x + math.cos(t * math.tau / n) * r,
                          y + math.sin(t * math.tau / n) * r) for t in range(n)], z0, z1)

    def trace(self, mat, a, b, w, z0, z1):
        x, y = a; q, p = b
        length = math.hypot(q - x, p - y)
        if length < 0.001: return
        dx, dy = (q - x) / length, (p - y) / length
        s, t = -dy * w / 2, dx * w / 2
        self.prism(mat, [(x - s, y - t), (q - s, p - t), (q + s, p + t), (x + s, y + t)], z0, z1)

    def write(self, path):
        with path.open("w", encoding="ascii", newline="\n") as out:
            out.write('version 1\nnodes\n0 "root" -1\nend\nskeleton\ntime 0\n0 0 0 0 0 0 0\nend\ntriangles\n')
            for mat, vs, n in self.tris:
                out.write(mat + "\n")
                for v, uv in zip(vs, [(0, 0), (1, 0), (1, 1)]):
                    out.write("0 " + " ".join(f"{q:.6f}" for q in (*v, *n, *uv)) + " 1 0 1\n")
            out.write("end\n")


GLYPHS = {
  "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
  "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
  "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
  "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
  "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
  "N": ["10001", "11001", "11001", "10101", "10011", "10011", "10001"],
  "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
  "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
  ".": ["00000", "00000", "00000", "00000", "00000", "00100", "00100"],
  "V": ["10001", "10001", "10001", "10001", "01010", "00100", "00000"],
  "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
  "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
  "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
  "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
  "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
  "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
  "W": ["10001", "10001", "10001", "10001", "10101", "11011", "10001"],
}


def glyphs(mesh, word, x, y, scale, z, mat):
    for k, c in enumerate(word):
        for row, line in enumerate(GLYPHS[c]):
            for col, state in enumerate(line):
                if state == "1":
                    mesh.box(mat, x + (k * 6 + col) * scale, y - row * scale,
                             scale * .86, scale * .86, z, z + .07)


def build_variant_mesh(kind):
    """Build one variant. All share a 45x45 footprint but silhouettes differ."""
    m = Mesh()
    if kind == "v1":   # CYAN CORE ??? standard chip
        m.box("chassis", 0, 0, 45, 45, -3, 1.5, 3)
        m.box("gold", 0, 0, 43.6, 43.6, 1.3, 1.9, 2.8)
        m.box("bezel", 0, 0, 42.6, 42.6, 1.9, 3.1, 2.6)
        m.box("board", 0, 0, 39, 39, 3.1, 3.6, 2)
        m.box("ceramic", 0, 0, 23, 21, 3.6, 5.0, 1.1)
        m.box("cyan", 0, 0, 22.5, 20.5, 5.0, 5.2, 1)
        m.box("glass", 0, 0, 21.3, 19, 5.2, 6.1, .9)
        glyphs(m, "PYTHON", -8.9, 3.4, .51, 6.1, "white")
        glyphs(m, "2.0", -2.8, -1.2, .38, 6.1, "amber")
        for side in (-1, 1):
            for i in range(7):
                y = -10.7 + i * 3.55
                x = side * 20.15
                m.box("gold", x, y, 3.9, 1.55, 2.75, 3.66, .25)
                m.trace("gold", (side * 16.8, y), (side * 14.2, y), .34, 3.61, 3.72)
                m.trace("gold", (side * 14.2, y), (side * 12.1, y * .73), .3, 3.61, 3.72)
                m.circle("gold", side * 16.8, y, .48, 3.62, 3.8, 8)
        for side in (-1, 1):
            m.box("bezel", 0, side * 12.05, 25, 3.8, 3.6, 4.25, .5)
            for i in range(10):
                m.box("chassis", -10.7 + i * 2.38, side * 12.05, 1.45, 3.45, 4.25, 5.45, .22)
            m.box("amber" if side < 0 else "cyan", 0, side * 15.0, 26, .64, 3.1, 3.35, .2)
        for x in (-17, 17):
            for y in (-11.8, 11.8):
                m.circle("bezel", x, y, 1.48, 3.6, 4.35, 12)
                m.circle("gold", x, y, .88, 4.35, 4.52, 10)
                m.box("ceramic", x, y, 1.0, .26, 4.52, 4.59)
        for y in (-7.8, 7.8):
            m.box("cyan", 0, y, 15, .42, 5.0, 5.3, .12)
        for x in (-13.7, 13.7):
            m.box("ceramic", x, 0, 3.4, 4.7, 3.7, 5.1, .35)
            m.box("amber", x, 0, 1.3, 2.7, 5.1, 5.3, .2)

    elif kind == "v2":   # AMBER VAULT ??? low wide vault block
        m.box("chassis", 0, 0, 45, 45, -3, 1.2, 5)
        m.box("gold", 0, 0, 43.0, 43.0, 1.0, 1.5, 3.6)
        m.box("bezel", 0, 0, 41.5, 41.5, 1.5, 2.0, 2.4)
        m.box("board", 0, 0, 38.5, 38.5, 2.0, 2.3, 2)
        # low ceramic vault block with raised rim
        m.box("ceramic", 0, 0, 27, 27, 2.3, 3.1, 1.6)
        m.box("cyan", 0, 0, 26.0, 26.0, 3.1, 3.25, 1.4)
        m.box("glass", 0, 0, 24.0, 24.0, 3.25, 3.55, 1.2)
        glyphs(m, "VAULT", -7.2, 2.4, .46, 3.55, "white")
        # vault rim rails (low)
        for side in (-1, 1):
            m.box("bezel", 0, side * 14.5, 30, 3.2, 2.3, 2.75, .5)
            for i in range(8):
                m.box("chassis", -11.7 + i * 3.35, side * 14.5, 1.5, 2.9, 2.75, 3.2, .25)
        # corner studs
        for x in (-16.5, 16.5):
            for y in (-16.5, 16.5):
                m.circle("bezel", x, y, 1.5, 2.3, 2.85, 12)
                m.circle("gold", x, y, .8, 2.85, 3.05, 10)
        # gold edge strips
        for side in (-1, 1):
            m.box("gold", side * 18.5, 0, 2.4, 30, 2.3, 2.55, .35)

    elif kind == "v3":   # GOLD EDGE ??? thin plaque
        m.box("chassis", 0, 0, 45, 45, -3, 0.7, 2)
        m.box("gold", 0, 0, 43.4, 43.4, .5, 1.05, 2.2)
        m.box("bezel", 0, 0, 42.0, 42.0, 1.05, 1.5, 2.0)
        m.box("board", 0, 0, 38.0, 38.0, 1.5, 1.9, 1.8)
        # thin ceramic strip + glass
        m.box("ceramic", 0, 0, 24, 22, 1.9, 2.45, 1.2)
        m.box("cyan", 0, 0, 23.0, 21.0, 2.45, 2.55, 1.0)
        m.box("glass", 0, 0, 21.5, 19.5, 2.55, 2.85, .8)
        glyphs(m, "PLATE", -6.6, 2.0, .46, 2.85, "white")
        # thin side rails
        for side in (-1, 1):
            m.box("bezel", 0, side * 13.0, 32, 2.8, 1.5, 2.0, .4)
        # gold edge lines
        for side in (-1, 1):
            m.box("gold", side * 19.5, 0, 1.8, 34, .5, .75, .3)
        for x in (-16.0, 16.0):
            for y in (-16.0, 16.0):
                m.circle("bezel", x, y, 1.3, 1.5, 2.0, 10)
                m.circle("gold", x, y, .7, 2.0, 2.2, 8)

    elif kind == "v4":   # SILVER WHITE ??? tall tower
        m.box("chassis", 0, 0, 45, 45, -3, 1.5, 3)
        m.box("gold", 0, 0, 43.2, 43.2, 1.3, 1.9, 2.6)
        m.box("bezel", 0, 0, 41.6, 41.6, 1.9, 2.5, 2.2)
        m.box("board", 0, 0, 38.5, 38.5, 2.5, 2.9, 1.9)
        # tall ceramic totem
        m.box("ceramic", 0, 0, 24, 22, 2.9, 6.8, 1.3)
        m.box("cyan", 0, 0, 23.0, 21.0, 6.8, 7.0, 1.0)
        m.box("glass", 0, 0, 21.5, 19.5, 7.0, 8.2, .85)
        glyphs(m, "TOWER", -6.2, 2.6, .46, 8.2, "white")
        # tower fins
        for side in (-1, 1):
            m.box("bezel", 0, side * 12.5, 28, 3.0, 2.9, 3.35, .5)
            for i in range(9):
                m.box("chassis", -10.7 + i * 2.7, side * 12.5, 1.4, 2.7, 3.35, 4.55, .2)
        # tall corner pylons
        for x in (-15.5, 15.5):
            for y in (-15.5, 15.5):
                m.box("bezel", x, y, 4.2, 4.2, 2.5, 4.6, .6)
                m.box("cyan", x, y, 2.6, 2.6, 4.6, 4.95, .4)
        # gold crest
        m.box("gold", 0, 0, 18, 2.0, 2.5, 2.85, .3)

    return m


def main():
    materials_dir = HERE.parent / "addon" / "materials" / "models" / "pywire"
    materials_dir.mkdir(parents=True, exist_ok=True)
    for kind in ("v1", "v2", "v3", "v4"):
        mesh = build_variant_mesh(kind)
        path = OUT / f"python_chip_{kind}.smd"
        mesh.write(path)
        # physics collision (solid 45x45, actual footprint per variant)
        col = Mesh()
        collision_z1 = {"v1": 6.2, "v2": 3.65, "v3": 2.95, "v4": 8.3}[kind]
        col.box("chassis", 0, 0, 45, 45, -3, collision_z1, 2.8)
        col.write(OUT / f"python_chip_{kind}_phys.smd")
        # QC file
        (OUT / f"python_chip_{kind}.qc").write_text(f'''$modelname "pywire/python_chip_{kind}.mdl"
$body "body" "python_chip_{kind}.smd"
$cdmaterials "models/pywire/{kind}/"
$surfaceprop "metal"
$contents "solid"
$staticprop
$sequence "idle" "python_chip_{kind}.smd" fps 1
$collisionmodel "python_chip_{kind}_phys.smd"
{{
    $mass 15
}}
''', encoding="ascii")
        print(kind, len(mesh.tris), "triangles ->", path.name)


if __name__ == "__main__":
    main()

