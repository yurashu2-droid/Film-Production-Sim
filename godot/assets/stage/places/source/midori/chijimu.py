"""midori.glb を軽くする：色を 8 ビット、UV を 16 ビットに詰め直す。 python midori/chijimu.py <入力> <出力>"""
import json, struct, sys
import numpy as np
b = open(sys.argv[1], "rb").read()
n = struct.unpack("<I", b[12:16])[0]
j, bi = json.loads(b[20:20 + n]), b[28 + n:]
out, views = bytearray(), []
T = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "<u1"}
W = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
role = {}
for m in j["meshes"]:
    for p in m["primitives"]:
        for k, i in p["attributes"].items():
            role[i] = k
for i, a in enumerate(j["accessors"]):
    v = j["bufferViews"][a["bufferView"]]
    o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    d = np.frombuffer(bi, T[a["componentType"]], a["count"] * W[a["type"]], o)
    k = role.get(i)
    if k == "COLOR_0":
        d = np.round(d / (65535 if a["componentType"] == 5123 else 1) * 255).astype("<u1")
        a["componentType"], a["normalized"] = 5121, True
    elif k == "TEXCOORD_0":
        d = np.round(np.clip(d, 0, 1) * 65535).astype("<u2")
        a["componentType"], a["normalized"] = 5123, True
    elif k is None and d.max() < 65535:
        d = d.astype("<u2")
        a["componentType"] = 5123
    a.pop("byteOffset", None)
    a["bufferView"] = len(views)
    r = {"buffer": 0, "byteOffset": len(out), "byteLength": d.nbytes, "target": 34963 if k is None else 34962}
    views.append(r)
    out += d.tobytes()
    out += b"\0" * (-len(out) % 4)
j["bufferViews"], j["buffers"] = views, [{"byteLength": len(out)}]
t = json.dumps(j, separators=(",", ":"), ensure_ascii=False).encode()
t += b" " * (-len(t) % 4)
open(sys.argv[2], "wb").write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(t) + len(out), len(t), 0x4E4F534A) + t + struct.pack("<II", len(out), 0x004E4942) + out)
print("KB", len(b) // 1024, "→", (28 + len(t) + len(out)) // 1024)
