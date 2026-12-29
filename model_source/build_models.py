"""Original PyWire 2 models; creates SMD/QC files, Source materials and a simple convex collision mesh."""
import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
MAT = HERE.parent / "addon" / "materials" / "models" / "pywire"
MAT.mkdir(parents=True, exist_ok=True)

COLORS = {
    "chassis": (0.085, 0.12, 0.15, False),
    "bezel": (0.19, 0.25, 0.28, False),
    "board": (0.035, 0.12, 0.13, False),
    "ceramic": (0.04, 0.06, 0.08, False),
    "gold": (0.92, 0.60, 0.15, False),
    "cyan": (0.07, 0.76, 0.88, True),
    "amber": (1.00, 0.66, 0.15, True),
    "glass": (0.12, 0.23, 0.29, False),
    "white": (0.75, 0.91, 0.91, True),
}

def materials():
    for name, (r, g, b, luminous) in COLORS.items():
        shader = "UnlitGeneric" if luminous else "VertexLitGeneric"
        extra = "" if luminous else '\n "$phong" "1"\n "$phongexponent" "20"\n "$phongboost" "0.6"\n "$phongfresnelranges" "[0.1 0.3 1]"'
        tint = "$color" if luminous else "$color2"
        # debugwhite is a stock Source texture; custom tint/material defines the design.
        (MAT / (name + ".vmt")).write_text(
            f'"{shader}"\n{{\n "$basetexture" "models/debug/debugwhite"\n "{tint}" "[{r} {g} {b}]"\n "$model" "1"{extra}\n}}\n', encoding="ascii")

class Mesh:
    def __init__(self): self.tris = []

    def tri(self, mat, a, b, c):
        u = tuple(b[i]-a[i] for i in range(3))
        v = tuple(c[i]-a[i] for i in range(3))
        n = (u[1]*v[2]-u[2]*v[1], u[2]*v[0]-u[0]*v[2], u[0]*v[1]-u[1]*v[0])
        d = math.sqrt(sum(x*x for x in n))
        if d < 1e-8: return
        self.tris.append((mat, (a,b,c), tuple(x/d for x in n)))

    def quad(self, mat, a,b,c,d):
        self.tri(mat,a,b,c); self.tri(mat,a,c,d)

    def prism(self, mat, polygon, z0, z1):
        bottom = [(x,y,z0) for x,y in polygon]
        top = [(x,y,z1) for x,y in polygon]
        for i in range(1,len(polygon)-1):
            self.tri(mat,top[0],top[i],top[i+1])
            self.tri(mat,bottom[0],bottom[i+1],bottom[i])
        for i in range(len(polygon)):
            j=(i+1)%len(polygon)
            self.quad(mat,bottom[i],bottom[j],top[j],top[i])

    def box(self, mat, x,y,w,h,z0,z1, chamfer=0):
        a,b=w/2,h/2
        c=min(chamfer,a*.95,b*.95)
        if c:
            poly=[(-a+c,-b),(a-c,-b),(a,-b+c),(a,b-c),(a-c,b),(-a+c,b),(-a,b-c),(-a,-b+c)]
        else:
            poly=[(-a,-b),(a,-b),(a,b),(-a,b)]
        self.prism(mat, [(x+i,y+j) for i,j in poly], z0,z1)

    def circle(self, mat,x,y,r,z0,z1,n=16):
        self.prism(mat,[(x+math.cos(t*math.tau/n)*r,y+math.sin(t*math.tau/n)*r) for t in range(n)],z0,z1)

    def trace(self, mat, a,b,w,z0,z1):
        x,y=a; q,p=b
        length=math.hypot(q-x,p-y)
        if length < 0.001: return
        dx,dy=(q-x)/length,(p-y)/length
        # perpendicular offsets
        s,t=-dy*w/2,dx*w/2
        self.prism(mat,[(x-s,y-t),(q-s,p-t),(q+s,p+t),(x+s,y+t)],z0,z1)

    def write(self,path):
        with path.open("w",encoding="ascii",newline="\n") as out:
            out.write('version 1\nnodes\n0 "root" -1\nend\nskeleton\ntime 0\n0 0 0 0 0 0 0\nend\ntriangles\n')
            for mat,vs,n in self.tris:
                out.write(mat+"\n")
                for v,uv in zip(vs,[(0,0),(1,0),(1,1)]):
                    out.write("0 "+" ".join(f"{q:.6f}" for q in (*v,*n,*uv))+" 1 0 1\n")
            out.write("end\n")

GLYPHS = {
  "P":["11110","10001","10001","11110","10000","10000","10000"],
  "Y":["10001","10001","01010","00100","00100","00100","00100"],
  "T":["11111","00100","00100","00100","00100","00100","00100"],
  "H":["10001","10001","10001","11111","10001","10001","10001"],
  "O":["01110","10001","10001","10001","10001","10001","01110"],
  "N":["10001","11001","11001","10101","10011","10011","10001"],
  "2":["01110","10001","00001","00110","01000","10000","11111"],
  "0":["01110","10001","10011","10101","11001","10001","01110"],
  ".":["00000","00000","00000","00000","00000","00100","00100"],
}
def glyphs(mesh,word,x,y,scale,z,mat):
    # word runs across X, row 0 points towards +Y
    for k,c in enumerate(word):
        for row,line in enumerate(GLYPHS[c]):
            for col,state in enumerate(line):
                if state=="1": mesh.box(mat,x+(k*6+col)*scale,y-row*scale,scale*.86,scale*.86,z,z+.07)

def chip():
    m=Mesh()
    m.box("chassis",0,0,45,34,-3,1.5,3)
    m.box("gold",0,0,43.6,32.6,1.3,1.9,2.8)
    m.box("bezel",0,0,42.6,31.6,1.9,3.1,2.6)
    m.box("board",0,0,39,28.2,3.1,3.6,2)
    # central processor package, ceramic, luminous edge and cold plate
    m.box("ceramic",0,0,23,16,3.6,5.0,1.1)
    m.box("cyan",0,0,22.5,15.5,5,5.2,1)
    m.box("glass",0,0,21.3,14.3,5.2,6.1,.9)
    glyphs(m,"PYTHON",-8.9,3.4,.51,6.1,"white")
    glyphs(m,"2.0",-2.8,-1.2,.38,6.1,"amber")
    # gold contact fingers and etched signal paths
    for side in (-1,1):
        for i in range(7):
            y=-10.7+i*3.55
            x=side*20.15
            m.box("gold",x,y,3.9,1.55,2.75,3.66,.25)
            m.trace("gold",(side*16.8,y),(side*14.2,y),.34,3.61,3.72)
            m.trace("gold",(side*14.2,y),(side*12.1,y*.73),.3,3.61,3.72)
            m.circle("gold",side*16.8,y,.48,3.62,3.8,8)
    # integrated heat sinks / rails
    for side in (-1,1):
        m.box("bezel",0,side*12.05,25,3.8,3.6,4.25,.5)
        for i in range(10):
            m.box("chassis",-10.7+i*2.38,side*12.05,1.45,3.45,4.25,5.45,.22)
        m.box("amber" if side<0 else "cyan",0,side*15.0,26,.64,3.1,3.35,.2)
    # corner screws plus luminous rivet sockets, shield panels
    for x in (-17,17):
        for y in (-11.8,11.8):
            m.circle("bezel",x,y,1.48,3.6,4.35,12)
            m.circle("gold",x,y,.88,4.35,4.52,10)
            m.box("ceramic",x,y,1.0,.26,4.52,4.59)
    for y in (-7.8,7.8):
        m.box("cyan",0,y,15,.42,5.0,5.3,.12)
    # raised connector housings
    for x in (-13.7,13.7):
        m.box("ceramic",x,0,3.4,4.7,3.7,5.1,.35)
        m.box("amber",x,0,1.3,2.7,5.1,5.3,.2)
    return m

def display():
    m=Mesh()
    m.box("chassis",0,0,37,37,-2.5,1.3,5)
    m.box("gold",0,0,35.5,35.5,1.3,1.75,4.5)
    m.box("bezel",0,0,34.5,34.5,1.75,3.4,4)
    m.box("ceramic",0,0,28,28,3.4,4.4,3)
    m.circle("cyan",0,0,10.8,4.4,4.7,32)
    m.circle("glass",0,0,10.1,4.7,5.0,32)
    m.circle("amber",0,0,4,5,5.3,16)
    for x in (-12.2,12.2):
        for y in (-12.2,12.2):
            m.box("bezel",x,y,5.3,5.3,3.4,7.4,.6)
            m.box("cyan",x,y,3.3,3.3,7.4,7.7,.45)
    for i in range(11):
        m.box("gold",-12+i*2.4,-16.2,1.45,1.6,2.7,3.5,.2)
    return m

def build():
    materials()
    for name,mesh,w,h,z0,z1 in (("python_chip",chip(),45,34,-3,6.2),("python_display",display(),37,37,-2.5,7.7)):
        mesh.write(HERE/(name+".smd"))
        col=Mesh()
        col.box("chassis",0,0,w,h,z0,z1,2.8)
        col.write(HERE/(name+"_phys.smd"))
        (HERE/(name+".qc")).write_text(f'''$modelname "pywire/{name}.mdl"
$body "body" "{name}.smd"
$cdmaterials "models/pywire/"
$surfaceprop "metal"
$contents "solid"
$staticprop
$sequence "idle" "{name}.smd" fps 1
$collisionmodel "{name}_phys.smd"
{{
    $mass 15
}}
''',encoding="ascii")
        print(name, len(mesh.tris), "triangles")

if __name__=="__main__":
    build()
