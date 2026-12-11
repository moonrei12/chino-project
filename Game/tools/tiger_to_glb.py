"""셔먼 게임(Unity) Tiger LowPoly .bytes -> glTF(.glb) 변환.
.bytes 형식 (TigerLowPolyInstaller.cs): int32 nv, int32 nt, nv*(pos3,normal3,uv2 float32), nt*3 int32.
Unity(왼손, +Z 앞) -> glTF/Godot(오른손, -Z 앞): z 반전, 삼각형 감기 반전, v = 1 - v.
사용: python3 -I tiger_to_glb.py <LowPoly 폴더> <출력 폴더>
"""
import json, os, struct, sys
import numpy as np
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
model = json.load(open(os.path.join(src, "Source", "Tiger_LowPoly.json")))
TURRET_CHILDREN = {"Mantlet", "Gun_Recoil", "Turret_Stowage", "Turret_Trunnions", "Hatch_Commander", "Hatch_Loader", "Smoke_L", "Smoke_R"}
GUN_CHILDREN = {"Gun_Recoil"}

def conv(p):
    return [p[0], p[1], -p[2]]

blob = bytearray()
views, accessors, meshes, nodes = [], [], [], []

def add_view(data, target):
    while len(blob) % 4: blob.append(0)
    off = len(blob); blob.extend(data)
    views.append({"buffer": 0, "byteOffset": off, "byteLength": len(data), "target": target})
    return len(views) - 1

def add_acc(arr, comp, typ, target, minmax=False):
    v = add_view(arr.tobytes(), target)
    a = {"bufferView": v, "componentType": comp, "count": int(arr.shape[0]), "type": typ}
    if minmax:
        a["min"] = arr.min(axis=0).tolist(); a["max"] = arr.max(axis=0).tolist()
    accessors.append(a); return len(accessors) - 1

mat_index = {"Armor": 0, "Track": 1}
for part in model["parts"]:
    b = open(os.path.join(src, "Source", part["file"]), "rb").read()
    nv, nt = struct.unpack_from("<ii", b)
    assert len(b) == 8 + nv * 32 + nt * 12, part["file"]
    vt = np.frombuffer(b, dtype="<f4", count=nv * 8, offset=8).reshape(nv, 8).copy()
    idx = np.frombuffer(b, dtype="<i4", count=nt * 3, offset=8 + nv * 32).reshape(nt, 3).copy()
    pos = vt[:, 0:3].copy(); pos[:, 2] *= -1
    nrm = vt[:, 3:6].copy(); nrm[:, 2] *= -1
    uv = vt[:, 6:8].copy(); uv[:, 1] = 1.0 - uv[:, 1]
    idx = idx[:, [0, 2, 1]].astype("<u4").reshape(-1)
    prim = {"attributes": {
        "POSITION": add_acc(pos.astype("<f4"), 5126, "VEC3", 34962, True),
        "NORMAL": add_acc(nrm.astype("<f4"), 5126, "VEC3", 34962),
        "TEXCOORD_0": add_acc(uv.astype("<f4"), 5126, "VEC2", 34962)},
        "indices": add_acc(idx, 5125, "SCALAR", 34963), "material": mat_index[part["material"]]}
    meshes.append({"name": part["name"], "primitives": [prim]})
    nodes.append({"name": part["name"], "mesh": len(meshes) - 1, "_pivot": part.get("pivot", [0, 0, 0])})

by_name = {n["name"]: i for i, n in enumerate(nodes)}
turret_pivot = nodes[by_name["Turret"]]["_pivot"]
gun_pivot = nodes[by_name["Mantlet"]]["_pivot"]
# 포탑 회전축(Turret), 포 상하축(GunPivot=Mantlet 피벗) 노드 구성
nodes.append({"name": "TurretPivot", "children": []}); tp = len(nodes) - 1
nodes.append({"name": "GunPivot", "children": []}); gp = len(nodes) - 1
nodes.append({"name": "Hull", "children": []}); hull = len(nodes) - 1
nodes.append({"name": "Muzzle"}); muz = len(nodes) - 1
nodes[tp]["translation"] = conv(turret_pivot)
nodes[gp]["translation"] = conv([gun_pivot[i] - turret_pivot[i] for i in range(3)])
# 포구 위치: Gun_Recoil 메시의 앞쪽 끝
gr = meshes[nodes[by_name["Gun_Recoil"]]["mesh"]]["primitives"][0]["attributes"]["POSITION"]
nodes[muz]["translation"] = [0.0, 0.0, accessors[gr]["min"][2]]
for name, i in by_name.items():
    p = nodes[i].pop("_pivot")
    if name == "Turret":
        nodes[tp]["children"].append(i)
    elif name in GUN_CHILDREN:
        nodes[i]["translation"] = conv([p[k] - gun_pivot[k] for k in range(3)])
        nodes[gp]["children"].append(i)
    elif name == "Mantlet":
        nodes[gp]["children"].append(i)
    elif name in TURRET_CHILDREN:
        nodes[i]["translation"] = conv([p[k] - turret_pivot[k] for k in range(3)])
        nodes[tp]["children"].append(i)
    else:
        if any(p): nodes[i]["translation"] = conv(p)
        nodes[hull]["children"].append(i)
nodes[by_name["Gun_Recoil"]]["children"] = [muz]
for n in nodes:
    if n.get("translation") == [0, 0, 0] or n.get("translation") == [0.0, 0.0, -0.0]: n.pop("translation")
nodes[tp]["children"].append(gp)
nodes.append({"name": "Tiger", "children": [hull, tp]}); root = len(nodes) - 1

# 텍스처: 2048로 줄여서 저장
tex_src = os.path.join(src, "Textures")
images = []
for key, size in (("Final", 2048), ("Track", 1024)):
    for kind in ("BaseColor", "Normal_OpenGL"):
        im = Image.open(os.path.join(tex_src, f"Tiger_LOD2_{key}_{kind}.png"))
        im = im.convert("RGB")
        if im.width > size: im = im.resize((size, size), Image.LANCZOS)
        fn = f"tiger_{key.lower()}_{'albedo' if kind == 'BaseColor' else 'normal'}.png"
        im.save(os.path.join(out, fn), optimize=True)
        images.append({"uri": fn})
gltf = {
    "asset": {"version": "2.0", "generator": "chino-project tiger_to_glb.py"},
    "scene": 0, "scenes": [{"nodes": [root]}], "nodes": nodes, "meshes": meshes,
    "materials": [
        {"name": "Tiger_Armor", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.3, "roughnessFactor": 0.75}, "normalTexture": {"index": 1}},
        {"name": "Tiger_Track", "pbrMetallicRoughness": {"baseColorTexture": {"index": 2}, "metallicFactor": 0.6, "roughnessFactor": 0.6}, "normalTexture": {"index": 3}},
    ],
    "textures": [{"source": i, "sampler": 0} for i in range(4)],
    "samplers": [{"wrapS": 10497, "wrapT": 10497}],
    "images": images,
    "accessors": accessors, "bufferViews": views,
    "buffers": [{"byteLength": len(blob)}],
}
js = json.dumps(gltf, separators=(",", ":")).encode()
js += b" " * ((4 - len(js) % 4) % 4)
while len(blob) % 4: blob.append(0)
glb = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob))
glb += struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
open(os.path.join(out, "tiger.glb"), "wb").write(glb)
print("tris", sum(a["count"] for a in accessors if a["type"] == "SCALAR") // 3, "bytes", len(glb))
