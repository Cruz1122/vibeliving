#!/usr/bin/env python3
"""Skin the playtest wardrobe onto the mannequin skeleton.

    python3 game/world/characters/mannequins/skin_wardrobe.py [--only SUBSTR ...] [--plot DIR] [--status PATH] [--dry-run] [--jobs N]

Reads every GLB listed in the wardrobe ``models.json`` (static shells authored
in the mannequins' rest space) and writes
``skinned/wardrobe/<same filename>.glb``: the garment mesh plus a copy of the
body's ``Rig_Maniqui`` skin (same joint nodes, rest translations and inverse
bind matrices, byte for byte) and no animation clips. The body GLB plays the
clips; a garment follows when its mesh is bound to the body's skeleton.

Weights:
* hair and glasses are rigid on ``head``; shoes are rigid on their foot;
* everything else takes the body's weights at the closest body surface point
  (barycentric) on its own side, so no vertex mixes a ``.L`` limb bone with a
  ``.R`` one. Pants and skirts never look at the arms. Tops are anchored on
  both the trunk and the arm and blended by which surface is closer, because
  their sleeves share a seam with the trunk flank (see ``bind``).

Pant legs are cut with horizontal planes around the knee and below the hip,
sleeves around the elbow (as ``skin_mannequin.py`` did for the bodies), so
long triangles can bend there. Cuts add vertices on the existing triangles;
the rest shape is unchanged.

Before writing, every garment is linear-blend skinned with the body's own
clips (all frames of Caminar, Reposo, Sentarse); a file that moves away from
the body, stretches an edge, or sinks below the floor is not written.

The body GLBs are read once (with retries on a truncated read) and are never
written or imported as a module. Only numpy is required; ``--plot`` needs
matplotlib.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
WARDROBE_DIR = HERE / "source/wardrobe"
BODY_GLBS = {
    "male": HERE / "skinned/male_character_skinned.glb",
    "female": HERE / "skinned/female_character_skinned.glb",
}
OUT_DIR = HERE / "skinned/wardrobe"
DEFAULT_STATUS = Path("/tmp/vibeliving-wardrobe-skin/STATUS.md")

ARMATURE_NAME = "Rig_Maniqui"
BONES = [
    "root", "pelvis", "spine", "chest", "neck", "head",
    "clavicle.L", "upper_arm.L", "forearm.L", "hand.L",
    "clavicle.R", "upper_arm.R", "forearm.R", "hand.R",
    "thigh.L", "shin.L", "foot.L",
    "thigh.R", "shin.R", "foot.R",
]
PARENT = {
    "root": None, "pelvis": "root", "spine": "pelvis", "chest": "spine",
    "neck": "chest", "head": "neck",
    "clavicle.L": "chest", "upper_arm.L": "clavicle.L", "forearm.L": "upper_arm.L", "hand.L": "forearm.L",
    "clavicle.R": "chest", "upper_arm.R": "clavicle.R", "forearm.R": "upper_arm.R", "hand.R": "forearm.R",
    "thigh.L": "pelvis", "shin.L": "thigh.L", "foot.L": "shin.L",
    "thigh.R": "pelvis", "shin.R": "thigh.R", "foot.R": "shin.R",
}
BONE_INDEX = {name: i for i, name in enumerate(BONES)}
# Limb bones carry a side; the rule is that no vertex mixes the two sides.
LIMB_SIDE = np.array([{"L": 1, "R": -1}.get(b[-1], 0) if b.endswith((".L", ".R")) else 0 for b in BONES])
ARM_BONES = {f"{b}.{s}" for b in ("upper_arm", "forearm", "hand") for s in "LR"}
LEG_BONES = {f"{b}.{s}" for b in ("thigh", "shin", "foot") for s in "LR"}

# Checks (metres), run on Sentarse end, Caminar t=0.5 and every key of all
# three clips.
# * Raw displacement from rest <= 0.45 applies where the body itself stays
#   within it (Caminar, Reposo). In Sentarse the body's own vertices move
#   ~0.48 m (hips go back and down, knees stay), so there the raw number is
#   recorded next to the body's and not gated: nothing above the knee passes.
# * Gap change: the garment-to-body offset (from each garment vertex to the
#   body point it was bound next to) may change by at most MAX_GAP_CHANGE in
#   any pose. This is what catches a sleeve or pant leg left behind by the limb.
# Only the clips of the skeleton contract are checked; the body file may
# carry other clips that a garment is not validated against.
CHECK_CLIPS = ("Caminar", "Reposo", "Sentarse")
MAX_RAW_DISPLACEMENT = 0.45
MAX_GAP_CHANGE = 0.10
MAX_EDGE_GROWTH = 0.20
MIN_Y = -0.05

# Cut planes relative to the knee (shin head) and elbow (forearm head) height,
# matching the body's knee loops.
JOINT_CUTS = (-0.06, -0.03, 0.0, 0.03, 0.06)
# Pant thighs also run in one triangle from the hip crease to the knee; these
# planes (relative to the hip joint height) let the seated thigh stay round.
HIP_CUTS = (-0.08, -0.14, -0.20)
SMOOTH_ITERATIONS = 2
WELD_DECIMALS = 5


# --------------------------------------------------------------------------- #
# GLB I/O
# --------------------------------------------------------------------------- #

def read_glb(path: Path, retries: int = 5) -> tuple[dict, bytes]:
    """Parse a GLB; re-read if another process is mid-write (length mismatch)."""
    last_error: Exception | None = None
    for attempt in range(retries):
        try:
            data = path.read_bytes()
            magic, version, total = struct.unpack_from("<III", data, 0)
            if magic != 0x46546C67 or version != 2:
                raise ValueError("not a glTF 2.0 binary")
            if total != len(data):
                raise ValueError(f"header says {total} bytes, read {len(data)}")
            json_len, json_type = struct.unpack_from("<II", data, 12)
            if json_type != 0x4E4F534A:
                raise ValueError("first chunk is not JSON")
            gltf = json.loads(data[20:20 + json_len])
            bin_offset = 20 + json_len
            if bin_offset >= len(data):
                return gltf, b""
            bin_len, bin_type = struct.unpack_from("<II", data, bin_offset)
            if bin_type != 0x004E4942 or bin_offset + 8 + bin_len > len(data):
                raise ValueError("bad BIN chunk")
            return gltf, data[bin_offset + 8:bin_offset + 8 + bin_len]
        except (ValueError, struct.error, json.JSONDecodeError) as exc:
            last_error = exc
            time.sleep(0.5 * (attempt + 1))
    raise ValueError(f"{path}: unreadable after {retries} attempts: {last_error}")


_COMPONENT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
_WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def accessor(gltf: dict, blob: bytes, index: int) -> np.ndarray:
    acc = gltf["accessors"][index]
    if "sparse" in acc or "bufferView" not in acc:
        raise ValueError("sparse or view-less accessors are not supported")
    view = gltf["bufferViews"][acc["bufferView"]]
    dtype = np.dtype(_COMPONENT[acc["componentType"]])
    width = _WIDTH[acc["type"]]
    offset = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride", 0)
    if stride and stride != dtype.itemsize * width:
        rows = [np.frombuffer(blob, dtype=dtype, count=width, offset=offset + i * stride) for i in range(acc["count"])]
        arr = np.array(rows)
    else:
        arr = np.frombuffer(blob, dtype=dtype, count=acc["count"] * width, offset=offset).reshape(acc["count"], width).copy()
    if acc.get("normalized"):
        arr = arr.astype(np.float64) / np.iinfo(dtype).max
    return arr[:, 0] if acc["type"] == "SCALAR" else arr


def view_bytes(gltf: dict, blob: bytes, view_index: int) -> bytes:
    view = gltf["bufferViews"][view_index]
    start = view.get("byteOffset", 0)
    return blob[start:start + view["byteLength"]]


# --------------------------------------------------------------------------- #
# Quaternions / pose
# --------------------------------------------------------------------------- #

def qmat(q: np.ndarray) -> np.ndarray:
    x, y, z, w = q
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
    ])


def slerp(a: np.ndarray, b: np.ndarray, t: float) -> np.ndarray:
    d = float(a @ b)
    if d < 0:
        b, d = -b, -d
    if d > 0.9995:
        q = a + t * (b - a)
        return q / np.linalg.norm(q)
    th = math.acos(d)
    return (math.sin((1 - t) * th) * a + math.sin(t * th) * b) / math.sin(th)


def node_matrix(node: dict) -> np.ndarray:
    if "matrix" in node:
        return np.array(node["matrix"], dtype=np.float64).reshape(4, 4).T
    m = np.eye(4)
    s = np.diag(node.get("scale", [1.0, 1.0, 1.0]))
    m[:3, :3] = qmat(np.array(node.get("rotation", [0.0, 0.0, 0.0, 1.0]))) @ s
    m[:3, 3] = node.get("translation", [0.0, 0.0, 0.0])
    return m


# --------------------------------------------------------------------------- #
# Body (skeleton, weights, clips) — read once, never written
# --------------------------------------------------------------------------- #

@dataclass
class Clip:
    times: np.ndarray
    rotations: dict[str, np.ndarray]   # bone -> (F, 4)
    translations: dict[str, np.ndarray]  # bone -> (F, 3)

    def sample(self, t: float) -> tuple[dict[str, np.ndarray], dict[str, np.ndarray]]:
        t = float(np.clip(t, self.times[0], self.times[-1]))
        k = int(np.clip(np.searchsorted(self.times, t, side="right") - 1, 0, len(self.times) - 1))
        if k == len(self.times) - 1:
            return ({b: r[k] for b, r in self.rotations.items()}, {b: v[k] for b, v in self.translations.items()})
        u = (t - self.times[k]) / (self.times[k + 1] - self.times[k])
        rots = {b: slerp(r[k], r[k + 1], u) for b, r in self.rotations.items()}
        trans = {b: v[k] + u * (v[k + 1] - v[k]) for b, v in self.translations.items()}
        return rots, trans


@dataclass
class Body:
    sex: str
    gltf: dict
    blob: bytes
    joint_nodes: list[int]          # glTF node index per BONES entry
    rest_t: np.ndarray              # (20, 3) local rest translations
    heads: np.ndarray               # (20, 3) world rest joint positions
    ibm_bytes: bytes                # inverse bind matrices, copied verbatim
    positions: np.ndarray
    tris: np.ndarray                # (m, 3)
    dense_w: np.ndarray             # (n, 20)
    clips: dict[str, Clip]
    region: np.ndarray = field(default_factory=lambda: np.zeros(0))  # per vertex: 0 torso/head, +-1 arm, +-2 leg

    def head(self, bone: str) -> np.ndarray:
        return self.heads[BONE_INDEX[bone]]

    def skin_matrices(self, rots: dict[str, np.ndarray], trans: dict[str, np.ndarray]) -> np.ndarray:
        world: list[np.ndarray] = []
        out = np.zeros((len(BONES), 4, 4))
        for k, bone in enumerate(BONES):
            local = np.eye(4)
            local[:3, :3] = qmat(rots.get(bone, np.array([0.0, 0.0, 0.0, 1.0])))
            local[:3, 3] = trans.get(bone, self.rest_t[k])
            parent = PARENT[bone]
            world.append(world[BONE_INDEX[parent]] @ local if parent else local)
            inv = np.eye(4)
            inv[:3, 3] = -self.heads[k]
            out[k] = world[k] @ inv
        return out


def load_body(sex: str) -> Body:
    gltf, blob = read_glb(BODY_GLBS[sex])
    names = [n.get("name") for n in gltf["nodes"]]
    skin = gltf["skins"][0]
    joint_nodes = list(skin["joints"])
    if [names[j] for j in joint_nodes] != BONES:
        raise ValueError(f"{sex}: joint order differs from the contract")
    if names[0] != ARMATURE_NAME:
        raise ValueError(f"{sex}: armature node is {names[0]!r}")
    for b in BONES:
        node = gltf["nodes"][joint_nodes[BONE_INDEX[b]]]
        kids = {names[c] for c in node.get("children", [])}
        if kids != {c for c in BONES if PARENT[c] == b}:
            raise ValueError(f"{sex}: hierarchy under {b} differs from the contract")
        if "rotation" in node or "scale" in node or "matrix" in node:
            raise ValueError(f"{sex}: {b} rest is not a pure translation")
    rest_t = np.array([gltf["nodes"][j].get("translation", [0, 0, 0]) for j in joint_nodes], dtype=np.float64)
    heads = np.zeros((len(BONES), 3))
    for k, b in enumerate(BONES):
        heads[k] = rest_t[k] + (heads[BONE_INDEX[PARENT[b]]] if PARENT[b] else 0.0)
    ibm = accessor(gltf, blob, skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    for k in range(len(BONES)):
        expect = np.eye(4)
        expect[:3, 3] = -heads[k]
        if np.abs(ibm[k] - expect).max() > 1e-5:
            raise ValueError(f"{sex}: inverse bind of {BONES[k]} is not the pure rest translation")
    ibm_view = gltf["accessors"][skin["inverseBindMatrices"]]
    ibm_bytes = view_bytes(gltf, blob, ibm_view["bufferView"])[ibm_view.get("byteOffset", 0):][:len(BONES) * 64]

    mesh_node = next(n for n in gltf["nodes"] if "mesh" in n)
    prim = gltf["meshes"][mesh_node["mesh"]]["primitives"][0]
    positions = accessor(gltf, blob, prim["attributes"]["POSITION"]).astype(np.float64)
    tris = accessor(gltf, blob, prim["indices"]).astype(np.int64).reshape(-1, 3)
    joints = accessor(gltf, blob, prim["attributes"]["JOINTS_0"]).astype(np.int64)
    weights = accessor(gltf, blob, prim["attributes"]["WEIGHTS_0"]).astype(np.float64)
    dense = np.zeros((len(positions), len(BONES)))
    for k in range(4):
        np.add.at(dense, (np.arange(len(positions)), joints[:, k]), weights[:, k])

    node_to_bone = {j: BONES[k] for k, j in enumerate(joint_nodes)}
    clips: dict[str, Clip] = {}
    for anim in gltf["animations"]:
        rotations: dict[str, np.ndarray] = {}
        translations: dict[str, np.ndarray] = {}
        times = None
        for ch in anim["channels"]:
            sampler = anim["samplers"][ch["sampler"]]
            if sampler.get("interpolation", "LINEAR") != "LINEAR":
                raise ValueError(f"{sex}/{anim['name']}: only LINEAR samplers are supported")
            t = accessor(gltf, blob, sampler["input"]).astype(np.float64)
            if times is None:
                times = t
            elif len(t) != len(times) or np.abs(t - times).max() > 1e-6:
                raise ValueError(f"{sex}/{anim['name']}: channels use different key times")
            bone = node_to_bone[ch["target"]["node"]]
            values = accessor(gltf, blob, sampler["output"]).astype(np.float64)
            {"rotation": rotations, "translation": translations}[ch["target"]["path"]][bone] = values
        clips[anim["name"]] = Clip(times, rotations, translations)
    body = Body(sex, gltf, blob, joint_nodes, rest_t, heads, ibm_bytes, positions, tris, dense, clips)
    dominant = np.array(BONES)[dense.argmax(axis=1)]
    body.region = np.array([
        (2 if b in LEG_BONES else 1) * (1 if b.endswith(".L") else -1) if b in ARM_BONES | LEG_BONES else 0
        for b in dominant
    ])
    return body


def check_poses(body: Body) -> list[tuple[str, dict, dict]]:
    """(label, rotations, translations) for every key of every clip, plus the two named poses."""
    poses = [("Sentarse end", *body.clips["Sentarse"].sample(1e9)),
             ("Caminar t=0.5", *body.clips["Caminar"].sample(0.5))]
    for name in CHECK_CLIPS:
        clip = body.clips[name]
        for t in clip.times:
            poses.append((f"{name} t={t:.3f}", *clip.sample(float(t))))
    return poses


# --------------------------------------------------------------------------- #
# Garment
# --------------------------------------------------------------------------- #

@dataclass
class Prim:
    attrs: dict[str, np.ndarray]   # float64 arrays; POSITION/NORMAL already in rest world space
    tris: np.ndarray               # (m, 3) int64
    material: int | None
    source_node: str


@dataclass
class Garment:
    name: str
    gltf: dict
    blob: bytes
    prims: list[Prim]
    mesh_name: str


SUPPORTED_ATTRS = ("POSITION", "NORMAL", "TEXCOORD_0", "TEXCOORD_1", "COLOR_0")


def load_garment(path: Path) -> Garment:
    gltf, blob = read_glb(path)
    if gltf.get("skins") or gltf.get("animations"):
        raise ValueError("source already has a skin or clips")
    scene = gltf["scenes"][gltf.get("scene", 0)]
    prims: list[Prim] = []

    def walk(index: int, parent: np.ndarray) -> None:
        node = gltf["nodes"][index]
        world = parent @ node_matrix(node)
        if "mesh" in node:
            normal_m = np.linalg.inv(world[:3, :3]).T
            for p in gltf["meshes"][node["mesh"]]["primitives"]:
                if p.get("mode", 4) != 4 or "indices" not in p or p.get("targets"):
                    raise ValueError("only indexed triangle lists without morph targets are supported")
                unknown = set(p["attributes"]) - set(SUPPORTED_ATTRS)
                if unknown:
                    raise ValueError(f"unsupported attributes {sorted(unknown)}")
                attrs = {k: accessor(gltf, blob, v).astype(np.float64) for k, v in p["attributes"].items()}
                pos = attrs["POSITION"]
                attrs["POSITION"] = pos @ world[:3, :3].T + world[:3, 3]
                if "NORMAL" in attrs:
                    n = attrs["NORMAL"] @ normal_m.T
                    attrs["NORMAL"] = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
                tris = accessor(gltf, blob, p["indices"]).astype(np.int64).reshape(-1, 3)
                if np.linalg.det(world[:3, :3]) < 0:
                    tris = tris[:, ::-1]
                prims.append(Prim(attrs, tris, p.get("material"), node.get("name", "")))
        for child in node.get("children", []):
            walk(child, world)

    for root in scene["nodes"]:
        walk(root, np.eye(4))
    mesh_names = [m.get("name", "") for m in gltf["meshes"]]
    return Garment(path.name, gltf, blob, prims, mesh_names[0] if len(mesh_names) == 1 else Path(path.name).stem)


def body_for(name: str) -> str | None:
    """Which skeleton a wardrobe file binds to; None for files without a fixed sex."""
    if "__men__" in name or "male_hair" in name and "female_hair" not in name:
        return "male"
    if "__women__" in name or "female_hair" in name:
        return "female"
    return None


def kind_of(name: str) -> str:
    if name.startswith("hair__") or "glasses" in name:
        return "head"
    if "__pants__" in name or name.endswith("tuxedo_pants.glb"):
        return "pants"
    if "__skirts__" in name:
        return "skirt"
    if "__tops__" in name or name.endswith("tuxedo_jacket.glb"):
        return "top"
    return "other"  # footwear


# --------------------------------------------------------------------------- #
# Closest point on the body
# --------------------------------------------------------------------------- #

def closest_on_body(points: np.ndarray, body: Body, allowed: np.ndarray | None = None,
                    chunk: int = 128) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Closest body triangle per point: (triangle index, barycentric (n,3), distance).

    ``allowed`` (per body triangle) restricts the search to part of the body.
    """
    tri_ids = np.arange(len(body.tris)) if allowed is None else np.where(allowed)[0]
    a = body.positions[body.tris[tri_ids, 0]]
    b = body.positions[body.tris[tri_ids, 1]]
    c = body.positions[body.tris[tri_ids, 2]]
    ab, ac = b - a, c - a
    best_t = np.zeros(len(points), dtype=np.int64)
    best_bc = np.zeros((len(points), 3))
    best_d = np.full(len(points), np.inf)
    for s in range(0, len(points), chunk):
        p = points[s:s + chunk, None, :]          # (k, 1, 3)
        ap = p - a
        d1 = np.einsum("ktj,tj->kt", ap, ab)
        d2 = np.einsum("ktj,tj->kt", ap, ac)
        bp = p - b
        d3 = np.einsum("ktj,tj->kt", bp, ab)
        d4 = np.einsum("ktj,tj->kt", bp, ac)
        cp = p - c
        d5 = np.einsum("ktj,tj->kt", cp, ab)
        d6 = np.einsum("ktj,tj->kt", cp, ac)
        va = d3 * d6 - d5 * d4
        vb = d5 * d2 - d1 * d6
        vc = d1 * d4 - d3 * d2
        denom = va + vb + vc
        denom = np.where(np.abs(denom) < 1e-18, 1e-18, denom)
        v = vb / denom
        w = vc / denom
        # Region tests (Ericson, Real-Time Collision Detection 5.1.5), in
        # reverse priority so the most specific case wins.
        u_out, v_out, w_out = 1 - v - w, v, w

        def setv(mask, uu, vv, ww):
            nonlocal u_out, v_out, w_out
            u_out = np.where(mask, uu, u_out)
            v_out = np.where(mask, vv, v_out)
            w_out = np.where(mask, ww, w_out)

        e_bc = (va <= 0) & ((d4 - d3) >= 0) & ((d5 - d6) >= 0)
        t_bc = np.clip((d4 - d3) / np.maximum((d4 - d3) + (d5 - d6), 1e-18), 0, 1)
        setv(e_bc, 0.0, 1 - t_bc, t_bc)
        e_ac = (vb <= 0) & (d2 >= 0) & (d6 <= 0)
        t_ac = np.clip(d2 / np.maximum(d2 - d6, 1e-18), 0, 1)
        setv(e_ac, 1 - t_ac, 0.0, t_ac)
        e_ab = (vc <= 0) & (d1 >= 0) & (d3 <= 0)
        t_ab = np.clip(d1 / np.maximum(d1 - d3, 1e-18), 0, 1)
        setv(e_ab, 1 - t_ab, t_ab, 0.0)
        setv((d6 >= 0) & (d5 <= d6), 0.0, 0.0, 1.0)
        setv((d3 >= 0) & (d4 <= d3), 0.0, 1.0, 0.0)
        setv((d1 <= 0) & (d2 <= 0), 1.0, 0.0, 0.0)
        q = u_out[..., None] * a + v_out[..., None] * b + w_out[..., None] * c
        dist = np.linalg.norm(p - q, axis=2)
        k = dist.argmin(axis=1)
        rows = np.arange(len(k))
        best_t[s:s + chunk] = tri_ids[k]
        best_bc[s:s + chunk] = np.stack([u_out[rows, k], v_out[rows, k], w_out[rows, k]], axis=1)
        best_d[s:s + chunk] = dist[rows, k]
    return best_t, best_bc, best_d


# --------------------------------------------------------------------------- #
# Welding (UV seams split vertices; weights must not)
# --------------------------------------------------------------------------- #

@dataclass
class Welded:
    points: np.ndarray        # (u, 3) unique rest positions
    owner: list[np.ndarray]   # per prim: (n_p,) index into points
    edges: np.ndarray         # (e, 2) unique edges between welded points


def weld(prims: list[Prim]) -> Welded:
    keys: dict[tuple, int] = {}
    points: list[np.ndarray] = []
    owner = []
    for p in prims:
        ids = np.empty(len(p.attrs["POSITION"]), dtype=np.int64)
        for i, v in enumerate(np.round(p.attrs["POSITION"], WELD_DECIMALS)):
            key = tuple(v.tolist())
            if key not in keys:
                keys[key] = len(points)
                points.append(p.attrs["POSITION"][i])
            ids[i] = keys[key]
        owner.append(ids)
    edges = set()
    for p, ids in zip(prims, owner):
        t = ids[p.tris]
        for u, v in ((0, 1), (1, 2), (2, 0)):
            for a, b in zip(t[:, u], t[:, v]):
                if a != b:
                    edges.add((min(a, b), max(a, b)))
    return Welded(np.array(points), owner, np.array(sorted(edges), dtype=np.int64).reshape(-1, 2))


# --------------------------------------------------------------------------- #
# Joint loops
# --------------------------------------------------------------------------- #

def cut_plane(prim: Prim, plane_y: float, eligible: np.ndarray) -> tuple[Prim, np.ndarray]:
    """Split triangles of ``prim`` flagged in ``eligible`` (per triangle) that cross y = plane_y.

    New vertices sit on the original edges, so the rest surface is unchanged;
    every float attribute is interpolated and normals are renormalised.
    Returns the new primitive and, per new vertex, the (a, b) source pair.
    """
    attrs = {k: list(v) for k, v in prim.attrs.items()}
    pos = prim.attrs["POSITION"]
    split: dict[tuple[int, int], int] = {}
    n0 = len(pos)

    def side(i: int) -> int:
        d = attrs["POSITION"][i][1] - plane_y
        return 0 if abs(d) < 1e-6 else (1 if d > 0 else -1)

    def cut(a: int, b: int) -> int:
        key = (min(a, b), max(a, b))
        if key not in split:
            pa, pb = attrs["POSITION"][a], attrs["POSITION"][b]
            t = (plane_y - pa[1]) / (pb[1] - pa[1])
            for k, values in attrs.items():
                v = values[a] + t * (values[b] - values[a])
                if k == "NORMAL":
                    v = v / max(np.linalg.norm(v), 1e-12)
                values.append(v)
            split[key] = len(attrs["POSITION"]) - 1
        return split[key]

    tris = []
    for tri, ok in zip(prim.tris.tolist(), eligible):
        sides = [side(v) for v in tri]
        if not ok or not (1 in sides and -1 in sides):
            tris.append(tri)
            continue
        for r in range(3):
            a, b, c = tri[r], tri[(r + 1) % 3], tri[(r + 2) % 3]
            sa, sb, sc = sides[r], sides[(r + 1) % 3], sides[(r + 2) % 3]
            if sa != 0 and sb != sa and sc != sa:
                break
        if sb == 0 or sc == 0:
            m = cut(a, c if sb == 0 else b)
            tris += [[a, b, m], [m, b, c]] if sb == 0 else [[a, m, c], [m, b, c]]
        else:
            mab, mac = cut(a, b), cut(a, c)
            tris += [[a, mab, mac], [mab, b, c], [mab, c, mac]]
    out = Prim({k: np.array(v) for k, v in attrs.items()}, np.array(tris, dtype=np.int64).reshape(-1, 3),
               prim.material, prim.source_node)
    pairs = np.array(sorted(split, key=split.get), dtype=np.int64).reshape(-1, 2)
    assert len(pairs) == len(out.attrs["POSITION"]) - n0
    return out, pairs


# Side follows the character: +1 left (+x), -1 right; x == 0 counts as left.
TRUNK, ARM = 0, 1
# Width (metres) of the band over which a top blends from trunk to sleeve.
ARM_BLEND = 0.02


@dataclass
class Anchor:
    """A body surface point per garment vertex: rest position and its body weights."""
    rest: np.ndarray     # (u, 3)
    weights: np.ndarray  # (u, 20)
    dist: np.ndarray     # (u,)
    normal: np.ndarray   # (u, 3) smooth outward body normal at ``rest``


@dataclass
class Binding:
    side: np.ndarray     # (u,) +1 / -1
    arm: np.ndarray      # (u,) 0 = trunk, 1 = sleeve, in between on the seam band
    anchors: dict[int, Anchor]

    def posed_anchor(self, body: Body, skin: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        """(rest, posed) body point each garment vertex was bound next to, blended like its weights."""
        rest = np.zeros_like(self.anchors[TRUNK].rest)
        posed = np.zeros_like(rest)
        for part, a in self.anchors.items():
            f = (self.arm if part == ARM else 1 - self.arm)[:, None]
            rest += f * a.rest
            posed += f * lbs(a.rest, a.weights, skin)
        return rest, posed


def allowed_triangles(body: Body, part: int, side: int) -> np.ndarray:
    """Body triangles a garment point of (part, side) may take weights from."""
    reg = body.region[body.tris]
    if part == ARM:
        return (reg == side).any(axis=1)
    # Trunk, legs, skirts: never an arm, never the other leg.
    return ~(np.abs(reg) == 1).any(axis=1) & ~(reg == -2 * side).any(axis=1)


def anchor(points: np.ndarray, side: np.ndarray, part: int, body: Body, leg_only: np.ndarray | None = None,
           no_legs: bool = False) -> Anchor:
    """Closest allowed body point per garment point; ``leg_only`` rows search only their own leg.

    ``no_legs`` keeps a top's hem off the thighs, which swing ~90 degrees in Sentarse.
    """
    out = Anchor(np.zeros_like(points), np.zeros((len(points), len(BONES))), np.zeros(len(points)),
                 np.zeros_like(points))
    leg_only = np.zeros(len(points), bool) if leg_only is None else leg_only
    reg = body.region[body.tris]
    for s in (1, -1):
        for legs in (False, True):
            rows = np.where((side == s) & (leg_only == legs))[0]
            if not len(rows):
                continue
            allowed = (reg == 2 * s).any(axis=1) if legs else allowed_triangles(body, part, s)
            if no_legs and not legs:
                allowed &= ~(np.abs(reg) == 2).any(axis=1)
            _fill(out, rows, points, body, allowed)
    return out


def body_vertex_normals(body: Body, positions: np.ndarray | None = None) -> np.ndarray:
    pos = body.positions if positions is None else positions
    face = np.cross(pos[body.tris[:, 1]] - pos[body.tris[:, 0]], pos[body.tris[:, 2]] - pos[body.tris[:, 0]])
    normals = np.zeros_like(pos)
    for k in range(3):
        np.add.at(normals, body.tris[:, k], face)
    return normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)


def _fill(out: Anchor, rows: np.ndarray, points: np.ndarray, body: Body, allowed: np.ndarray) -> None:
    tri, bc, dist = closest_on_body(points[rows], body, allowed)
    corners = body.tris[tri]
    out.rest[rows] = np.einsum("uk,ukj->uj", bc, body.positions[corners])
    out.weights[rows] = np.einsum("uk,ukb->ub", bc, body.dense_w[corners])
    out.dist[rows] = dist
    n = np.einsum("uk,ukj->uj", bc, body_vertex_normals(body)[corners])
    out.normal[rows] = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


# Below this height (relative to the shoulder joint) a long sleeve is its own
# closed tube: it touches the trunk tube but shares no edge with it. Only the
# armpit and shoulder above it are one shell.
ARMPIT_DROP = 0.20


def tube_labels(points: np.ndarray, edges: np.ndarray, body: Body) -> np.ndarray:
    """Per point of a top: 1 on a sleeve tube, 0 on the trunk tube, NaN on the shared armpit/shoulder shell.

    Connected components of the shell below the armpit line: a component that
    stays on one side of x = 0 is a sleeve, one that spans it is the trunk.
    Proximity cannot tell them apart, because the hanging arm lies against
    the flank and a sleeve's inner wall sits as close to the torso as to the arm.
    """
    cut = float(np.mean([body.head("upper_arm.L")[1], body.head("upper_arm.R")[1]])) - ARMPIT_DROP
    below = points[:, 1] < cut
    parent = np.arange(len(points))

    def find(a: int) -> int:
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for a, b in edges:
        if below[a] and below[b]:
            parent[find(a)] = find(b)
    roots = np.array([find(i) for i in range(len(points))])
    labels = np.full(len(points), np.nan)
    for r in np.unique(roots[below]):
        members = np.where(below & (roots == r))[0]
        xs = points[members, 0]
        spans = xs.min() < 0 < xs.max()
        labels[members] = 0.0 if spans else 1.0
    return labels


def bind(points: np.ndarray, kind: str, body: Body, edges: np.ndarray | None = None) -> Binding:
    """Anchor every garment point on the trunk/legs and, for tops, on the arm of its side.

    A long sleeve below the armpit is a separate tube (``tube_labels``) and is
    bound to the arm alone; the trunk tube below it to the torso alone. Only
    the shared armpit/shoulder shell blends, by how much closer a point is to
    the arm surface than to the torso, ramped over ARM_BLEND.
    """
    side = np.where(points[:, 0] >= 0, 1, -1)
    leg_only = skirt_on_thigh(points, body) if kind == "skirt" else None
    anchors = {TRUNK: anchor(points, side, TRUNK, body, leg_only, no_legs=kind == "top")}
    arm = np.zeros(len(points))
    if kind == "top":
        if edges is None:
            raise ValueError("binding a top needs its edges")
        anchors[ARM] = anchor(points, side, ARM, body)
        lead = anchors[TRUNK].dist - anchors[ARM].dist
        arm = np.clip(0.5 + lead / (2 * ARM_BLEND), 0.0, 1.0)
        tube = tube_labels(points, edges, body)
        fixed = ~np.isnan(tube)
        arm[fixed] = tube[fixed]
        # Spread the armpit blend over the neighbouring ring so it does not
        # jump 0 -> 1 across one edge; the tubes stay pinned to their part.
        smoothed = np.clip(smooth(arm[:, None], edges, side)[:, 0], 0.0, 1.0)
        arm = np.where(fixed, arm, smoothed)
        arm[arm < 1e-3] = 0.0
        arm[arm > 1 - 1e-3] = 1.0
    return Binding(side, arm, anchors)


def add_joint_loops(garment: Garment, kind: str, body: Body) -> tuple[int, int]:
    """Cut pant legs at the knees and sleeves at the elbows. Returns (knee, elbow) vertices added."""
    added = {"knee": 0, "hip": 0, "elbow": 0}
    plans = []
    if kind == "pants":
        plans.append(("knee", float(np.mean([body.head("shin.L")[1], body.head("shin.R")[1]])), JOINT_CUTS))
        plans.append(("hip", float(np.mean([body.head("thigh.L")[1], body.head("thigh.R")[1]])), HIP_CUTS))
    if kind == "skirt":
        # Skirt panels run waist to hem in one triangle across the hip; the
        # hem itself is never cut.
        plans.append(("hip", float(np.mean([body.head("thigh.L")[1], body.head("thigh.R")[1]])), HIP_CUTS))
    if kind == "top":
        elbow_y = float(np.mean([body.head("forearm.L")[1], body.head("forearm.R")[1]]))
        elbow_x = float(np.mean([abs(body.head("forearm.L")[0]), abs(body.head("forearm.R")[0])]))
        # Only a long sleeve crosses the elbow: something must hang below the
        # lowest plane outside the forearm axis. Short sleeves end above it and
        # their trunk is left uncut.
        pts = np.vstack([p.attrs["POSITION"] for p in garment.prims])
        if np.any((np.abs(pts[:, 0]) >= elbow_x) & (pts[:, 1] < elbow_y + min(JOINT_CUTS))):
            plans.append(("elbow", elbow_y, JOINT_CUTS))
    for joint, centre, offsets in plans:
        for i, prim in enumerate(garment.prims):
            if kind == "top":
                local = weld([prim])
                b = bind(local.points, kind, body, local.edges)
                label = np.where(b.arm >= 0.5, b.side, 0)[local.owner[0]]
            for offset in offsets:
                if kind in ("pants", "skirt"):
                    # Pants: every triangle at these heights is a leg tube or the crotch.
                    # Skirts: only the hip planes, which sit above the hem.
                    eligible = np.ones(len(prim.tris), bool)
                else:
                    # Sleeve triangles: at least two sleeve corners, one side only.
                    # Trunk triangles that merely touch the seam are left whole.
                    lab = label[prim.tris]
                    eligible = ((lab != 0).sum(axis=1) >= 2) & ~((lab == 1).any(axis=1) & (lab == -1).any(axis=1))
                before = len(prim.attrs["POSITION"])
                prim, pairs = cut_plane(prim, centre + offset, eligible)
                if kind == "top":
                    new = np.where((label[pairs[:, 0]] != 0) | (label[pairs[:, 1]] != 0),
                                   np.where(label[pairs[:, 0]] != 0, label[pairs[:, 0]], label[pairs[:, 1]]), 0)
                    label = np.concatenate([label, new])
                added[joint] += len(prim.attrs["POSITION"]) - before
            garment.prims[i] = prim
    return added["knee"] + added["hip"], added["elbow"]


# --------------------------------------------------------------------------- #
# Weights
# --------------------------------------------------------------------------- #

def side_mask(signs: np.ndarray) -> np.ndarray:
    """(n, 20) bool: bones allowed for a vertex on side ``signs`` (+1 L, -1 R)."""
    return (LIMB_SIDE[None, :] == 0) | (LIMB_SIDE[None, :] == signs[:, None])


def smooth(values: np.ndarray, edges: np.ndarray, side: np.ndarray) -> np.ndarray:
    """A short Laplacian pass over the garment's own edges, never across x = 0.

    It turns the stair steps of a coarse body into a gradient while no
    vertex picks up the other side's limb.
    """
    e = edges[side[edges[:, 0]] == side[edges[:, 1]]] if len(edges) else edges
    if not len(e) or not SMOOTH_ITERATIONS:
        return values
    deg = np.zeros(len(values))
    np.add.at(deg, e[:, 0], 1)
    np.add.at(deg, e[:, 1], 1)
    for _ in range(SMOOTH_ITERATIONS):
        nbr = np.zeros_like(values)
        np.add.at(nbr, e[:, 0], values[e[:, 1]])
        np.add.at(nbr, e[:, 1], values[e[:, 0]])
        values = np.where(deg[:, None] > 0, 0.5 * values + 0.5 * nbr / np.maximum(deg, 1)[:, None], values)
    return values


def transfer_weights(binding: Binding, edges: np.ndarray) -> np.ndarray:
    """Dense (u, 20) weights: each anchor's body weights smoothed on its own, then blended by ``arm``.

    Smoothing the trunk and arm sets separately keeps a pure-trunk vertex free
    of arm bones (and the reverse); only the seam band mixes them.
    """
    side = binding.side
    dense = np.zeros_like(binding.anchors[TRUNK].weights)
    for part, a in binding.anchors.items():
        f = binding.arm if part == ARM else 1 - binding.arm
        dense += f[:, None] * smooth(a.weights, edges, side)
    return normalise(np.where(side_mask(side), dense, 0.0))


# Loose shell: minimum rest clearance (metres) between a garment vertex and
# the body surface it is bound to, measured along that surface's normal. The
# playtest shells sit 5-10 mm off the body; skinned with different weights
# they cross it as soon as a joint bends. A looser shell absorbs that drift.
CLEARANCE = {"top": 0.035, "pants": 0.035, "skirt": 0.04}


def own_normal(binding: Binding) -> np.ndarray:
    """Per garment point, the outward body normal of the part it follows (arm or trunk)."""
    trunk = binding.anchors[TRUNK].normal
    if ARM not in binding.anchors:
        return trunk
    return np.where((binding.arm >= 0.5)[:, None], binding.anchors[ARM].normal, trunk)


def loosen(points: np.ndarray, binding: Binding, kind: str, body: Body) -> tuple[np.ndarray, float]:
    """Push each vertex out along its own anchor's body normal to at least CLEARANCE.

    Each vertex moves off the part it follows (a sleeve off the arm, the trunk
    off the torso). Where that normal points at another body part (sleeve
    wall facing the flank, inner pant leg facing the other leg) the vertex
    stops halfway, so two shells never swap places. Returns the new points
    and the largest push.
    """
    clearance = CLEARANCE.get(kind)
    if clearance is None:
        return points, 0.0
    own = np.where(binding.arm >= 0.5, ARM, TRUNK)
    rest = np.where((own == ARM)[:, None], binding.anchors[ARM].rest if ARM in binding.anchors else 0.0,
                    binding.anchors[TRUNK].rest)
    normal = np.where((own == ARM)[:, None], binding.anchors[ARM].normal if ARM in binding.anchors else 0.0,
                      binding.anchors[TRUNK].normal)
    signed = np.einsum("ij,ij->i", points - rest, normal)
    push = np.maximum(0.0, clearance - signed)
    reg = body.region[body.tris]
    for s in (1, -1):
        for part in (TRUNK, ARM):
            rows = np.where((binding.side == s) & (own == part) & (push > 0))[0]
            if not len(rows):
                continue
            # The other surfaces this vertex must not cross: for a sleeve the
            # torso, for the trunk its arm, for a pant leg the other leg.
            if part == ARM:
                other = ~(reg == s).any(axis=1) & ~(np.abs(reg) == 2).any(axis=1)
            elif kind == "top":
                other = (reg == s).any(axis=1)
            else:
                other = (np.abs(reg) == 1).any(axis=1) | (reg == -2 * s).any(axis=1)
            tri, bc, dist = closest_on_body(points[rows], body, other)
            q = np.einsum("uk,ukj->uj", bc, body.positions[body.tris[tri]])
            toward = np.einsum("ij,ij->i", q - points[rows], normal[rows])
            room = np.where(toward > 0, np.maximum(0.0, 0.5 * toward - 0.005), np.inf)
            push[rows] = np.minimum(push[rows], room)
    return points + push[:, None] * normal, float(push.max(initial=0.0))


# Second loosening pass, driven by the coverage check: where a body sample
# still shows in some pose, the cloth triangle nearest to it is pushed out
# (at rest, along its own part's normal) by the exposure plus this margin,
# up to LOOSEN_MAX in total per vertex, for at most LOOSEN_PASSES rounds.
LOOSEN_MARGIN = 0.01
LOOSEN_MAX = 0.08
LOOSEN_PASSES = 3
LOOSEN_SPREAD = 2


def loosen_exposed(points: np.ndarray, dense: np.ndarray, tris: np.ndarray, edges: np.ndarray,
                   cover: "Coverage", body: Body, pushed: np.ndarray) -> np.ndarray:
    """Extra outward push per point for the exposures in ``cover``; ``pushed`` is what earlier rounds added."""
    need = np.zeros(len(points))
    poses = {label: (rots, trans) for label, rots, trans in check_poses(body)}
    for label, (samples, depth) in cover.exposed_points.items():
        cloth = lbs(points, dense, body.skin_matrices(*poses[label]))[tris]
        tri, _, _ = closest_on_body(samples, _soup(cloth))
        for k in range(3):
            np.maximum.at(need, tris[tri, k], depth + LOOSEN_MARGIN)
    # Spread the push over the neighbourhood so the shell bulges instead of
    # growing spikes: two rings of max, then averaging.
    for _ in range(LOOSEN_SPREAD):
        grown = need.copy()
        np.maximum.at(grown, edges[:, 0], need[edges[:, 1]])
        np.maximum.at(grown, edges[:, 1], need[edges[:, 0]])
        need = grown
    deg = np.zeros(len(points))
    np.add.at(deg, edges[:, 0], 1)
    np.add.at(deg, edges[:, 1], 1)
    for _ in range(LOOSEN_SPREAD + 2):
        nbr = np.zeros(len(points))
        np.add.at(nbr, edges[:, 0], need[edges[:, 1]])
        np.add.at(nbr, edges[:, 1], need[edges[:, 0]])
        need = np.where(deg > 0, 0.5 * need + 0.5 * nbr / np.maximum(deg, 1), need)
    return np.minimum(need, np.maximum(0.0, LOOSEN_MAX - pushed))


# A skirt hangs clear of the thighs, so its closest body point is often the
# crotch, and the seated thighs push through it. Below the hip line it is
# anchored on the thigh surface of its own side instead.
SKIRT_HIP_MARGIN = 0.03


def skirt_on_thigh(points: np.ndarray, body: Body) -> np.ndarray:
    hip_y = float(np.mean([body.head("thigh.L")[1], body.head("thigh.R")[1]]))
    return points[:, 1] < hip_y + SKIRT_HIP_MARGIN


def check_parts(kind: str, dense: np.ndarray, side: np.ndarray) -> list[str]:
    """Garment-kind sanity: lower-body pieces carry no arm weight; leg weight matches the side of x."""
    problems = []
    arm = [BONE_INDEX[b] for b in ARM_BONES]
    if kind in ("pants", "skirt", "other") and dense[:, arm].max() > 0:
        problems.append("lower-body garment carries arm weight")
    for s, letter in ((1, "L"), (-1, "R")):
        legs = [BONE_INDEX[f"{b}.{letter}"] for b in ("thigh", "shin", "foot")]
        if dense[side != s][:, legs].max(initial=0.0) > 0:
            problems.append(f"leg .{letter} weight on the other side of x=0")
    return problems


def rigid(points: np.ndarray, bone: str) -> np.ndarray:
    dense = np.zeros((len(points), len(BONES)))
    dense[:, BONE_INDEX[bone]] = 1.0
    return dense


def normalise(dense: np.ndarray) -> np.ndarray:
    total = dense.sum(axis=1, keepdims=True)
    if np.any(total <= 0):
        raise ValueError("vertex with zero total weight")
    return dense / total


def top4(dense: np.ndarray, floor: float = 0.02) -> tuple[np.ndarray, np.ndarray]:
    order = np.argsort(-dense, axis=1)[:, :4]
    w = np.take_along_axis(dense, order, axis=1)
    w = np.where(w < floor, 0.0, w)
    w[:, 0] = np.maximum(w[:, 0], 1e-6)
    w = w / w.sum(axis=1, keepdims=True)
    j = np.where(w > 0, order, 0)
    w = w.astype(np.float32)
    w /= w.sum(axis=1, keepdims=True)
    return j.astype(np.uint8), w


def check_weights(joints: np.ndarray, weights: np.ndarray) -> list[str]:
    problems = []
    sums = weights.astype(np.float64).sum(axis=1)
    if np.abs(sums - 1).max() > 1e-5:
        problems.append(f"weight sums off by {np.abs(sums - 1).max():.1e}")
    if np.any(weights.max(axis=1) <= 0):
        problems.append("vertex with zero weight")
    sides = np.where(weights > 0, LIMB_SIDE[joints], 0)
    if np.any((sides == 1).any(axis=1) & (sides == -1).any(axis=1)):
        problems.append("vertex mixes .L and .R limb bones")
    return problems


# --------------------------------------------------------------------------- #
# Pose checks
# --------------------------------------------------------------------------- #

def lbs(points: np.ndarray, dense: np.ndarray, skin: np.ndarray) -> np.ndarray:
    homo = np.hstack([points, np.ones((len(points), 1))])
    per_bone = np.einsum("bij,nj->nbi", skin[:, :3, :], homo)   # (n, 20, 3)
    return np.einsum("nb,nbi->ni", dense, per_bone)


@dataclass
class PoseStats:
    gap: float = 0.0
    band_lag: float = 0.0      # seam band vs its blended anchor, recorded only
    raw: float = 0.0           # gated poses only (Caminar, Reposo)
    raw_sit: float = 0.0       # Sentarse, recorded only
    body_raw_sit: float = 0.0  # the body's own Sentarse displacement, for scale
    growth: float = 0.0
    min_y: float = 9.0
    named: dict[str, str] = field(default_factory=dict)


def check_garment(points: np.ndarray, dense: np.ndarray, edges: np.ndarray, binding: Binding,
                  body: Body) -> tuple[list[str], PoseStats]:
    rest_len = np.linalg.norm(points[edges[:, 0]] - points[edges[:, 1]], axis=1) if len(edges) else np.zeros(0)
    stats = PoseStats(min_y=float(points[:, 1].min()))
    problems: list[str] = []
    for label, rots, trans in check_poses(body):
        skin = body.skin_matrices(rots, trans)
        out = lbs(points, dense, skin)
        # Pure trunk / pure sleeve vertices must land where their own anchor's
        # weights would carry them (the rest offset turns with the body part,
        # so a loose shell is not penalised for rotating with it); seam-band
        # vertices (0 < arm < 1) sit between two anchors by design and are
        # held by the edge-growth gate instead.
        gap = 0.0
        for part, a in binding.anchors.items():
            pure = binding.arm == (1.0 if part == ARM else 0.0)
            if pure.any():
                drift = out[pure] - lbs(points[pure], a.weights[pure], skin)
                gap = max(gap, float(np.linalg.norm(drift, axis=1).max()))
        band = (binding.arm > 0) & (binding.arm < 1)
        if band.any():
            anchor_rest, anchor_posed = binding.posed_anchor(body, skin)
            lag = np.linalg.norm((out[band] - anchor_posed[band]) - (points[band] - anchor_rest[band]), axis=1)
            stats.band_lag = max(stats.band_lag, float(lag.max()))
        growth = float((np.linalg.norm(out[edges[:, 0]] - out[edges[:, 1]], axis=1) - rest_len).max()) if len(edges) else 0.0
        raw = float(np.linalg.norm(out - points, axis=1).max())
        min_y = float(out[:, 1].min())
        sitting = label.startswith("Sentarse")
        stats.gap = max(stats.gap, gap)
        stats.growth = max(stats.growth, growth)
        stats.min_y = min(stats.min_y, min_y)
        if sitting:
            stats.raw_sit = max(stats.raw_sit, raw)
            body_out = lbs(body.positions, body.dense_w, skin)
            stats.body_raw_sit = max(stats.body_raw_sit, float(np.linalg.norm(body_out - body.positions, axis=1).max()))
        else:
            stats.raw = max(stats.raw, raw)
        for what, value, limit, bad in (("gap change", gap, MAX_GAP_CHANGE, gap > MAX_GAP_CHANGE),
                                        ("edge growth", growth, MAX_EDGE_GROWTH, growth > MAX_EDGE_GROWTH),
                                        ("raw displacement", raw, MAX_RAW_DISPLACEMENT,
                                         not sitting and raw > MAX_RAW_DISPLACEMENT),
                                        ("min y", min_y, MIN_Y, min_y < MIN_Y)):
            if bad:
                problems.append(f"{label}: {what} {value:.3f} (limit {limit})")
        if label in ("Sentarse end", "Caminar t=0.5"):
            stats.named[label] = f"gap {gap:.3f}, growth {growth:.3f}, raw {raw:.3f}, min_y {min_y:.3f}"
    return problems, stats


# --------------------------------------------------------------------------- #
# Coverage: the body must stay inside the garment
# --------------------------------------------------------------------------- #

# Which body regions (Body.region) a garment kind is meant to cover.
COVER_REGIONS = {"top": (0, 1, -1), "pants": (0, 2, -2), "skirt": (0, 2, -2)}
# A body sample is "covered" at rest when the garment is this close to it
# (closest point) and a ray along its normal meets the garment within 1.5x.
COVER_REACH = {"top": 0.06, "pants": 0.06, "skirt": 0.14}
# Samples whose garment lies this close to a hem, cuff or neckline are left
# out: an opening may slide a few centimetres along the body.
COVER_BORDER = 0.04
# A covered sample is exposed in a pose if any ray of a cone around its
# normal (the normal and four rays tilted ~42 degrees) leaves without meeting
# the garment: from that direction the body is seen through a hole or
# because it pokes through.
COVER_TILT = 0.9
COVER_RAY = 0.25
# Worst exposure (distance from an exposed body sample to the nearest cloth)
# a file may have. Above it the file FAILs, whatever the other gates say.
MAX_POKE = 0.003
_SAMPLE_BARY = np.array([[1 / 3, 1 / 3, 1 / 3], [0.6, 0.2, 0.2], [0.2, 0.6, 0.2], [0.2, 0.2, 0.6]])


def ray_hits(origins: np.ndarray, dirs: np.ndarray, tris: np.ndarray, tmax: float, chunk: int = 48) -> np.ndarray:
    """True per ray that meets any of ``tris`` (m, 3, 3) within ``tmax`` (Moller-Trumbore, AABB-culled)."""
    hit = np.zeros(len(origins), bool)
    if not len(origins) or not len(tris):
        return hit
    lo, hi = tris.min(axis=1), tris.max(axis=1)
    v0 = tris[:, 0]
    e1, e2 = tris[:, 1] - v0, tris[:, 2] - v0
    order = np.lexsort(np.floor(origins / 0.05).T[::-1])
    for s in range(0, len(origins), chunk):
        ids = order[s:s + chunk]
        o, d = origins[ids], dirs[ids]
        end = o + d * tmax
        box_lo, box_hi = np.minimum(o, end).min(axis=0), np.maximum(o, end).max(axis=0)
        m = np.where(((lo <= box_hi) & (hi >= box_lo)).all(axis=1))[0]
        if not len(m):
            continue
        E1, E2 = e1[m][None], e2[m][None]
        h = np.cross(d[:, None, :], E2)
        a = (h * E1).sum(axis=2)
        ok = np.abs(a) > 1e-12
        f = np.where(ok, 1.0 / np.where(ok, a, 1.0), 0.0)
        sv = o[:, None, :] - v0[m][None]
        u = f * (sv * h).sum(axis=2)
        q = np.cross(sv, E1)
        v = f * (d[:, None, :] * q).sum(axis=2)
        t = f * (E2 * q).sum(axis=2)
        hit[ids] = (ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 1e-5) & (t < tmax)).any(axis=1)
    return hit


def _soup(tris: np.ndarray) -> Body:
    """A triangle soup wrapped as a Body, so closest_on_body can search it."""
    pos = tris.reshape(-1, 3)
    return Body("", {}, b"", [], np.zeros(0), np.zeros(0), b"", pos, np.arange(len(pos)).reshape(-1, 3),
                np.zeros(0), {})


def _segment_distance(points: np.ndarray, a: np.ndarray, b: np.ndarray) -> np.ndarray:
    out = np.full(len(points), np.inf)
    if not len(a):
        return out
    ab = b - a
    for s in range(0, len(points), 256):
        p = points[s:s + 256, None]
        t = np.clip(((p - a) * ab).sum(axis=2) / np.maximum((ab * ab).sum(axis=1), 1e-12), 0.0, 1.0)
        out[s:s + 256] = np.linalg.norm(p - (a + t[..., None] * ab), axis=2).min(axis=1)
    return out


def _cone(n: np.ndarray) -> list[np.ndarray]:
    ref = np.where(np.abs(n[:, 1:2]) < 0.9, np.array([[0.0, 1.0, 0.0]]), np.array([[1.0, 0.0, 0.0]]))
    t1 = np.cross(n, ref)
    t1 /= np.linalg.norm(t1, axis=1, keepdims=True)
    t2 = np.cross(n, t1)
    dirs = [n]
    for t in (t1, -t1, t2, -t2):
        d = n + COVER_TILT * t
        dirs.append(d / np.linalg.norm(d, axis=1, keepdims=True))
    return dirs


def _face_normals(pos: np.ndarray, tris: np.ndarray) -> np.ndarray:
    n = np.cross(pos[tris[:, 1]] - pos[tris[:, 0]], pos[tris[:, 2]] - pos[tris[:, 0]])
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def covered_samples(body: Body, kind: str, points: np.ndarray, tris: np.ndarray,
                    arm: np.ndarray | None = None) -> tuple[np.ndarray, np.ndarray]:
    """Body surface samples the garment covers at rest: (barycentric (s, 3), body triangle (s,)).

    For a top, ``arm`` (per garment point) says which cloth follows the arm:
    an arm sample counts only when a sleeve covers it, a torso sample only
    when the trunk does. The hanging arm lies against the flank, so without
    this the trunk shell would "cover" the inner arm at rest.
    """
    reg = body.region[body.tris]
    tri_ids = np.where(np.isin(reg, COVER_REGIONS[kind]).all(axis=1))[0]
    bary = np.tile(_SAMPLE_BARY, (len(tri_ids), 1))
    tri_of = np.repeat(tri_ids, len(_SAMPLE_BARY))
    samples = np.einsum("sk,skj->sj", bary, body.positions[body.tris[tri_of]])
    normals = _face_normals(body.positions, body.tris)[tri_of]
    on_arm = (np.abs(body.region[body.tris[tri_of]]) == 1).any(axis=1)
    sleeve_tri = (arm[tris] >= 0.5).sum(axis=1) >= 2 if arm is not None else np.zeros(len(tris), bool)
    e = np.sort(np.vstack([tris[:, [0, 1]], tris[:, [1, 2]], tris[:, [2, 0]]]), axis=1)
    uniq, count = np.unique(e, axis=0, return_counts=True)
    border = uniq[count == 1]
    reach = COVER_REACH[kind]
    keep = np.zeros(len(samples), bool)
    for rows, cloth_tris in ((~on_arm, tris[~sleeve_tri] if arm is not None else tris),
                             (on_arm, tris[sleeve_tri] if arm is not None else tris)):
        rows = np.where(rows)[0]
        if not len(rows) or not len(cloth_tris):
            continue
        cloth = points[cloth_tris]
        hit = ray_hits(samples[rows], normals[rows], cloth, 1.5 * reach)
        near_tri, near_bc, near_d = closest_on_body(samples[rows], _soup(cloth))
        nearest = np.einsum("uk,ukj->uj", near_bc, cloth[near_tri])
        to_border = _segment_distance(nearest, points[border[:, 0]], points[border[:, 1]])
        keep[rows] = hit & (near_d <= reach) & (to_border >= COVER_BORDER)
    return bary[keep], tri_of[keep]


def coverage_poses(body: Body) -> list[tuple[str, dict, dict]]:
    """Poses for the coverage gate: every key of Caminar and Sentarse, every third of Reposo (an idle sway)."""
    reposo = body.clips["Reposo"].times
    keep = []
    for label, rots, trans in check_poses(body):
        if label.startswith("Reposo t="):
            k = int(np.argmin(np.abs(reposo - float(label.split("=")[1]))))
            if k % 3 and k != len(reposo) - 1:
                continue
        keep.append((label, rots, trans))
    return keep


@dataclass
class Coverage:
    samples: int = 0
    worst: float = 0.0     # metres from the worst exposed body sample to the nearest cloth
    worst_pose: str = ""
    worst_at: list = field(default_factory=list)
    exposed: int = 0       # exposed samples in the worst pose
    exposed_points: dict = field(default_factory=dict)  # pose -> (k, 3) posed points, for loosening


def check_coverage(body: Body, kind: str, points: np.ndarray, dense: np.ndarray, tris: np.ndarray,
                   poses: list[tuple[str, dict, dict]], arm: np.ndarray | None = None) -> Coverage:
    bary, tri_of = covered_samples(body, kind, points, tris, arm)
    out = Coverage(samples=len(tri_of))
    corners = body.tris[tri_of]
    for label, rots, trans in poses:
        skin = body.skin_matrices(rots, trans)
        body_pos = lbs(body.positions, body.dense_w, skin)
        cloth = lbs(points, dense, skin)[tris]
        samples = np.einsum("sk,skj->sj", bary, body_pos[corners])
        n = _face_normals(body_pos, body.tris)[tri_of]
        exposed = np.zeros(len(samples), bool)
        for d in _cone(n):
            exposed |= ~ray_hits(samples, d, cloth, COVER_RAY)
        if not exposed.any():
            continue
        _, _, depth = closest_on_body(samples[exposed], _soup(cloth))
        out.exposed_points[label] = (samples[exposed], depth)
        k = int(depth.argmax())
        if depth[k] > out.worst:
            out.worst, out.worst_pose, out.exposed = float(depth[k]), label, int(exposed.sum())
            out.worst_at = np.round(samples[exposed][k], 3).tolist()
    return out


# --------------------------------------------------------------------------- #
# Writer
# --------------------------------------------------------------------------- #

class Builder:
    def __init__(self) -> None:
        self.blob = bytearray()
        self.views: list[dict] = []
        self.accessors: list[dict] = []

    def raw(self, data: bytes, target: int | None = None) -> int:
        while len(self.blob) % 4:
            self.blob.append(0)
        view = {"buffer": 0, "byteOffset": len(self.blob), "byteLength": len(data)}
        if target is not None:
            view["target"] = target
        self.blob += data
        self.views.append(view)
        return len(self.views) - 1

    def add(self, array: np.ndarray, gltf_type: str, component: int, target: int | None = None, minmax: bool = False) -> int:
        view = self.raw(np.ascontiguousarray(array).tobytes(), target)
        acc = {"bufferView": view, "componentType": component, "count": int(array.shape[0]), "type": gltf_type}
        if minmax:
            flat = array.reshape(array.shape[0], -1)
            acc["min"] = flat.min(axis=0).astype(float).tolist()
            acc["max"] = flat.max(axis=0).astype(float).tolist()
        self.accessors.append(acc)
        return len(self.accessors) - 1


def ascii_image_name(name: str) -> str:
    """Return the embedded image name with spaces and the middle dot made ASCII.

    Godot extracts each embedded image to ``<glb>_<image name>.png`` (the
    skinned GLBs import with ``gltf/embedded_image_handling=1``), so the image
    name becomes a tracked file name. The validator rejects spaces and
    non-ASCII characters in tracked game paths (#125).
    """
    return "_".join(name.replace("\u00b7", " ").split())


def write_glb(path: Path, garment: Garment, body: Body, skinned: list[tuple[np.ndarray, np.ndarray]]) -> None:
    FLOAT, UBYTE, USHORT, UINT = 5126, 5121, 5123, 5125
    ARRAY, ELEMENT = 34962, 34963
    b = Builder()
    src = garment.gltf

    # Images first so their views keep a stable order; textures, samplers and
    # materials are copied verbatim (indices into those arrays are unchanged).
    images = []
    for image in src.get("images", []):
        image = dict(image)
        if "name" in image:
            image["name"] = ascii_image_name(image["name"])
        if "bufferView" in image:
            image["bufferView"] = b.raw(view_bytes(src, garment.blob, image["bufferView"]))
        images.append(image)

    primitives = []
    for prim, (joints, weights) in zip(garment.prims, skinned):
        attributes = {}
        for key in SUPPORTED_ATTRS:
            if key not in prim.attrs:
                continue
            arr = prim.attrs[key].astype(np.float32)
            gl_type = {2: "VEC2", 3: "VEC3", 4: "VEC4"}[arr.shape[1]]
            attributes[key] = b.add(arr, gl_type, FLOAT, ARRAY, minmax=key == "POSITION")
        attributes["JOINTS_0"] = b.add(joints, "VEC4", UBYTE, ARRAY)
        attributes["WEIGHTS_0"] = b.add(weights, "VEC4", FLOAT, ARRAY)
        big = len(prim.attrs["POSITION"]) > 65535
        idx = prim.tris.reshape(-1).astype(np.uint32 if big else np.uint16)
        entry = {"attributes": attributes, "indices": b.add(idx, "SCALAR", UINT if big else USHORT, ELEMENT)}
        if prim.material is not None:
            entry["material"] = prim.material
        primitives.append(entry)

    ibm_view = b.raw(body.ibm_bytes)
    b.accessors.append({"bufferView": ibm_view, "componentType": FLOAT, "count": len(BONES), "type": "MAT4"})
    ibm = len(b.accessors) - 1

    # Node layout copied from the body: 0 = armature, 1..20 = joints in BONES
    # order with the body's own rest translations, 21 = garment mesh.
    nodes: list[dict] = [{"name": ARMATURE_NAME, "children": [1]}]
    for k, bone in enumerate(BONES):
        src_node = body.gltf["nodes"][body.joint_nodes[k]]
        node = {"name": bone, "translation": src_node.get("translation", [0.0, 0.0, 0.0])}
        children = [1 + BONE_INDEX[c] for c in BONES if PARENT[c] == bone]
        if children:
            node["children"] = children
        nodes.append(node)
    nodes.append({"name": Path(garment.name).stem, "mesh": 0, "skin": 0})

    while len(b.blob) % 4:
        b.blob.append(0)
    gltf = {
        "asset": {"version": "2.0", "generator": "vibeliving skin_wardrobe.py"},
        "scene": 0,
        "scenes": [{"name": Path(garment.name).stem, "nodes": [0, len(nodes) - 1]}],
        "nodes": nodes,
        "meshes": [{"name": garment.mesh_name, "primitives": primitives}],
        "skins": [{"name": ARMATURE_NAME, "inverseBindMatrices": ibm, "skeleton": 1,
                   "joints": [1 + k for k in range(len(BONES))]}],
        "accessors": b.accessors,
        "bufferViews": b.views,
        "buffers": [{"byteLength": len(b.blob)}],
    }
    for key in ("materials", "textures", "samplers", "extensionsUsed", "extensionsRequired"):
        if key in src:
            gltf[key] = src[key]
    if images:
        gltf["images"] = images
    text = json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    text += b" " * (-len(text) % 4)
    total = 12 + 8 + len(text) + 8 + len(b.blob)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".glb.tmp")
    tmp.write_bytes(struct.pack("<III", 0x46546C67, 2, total)
                    + struct.pack("<II", len(text), 0x4E4F534A) + text
                    + struct.pack("<II", len(b.blob), 0x004E4942) + bytes(b.blob))
    tmp.replace(path)


# --------------------------------------------------------------------------- #
# Glasses without a sex
# --------------------------------------------------------------------------- #

def inside_body(points: np.ndarray, body: Body) -> np.ndarray:
    """Ray-parity test against the closed body shell (majority of 3 rays), per point."""
    tris = body.positions[body.tris]
    v0, e1, e2 = tris[:, 0], tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]
    votes = np.zeros(len(points), dtype=int)
    for direction in ((1.0, 0.013, 0.007), (-0.011, 0.004, 1.0), (0.009, -1.0, 0.017)):
        d = np.asarray(direction) / np.linalg.norm(direction)
        h = np.cross(d, e2)
        a = np.einsum("ij,ij->i", e1, h)
        ok = np.abs(a) > 1e-12
        f = np.where(ok, 1.0 / np.where(ok, a, 1.0), 0.0)
        for i, point in enumerate(points):
            s = point - v0
            u = f * np.einsum("ij,ij->i", s, h)
            q = np.cross(s, e1)
            v = f * (q @ d)
            t = f * np.einsum("ij,ij->i", e2, q)
            votes[i] += int((ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-9)).sum()) % 2
    return votes >= 2


def fitted_reference(sex: str) -> np.ndarray:
    name = f"fitted_glasses__{'men' if sex == 'male' else 'women'}__glasses_01_rectangular.glb"
    return np.vstack([p.attrs["POSITION"] for p in load_garment(WARDROBE_DIR / name).prims])


# A loose frame sits on a body when its centre is within this of the fitted
# frame's centre and little of it is buried in the head.
MAX_FRAME_OFFSET = 0.02
MAX_FRAME_BURIED = 0.02


def choose_glasses_body(garment: Garment, bodies: dict[str, Body]) -> tuple[str | None, str]:
    pts = np.vstack([p.attrs["POSITION"] for p in garment.prims])
    best, notes = None, []
    for sex in ("male", "female"):
        ref = fitted_reference(sex)
        offset = pts.mean(axis=0) - ref.mean(axis=0)
        width = (pts[:, 0].max() - pts[:, 0].min()) / (ref[:, 0].max() - ref[:, 0].min())
        buried = float(inside_body(pts, bodies[sex]).mean())
        notes.append(f"{sex}: centre {np.round(offset, 3).tolist()} m from fitted, width x{width:.2f}, "
                     f"{100 * buried:.0f}% of vertices inside the head")
        if np.linalg.norm(offset) <= MAX_FRAME_OFFSET and buried <= MAX_FRAME_BURIED:
            best = sex
    return best, "; ".join(notes)


# --------------------------------------------------------------------------- #
# Main
# --------------------------------------------------------------------------- #

@dataclass
class Result:
    name: str
    sex: str
    status: str               # PASS / FAIL / SKIP
    detail: str
    verts: str = ""
    poke: str = "-"           # worst body-through-garment distance (m) over the checked poses


def build_one(name: str, bodies: dict[str, Body], plot: Path | None, write: bool = True,
              out_dir: Path = OUT_DIR, write_failed: bool = False) -> Result:
    garment = load_garment(WARDROBE_DIR / name)
    kind = kind_of(name)
    sex = body_for(name)
    if sex is None:
        sex, notes = choose_glasses_body(garment, bodies)
        if sex is None:
            return Result(name, "-", "SKIP", "unfitted loose frame, sits on neither face: " + notes)
    body = bodies[sex]
    verts_before = sum(len(p.attrs["POSITION"]) for p in garment.prims)
    knee, elbow = add_joint_loops(garment, kind, body)
    welded = weld(garment.prims)
    binding = bind(welded.points, kind, body, welded.edges)
    side = binding.side
    welded.points, max_push = loosen(welded.points, binding, kind, body)
    for prim, ids in zip(garment.prims, welded.owner):
        # Welded copies (UV seams) take the same offset, so they stay coincident.
        prim.attrs["POSITION"] = welded.points[ids].copy()
    if kind == "head":
        dense = rigid(welded.points, "head")
    elif kind == "other":  # footwear: rigid on the foot of its side, stiff but never sheared
        dense = np.where((side > 0)[:, None], rigid(welded.points, "foot.L"), rigid(welded.points, "foot.R"))
    else:
        dense = transfer_weights(binding, welded.edges)
    joints4, weights4 = top4(dense)
    # Check exactly what ships: the top-4, float32 weights.
    shipped = np.zeros_like(dense)
    for k in range(4):
        np.add.at(shipped, (np.arange(len(dense)), joints4[:, k].astype(np.int64)), weights4[:, k])
    problems = check_weights(joints4, weights4) + check_parts(kind, shipped, side)
    pose_problems, stats = check_garment(welded.points, shipped, welded.edges, binding, body)
    problems += pose_problems
    poke = "-"
    if kind in COVER_REGIONS:
        tris = np.vstack([ids[p.tris] for p, ids in zip(garment.prims, welded.owner)])
        poses = coverage_poses(body)
        # Weights do not depend on positions, so the shell can be loosened
        # further without re-binding; the gates above are re-run afterwards.
        normal = own_normal(binding)
        arm_part = binding.arm if kind == "top" else None
        pushed = np.zeros(len(welded.points))
        for _ in range(LOOSEN_PASSES):
            cover = check_coverage(body, kind, welded.points, shipped, tris, poses, arm_part)
            if cover.worst <= MAX_POKE:
                break
            extra = loosen_exposed(welded.points, shipped, tris, welded.edges, cover, body, pushed)
            if extra.max(initial=0.0) <= 1e-4:
                break
            welded.points = welded.points + extra[:, None] * normal
            pushed += extra
        else:
            cover = check_coverage(body, kind, welded.points, shipped, tris, poses, arm_part)
        if pushed.any():
            max_push = max(max_push, float(pushed.max()))
            for prim, ids in zip(garment.prims, welded.owner):
                prim.attrs["POSITION"] = welded.points[ids].copy()
            pose_problems, stats = check_garment(welded.points, shipped, welded.edges, binding, body)
            problems = check_weights(joints4, weights4) + check_parts(kind, shipped, side) + pose_problems
        poke = f"{cover.worst:.3f}"
        if cover.worst > MAX_POKE:
            problems.append(f"body shows through: {cover.worst:.3f} m at {cover.worst_pose} {cover.worst_at} "
                            f"({cover.exposed} of {cover.samples} covered samples exposed)")
    verts_after = sum(len(p.attrs["POSITION"]) for p in garment.prims)
    verts = f"{verts_before}->{verts_after} (knee+hip loops +{knee}, elbow loops +{elbow}, sleeve pts {int((binding.arm >= 0.5).sum())}, seam band {int(((binding.arm > 0) & (binding.arm < 1)).sum())})"
    detail = (f"loosened up to {max_push:.3f}, max gap change {stats.gap:.3f} (seam band {stats.band_lag:.3f}), edge growth {stats.growth:.3f}, raw walk/rest {stats.raw:.3f}, "
              f"raw sit {stats.raw_sit:.3f} (body {stats.body_raw_sit:.3f}), min y {stats.min_y:.3f}; "
              f"Sentarse end [{stats.named.get('Sentarse end')}]; Caminar 0.5 [{stats.named.get('Caminar t=0.5')}]")
    if kind == "head":
        # Not gated: a shell authored for a different head is an asset problem,
        # not a skinning one, but it must be visible in the status.
        buried = float(inside_body(welded.points[::4], body).mean())
        detail += f"; {100 * buried:.0f}% of vertices inside the body at rest"
        if buried > 0.25:
            detail += " (WARNING: source shell does not fit this head)"
    if plot is not None:
        plot_garment(plot, name, welded, shipped, binding.arm, body)
    if problems:
        shown = problems[:4] + ([f"... {len(problems) - 4} more"] if len(problems) > 4 else [])
        if write_failed:
            write_glb(out_dir / name, garment, body, [(joints4[ids], weights4[ids]) for ids in welded.owner])
        return Result(name, sex, "FAIL", "; ".join(shown) + " / " + detail, verts, poke)
    skinned = [(joints4[ids], weights4[ids]) for ids in welded.owner]
    if write:
        write_glb(out_dir / name, garment, body, skinned)
    return Result(name, sex, "PASS", detail, verts, poke)


def plot_garment(out_dir: Path, name: str, welded: Welded, dense: np.ndarray, arm: np.ndarray, body: Body) -> None:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.collections import LineCollection
    palette = plt.get_cmap("tab20")
    colours = [palette(int(d) % 20) for d in dense.argmax(axis=1)]
    poses = [("rest", None), ("Caminar 0.5", body.clips["Caminar"].sample(0.5)),
             ("Sentarse end", body.clips["Sentarse"].sample(1e9))]
    fig, axes = plt.subplots(2, 3, figsize=(10, 10))
    for col, (label, pose) in enumerate(poses):
        if pose is None:
            g, bpos = welded.points, body.positions
        else:
            skin = body.skin_matrices(*pose)
            g = lbs(welded.points, dense, skin)
            bpos = lbs(body.positions, body.dense_w, skin)
        for row, u in enumerate((0, 2)):
            ax = axes[row, col]
            ax.scatter(bpos[:, u], bpos[:, 1], s=1, c="0.8")
            ax.add_collection(LineCollection(g[welded.edges][:, :, [u, 1]], lw=0.3, colors="0.35"))
            ax.scatter(g[:, u], g[:, 1], s=6, c=colours, marker="o", linewidths=0)
            ax.scatter(g[arm >= 0.5, u], g[arm >= 0.5, 1], s=14, facecolors="none", edgecolors="k", linewidths=0.3)
            ax.set_aspect("equal")
            ax.set_xlim(-0.6, 0.6)
            ax.set_ylim(-0.05, 1.9)
            ax.set_title(f"{label} {'front' if u == 0 else 'side'}", fontsize=7)
    fig.suptitle(f"{name} (dot colour = dominant bone, ring = sleeve)", fontsize=8)
    out_dir.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_dir / f"{Path(name).stem}.png", dpi=80)
    plt.close(fig)


def write_status(path: Path, results: list[Result], written: bool) -> None:
    lines = ["# Wardrobe skinning status", "",
             "Generated by game/world/characters/mannequins/skin_wardrobe.py.", "",
             f"Gates (Sentarse end, Caminar t=0.5 and every key of Caminar/Reposo/Sentarse): "
             f"garment-to-body gap change <= {MAX_GAP_CHANGE} m, edge growth <= {MAX_EDGE_GROWTH} m, "
             f"min y >= {MIN_Y} m, raw displacement from rest <= {MAX_RAW_DISPLACEMENT} m on Caminar/Reposo. "
             "Raw displacement on Sentarse is recorded next to the body's own (~0.48 m), not gated.", "",
             f"Coverage gate (tops, pants, skirts; same poses): body samples the garment covers at rest "
             f"(cloth within {COVER_REACH['top']} m, {COVER_REACH['skirt']} m for skirts, and at least "
             f"{COVER_BORDER} m from a hem, cuff or neckline) must stay inside it: a sample is exposed when a ray "
             f"along its normal, or tilted ~42 degrees from it, leaves without meeting the cloth. "
             f"'poke (m)' is the distance from the worst exposed sample to the nearest cloth; above {MAX_POKE} m "
             "the file FAILs. Hair, glasses and shoes are not covered by this gate.", "",
             "FAIL files are not written" + ("; a GLB from an earlier run may still sit in skinned/wardrobe/."
                                             if written else ". This was a dry run: nothing was written."), "",
             "| file | body | status | poke (m) | vertices | detail |", "|---|---|---|---|---|---|"]
    for r in results:
        lines.append(f"| {r.name} | {r.sex} | {r.status} | {r.poke} | {r.verts} | {r.detail.replace('|', '/')} |")
    counts = {s: sum(r.status == s for r in results) for s in ("PASS", "FAIL", "SKIP")}
    lines += ["", f"PASS {counts['PASS']}, FAIL {counts['FAIL']}, SKIP {counts['SKIP']} of {len(results)}"]
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


_BODIES: dict[str, Body] = {}


def _worker(job: tuple[str, Path | None, bool, Path, bool]) -> Result:
    name, plot, write, out_dir, write_failed = job
    if not _BODIES:
        _BODIES.update({sex: load_body(sex) for sex in BODY_GLBS})
    try:
        return build_one(name, _BODIES, plot, write, out_dir, write_failed)
    except ValueError as exc:
        return Result(name, "?", "FAIL", f"error: {exc}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--only", action="append",
                        help="process only files whose name contains this text (repeatable)")
    parser.add_argument("--plot", type=Path, help="write matplotlib pose sheets to this directory")
    parser.add_argument("--status", type=Path, default=DEFAULT_STATUS, help="status markdown path")
    parser.add_argument("--dry-run", action="store_true", help="run every check, write no GLB")
    parser.add_argument("--out", type=Path, default=OUT_DIR, help="output directory for the skinned GLBs")
    parser.add_argument("--write-failed", action="store_true",
                        help="also write files that FAIL (for inspection; use with --out)")
    parser.add_argument("--jobs", type=int, default=min(8, os.cpu_count() or 1), help="worker processes")
    args = parser.parse_args()
    names = json.loads((WARDROBE_DIR / "models.json").read_text(encoding="utf-8"))
    if args.only:
        names = [n for n in names if any(o in n for o in args.only)]
    if args.write_failed and args.out.resolve() == OUT_DIR.resolve():
        parser.error("--write-failed needs --out pointing away from skinned/wardrobe/")
    jobs = [(name, args.plot, not args.dry_run, args.out, args.write_failed) for name in names]
    with ProcessPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        results = []
        for result in pool.map(_worker, jobs):
            results.append(result)
            print(f"{result.status:<4} poke {result.poke} {result.name} {result.verts} {result.detail}", flush=True)
    write_status(args.status, results, not args.dry_run)
    return 1 if any(r.status == "FAIL" for r in results) else 0


if __name__ == "__main__":
    sys.exit(main())
