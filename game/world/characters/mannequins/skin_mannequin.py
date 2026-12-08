#!/usr/bin/env python3
"""Skin the static playtest mannequins and add their test clips.

Reads the two static mannequin GLBs (POSITION/NORMAL/TEXCOORD_0, no skin) and
writes skinned copies with a 20-bone humanoid skeleton fitted to *this* mesh:

    python3 game/world/characters/mannequins/skin_mannequin.py [--plot DIR]

Bone names match the project humanoid (Rig_Humano) so clips can be shared
later, but the rest pose, bone positions and curves are fitted/authored here.
Every joint has an identity rest rotation, so inverse bind matrices are pure
translations and clip rotations are deltas expressed in world axes
(character faces +Z, Y up, character left is +X).

Clips: Caminar, Reposo, Sentarse, CelularSentado (desk slump, head on
forearm.L, phone hand under the desktop), CelularParado (standing, head bowed
over hand.R), Pillado (caught: from CelularSentado frame 0 the head snaps up,
hand.R lays the phone on the lap, then hand.L rests on a keyboard and hand.R on
a mouse; 2 s, not looped) and a one-key RESET at rest. The phone clips loop
over 2 s with a 1 s hand.R scroll flick (extremes at t=0 and t=0.5) and a
small head nod.
The phone and desk are viewer props; the desk size is printed per sex.

Note: Godot's glTF import (and GLTFDocument.generate_scene) drops tracks whose
keys equal the rest pose unless remove_immutable_tracks is false, which
empties RESET and lets bone poses leak from one clip into the next.

Only numpy is required. ``--plot`` additionally needs matplotlib.
The script exits non-zero if any skinning check fails; it never writes a GLB
that failed a check.
"""

from __future__ import annotations

import argparse
import json
import math
import struct
import sys
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np

REPO = Path(__file__).resolve().parents[4]
SOURCES = {
    "male": REPO / "game/world/environment/playtest_assets/male_character.glb",
    "female": REPO / "game/world/environment/playtest_assets/female_character.glb",
}
OUT_DIR = Path(__file__).resolve().parent / "skinned"

FPS = 24
ARMATURE_NAME = "Rig_Maniqui"

# Order is the glTF joint order (and the JOINTS_0 index space).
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
LIMB_SIDE = {name: name[-1] for name in BONES if name.endswith((".L", ".R"))}

# Limits enforced before a GLB is written.
MAX_LOOP_DISPLACEMENT = 0.35  # metres, Reposo and Caminar
MIN_Y, MAX_Y = -0.05, 2.05
MAX_EDGE_STRETCH = 2.5        # deformed / rest edge length (spike detector)
# Absolute growth cap. The midline crotch vertices stay on the pelvis (no
# left/right mix), so their 30 cm edges to the inner knee lengthen ~11 cm when
# seated; a flying vertex grows its edges far more than this.
MAX_EDGE_GROWTH = 0.15
ARM_FLOOD_TOP = 1.12  # arm vertices below this height are flooded from the hand


# --------------------------------------------------------------------------- #
# GLB I/O
# --------------------------------------------------------------------------- #

@dataclass
class SourceMesh:
    node_name: str
    mesh_name: str
    material: dict
    positions: np.ndarray  # (n, 3) float32, node translation baked in
    normals: np.ndarray    # (n, 3) float32
    uvs: np.ndarray        # (n, 2) float32
    indices: np.ndarray    # (m,) uint16
    asset: dict = field(default_factory=dict)


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    magic, version, _ = struct.unpack_from("<III", data, 0)
    if magic != 0x46546C67 or version != 2:
        raise ValueError(f"{path}: not a glTF 2.0 binary")
    json_len, json_type = struct.unpack_from("<II", data, 12)
    if json_type != 0x4E4F534A:
        raise ValueError(f"{path}: first chunk is not JSON")
    gltf = json.loads(data[20:20 + json_len])
    bin_offset = 20 + json_len
    bin_len, bin_type = struct.unpack_from("<II", data, bin_offset)
    if bin_type != 0x004E4942:
        raise ValueError(f"{path}: second chunk is not BIN")
    return gltf, data[bin_offset + 8:bin_offset + 8 + bin_len]


def _accessor(gltf: dict, blob: bytes, index: int) -> np.ndarray:
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    if view.get("byteStride"):
        raise ValueError("interleaved buffer views are not supported")
    dtype = {5126: np.float32, 5123: np.uint16, 5125: np.uint32}[acc["componentType"]]
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[acc["type"]]
    offset = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    arr = np.frombuffer(blob, dtype=dtype, count=acc["count"] * width, offset=offset)
    return arr.reshape(acc["count"], width).copy() if width > 1 else arr.copy()


def load_source(path: Path) -> SourceMesh:
    gltf, blob = read_glb(path)
    mesh_nodes = [n for n in gltf["nodes"] if "mesh" in n]
    if len(mesh_nodes) != 1 or len(gltf["meshes"]) != 1:
        raise ValueError(f"{path}: expected exactly one mesh node")
    node = mesh_nodes[0]
    if "rotation" in node or "scale" in node or "matrix" in node:
        raise ValueError(f"{path}: only a translated mesh node is supported")
    mesh = gltf["meshes"][node["mesh"]]
    if len(mesh["primitives"]) != 1:
        raise ValueError(f"{path}: expected one primitive")
    prim = mesh["primitives"][0]
    attrs = prim["attributes"]
    if "JOINTS_0" in attrs or gltf.get("skins"):
        raise ValueError(f"{path}: source is already skinned")
    positions = _accessor(gltf, blob, attrs["POSITION"]).astype(np.float32)
    # A skinned mesh node must not carry a transform (glTF ignores it), so the
    # source node translation is baked into the vertices instead.
    positions += np.asarray(node.get("translation", [0, 0, 0]), dtype=np.float32)
    return SourceMesh(
        node_name=node["name"],
        mesh_name=mesh["name"],
        material=gltf["materials"][prim["material"]],
        positions=positions,
        normals=_accessor(gltf, blob, attrs["NORMAL"]).astype(np.float32),
        uvs=_accessor(gltf, blob, attrs["TEXCOORD_0"]).astype(np.float32),
        indices=_accessor(gltf, blob, prim["indices"]).astype(np.uint16),
        asset=gltf.get("asset", {}),
    )


# --------------------------------------------------------------------------- #
# Skeleton fitting
# --------------------------------------------------------------------------- #

def adjacency(n: int, indices: np.ndarray) -> list[set[int]]:
    adj: list[set[int]] = [set() for _ in range(n)]
    for a, b, c in indices.reshape(-1, 3):
        adj[a] |= {b, c}
        adj[b] |= {a, c}
        adj[c] |= {a, b}
    return adj


def flood(seeds: np.ndarray, allowed: np.ndarray, adj: list[set[int]]) -> np.ndarray:
    region = np.zeros(len(allowed), dtype=bool)
    stack = [int(i) for i in np.where(seeds & allowed)[0]]
    region[stack] = True
    while stack:
        i = stack.pop()
        for j in adj[i]:
            if allowed[j] and not region[j]:
                region[j] = True
                stack.append(j)
    return region


def slice_centroid(pos: np.ndarray, mask: np.ndarray, y: float, half: float) -> np.ndarray:
    """Mid-range x/z of the vertices of ``mask`` within ``half`` of height ``y``."""
    local = mask & (np.abs(pos[:, 1] - y) <= half)
    if local.sum() < 3:
        raise ValueError(f"no vertices around y={y:.3f}")
    lo, hi = pos[local].min(axis=0), pos[local].max(axis=0)
    return np.array([(lo[0] + hi[0]) / 2, y, (lo[2] + hi[2]) / 2])


def ring_centroid(pos: np.ndarray, mask: np.ndarray, lo: float, hi: float, half: float = 0.02) -> np.ndarray:
    """Centroid of the densest horizontal vertex ring in [lo, hi] within ``mask``."""
    ys = pos[mask, 1]
    best_y, best_count = None, -1
    for y in np.arange(lo, hi + 1e-9, 0.0025):
        count = int(np.sum(np.abs(ys - y) <= half))
        if count > best_count:
            best_y, best_count = y, count
    ring = mask & (np.abs(pos[:, 1] - best_y) <= half)
    if ring.sum() < 3:
        raise ValueError(f"no vertex ring in [{lo}, {hi}]")
    return pos[ring].mean(axis=0)


@dataclass
class Fit:
    heads: dict[str, np.ndarray]   # bone name -> head position (rest, world)
    tails: dict[str, np.ndarray]   # bone name -> tail position (for weighting segments)
    region: dict[str, np.ndarray]  # region name -> bool mask over vertices
    seam: dict[str, np.ndarray]    # side -> torso vertices on the arm/torso seam
    adj: list[set[int]]


def fit_skeleton(mesh: SourceMesh) -> Fit:
    pos = mesh.positions
    x, y = pos[:, 0], pos[:, 1]
    adj = adjacency(len(pos), mesh.indices)
    region: dict[str, np.ndarray] = {}
    seam: dict[str, np.ndarray] = {}
    heads: dict[str, np.ndarray] = {}
    tails: dict[str, np.ndarray] = {}

    for side, sign in (("L", 1.0), ("R", -1.0)):
        sx = sign * x
        # Arms: below y ~1.12 the arm shares no edge with the torso, so flood
        # from the hands; above it, the outer column (|x| >= 0.15) is arm.
        hand_seed = (y > 0.60) & (y < 0.80) & (sx > 0.15)
        lower_arm = flood(hand_seed, (y > 0.60) & (y < ARM_FLOOD_TOP) & (sx > 0.13), adj)
        upper_arm = (y >= ARM_FLOOD_TOP) & (y < 1.40) & (sx >= 0.15)
        region[f"arm.{side}"] = lower_arm | upper_arm
        # Legs: flood from the soles, below the crotch, on this side only.
        foot_seed = (y < 0.06) & (sx > 0.02)
        region[f"leg.{side}"] = flood(foot_seed, (y < 0.80) & (sx > 0.005), adj)
    for side, sign in (("L", 1.0), ("R", -1.0)):
        other = "R" if side == "L" else "L"
        if np.any(region[f"arm.{side}"] & (region[f"arm.{other}"] | region["leg.L"] | region["leg.R"])):
            raise ValueError("limb regions overlap")
    limbs = region["arm.L"] | region["arm.R"] | region["leg.L"] | region["leg.R"]
    region["head"] = (y > 1.43) & ~limbs
    region["torso"] = ~limbs & ~region["head"]
    for side, sign in (("L", 1.0), ("R", -1.0)):
        seam[side] = region["torso"] & (sign * x >= 0.125) & (y > 1.10) & (y < 1.38)

    torso = region["torso"]
    for side, sign in (("L", 1.0), ("R", -1.0)):
        arm = region[f"arm.{side}"]
        leg = region[f"leg.{side}"]
        arm_top = pos[arm, 1].max()
        hand_bottom = pos[arm, 1].min()
        shoulder = pos[arm & (y > arm_top - 0.10)].mean(axis=0)
        shoulder[1] = arm_top - 0.06
        # The arm tube has too few rings for a density search (one side has
        # two vertices near the elbow), so the wrist sits at the top of the
        # hand blob and the elbow on the shoulder->wrist line at the usual
        # 54 %. check_joints_inside() verifies it stays in the tube.
        wrist = slice_centroid(pos, arm, hand_bottom + 0.155, 0.03)
        elbow = shoulder + 0.54 * (wrist - shoulder)
        hand_tip = slice_centroid(pos, arm, hand_bottom + 0.02, 0.03)
        knee = ring_centroid(pos, leg, 0.40, 0.60)
        ankle = ring_centroid(pos, leg, 0.08, 0.16, half=0.015)
        crotch_y = float(pos[torso & (np.abs(x) < 0.03), 1].min())
        # The leg tubes are sparse and their inner faces belong to the torso
        # region near the crotch, so the hip uses every non-arm vertex on
        # this side of the thigh band.
        hip = slice_centroid(pos, ~region["arm.L"] & ~region["arm.R"] & (sign * x > 0.0), 0.55, 0.25)
        hip[1] = crotch_y + 0.05
        foot = leg & (y < 0.06)
        toe = np.array([ankle[0], 0.03, pos[foot, 2].max() - 0.025])
        heads[f"upper_arm.{side}"], tails[f"upper_arm.{side}"] = shoulder, elbow
        heads[f"forearm.{side}"], tails[f"forearm.{side}"] = elbow, wrist
        heads[f"hand.{side}"], tails[f"hand.{side}"] = wrist, hand_tip
        heads[f"thigh.{side}"], tails[f"thigh.{side}"] = hip, knee
        heads[f"shin.{side}"], tails[f"shin.{side}"] = knee, ankle
        heads[f"foot.{side}"], tails[f"foot.{side}"] = ankle, toe

    hip_y = float(np.mean([heads["thigh.L"][1], heads["thigh.R"][1]]))
    def centre_z(lo: float, hi: float) -> float:
        zs = pos[torso & (y > lo) & (y < hi), 2]
        return float((zs.min() + zs.max()) / 2)

    waist = ring_centroid(pos, torso, 0.98, 1.10)
    neck_base_y = float(pos[torso & (np.abs(x) > 0.08) & (y < 1.45), 1].max())
    head_base_y = float(pos[region["head"] & (np.abs(x) > 0.06), 1].min())
    head_top_y = float(y.max())
    chest_y = waist[1] + 0.45 * (neck_base_y - waist[1])
    heads["root"] = np.array([0.0, 0.0, 0.0])
    heads["pelvis"] = np.array([0.0, hip_y, centre_z(hip_y - 0.04, hip_y + 0.04)])
    heads["spine"] = np.array([0.0, waist[1], centre_z(waist[1] - 0.03, waist[1] + 0.03)])
    heads["chest"] = np.array([0.0, chest_y, centre_z(chest_y - 0.03, chest_y + 0.03)])
    neck_z = centre_z(neck_base_y - 0.02, head_base_y)
    heads["neck"] = np.array([0.0, neck_base_y - 0.01, neck_z])
    heads["head"] = np.array([0.0, head_base_y, neck_z])
    tails["root"] = heads["pelvis"]
    tails["pelvis"] = heads["spine"]
    tails["spine"] = heads["chest"]
    tails["chest"] = heads["neck"]
    tails["neck"] = heads["head"]
    tails["head"] = np.array([0.0, head_top_y - 0.01, neck_z])
    for side, sign in (("L", 1.0), ("R", -1.0)):
        heads[f"clavicle.{side}"] = np.array([sign * 0.035, neck_base_y - 0.03, heads["chest"][2]])
        tails[f"clavicle.{side}"] = heads[f"upper_arm.{side}"]
    return Fit(heads=heads, tails=tails, region=region, seam=seam, adj=adj)


def inside_mesh(mesh: SourceMesh, point: np.ndarray) -> bool:
    """Ray-parity test against the closed source shell (majority of 3 rays)."""
    tris = mesh.positions[mesh.indices.reshape(-1, 3)].astype(np.float64)
    v0, e1, e2 = tris[:, 0], tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]
    votes = 0
    for direction in ((1.0, 0.013, 0.007), (-0.011, 0.004, 1.0), (0.009, -1.0, 0.017)):
        d = np.asarray(direction) / np.linalg.norm(direction)
        h = np.cross(d, e2)
        a = np.einsum("ij,ij->i", e1, h)
        ok = np.abs(a) > 1e-12
        f = np.where(ok, 1.0 / np.where(ok, a, 1.0), 0.0)
        s = point - v0
        u = f * np.einsum("ij,ij->i", s, h)
        q = np.cross(s, e1)
        v = f * (q @ d)
        t = f * np.einsum("ij,ij->i", e2, q)
        hits = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-9)
        votes += int(hits.sum()) % 2
    return votes >= 2


def check_joints_inside(mesh: SourceMesh, fit: Fit) -> list[str]:
    """Every bone head and tail (except the root head at the floor) must lie inside the shell."""
    return [
        f"{name} {end}: {point.round(3).tolist()} is outside the mesh"
        for end, points in (("head", fit.heads), ("tail", fit.tails))
        for name, point in points.items()
        if not (name == "root" and end == "head") and not inside_mesh(mesh, point)
    ]


# --------------------------------------------------------------------------- #
# Knee edge loops
# --------------------------------------------------------------------------- #

# The source leg tubes are decimated: many triangles run from above the knee
# (or the crotch) straight to the ankle, so no weighting can bend them and a
# seated leg reads as a wedge. Cutting the legs with horizontal planes around
# the knee adds vertices *on* the original triangles: the rest shape is
# unchanged, normals and uvs are interpolated along the cut edges.
KNEE_CUTS = (-0.06, -0.03, 0.0, 0.03, 0.06)  # metres relative to the fitted knee height


def _cut_plane(mesh: SourceMesh, fit: Fit, plane_y: float, limb: str = "leg") -> SourceMesh:
    """Cut the ``limb`` ("leg" or "arm") triangles that straddle ``plane_y``.

    Legs cut any triangle touching a leg vertex (the original knee behaviour;
    no torso triangle reaches the knee). The inner arm is welded to the torso
    down to elbow height, so arms only split arm-to-arm edges: a mixed
    triangle with one such edge is split in two, and every split edge is split
    on both of its triangles, so the cut leaves no T-junction.
    """
    pos, nrm, uv = list(mesh.positions), list(mesh.normals), list(mesh.uvs)
    region = {k: list(v) for k, v in fit.region.items()}
    seam = {k: list(v) for k, v in fit.seam.items()}
    members = fit.region[f"{limb}.L"] | fit.region[f"{limb}.R"]
    split: dict[tuple[int, int], int] = {}

    def side(i: int) -> int:
        d = pos[i][1] - plane_y
        return 0 if abs(d) < 1e-6 else (1 if d > 0 else -1)

    def cut(a: int, b: int) -> int:
        key = (min(a, b), max(a, b))
        if key not in split:
            t = (plane_y - pos[a][1]) / (pos[b][1] - pos[a][1])
            pos.append(pos[a] + t * (pos[b] - pos[a]))
            n = nrm[a] + t * (nrm[b] - nrm[a])
            nrm.append((n / np.linalg.norm(n)).astype(np.float32))
            uv.append(uv[a] + t * (uv[b] - uv[a]))
            # The new vertex belongs to the limb of whichever end is a limb vertex.
            limb_end = a if members[a] else b
            for k in region:
                region[k].append(region[k][limb_end] if k.startswith(f"{limb}.") else False)
            for k in seam:
                seam[k].append(False)
            split[key] = len(pos) - 1
        return split[key]

    tris = []
    for tri in mesh.indices.reshape(-1, 3):
        tri = [int(v) for v in tri]
        sides = [side(v) for v in tri]
        if not (1 in sides and -1 in sides) or not any(members[v] for v in tri):
            tris.append(tri)
            continue
        # Rotate so the lone vertex (strictly on one side) is first; winding kept.
        for r in range(3):
            a, b, c = tri[r], tri[(r + 1) % 3], tri[(r + 2) % 3]
            sa, sb, sc = sides[r], sides[(r + 1) % 3], sides[(r + 2) % 3]
            if sa != 0 and sb != sa and sc != sa:
                break
        cut_ab = sb != 0 and (limb == "leg" or bool(members[a] and members[b]))
        cut_ac = sc != 0 and (limb == "leg" or bool(members[a] and members[c]))
        if cut_ab and cut_ac:
            mab, mac = cut(a, b), cut(a, c)
            tris += [[a, mab, mac], [mab, b, c], [mab, c, mac]]
        elif cut_ab:  # one cut edge (plane through c, or a-c not an arm edge): two triangles
            m = cut(a, b)
            tris += [[a, m, c], [m, b, c]]
        elif cut_ac:
            m = cut(a, c)
            tris += [[a, b, m], [m, b, c]]
        else:
            tris.append(tri)
    out = SourceMesh(mesh.node_name, mesh.mesh_name, mesh.material,
                     np.array(pos, dtype=np.float32), np.array(nrm, dtype=np.float32),
                     np.array(uv, dtype=np.float32), np.array(tris, dtype=np.uint16).reshape(-1), mesh.asset)
    fit.region = {k: np.array(v, dtype=bool) for k, v in region.items()}
    fit.seam = {k: np.array(v, dtype=bool) for k, v in seam.items()}
    return out


def add_knee_loops(mesh: SourceMesh, fit: Fit) -> SourceMesh:
    """Return a copy of ``mesh`` cut at KNEE_CUTS; ``fit`` regions are extended in place."""
    knee_y = float(np.mean([fit.heads["shin.L"][1], fit.heads["shin.R"][1]]))
    for offset in KNEE_CUTS:
        mesh = _cut_plane(mesh, fit, knee_y + offset)
    fit.adj = adjacency(len(mesh.positions), mesh.indices)
    return mesh


# The forearm tubes carry four or five vertices between wrist and elbow, so a
# phone-holding or desk-resting elbow (100+ degrees) folds into a wedge. Same
# fix as the knees: horizontal cuts around the fitted elbow, arm triangles only.
ELBOW_CUTS = (-0.09, -0.06, -0.03, 0.0, 0.03, 0.06)  # metres relative to the fitted elbow height


def add_elbow_loops(mesh: SourceMesh, fit: Fit) -> SourceMesh:
    """Return a copy of ``mesh`` cut at ELBOW_CUTS; ``fit`` regions are extended in place."""
    elbow_y = float(np.mean([fit.heads["forearm.L"][1], fit.heads["forearm.R"][1]]))
    for offset in ELBOW_CUTS:
        mesh = _cut_plane(mesh, fit, elbow_y + offset, limb="arm")
    fit.adj = adjacency(len(mesh.positions), mesh.indices)
    return mesh


# --------------------------------------------------------------------------- #
# Weights
# --------------------------------------------------------------------------- #

def _segment_distance(points: np.ndarray, a: np.ndarray, b: np.ndarray) -> np.ndarray:
    ab = b - a
    t = np.clip(((points - a) @ ab) / max(float(ab @ ab), 1e-12), 0.0, 1.0)
    return np.linalg.norm(points - (a + t[:, None] * ab), axis=1)


def _blend(point: np.ndarray, bones: list[str], fit: Fit, sigma: float) -> dict[str, float]:
    """Nearest-segment weights; neighbours only contribute within a few sigma (joints)."""
    d = np.array([_segment_distance(point[None], fit.heads[b], fit.tails[b])[0] for b in bones])
    w = np.exp(-(d - d.min()) / sigma)
    w[w < 0.05] = 0.0
    return {b: float(v) for b, v in zip(bones, w) if v > 0.0}


SEAM_ARM_SHARE = 0.3
WELD_ARM_SHARE = 0.6
SEAM_RAMP = 0.4  # extra share at the inner-arm edge of the seam (|x| = 0.15)


SEAM_RAMP_TOP = 1.28  # the shoulder cap above this keeps the flat share


def seam_share(ax: float, y: float, welded: bool) -> float:
    ramp = SEAM_RAMP * float(np.clip((ax - 0.125) / 0.025, 0.0, 1.0)) if y < SEAM_RAMP_TOP else 0.0
    return max(SEAM_ARM_SHARE + ramp, WELD_ARM_SHARE if welded else 0.0)


def compute_weights(mesh: SourceMesh, fit: Fit) -> tuple[np.ndarray, np.ndarray]:
    pos = mesh.positions.astype(np.float64)
    n = len(pos)
    joints = np.zeros((n, 4), dtype=np.uint8)
    weights = np.zeros((n, 4), dtype=np.float32)
    head_y = fit.heads["head"][1]
    neck_y = fit.heads["neck"][1]
    pelvis_y = fit.heads["pelvis"][1]
    arms = fit.region["arm.L"] | fit.region["arm.R"]
    welded = [bool(fit.seam["L"][i] or fit.seam["R"][i]) and any(arms[j] and pos[j, 1] < ARM_FLOOD_TOP for j in fit.adj[i])
              for i in range(n)]
    for i, p in enumerate(pos):
        x, y = p[0], p[1]
        side = "L" if x > 0 else "R"
        if fit.region["head"][i]:
            w = {"head": 1.0} if y >= head_y else _blend(p, ["neck", "head"], fit, 0.012)
        elif fit.region["arm.L"][i] or fit.region["arm.R"][i]:
            side = "L" if fit.region["arm.L"][i] else "R"
            if y < fit.heads[f"hand.{side}"][1] - 0.01:
                w = {f"hand.{side}": 1.0}
            else:
                chain = [f"clavicle.{side}", f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"]
                w = _blend(p, chain, fit, 0.012)
        elif fit.region["leg.L"][i] or fit.region["leg.R"][i]:
            side = "L" if fit.region["leg.L"][i] else "R"
            if y < fit.heads[f"foot.{side}"][1] - 0.03:
                w = {f"foot.{side}": 1.0}
            else:
                w = _blend(p, [f"thigh.{side}", f"shin.{side}", f"foot.{side}"], fit, 0.012)
        else:  # torso
            if y > neck_y - 0.02 and abs(x) < 0.07:
                bones = ["chest", "neck", "head"]
            else:
                bones = ["pelvis", "spine", "chest"]
                if abs(x) > 0.06 and y > neck_y - 0.10:
                    bones.append(f"clavicle.{side}")
            w = _blend(p, bones, fit, 0.02)
            # Hip and buttock flesh below the hip joint follows the thigh on a
            # height ramp (segment distance is ill-conditioned around the
            # hip). The midline stays on the pelvis so no vertex mixes legs.
            ramp = float(np.clip((pelvis_y + 0.02 - y) / 0.10, 0.0, 1.0)) * 0.8
            if abs(x) > 0.02 and ramp > 0.0:
                total = sum(w.values())
                w = {b: (1 - ramp) * v / total for b, v in w.items()}
                w[f"thigh.{side}"] = ramp
            if fit.seam["L"][i] or fit.seam["R"][i]:
                # Torso vertices shared with the inner upper arm get a bounded
                # arm share so the seam stretches instead of tearing. Seam
                # vertices welded to the arm below the upper-arm column are the
                # inner upper arm itself: they follow the arm almost fully, or a
                # raised elbow drags a web from the ribs.
                share = seam_share(abs(x), y, welded[i])
                w = {b: (1 - share) * v / sum(w.values()) for b, v in w.items()}
                w[f"upper_arm.{side}"] = w.get(f"upper_arm.{side}", 0.0) + share
        top = sorted(w.items(), key=lambda kv: -kv[1])[:4]
        total = sum(v for _, v in top)
        for k, (bone, v) in enumerate(top):
            joints[i, k] = BONE_INDEX[bone]
            weights[i, k] = v / total
    # Re-normalise in float32 so the stored sums are exact to rounding.
    weights /= weights.sum(axis=1, keepdims=True)
    return joints, weights


def check_weights(joints: np.ndarray, weights: np.ndarray) -> list[str]:
    problems = []
    sums = weights.sum(axis=1)
    if np.any(np.abs(sums - 1.0) > 1e-5):
        problems.append(f"weight sums off by up to {np.abs(sums - 1).max():.2e}")
    if np.any(weights.max(axis=1) <= 0.0):
        problems.append("vertex with zero total weight")
    for i in range(len(joints)):
        sides = {LIMB_SIDE.get(BONES[j]) for j, w in zip(joints[i], weights[i]) if w > 0}
        if {"L", "R"} <= sides:
            problems.append(f"vertex {i} mixes left and right limb bones")
    return problems


# --------------------------------------------------------------------------- #
# Clips
# --------------------------------------------------------------------------- #

def quat(axis: str, degrees: float) -> np.ndarray:
    """glTF [x, y, z, w] rotation about a world axis (rest rotations are identity)."""
    half = math.radians(degrees) / 2
    q = np.zeros(4)
    q["xyz".index(axis)] = math.sin(half)
    q[3] = math.cos(half)
    return q


def qmul(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return np.array([
        aw * bx + ax * bw + ay * bz - az * by,
        aw * by - ax * bz + ay * bw + az * bx,
        aw * bz + ax * by - ay * bx + az * bw,
        aw * bw - ax * bx - ay * by - az * bz,
    ])


def euler(pitch: float = 0.0, yaw: float = 0.0, roll: float = 0.0) -> np.ndarray:
    """Yaw (Y) * pitch (X) * roll (Z), degrees.

    Sign guide (+Z forward): +pitch tips a bone's upper end forward, so it
    swings a hanging limb backward. Thigh forward and elbow flex are negative
    pitch; knee flex is positive pitch.
    """
    return qmul(quat("y", yaw), qmul(quat("x", pitch), quat("z", roll)))


def qmat(q: np.ndarray) -> np.ndarray:
    x, y, z, w = q
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
    ])


@dataclass
class Clip:
    name: str
    times: np.ndarray                 # (F,)
    rotations: dict[str, np.ndarray]  # bone -> (F, 4) xyzw
    pelvis_offset: np.ndarray         # (F, 3) delta from rest local translation
    loop: bool


def rest_offsets(fit: Fit) -> dict[str, np.ndarray]:
    return {b: fit.heads[b] - (fit.heads[PARENT[b]] if PARENT[b] else 0.0) for b in BONES}


def pose_matrices(fit: Fit, rotations: dict[str, np.ndarray], pelvis_offset: np.ndarray) -> np.ndarray:
    """Skinning matrices (20, 4, 4) = joint world * inverse bind, for one frame."""
    offsets = rest_offsets(fit)
    world: dict[str, np.ndarray] = {}
    skin = np.zeros((len(BONES), 4, 4))
    for k, b in enumerate(BONES):
        local = np.eye(4)
        local[:3, :3] = qmat(rotations.get(b, np.array([0.0, 0.0, 0.0, 1.0])))
        local[:3, 3] = offsets[b] + (pelvis_offset if b == "pelvis" else 0.0)
        world[b] = world[PARENT[b]] @ local if PARENT[b] else local
        inv_bind = np.eye(4)
        inv_bind[:3, 3] = -fit.heads[b]
        skin[k] = world[b] @ inv_bind
    return skin


def skin_vertices(pos: np.ndarray, joints: np.ndarray, weights: np.ndarray, skin: np.ndarray) -> np.ndarray:
    homo = np.hstack([pos, np.ones((len(pos), 1))])
    out = np.zeros((len(pos), 3))
    for k in range(4):
        m = skin[joints[:, k]]  # (n, 4, 4)
        out += weights[:, k:k + 1] * np.einsum("nij,nj->ni", m, homo)[:, :3]
    return out


def _frames(duration: float) -> np.ndarray:
    return np.arange(round(duration * FPS) + 1) / FPS


def _pack(name: str, times: np.ndarray, poses: list[dict[str, np.ndarray]],
          pelvis: list[np.ndarray], loop: bool) -> Clip:
    rotations = {}
    identity = np.array([0.0, 0.0, 0.0, 1.0])
    for b in BONES:
        track = np.array([p.get(b, identity) for p in poses])
        track /= np.linalg.norm(track, axis=1, keepdims=True)
        for f in range(1, len(track)):  # keep the hemisphere continuous for slerp
            if track[f] @ track[f - 1] < 0:
                track[f] = -track[f]
        rotations[b] = track
    return Clip(name, times, rotations, np.array(pelvis), loop)


def clip_reposo() -> Clip:
    times = _frames(1.5)
    poses, pelvis = [], []
    for t in times:
        breath = 0.5 - 0.5 * math.cos(2 * math.pi * t / 1.5)  # 0 -> 1 -> 0
        sway = math.sin(2 * math.pi * t / 1.5)
        poses.append({
            "spine": euler(pitch=-0.6 * breath),
            "chest": euler(pitch=-1.2 * breath),
            "head": euler(pitch=1.8 * breath, yaw=1.0 * sway),
            "clavicle.L": euler(roll=1.5 * breath),
            "clavicle.R": euler(roll=-1.5 * breath),
            # Counter the clavicle lift so the hands stay beside the thighs.
            "upper_arm.L": euler(roll=-1.5 * breath),
            "upper_arm.R": euler(roll=1.5 * breath),
            "forearm.L": euler(pitch=-3.0),
            "forearm.R": euler(pitch=-3.0),
        })
        pelvis.append(np.zeros(3))
    return _pack("Reposo", times, poses, pelvis, loop=True)


def clip_caminar(fit: Fit, mesh: SourceMesh, joints: np.ndarray, weights: np.ndarray) -> Clip:
    """In-place walk: t=0 left foot forward contact, t=0.5 right foot forward."""
    times = _frames(1.0)
    thigh_amp, arm_amp = 16.0, 10.0
    poses, pelvis = [], []
    for t in times:
        phi = 2 * math.pi * t
        swing_l = max(0.0, -math.sin(phi))  # left leg travels forward when sin < 0
        swing_r = max(0.0, math.sin(phi))
        thigh_l = -thigh_amp * math.cos(phi)
        thigh_r = thigh_amp * math.cos(phi)
        knee_l = 4.0 + 30.0 * swing_l ** 1.3
        knee_r = 4.0 + 30.0 * swing_r ** 1.3
        pose = {
            "pelvis": euler(yaw=-5.0 * math.cos(phi), roll=2.0 * math.sin(phi)),
            "spine": euler(yaw=3.0 * math.cos(phi), roll=-1.5 * math.sin(phi)),
            "chest": euler(yaw=2.5 * math.cos(phi), roll=-0.5 * math.sin(phi)),
            "thigh.L": euler(pitch=thigh_l),
            "shin.L": euler(pitch=knee_l),
            "foot.L": euler(pitch=-(thigh_l + knee_l)),  # keep the sole level
            "thigh.R": euler(pitch=thigh_r),
            "shin.R": euler(pitch=knee_r),
            "foot.R": euler(pitch=-(thigh_r + knee_r)),
            "upper_arm.L": euler(pitch=arm_amp * math.cos(phi)),
            "upper_arm.R": euler(pitch=-arm_amp * math.cos(phi)),
            "forearm.L": euler(pitch=-8.0 - 6.0 * max(0.0, -math.cos(phi))),
            "forearm.R": euler(pitch=-8.0 - 6.0 * max(0.0, math.cos(phi))),
        }
        offset = np.array([0.012 * math.sin(phi), 0.0, 0.0])
        poses.append(pose)
        pelvis.append(offset)
    # Vertical bob: drop the pelvis so the lowest foot vertex stays on the floor.
    feet = fit.region["leg.L"] | fit.region["leg.R"]
    rest_floor = mesh.positions[feet, 1].min()
    for f in range(len(times)):
        skinned = skin_vertices(mesh.positions[feet], joints[feet], weights[feet],
                                pose_matrices(fit, poses[f], pelvis[f]))
        pelvis[f][1] = rest_floor - skinned[:, 1].min()
    pelvis[-1] = pelvis[0].copy()
    return _pack("Caminar", times, poses, pelvis, loop=True)


SIT_THIGH_PITCH = -85.0


def _sit_pelvis(fit: Fit, alpha: float) -> np.ndarray:
    """Pelvis offset that keeps the knees (and so the ankles) still for thigh pitch ``alpha``."""
    thigh_vec = np.mean([fit.heads[f"shin.{s}"] - fit.heads[f"thigh.{s}"] for s in "LR"], axis=0)
    return thigh_vec - qmat(euler(pitch=alpha)) @ thigh_vec


def clip_sentarse(fit: Fit) -> Clip:
    """Stand to sit in 0.75 s, then hold. Feet stay planted under the knees."""
    times = _frames(1.5)
    poses, pelvis = [], []
    for t in times:
        u = min(t / 0.75, 1.0)
        s = u * u * (3 - 2 * u)  # smoothstep
        alpha = SIT_THIGH_PITCH * s
        pose = {
            "thigh.L": euler(pitch=alpha), "thigh.R": euler(pitch=alpha),
            # Shin pitch cancels the thigh so the shin keeps its rest direction:
            # the ankle stays where it was once the pelvis takes up the slack.
            "shin.L": euler(pitch=-alpha), "shin.R": euler(pitch=-alpha),
            "spine": euler(pitch=14.0 * math.sin(math.pi * s)),
            "upper_arm.L": euler(pitch=-22.0 * s, roll=-6.0 * s),
            "upper_arm.R": euler(pitch=-22.0 * s, roll=6.0 * s),
            "forearm.L": euler(pitch=-50.0 * s),
            "forearm.R": euler(pitch=-50.0 * s),
        }
        poses.append(pose)
        pelvis.append(_sit_pelvis(fit, alpha))
    return _pack("Sentarse", times, poses, pelvis, loop=False)


def clip_reset() -> Clip:
    """One key, every bone at rest: Godot's RESET track source when clips change."""
    return _pack("RESET", np.zeros(1), [{}], [np.zeros(3)], loop=False)


# --------------------------------------------------------------------------- #
# Posing helpers (world targets -> local rotations)
# --------------------------------------------------------------------------- #

def mat_quat(m: np.ndarray) -> np.ndarray:
    """3x3 rotation matrix -> glTF [x, y, z, w]."""
    w = math.sqrt(max(0.0, 1.0 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = math.copysign(math.sqrt(max(0.0, 1.0 + m[0, 0] - m[1, 1] - m[2, 2])) / 2, m[2, 1] - m[1, 2])
    y = math.copysign(math.sqrt(max(0.0, 1.0 - m[0, 0] + m[1, 1] - m[2, 2])) / 2, m[0, 2] - m[2, 0])
    z = math.copysign(math.sqrt(max(0.0, 1.0 - m[0, 0] - m[1, 1] + m[2, 2])) / 2, m[1, 0] - m[0, 1])
    q = np.array([x, y, z, w])
    return q / np.linalg.norm(q)


def pose_world(fit: Fit, rotations: dict[str, np.ndarray], pelvis_offset: np.ndarray
               ) -> tuple[dict[str, np.ndarray], dict[str, np.ndarray]]:
    """Posed joint head positions and world rotations (rest rotations are identity)."""
    skin = pose_matrices(fit, rotations, pelvis_offset)
    positions = {b: (skin[k] @ np.append(fit.heads[b], 1.0))[:3] for k, b in enumerate(BONES)}
    return positions, {b: skin[k][:3, :3] for k, b in enumerate(BONES)}


def _unit(v: np.ndarray) -> np.ndarray:
    return v / np.linalg.norm(v)


def _angle(a: np.ndarray, b: np.ndarray) -> float:
    return math.acos(float(np.clip(_unit(a) @ _unit(b), -1.0, 1.0)))


def _frame(a: np.ndarray, c: np.ndarray) -> np.ndarray:
    a = _unit(a)
    n = _unit(np.cross(a, c))
    return np.column_stack([a, n, np.cross(a, n)])


def elbow_for(fit: Fit, side: str, shoulder: np.ndarray, wrist: np.ndarray, pole: np.ndarray) -> np.ndarray:
    """Two-bone IK: the elbow position bent toward ``pole`` (a world direction)."""
    lu = float(np.linalg.norm(fit.heads[f"forearm.{side}"] - fit.heads[f"upper_arm.{side}"]))
    lf = float(np.linalg.norm(fit.heads[f"hand.{side}"] - fit.heads[f"forearm.{side}"]))
    reach = min(float(np.linalg.norm(wrist - shoulder)), lu + lf - 1e-4)
    axis = _unit(wrist - shoulder)
    along = (lu * lu - lf * lf + reach * reach) / (2 * reach)
    bend = _unit(pole - (pole @ axis) * axis)
    return shoulder + along * axis + math.sqrt(max(lu * lu - along * along, 0.0)) * bend


def aim_arm(fit: Fit, pose: dict[str, np.ndarray], pelvis_offset: np.ndarray, side: str,
            elbow: np.ndarray, wrist: np.ndarray) -> None:
    """Point upper_arm at ``elbow`` and forearm at ``wrist`` (world), in place.

    The forearm stays a pure hinge, a negative local pitch, so the elbow can
    only flex forward; the shoulder takes the swing and the twist that puts
    the hinge plane through the wrist target.
    """
    shoulder_rest, elbow_rest, wrist_rest = (fit.heads[f"{b}.{side}"] for b in ("upper_arm", "forearm", "hand"))
    a0, b0 = _unit(elbow_rest - shoulder_rest), _unit(wrist_rest - elbow_rest)
    positions, world = pose_world(fit, pose, pelvis_offset)
    shoulder = positions[f"upper_arm.{side}"]
    u = _unit(elbow - shoulder)
    d = _unit(wrist - (shoulder + np.linalg.norm(elbow_rest - shoulder_rest) * u))
    target = _angle(u, d)
    lo, hi = 0.0, 170.0
    for _ in range(60):  # the bend angle grows monotonically with the hinge angle
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if _angle(a0, qmat(euler(pitch=-mid)) @ b0) < target else (lo, mid)
    flex = (lo + hi) / 2
    swing = _frame(u, d) @ _frame(a0, qmat(euler(pitch=-flex)) @ b0).T
    pose[f"upper_arm.{side}"] = mat_quat(world[f"clavicle.{side}"].T @ swing)
    pose[f"forearm.{side}"] = euler(pitch=-flex)


# --------------------------------------------------------------------------- #
# Phone clips (looping holds with a thumb-scroll wrist flick and a small nod)
# --------------------------------------------------------------------------- #

PHONE_LOOP = 2.0       # s, both phone clips
SCROLL_PERIOD = 1.0    # s, one flick and back: t=0 and t=0.5 are the two extremes
SCROLL_DEG = 6.0       # hand.R wrist flex, +/- around the hold
NOD_DEG = 1.5          # head nod amplitude (lifts, never presses), once per loop
# Desk slump (pitch in degrees, +pitch leans forward). The head is turned
# toward the phone in the head's own frame (-yaw faces character right).
# Less fold than a face-plant: the cheek still meets the forearm, but the
# face aims forward and down at the phone instead of into the tabletop.
SLUMP_PITCH = {"spine": 10.0, "chest": 20.0, "neck": 50.0, "head": 32.0}
# The female shoulder opens past the stretch limit below this. Male can sit
# further back; both are less face-down than the original 50°.
SLUMP_HEAD_PITCH = {"male": 32.0, "female": 48.0}
SLUMP_HEAD_TURN = -35.0
HEAD_ON_FOREARM = 0.9  # contact point, as a fraction of forearm.L from the elbow
DESK_THICKNESS = 0.03
# hand.R wrist under the desk: x, metres below the desk top, metres past the near edge.
DESK_PHONE_WRIST = (-0.06, 0.11, 0.06)
# Pose stays as authored. The body shifts back and the desk shifts forward so
# the chest is not inside the slab. Split evenly; forearms still reach the top.
SIT_BACK = 0.12
DESK_FORWARD = 0.10
# Standing: head bow (degrees) and the hand.R wrist in front of the lower chest.
STAND_PITCH = {"chest": 4.0, "neck": 15.0, "head": 25.0}
STAND_PHONE_WRIST = (-0.09, -0.12, 0.22)  # x, metres from the chest joint height, z


@dataclass
class Desk:
    """Viewer prop derived from the posed forearm: a slab whose top touches forearm.L."""
    top: float
    front_z: float
    thickness: float = DESK_THICKNESS


def _skinned(mesh: SourceMesh, fit: Fit, joints: np.ndarray, weights: np.ndarray,
             pose: dict[str, np.ndarray], pelvis_offset: np.ndarray) -> np.ndarray:
    return skin_vertices(mesh.positions.astype(np.float64), joints, weights, pose_matrices(fit, pose, pelvis_offset))


def _dominant(joints: np.ndarray, weights: np.ndarray, bone: str) -> np.ndarray:
    return joints[np.arange(len(joints)), weights.argmax(axis=1)] == BONE_INDEX[bone]


def forearm_radius(mesh: SourceMesh, fit: Fit, joints: np.ndarray, weights: np.ndarray, side: str) -> float:
    """Typical forearm tube radius (90th percentile distance to the bone)."""
    tube = fit.region[f"arm.{side}"] & _dominant(joints, weights, f"forearm.{side}")
    d = _segment_distance(mesh.positions[tube].astype(np.float64), fit.heads[f"forearm.{side}"], fit.heads[f"hand.{side}"])
    return float(np.percentile(d, 90))


def _seated_legs() -> dict[str, np.ndarray]:
    return {"thigh.L": euler(pitch=SIT_THIGH_PITCH), "thigh.R": euler(pitch=SIT_THIGH_PITCH),
            "shin.L": euler(pitch=-SIT_THIGH_PITCH), "shin.R": euler(pitch=-SIT_THIGH_PITCH)}


def desk_slump(fit: Fit, mesh: SourceMesh, joints: np.ndarray, weights: np.ndarray,
               head_pitch: float | None = None) -> tuple[dict[str, np.ndarray], np.ndarray, Desk]:
    """Sentarse hold slumped over a desk: head on forearm.L, phone hand under the top.

    The torso and head pitches are authored; everything else is solved from
    the skinned mesh: forearm.L lies flat under the lowest head vertex, the
    elbow sits on the circle the upper arm can reach at that height, and the
    desk is sized from that forearm. The pose itself is not moved. Afterwards
    the body is shifted back and the desk forward (SIT_BACK, DESK_FORWARD).
    """
    pelvis = _sit_pelvis(fit, SIT_THIGH_PITCH)
    pose = _seated_legs()
    for bone in ("spine", "chest", "neck"):
        pose[bone] = euler(pitch=SLUMP_PITCH[bone])
    pose["head"] = qmul(euler(pitch=SLUMP_PITCH["head"] if head_pitch is None else head_pitch), euler(yaw=SLUMP_HEAD_TURN))
    out = _skinned(mesh, fit, joints, weights, pose, pelvis)
    head = fit.region["head"]
    contact = out[np.where(head)[0][np.argmin(out[head, 1])]]
    radius = forearm_radius(mesh, fit, joints, weights, "L")
    forearm_y = contact[1] - radius
    positions, _ = pose_world(fit, pose, pelvis)
    shoulder = positions["upper_arm.L"]
    lu = float(np.linalg.norm(fit.heads["forearm.L"] - fit.heads["upper_arm.L"]))
    lf = float(np.linalg.norm(fit.heads["hand.L"] - fit.heads["forearm.L"]))
    # Elbow (x, z): on the upper-arm reach circle at forearm height, and
    # HEAD_ON_FOREARM * lf from the contact. Of the two, the inner one keeps
    # the upper arm close to the chest (least armpit stretch).
    r1 = math.sqrt(lu * lu - (shoulder[1] - forearm_y) ** 2)
    r2 = HEAD_ON_FOREARM * lf
    c1, c2 = shoulder[[0, 2]], contact[[0, 2]]
    d = float(np.linalg.norm(c2 - c1))
    if not abs(r1 - r2) <= d <= r1 + r2:
        raise ValueError("desk slump: forearm.L cannot reach under the head")
    along = (r1 * r1 - r2 * r2 + d * d) / (2 * d)
    off = math.sqrt(max(r1 * r1 - along * along, 0.0))
    mid = c1 + along * (c2 - c1) / d
    perp = np.array([-(c2 - c1)[1], (c2 - c1)[0]]) / d
    elbow_xz = min((mid + off * perp, mid - off * perp), key=lambda c: c[0])
    elbow = np.array([elbow_xz[0], forearm_y, elbow_xz[1]])
    wrist = elbow + lf * _unit(np.array([contact[0] - elbow[0], 0.0, contact[2] - elbow[2]]))
    aim_arm(fit, pose, pelvis, "L", elbow, wrist)
    out = _skinned(mesh, fit, joints, weights, pose, pelvis)
    near_elbow = fit.region["arm.L"] & (np.abs(out[:, 1] - forearm_y) < 0.1)
    desk = Desk(top=float(out[near_elbow, 1].min()), front_z=float(elbow[2] - radius - 0.02))
    x, below, past = DESK_PHONE_WRIST
    wrist_r = np.array([x, desk.top - below, desk.front_z + past])
    shoulder_r = pose_world(fit, pose, pelvis)[0]["upper_arm.R"]
    aim_arm(fit, pose, pelvis, "R", elbow_for(fit, "R", shoulder_r, wrist_r, np.array([-1.0, -0.3, -0.6])), wrist_r)
    pelvis = pelvis + np.array([0.0, 0.0, -SIT_BACK])
    desk = Desk(top=desk.top, front_z=desk.front_z + DESK_FORWARD, thickness=desk.thickness)
    return pose, pelvis, desk


def _phone_loop(name: str, hold: dict[str, np.ndarray], pelvis: np.ndarray) -> Clip:
    times = _frames(PHONE_LOOP)
    poses = []
    for t in times:
        pose = dict(hold)
        scroll = SCROLL_DEG * math.cos(2 * math.pi * t / SCROLL_PERIOD)
        nod = -NOD_DEG * (0.5 - 0.5 * math.cos(2 * math.pi * t / PHONE_LOOP))
        pose["hand.R"] = qmul(hold.get("hand.R", euler()), euler(pitch=scroll))
        pose["head"] = qmul(hold.get("head", euler()), euler(pitch=nod))
        poses.append(pose)
    return _pack(name, times, poses, [pelvis.copy() for _ in times], loop=True)


def clip_celular_sentado(fit: Fit, mesh: SourceMesh, joints: np.ndarray, weights: np.ndarray,
                         head_pitch: float | None = None) -> tuple[Clip, Desk]:
    hold, pelvis, desk = desk_slump(fit, mesh, joints, weights, head_pitch)
    return _phone_loop("CelularSentado", hold, pelvis), desk


def clip_celular_parado(fit: Fit) -> Clip:
    """Standing rest, head bowed over a phone held in hand.R; hand.L hangs."""
    pelvis = np.zeros(3)
    hold = {bone: euler(pitch=deg) for bone, deg in STAND_PITCH.items()}
    hold["forearm.L"] = euler(pitch=-3.0)
    x, dy, z = STAND_PHONE_WRIST
    wrist = np.array([x, fit.heads["chest"][1] + dy, z])
    shoulder = pose_world(fit, hold, pelvis)[0]["upper_arm.R"]
    aim_arm(fit, hold, pelvis, "R", elbow_for(fit, "R", shoulder, wrist, np.array([-0.3, -1.0, -0.4])), wrist)
    return _phone_loop("CelularParado", hold, pelvis)


# --------------------------------------------------------------------------- #
# Pillado: caught on the phone. Flinch out of the CelularSentado slump, stash
# the phone on the lap, end seated with hand.L on a keyboard, hand.R on a mouse.
# --------------------------------------------------------------------------- #

PILLADO_LENGTH = 2.0
# Phase ends (s). The torso snaps up first; the arms follow.
PILLADO_HOLD = 0.25      # slump held still (CelularSentado frame 0)
PILLADO_STARTLE = 0.45   # head off the forearm, shoulders up
PILLADO_STASH = 0.85     # hand.R lays the phone on the lap; viewers drop the prop here
PILLADO_RELEASE = 0.95   # hand.R lifts off the phone
PILLADO_KEYBOARD = 1.25  # hand.L on the keyboard
PILLADO_MOUSE = 1.6      # hand.R on the mouse
PILLADO_SETTLE = 1.75    # torso settled; held to the end
# Torso pitch (deg, +forward), head (pitch, yaw) and clavicle shrug (deg) per phase.
PILLADO_STARTLED = {"spine": 0.0, "chest": -2.0, "neck": 4.0, "head": (-6.0, -12.0), "shrug": 10.0}
PILLADO_STASHING = {"spine": 3.0, "chest": 4.0, "neck": 10.0, "head": (6.0, -6.0), "shrug": 4.0}
PILLADO_AT_DESK = {"spine": 5.0, "chest": 8.0, "neck": 12.0, "head": (14.0, 0.0), "shrug": 0.0}
# Wrist targets on the desk: x, metres above the top, metres past the near edge.
KEYBOARD_WRIST = (0.10, 0.045, 0.06)
MOUSE_WRIST = (-0.22, 0.045, 0.05)
# Phone on the right thigh: x, and fraction of the thigh from hip to knee.
LAP_PHONE = (-0.09, 0.6)
# Where the viewers hold the phone (hand.R local): palm point, and the eye
# point in the head frame the screen faces. Must match the phone prop setup.
PHONE_PALM = np.array([0.0, -0.075, 0.0])
PHONE_EYES = np.array([0.0, 0.11, 0.09])
PHONE_STANDOFF = 0.043  # palm point to the phone centre, along the screen normal
PHONE_HALF_THICKNESS = 0.008


def _smoothstep(u: float) -> float:
    return u * u * (3 - 2 * u)


def _lerp(a: np.ndarray, b: np.ndarray, u: float) -> np.ndarray:
    return a + u * (b - a)


def _snap(u: float) -> float:
    """Ease-out: most of the move in the first frames (a flinch, not a blend)."""
    return 1 - (1 - u) ** 3


def _slerp(a: np.ndarray, b: np.ndarray, u: float) -> np.ndarray:
    if a @ b < 0:
        b = -b
    dot = float(np.clip(a @ b, -1.0, 1.0))
    if dot > 0.9995:
        q = a + u * (b - a)
    else:
        theta = math.acos(dot)
        q = (math.sin((1 - u) * theta) * a + math.sin(u * theta) * b) / math.sin(theta)
    return q / np.linalg.norm(q)


def _bezier(points: list[np.ndarray], u: float) -> np.ndarray:
    while len(points) > 1:
        points = [p + u * (q - p) for p, q in zip(points, points[1:])]
    return points[0]


def _keyed(keys: list[tuple], t: float, blend):
    """Sample ``(time, value, ease)`` keys; ``ease`` shapes the segment ending at that key."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (t0, v0, _), (t1, v1, ease) in zip(keys, keys[1:]):
        if t <= t1:
            return blend(v0, v1, ease((t - t0) / (t1 - t0)))
    return keys[-1][1]


def _path_blend(a: np.ndarray, b: list[np.ndarray] | np.ndarray, u: float) -> np.ndarray:
    """Wrist path segment: straight, or a Bezier when the key lists control points."""
    controls = b if isinstance(b, list) else [b]
    return _bezier([a, *controls], u)


def _end(value: list[np.ndarray] | np.ndarray) -> np.ndarray:
    return value[-1] if isinstance(value, list) else value


def _orient(a_local: np.ndarray, b_local: np.ndarray, a_world: np.ndarray, b_world: np.ndarray) -> np.ndarray:
    """Rotation taking ``a_local`` exactly to ``a_world`` and ``b_local`` as near ``b_world`` as it can."""
    def basis(a: np.ndarray, b: np.ndarray) -> np.ndarray:
        a = _unit(a)
        b = _unit(b - (b @ a) * a)
        return np.column_stack([a, b, np.cross(a, b)])
    return basis(a_world, b_world) @ basis(a_local, b_local).T


def _torso(spec: dict) -> dict[str, np.ndarray]:
    pitch, yaw = spec["head"]
    pose = {bone: euler(pitch=spec[bone]) for bone in ("spine", "chest", "neck")}
    pose["head"] = qmul(euler(pitch=pitch), euler(yaw=yaw))
    pose["clavicle.L"] = euler(roll=spec["shrug"])
    pose["clavicle.R"] = euler(roll=-spec["shrug"])
    return pose


def _top_surface(out: np.ndarray, tris: np.ndarray, region: np.ndarray, x: float, z: float) -> float:
    """Highest point of the triangles touching ``region`` at (x, z): a vertical ray cast.

    Triangles count when any corner is in the region: the thigh top is a few
    large triangles shared with the hip, so all-corners leaves a hole.
    """
    tris = tris[region[tris].any(axis=1)]
    a, b, c = out[tris[:, 0]], out[tris[:, 1]], out[tris[:, 2]]
    v0, v1 = (b - a)[:, [0, 2]], (c - a)[:, [0, 2]]
    v2 = np.array([x, z]) - a[:, [0, 2]]
    den = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]
    ok = np.abs(den) > 1e-12
    den = np.where(ok, den, 1.0)
    u = (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / den
    v = (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / den
    hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1)
    if not hit.any():
        raise ValueError(f"no surface under ({x:.3f}, {z:.3f})")
    return float((a[:, 1] + u * (b - a)[:, 1] + v * (c - a)[:, 1])[hit].max())


def pillado_lap(fit: Fit, mesh: SourceMesh, joints: np.ndarray, weights: np.ndarray,
                hold: dict[str, np.ndarray], pelvis: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Stash target: (hand.R world rotation, wrist) that lays the phone screen-down on the right thigh."""
    positions, world = pose_world(fit, hold, pelvis)
    eyes = positions["head"] + world["head"] @ PHONE_EYES
    palm = positions["hand.R"] + world["hand.R"] @ PHONE_PALM
    screen = world["hand.R"].T @ _unit(eyes - palm)  # hand.R local, fixed while held
    rotation = _orient(screen, np.array([0.0, -1.0, 0.0]), np.array([0.0, -1.0, 0.0]), np.array([0.0, 0.0, 1.0]))
    # Screen stays down. Spin around world Y so the wrist does not roll a full turn to get there.
    hold_q = mat_quat(world["hand.R"])
    best_q, best = mat_quat(rotation), -1.0
    for deg in range(0, 360, 5):
        q = mat_quat(qmat(quat("y", float(deg))) @ rotation)
        score = abs(float(q @ hold_q))
        if score > best:
            best, best_q = score, q
    rotation = qmat(best_q)
    x, along = LAP_PHONE
    hip, knee = positions["thigh.R"], positions["shin.R"]
    spot = hip + along * (knee - hip)
    out = _skinned(mesh, fit, joints, weights, hold, pelvis)
    surface = _top_surface(out, mesh.indices.reshape(-1, 3), fit.region["leg.R"], x, float(spot[2]))
    phone_centre = np.array([x, surface + PHONE_HALF_THICKNESS, spot[2]])
    palm_target = phone_centre + PHONE_STANDOFF * np.array([0.0, 1.0, 0.0])
    return rotation, palm_target - rotation @ PHONE_PALM


def clip_pillado(fit: Fit, mesh: SourceMesh, joints: np.ndarray, weights: np.ndarray,
                 start: Clip, desk: Desk) -> Clip:
    """CelularSentado frame 0 -> startle -> phone to the lap -> hands on keyboard and mouse."""
    hold = {b: start.rotations[b][0].copy() for b in BONES}
    pelvis = start.pelvis_offset[0].copy()
    positions, world = pose_world(fit, hold, pelvis)
    torso_keys = [(PILLADO_HOLD, {b: hold[b] for b in ("spine", "chest", "neck", "head", "clavicle.L", "clavicle.R")}, _smoothstep),
                  (PILLADO_STARTLE, _torso(PILLADO_STARTLED), _snap),
                  (PILLADO_STASH, _torso(PILLADO_STASHING), _smoothstep),
                  (PILLADO_SETTLE, _torso(PILLADO_AT_DESK), _smoothstep)]

    def on_desk(spec: tuple[float, float, float]) -> np.ndarray:
        x, above, past = spec
        return np.array([x, desk.top + above, desk.front_z + past])

    down, forward = np.array([0.0, -1.0, 0.0]), np.array([0.0, 0.0, 1.0])
    along = np.array([0.0, -1.0, 0.0])  # hand bone direction, local
    _lap_rotation, lap_wrist = pillado_lap(fit, mesh, joints, weights, hold, pelvis)
    keyboard, mouse = on_desk(KEYBOARD_WRIST), on_desk(MOUSE_WRIST)
    lift = desk.top + 0.11
    arms = {
        "L": {
            "wrist": [(PILLADO_HOLD, positions["hand.L"], _smoothstep),
                      (PILLADO_STARTLE, positions["hand.L"] + np.array([0.04, 0.07, -0.14]), _snap),
                      (PILLADO_KEYBOARD, [np.array([keyboard[0], lift, keyboard[2] - 0.04]), keyboard], _smoothstep)],
            # Elbow stays out to the character's left. A downward pole is parallel
            # to a lowered arm and flips the elbow over the shoulder.
            "pole": [(PILLADO_HOLD, positions["forearm.L"] - positions["upper_arm.L"], _smoothstep),
                     (PILLADO_STARTLE, positions["forearm.L"] - positions["upper_arm.L"], _snap),
                     (PILLADO_KEYBOARD, np.array([0.35, -1.0, -0.45]), _smoothstep)],
            "hand": [(PILLADO_HOLD, mat_quat(world["hand.L"]), _smoothstep),
                     (PILLADO_STARTLE, mat_quat(world["hand.L"]), _snap),
                     (PILLADO_KEYBOARD, mat_quat(_orient(np.array([-1.0, 0.0, 0.0]), along, down, forward)), _smoothstep)],
        },
        "R": {
            "wrist": [(PILLADO_HOLD, positions["hand.R"], _smoothstep),
                      (PILLADO_STARTLE, positions["hand.R"] + np.array([0.0, 0.0, -0.03]), _snap),
                      (PILLADO_STASH, lap_wrist, _smoothstep),
                      (PILLADO_RELEASE, lap_wrist + np.array([0.0, 0.03, -0.01]), _smoothstep),
                      # Clear the near edge before moving forward: wrist high and behind it,
                      # so the fingers are not inside the slab while the palm turns over.
                      (1.20, np.array([lap_wrist[0], desk.top + 0.12, desk.front_z - 0.14]), _smoothstep),
                      (PILLADO_MOUSE, mouse, _smoothstep)],
            # Elbow drops down and a little back. A sideways pole rolls the shoulder.
            "pole": [(PILLADO_HOLD, positions["forearm.R"] - positions["upper_arm.R"], _smoothstep),
                     (PILLADO_STARTLE, positions["forearm.R"] - positions["upper_arm.R"], _snap),
                     (PILLADO_STASH, np.array([-0.25, -1.0, -0.45]), _smoothstep),
                     (PILLADO_RELEASE, np.array([-0.25, -1.0, -0.45]), _smoothstep),
                     (PILLADO_MOUSE, np.array([-0.25, -1.0, -0.45]), _smoothstep)],
            # Keep the grip through the stash. Flipping the palm to lay the phone
            # down rolled the straight arm. The prop is set flat when it is dropped.
            "hand": [(PILLADO_HOLD, mat_quat(world["hand.R"]), _smoothstep),
                     (PILLADO_RELEASE, mat_quat(world["hand.R"]), _smoothstep),
                     (1.20, mat_quat(_orient(np.array([1.0, 0.0, 0.0]), along, down, forward)), _smoothstep),
                     (PILLADO_MOUSE, mat_quat(_orient(np.array([1.0, 0.0, 0.0]), along, down, forward)), _smoothstep)],
        },
    }
    times = _frames(PILLADO_LENGTH)
    poses = []
    for t in times:
        if t <= PILLADO_HOLD + 1e-9:
            poses.append(dict(hold))
            continue
        pose = dict(hold)
        torso = _keyed(torso_keys, t, lambda a, b, u: {k: _slerp(a[k], b[k], u) for k in a})
        pose.update(torso)
        for side, arm in arms.items():
            shoulder = pose_world(fit, pose, pelvis)[0][f"upper_arm.{side}"]
            wrist = _end(_keyed(arm["wrist"], t, lambda a, b, u: _path_blend(_end(a), b, u)))
            pole = _keyed(arm["pole"], t, _lerp)
            aim_arm(fit, pose, pelvis, side, elbow_for(fit, side, shoulder, wrist, pole), wrist)
            hand_world = qmat(_keyed(arm["hand"], t, _slerp))
            pose[f"hand.{side}"] = mat_quat(pose_world(fit, pose, pelvis)[1][f"forearm.{side}"].T @ hand_world)
        poses.append(pose)
    return _pack("Pillado", times, poses, [pelvis.copy() for _ in times], loop=False)


# --------------------------------------------------------------------------- #
# Clip validation (linear-blend skinning in numpy, before anything is written)
# --------------------------------------------------------------------------- #

def _pitch_of(q: np.ndarray) -> float:
    """Signed angle (degrees) of a pure X rotation, as authored by euler(pitch=...)."""
    return math.degrees(2 * math.atan2(q[0], q[3]))


def check_clip(clip: Clip, mesh: SourceMesh, fit: Fit, joints: np.ndarray, weights: np.ndarray) -> tuple[list[str], dict]:
    pos = mesh.positions.astype(np.float64)
    edges = {tuple(sorted((int(a), int(b)))) for t in mesh.indices.reshape(-1, 3) for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0]))}
    edges_arr = np.array(sorted(edges))
    rest_len = np.linalg.norm(pos[edges_arr[:, 0]] - pos[edges_arr[:, 1]], axis=1)
    # Ratio is meaningless on millimetre edges, so it only applies to edges
    # longer than 3 cm; every edge is also capped in absolute growth.
    long_edges = rest_len > 0.03
    leg_l, leg_r = fit.region["leg.L"], fit.region["leg.R"]
    problems: list[str] = []
    stats = {"max_disp": 0.0, "min_y": 9.0, "max_y": -9.0, "max_stretch": 0.0, "max_growth": 0.0, "min_leg_gap": 9.0}
    for f, _ in enumerate(clip.times):
        rots = {b: clip.rotations[b][f] for b in BONES}
        out = skin_vertices(pos, joints, weights, pose_matrices(fit, rots, clip.pelvis_offset[f]))
        if not np.all(np.isfinite(out)):
            problems.append(f"{clip.name} f{f}: non-finite vertices")
            continue
        disp = np.linalg.norm(out - pos, axis=1).max()
        length = np.linalg.norm(out[edges_arr[:, 0]] - out[edges_arr[:, 1]], axis=1)
        stretch = (length[long_edges] / rest_len[long_edges]).max()
        growth = (length - rest_len).max()
        gap = out[leg_l, 0].min() - out[leg_r, 0].max()
        stats["max_disp"] = max(stats["max_disp"], float(disp))
        stats["min_y"] = min(stats["min_y"], float(out[:, 1].min()))
        stats["max_y"] = max(stats["max_y"], float(out[:, 1].max()))
        stats["max_stretch"] = max(stats["max_stretch"], float(stretch))
        stats["max_growth"] = max(stats["max_growth"], float(growth))
        stats["min_leg_gap"] = min(stats["min_leg_gap"], float(gap))
    if clip.name in ("Reposo", "Caminar") and stats["max_disp"] > MAX_LOOP_DISPLACEMENT:
        problems.append(f"{clip.name}: vertex moves {stats['max_disp']:.3f} m from rest")
    if stats["min_y"] <= MIN_Y or stats["max_y"] >= MAX_Y:
        problems.append(f"{clip.name}: y range [{stats['min_y']:.3f}, {stats['max_y']:.3f}]")
    if stats["max_stretch"] > MAX_EDGE_STRETCH or stats["max_growth"] > MAX_EDGE_GROWTH:
        problems.append(f"{clip.name}: edge stretched x{stats['max_stretch']:.2f} / +{stats['max_growth']:.3f} m (spike)")
    if stats["min_leg_gap"] <= 0.0:
        problems.append(f"{clip.name}: legs cross (gap {stats['min_leg_gap']:.3f})")
    # Joint direction sanity: knees only flex backward, elbows only forward.
    for side in "LR":
        knee = [_pitch_of(q) for q in clip.rotations[f"shin.{side}"]]
        elbow = [_pitch_of(q) for q in clip.rotations[f"forearm.{side}"]]
        if min(knee) < -1e-6 and clip.name != "Sentarse":
            problems.append(f"{clip.name}: knee {side} bends forward")
        if max(elbow) > 1e-6:
            problems.append(f"{clip.name}: elbow {side} bends backward")
    if clip.loop:
        for b in BONES:
            if abs(abs(clip.rotations[b][0] @ clip.rotations[b][-1]) - 1) > 1e-9:
                problems.append(f"{clip.name}: {b} first/last key differ")
        if np.abs(clip.pelvis_offset[0] - clip.pelvis_offset[-1]).max() > 1e-9:
            problems.append(f"{clip.name}: pelvis first/last key differ")
    return problems, stats


def check_directions(fit: Fit, clips: dict[str, Clip]) -> list[str]:
    """Rotation-sign sanity measured on joint positions, not assumed."""
    problems = []

    def joint_world(clip: Clip, f: int) -> dict[str, np.ndarray]:
        rots = {b: clip.rotations[b][f] for b in BONES}
        skin = pose_matrices(fit, rots, clip.pelvis_offset[f])
        return {b: (skin[k] @ np.append(fit.heads[b], 1.0))[:3] for k, b in enumerate(BONES)}

    walk = clips["Caminar"]
    start = joint_world(walk, 0)
    if not (start["foot.L"][2] > fit.heads["foot.L"][2] + 0.05 > start["foot.R"][2] + 0.05):
        problems.append("Caminar t=0: left foot is not forward of the right foot")
    swing = joint_world(walk, round(0.75 * FPS))  # left leg mid-swing
    if not swing["foot.L"][1] > fit.heads["foot.L"][1] + 0.02:
        problems.append("Caminar t=0.75: left foot does not lift during swing")
    sit = clips["Sentarse"]
    end = joint_world(sit, len(sit.times) - 1)
    for s in "LR":
        if np.linalg.norm(end[f"foot.{s}"] - fit.heads[f"foot.{s}"]) > 0.01:
            problems.append(f"Sentarse: ankle {s} slides {np.linalg.norm(end[f'foot.{s}'] - fit.heads[f'foot.{s}']):.3f} m")
        if abs(end[f"shin.{s}"][2] - end[f"foot.{s}"][2]) > 0.05:
            problems.append(f"Sentarse: foot {s} is not under the knee")
        reach = (end[f"hand.{s}"] - end[f"upper_arm.{s}"])[2] - (fit.heads[f"hand.{s}"] - fit.heads[f"upper_arm.{s}"])[2]
        if reach < 0.1:
            problems.append(f"Sentarse: elbow {s} flex does not bring the hand forward")
    if end["pelvis"][1] > fit.heads["pelvis"][1] - 0.25:
        problems.append("Sentarse: pelvis does not lower")
    return problems


def check_phone_clips(fit: Fit, mesh: SourceMesh, joints: np.ndarray, weights: np.ndarray,
                      clips: dict[str, Clip], desk: Desk) -> list[str]:
    """Contacts measured on the skinned mesh, every frame of both phone clips."""
    problems: list[str] = []
    radius = forearm_radius(mesh, fit, joints, weights, "L")
    head = fit.region["head"]
    torso = fit.region["torso"] | head
    hand_r = fit.region["arm.R"] & _dominant(joints, weights, "hand.R")
    planted = np.array([0.0, 0.0, -SIT_BACK])
    stats = {"head_gap": (9.0, -9.0), "hand_top": -9.0, "ankle_slide": 0.0, "in_wood": 0}
    sit = clips["CelularSentado"]
    for f in range(len(sit.times)):
        rots = {b: sit.rotations[b][f] for b in BONES}
        out = _skinned(mesh, fit, joints, weights, rots, sit.pelvis_offset[f])
        joint, _ = pose_world(fit, rots, sit.pelvis_offset[f])
        gap = float(_segment_distance(out[head], joint["forearm.L"], joint["hand.L"]).min()) - radius
        stats["head_gap"] = (min(stats["head_gap"][0], gap), max(stats["head_gap"][1], gap))
        stats["hand_top"] = max(stats["hand_top"], float(out[hand_r, 1].max()))
        for s in "LR":
            slide = float(np.linalg.norm(joint[f"foot.{s}"] - fit.heads[f"foot.{s}"] - planted))
            stats["ankle_slide"] = max(stats["ankle_slide"], slide)
        in_wood = torso & (out[:, 1] < desk.top - 0.004) & (out[:, 1] > desk.top - desk.thickness) & (out[:, 2] > desk.front_z)
        stats["in_wood"] = max(stats["in_wood"], int(in_wood.sum()))
        if f == 0:
            on_desk = fit.region["arm.L"] & (out[:, 1] < desk.top + 0.02) & (out[:, 2] > desk.front_z)
            if not np.any(on_desk):
                problems.append("CelularSentado: forearm.L is not on the desk")
    lo, hi = stats["head_gap"]
    if lo < -0.015 or hi > 0.02:
        problems.append(f"CelularSentado: head to forearm.L gap [{lo:.3f}, {hi:.3f}] m (sinks or floats)")
    if stats["in_wood"]:
        problems.append(f"CelularSentado: {stats['in_wood']} torso vertices inside the desk")
    if stats["hand_top"] > desk.top - desk.thickness:
        problems.append(f"CelularSentado: hand.R reaches {stats['hand_top']:.3f}, above the desk underside")
    if stats["ankle_slide"] > 0.01:
        problems.append(f"CelularSentado: ankles slide {stats['ankle_slide']:.3f} m")
    stand = clips["CelularParado"]
    if np.abs(stand.pelvis_offset).max() > 0.0:
        problems.append("CelularParado: pelvis moves (should stand in place)")
    for f in (0, len(stand.times) // 4):
        rots = {b: stand.rotations[b][f] for b in BONES}
        joint, _ = pose_world(fit, rots, stand.pelvis_offset[f])
        for s in "LR":
            if np.linalg.norm(joint[f"foot.{s}"] - fit.heads[f"foot.{s}"]) > 1e-6:
                problems.append(f"CelularParado: ankle {s} moves")
        wrist = joint["hand.R"]
        if not (wrist[2] > joint["chest"][2] + 0.12 and joint["spine"][1] < wrist[1] < joint["neck"][1]):
            problems.append("CelularParado: phone hand is not in front of the chest")
        if joint["hand.L"][1] > fit.heads["hand.L"][1] + 0.03:
            problems.append("CelularParado: hand.L does not hang")
    print(f"  phone checks: head gap [{lo:.3f}, {hi:.3f}]  torso in desk {stats['in_wood']}  "
          f"hand.R top {stats['hand_top']:.3f} (desk underside {desk.top - desk.thickness:.3f})  "
          f"ankle slide {stats['ankle_slide']:.4f}")
    return problems


def check_pillado(fit: Fit, mesh: SourceMesh, joints: np.ndarray, weights: np.ndarray,
                  clips: dict[str, Clip], desk: Desk) -> list[str]:
    """Pillado cuts in from CelularSentado frame 0 and ends with both hands on the desktop."""
    problems: list[str] = []
    clip, sit = clips["Pillado"], clips["CelularSentado"]
    for b in BONES:
        if abs(abs(clip.rotations[b][0] @ sit.rotations[b][0]) - 1) > 1e-9:
            problems.append(f"Pillado: frame 0 {b} differs from CelularSentado frame 0")
    if np.abs(clip.pelvis_offset - sit.pelvis_offset[0]).max() > 1e-9:
        problems.append("Pillado: pelvis leaves the CelularSentado seat")
    body = fit.region["torso"] | fit.region["head"] | fit.region["arm.L"] | fit.region["arm.R"]
    hands = {s: fit.region[f"arm.{s}"] & _dominant(joints, weights, f"hand.{s}") for s in "LR"}

    def over_slab(out: np.ndarray) -> np.ndarray:
        return (out[:, 2] > desk.front_z) & (out[:, 2] < desk.front_z + 0.7) & (np.abs(out[:, 0]) < 0.6)

    in_wood = 0
    for f in range(len(clip.times)):
        rots = {b: clip.rotations[b][f] for b in BONES}
        out = _skinned(mesh, fit, joints, weights, rots, clip.pelvis_offset[f])
        inside = body & over_slab(out) & (out[:, 1] < desk.top - 0.004) & (out[:, 1] > desk.top - desk.thickness)
        in_wood = max(in_wood, int(inside.sum()))
    if in_wood:
        problems.append(f"Pillado: {in_wood} body vertices inside the desk")
    stash = round(PILLADO_STASH * FPS)
    rots = {b: clip.rotations[b][stash] for b in BONES}
    out = _skinned(mesh, fit, joints, weights, rots, clip.pelvis_offset[stash])
    stash_top = float(out[hands["R"], 1].max())
    if stash_top > desk.top - desk.thickness:
        problems.append(f"Pillado: stash hand.R reaches {stash_top:.3f}, above the desk underside")
    last = len(clip.times) - 1
    rots = {b: clip.rotations[b][last] for b in BONES}
    out = _skinned(mesh, fit, joints, weights, rots, clip.pelvis_offset[last])
    joint, _ = pose_world(fit, rots, clip.pelvis_offset[last])
    rest = {}
    for s, side_ok in (("L", joint["hand.L"][0] > 0.0), ("R", joint["hand.R"][0] < 0.0)):
        wrist = joint[f"hand.{s}"]
        rest[s] = float(out[hands[s], 1].min()) - desk.top
        if not side_ok:
            problems.append(f"Pillado: end hand.{s} is on the wrong side (x {wrist[0]:.3f})")
        if not desk.front_z < wrist[2] < desk.front_z + 0.7 or not np.all(over_slab(out[hands[s]])):
            problems.append(f"Pillado: end hand.{s} is not over the desk (wrist z {wrist[2]:.3f})")
        if not (wrist[1] > desk.top and -0.004 <= rest[s] <= 0.015):
            problems.append(f"Pillado: end hand.{s} does not rest on the top (lowest point {rest[s]:+.3f} m)")
    print(f"  Pillado checks: body in desk {in_wood}  stash hand.R top {stash_top:.3f}  "
          f"end hands above top L {rest['L']:+.3f} R {rest['R']:+.3f}")
    return problems


# --------------------------------------------------------------------------- #
# GLB writer
# --------------------------------------------------------------------------- #

class _Builder:
    def __init__(self) -> None:
        self.blob = bytearray()
        self.views: list[dict] = []
        self.accessors: list[dict] = []

    def add(self, array: np.ndarray, gltf_type: str, component: int, target: int | None = None,
            minmax: bool = False, normalized: bool = False) -> int:
        while len(self.blob) % 4:
            self.blob.append(0)
        data = np.ascontiguousarray(array).tobytes()
        view = {"buffer": 0, "byteOffset": len(self.blob), "byteLength": len(data)}
        if target is not None:
            view["target"] = target
        self.blob += data
        self.views.append(view)
        acc = {"bufferView": len(self.views) - 1, "componentType": component,
               "count": int(array.shape[0]), "type": gltf_type}
        if normalized:
            acc["normalized"] = True
        if minmax:
            flat = array.reshape(array.shape[0], -1)
            acc["min"] = flat.min(axis=0).astype(float).tolist()
            acc["max"] = flat.max(axis=0).astype(float).tolist()
        self.accessors.append(acc)
        return len(self.accessors) - 1


def write_glb(path: Path, mesh: SourceMesh, fit: Fit, joints: np.ndarray, weights: np.ndarray, clips: list[Clip]) -> None:
    FLOAT, USHORT, UBYTE = 5126, 5123, 5121
    ARRAY, ELEMENT = 34962, 34963
    b = _Builder()
    attributes = {
        "POSITION": b.add(mesh.positions.astype(np.float32), "VEC3", FLOAT, ARRAY, minmax=True),
        "NORMAL": b.add(mesh.normals, "VEC3", FLOAT, ARRAY),
        "TEXCOORD_0": b.add(mesh.uvs, "VEC2", FLOAT, ARRAY),
        "JOINTS_0": b.add(joints, "VEC4", UBYTE, ARRAY),
        "WEIGHTS_0": b.add(weights.astype(np.float32), "VEC4", FLOAT, ARRAY),
    }
    indices = b.add(mesh.indices, "SCALAR", USHORT, ELEMENT)
    inverse_binds = np.zeros((len(BONES), 4, 4), dtype=np.float32)
    for k, bone in enumerate(BONES):
        m = np.eye(4, dtype=np.float32)
        m[:3, 3] = -fit.heads[bone]
        inverse_binds[k] = m.T  # glTF matrices are column-major
    ibm = b.add(inverse_binds.reshape(len(BONES), 16), "MAT4", FLOAT)

    # Node layout: 0 = armature, 1..20 = joints (BONES order), 21 = mesh node.
    offsets = rest_offsets(fit)
    nodes: list[dict] = [{"name": ARMATURE_NAME, "children": [1]}]
    for bone in BONES:
        node = {"name": bone, "translation": offsets[bone].astype(float).round(6).tolist()}
        children = [1 + BONE_INDEX[c] for c in BONES if PARENT[c] == bone]
        if children:
            node["children"] = children
        nodes.append(node)
    mesh_node = len(nodes)
    nodes.append({"name": mesh.node_name, "mesh": 0, "skin": 0})

    animations = []
    for clip in clips:
        times = b.add(clip.times.astype(np.float32), "SCALAR", FLOAT, minmax=True)
        samplers, channels = [], []
        for bone in BONES:
            out = b.add(clip.rotations[bone].astype(np.float32), "VEC4", FLOAT)
            samplers.append({"input": times, "output": out, "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": 1 + BONE_INDEX[bone], "path": "rotation"}})
        translation = (offsets["pelvis"][None, :] + clip.pelvis_offset).astype(np.float32)
        out = b.add(translation, "VEC3", FLOAT)
        samplers.append({"input": times, "output": out, "interpolation": "LINEAR"})
        channels.append({"sampler": len(samplers) - 1, "target": {"node": 1 + BONE_INDEX["pelvis"], "path": "translation"}})
        animations.append({"name": clip.name, "samplers": samplers, "channels": channels})

    while len(b.blob) % 4:
        b.blob.append(0)
    gltf = {
        "asset": {"version": "2.0", "generator": "vibeliving skin_mannequin.py"},
        "scene": 0,
        "scenes": [{"name": mesh.node_name, "nodes": [0, mesh_node]}],
        "nodes": nodes,
        "meshes": [{"name": mesh.mesh_name, "primitives": [{"attributes": attributes, "indices": indices, "material": 0}]}],
        "materials": [mesh.material],
        "skins": [{"name": ARMATURE_NAME, "inverseBindMatrices": ibm, "skeleton": 1,
                   "joints": [1 + k for k in range(len(BONES))]}],
        "animations": animations,
        "accessors": b.accessors,
        "bufferViews": b.views,
        "buffers": [{"byteLength": len(b.blob)}],
    }
    text = json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    text += b" " * (-len(text) % 4)
    total = 12 + 8 + len(text) + 8 + len(b.blob)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(
        struct.pack("<III", 0x46546C67, 2, total)
        + struct.pack("<II", len(text), 0x4E4F534A) + text
        + struct.pack("<II", len(b.blob), 0x004E4942) + bytes(b.blob)
    )


# --------------------------------------------------------------------------- #
# Main
# --------------------------------------------------------------------------- #

def plot_debug(out_dir: Path, sex: str, mesh: SourceMesh, fit: Fit, joints: np.ndarray, weights: np.ndarray,
               clips: dict[str, Clip]) -> None:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from matplotlib.collections import PolyCollection

    pos = mesh.positions.astype(np.float64)
    tris = mesh.indices.reshape(-1, 3)
    palette = plt.get_cmap("tab20")
    dominant = joints[np.arange(len(joints)), weights.argmax(axis=1)]
    poses = [("rest", None, 0)] + [(c, clips[c], f) for c in ("Reposo", "Caminar", "Sentarse")
                                   for f in (0, len(clips[c].times) // 2, len(clips[c].times) - 1)]
    fig, axes = plt.subplots(2, len(poses), figsize=(2.2 * len(poses), 9))
    for col, (label, clip, f) in enumerate(poses):
        if clip is None:
            out = pos
        else:
            rots = {b: clip.rotations[b][f] for b in BONES}
            out = skin_vertices(pos, joints, weights, pose_matrices(fit, rots, clip.pelvis_offset[f]))
        for row, u in enumerate((0, 2)):
            ax = axes[row, col]
            ax.add_collection(PolyCollection([out[t][:, [u, 1]] for t in tris], facecolor=(0.8, 0.6, 0.5, 0.25),
                                             edgecolor=(0, 0, 0, 0.25), lw=0.3))
            ax.scatter(out[:, u], out[:, 1], s=3, c=[palette(int(d) % 20) for d in dominant])
            ax.set_xlim(-0.5, 0.5)
            ax.set_ylim(-0.05, 1.85)
            ax.set_aspect("equal")
            ax.axhline(0, color="k", lw=0.5)
            ax.set_title(f"{label} {f}/{24}" if clip else "rest", fontsize=7)
            ax.tick_params(labelsize=5)
    fig.suptitle(f"{sex}: front (x) row 1, side (z) row 2; dots = dominant bone", fontsize=9)
    fig.savefig(out_dir / f"py_{sex}_poses.png", dpi=90)
    plt.close(fig)


# glTF animation order: the original three first, so their indices do not move.
CLIP_ORDER = ("Caminar", "Reposo", "Sentarse", "CelularSentado", "CelularParado", "Pillado", "RESET")


def build(sex: str, plot_dir: Path | None, out_dir: Path = OUT_DIR) -> list[str]:
    source = load_source(SOURCES[sex])
    fit = fit_skeleton(source)
    problems = check_joints_inside(source, fit)
    mesh = add_elbow_loops(add_knee_loops(source, fit), fit)
    print(f"[{sex}] knee + elbow loops: {len(source.positions)} -> {len(mesh.positions)} vertices, "
          f"{len(source.indices) // 3} -> {len(mesh.indices) // 3} triangles")
    joints, weights = compute_weights(mesh, fit)
    problems += check_weights(joints, weights)
    sentado, desk = clip_celular_sentado(fit, mesh, joints, weights, SLUMP_HEAD_PITCH[sex])
    clips = {"Reposo": clip_reposo(), "Caminar": clip_caminar(fit, mesh, joints, weights), "Sentarse": clip_sentarse(fit),
             "CelularSentado": sentado, "CelularParado": clip_celular_parado(fit),
             "Pillado": clip_pillado(fit, mesh, joints, weights, sentado, desk), "RESET": clip_reset()}
    print(f"[{sex}] desk for CelularSentado: top {desk.top:.4f}  near edge z {desk.front_z:.4f}  thickness {desk.thickness}")
    print(f"[{sex}] joints:")
    for bone in BONES:
        print(f"  {bone:<12} head {np.round(fit.heads[bone], 3).tolist()}")
    for clip in clips.values():
        clip_problems, stats = check_clip(clip, mesh, fit, joints, weights)
        problems += clip_problems
        print(f"[{sex}] {clip.name:<14} {len(clip.times)} keys  " + "  ".join(f"{k}={v:.3f}" for k, v in stats.items()))
    problems += check_directions(fit, clips)
    problems += check_phone_clips(fit, mesh, joints, weights, clips, desk)
    problems += check_pillado(fit, mesh, joints, weights, clips, desk)
    if plot_dir is not None:
        plot_dir.mkdir(parents=True, exist_ok=True)
        plot_debug(plot_dir, sex, mesh, fit, joints, weights, clips)
    if problems:
        return [f"[{sex}] {p}" for p in problems]
    out = out_dir / f"{sex}_character_skinned.glb"
    write_glb(out, mesh, fit, joints, weights, [clips[name] for name in CLIP_ORDER])
    print(f"[{sex}] wrote {out}")
    return []


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--plot", type=Path, help="write matplotlib pose sheets to this directory")
    parser.add_argument("--out-dir", type=Path, default=OUT_DIR, help="write the GLBs here (default: skinned/)")
    args = parser.parse_args()
    problems = []
    for sex in SOURCES:
        problems += build(sex, args.plot, args.out_dir)
    for p in problems:
        print("FAIL", p, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
