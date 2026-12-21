"""Hushwold plateau terrain: heightfield design -> chunked meshes + heightmap + scatter.

Run: tools/blender/run.sh tools/blender/assets/terrain/hushwold.py [--seed N]

Outputs (game/assets/terrain/hushwold/):
  chunk_<cx>_<cz>.glb   terrain chunk meshes (local coords, skirts hide LOD seams)
  far.glb               whole-world low-res mesh, sunk 1.5 m, shown beyond streamed chunks
  height.r32            float32 LE heightmap, row-major (rows = +Z), shared by collision/queries
  terrain.json          metadata, water bodies, landmarks, per-chunk scatter

Level design (botw-design-reference: triangle rule, landmark spacing 200-300 m):
  - isolated plateau (R≈330 m) ringed by terraced cliffs: ledges every ~14 m = stamina rest spots
  - Bell Peak (NE) is the big triangle visible from everywhere; hills hide/reveal views
  - monastery pad = spawn; lake (W) for swimming; lowlands + sea outside the plateau
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

import bpy
import numpy as np

from lib import common

WORLD = 1024.0
SPACING = 2.0
CHUNK_CELLS = 64
N = int(WORLD / SPACING) + 1          # 513 samples per side
ORIGIN = -WORLD / 2.0                 # world spans [-512, 512]
CHUNKS = int(WORLD / SPACING) // CHUNK_CELLS
FAR_STEP = 4                          # far mesh uses every 4th sample (8 m)
SKIRT = 4.0

PLATEAU_TOP = 72.0
LAKE = {"center": (-150.0, 80.0), "radius": 75.0, "water": 68.0}
SEA_LEVEL = 1.5
MONASTERY = (40.0, 120.0)
BELL_PEAK = (150.0, -150.0)


# --- noise ---------------------------------------------------------------------

def _hash(ix: np.ndarray, iz: np.ndarray, seed: int) -> np.ndarray:
	h = (ix.astype(np.int64) * 374761393 + iz.astype(np.int64) * 668265263 + seed * 982451653) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return (h & 0xFFFF).astype(np.float64) / 65535.0


def value_noise(x: np.ndarray, z: np.ndarray, seed: int) -> np.ndarray:
	x0 = np.floor(x)
	z0 = np.floor(z)
	fx = x - x0
	fz = z - z0
	ux = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
	uz = fz * fz * fz * (fz * (fz * 6 - 15) + 10)
	a = _hash(x0, z0, seed)
	b = _hash(x0 + 1, z0, seed)
	c = _hash(x0, z0 + 1, seed)
	d = _hash(x0 + 1, z0 + 1, seed)
	return (a + (b - a) * ux) + ((c + (d - c) * ux) - (a + (b - a) * ux)) * uz


def fbm(x: np.ndarray, z: np.ndarray, freq: float, octaves: int, seed: int, gain: float = 0.5) -> np.ndarray:
	total = np.zeros_like(x)
	amp = 1.0
	norm = 0.0
	for o in range(octaves):
		total += amp * value_noise(x * freq, z * freq, seed + o * 17)
		norm += amp
		amp *= gain
		freq *= 2.0
	return total / norm


def smoothstep(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
	t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3 - 2 * t)



def bump(X: np.ndarray, Z: np.ndarray, c: tuple[float, float], r: float) -> np.ndarray:
	d = np.hypot(X - c[0], Z - c[1]) / r
	return np.clip(1.0 - d * d, 0.0, 1.0) ** 2


# --- design ----------------------------------------------------------------------

def build_heights(seed: int) -> np.ndarray:
	coords = ORIGIN + np.arange(N) * SPACING
	X, Z = np.meshgrid(coords, coords)  # H[row=z][col=x]

	lowland = 5.0 + 12.0 * fbm(X, Z, 1 / 180.0, 4, seed) + 4.0 * fbm(X, Z, 1 / 40.0, 3, seed + 3)
	edge = np.maximum(np.abs(X), np.abs(Z))
	lowland -= 14.0 * smoothstep(380.0, 500.0, edge)  # coast to the sea at the world rim

	d = np.hypot(X, Z) + 1e-6
	dirx, dirz = X / d, Z / d
	radius = 330.0 + 45.0 * (fbm(dirx * 2.2 + 40.0, dirz * 2.2 + 40.0, 1.0, 3, seed + 9) - 0.5) * 2.0
	s = smoothstep(radius + 16.0, radius - 22.0, d)       # 0 outside .. 1 inside
	steps = 4.0                                           # terraced cliff: ~4 m ledges to rest on
	u = s * steps
	s_terraced = (np.floor(u) + smoothstep(0.42, 0.58, u - np.floor(u))) / steps
	s_terraced = np.where(s >= 0.999, 1.0, s_terraced)

	top = PLATEAU_TOP + 9.0 * (fbm(X, Z, 1 / 160.0, 4, seed + 21) - 0.5) * 2.0 + 2.0 * fbm(X, Z, 1 / 25.0, 2, seed + 31)
	ridged = 1.0 - np.abs(fbm(X, Z, 1 / 60.0, 4, seed + 41) * 2.0 - 1.0)
	# Bell Peak: sharp cone silhouette (reads as "the big triangle" from anywhere on the plateau)
	peak_dir = np.arctan2(Z - BELL_PEAK[1], X - BELL_PEAK[0])
	peak_r = 165.0 * (1.0 + 0.18 * np.sin(peak_dir * 3.0 + 0.7) + 0.08 * np.sin(peak_dir * 7.0))
	top += 125.0 * np.clip(1.0 - np.hypot(X - BELL_PEAK[0], Z - BELL_PEAK[1]) / peak_r, 0.0, 1.0) ** 1.25 * (0.82 + 0.25 * ridged)
	top += 30.0 * bump(X, Z, (-175.0, -130.0), 95.0)
	top += 14.0 * bump(X, Z, (-40.0, -40.0), 70.0)
	top += 24.0 * bump(X, Z, (205.0, 110.0), 80.0)

	# lake bowl, with a raised rim so the water never spills visually
	lc, lr = LAKE["center"], LAKE["radius"]
	ld = np.hypot(X - lc[0], Z - lc[1])
	rim = smoothstep(lr + 45.0, lr + 10.0, ld)
	top = top * (1 - rim) + np.maximum(top, LAKE["water"] + 2.5) * rim
	bowl = (LAKE["water"] - 7.0) + 9.5 * (ld / lr) ** 2
	top = np.where(ld < lr + 10.0, np.minimum(top, bowl), top)

	# flatten the monastery pad (spawn) with a soft blend
	md = np.hypot(X - MONASTERY[0], Z - MONASTERY[1])
	pad_h = float(top[np.argmin(np.abs(coords - MONASTERY[1])), np.argmin(np.abs(coords - MONASTERY[0]))])
	w = smoothstep(34.0, 20.0, md)
	top = top * (1 - w) + pad_h * w

	H = lowland * (1 - s_terraced) + np.maximum(top, lowland) * s_terraced
	return H.astype(np.float32)


def scatter(H: np.ndarray, seed: int) -> dict[str, list]:
	rng = np.random.default_rng(seed)
	gz, gx = np.gradient(H.astype(np.float64), SPACING)
	ny = 1.0 / np.sqrt(gx * gx + gz * gz + 1.0)
	out: dict[str, list] = {}
	cell = 6.0
	coords = np.arange(ORIGIN + cell * 0.5, -ORIGIN, cell)
	for zc in coords:
		for xc in coords:
			# hex-offset rows + full-cell jitter: no visible grid lines along forest edges
			x = xc + (cell * 0.5 if int((zc - ORIGIN) / cell) % 2 else 0.0) + rng.uniform(-cell * 0.5, cell * 0.5)
			z = zc + rng.uniform(-cell * 0.5, cell * 0.5)
			i = int(round((x - ORIGIN) / SPACING))
			j = int(round((z - ORIGIN) / SPACING))
			if not (0 <= i < N and 0 <= j < N):
				continue
			h = float(H[j, i])
			n = float(ny[j, i])
			density = float(fbm(np.array([x]), np.array([z]), 1 / 70.0, 3, seed + 77)[0])
			kind = None
			# nothing underwater or on the lake's beach
			if h < LAKE["water"] + 1.0 and math.hypot(x - LAKE["center"][0], z - LAKE["center"][1]) < LAKE["radius"] + 20:
				continue
			if math.hypot(x - MONASTERY[0], z - MONASTERY[1]) < 30:
				continue
			if h < SEA_LEVEL + 1.0:
				continue
			density += rng.uniform(-0.06, 0.06)  # ragged forest edges
			if n > 0.9 and density > 0.56:
				kind = "tree_pine" if h > 105 or (h < 40 and rng.random() < 0.5) else "tree_broadleaf"
			elif 0.55 < n < 0.88 and rng.random() < 0.06:
				kind = "rock_boulder"
			elif n > 0.9 and rng.random() < 0.012:
				kind = "rock_boulder"
			if kind is None:
				continue
			cx = min(int((x - ORIGIN) // (CHUNK_CELLS * SPACING)), CHUNKS - 1)
			cz = min(int((z - ORIGIN) // (CHUNK_CELLS * SPACING)), CHUNKS - 1)
			out.setdefault(f"{cx}_{cz}", []).append(
				[kind, round(x, 2), round(h - 0.15, 2), round(z, 2), round(rng.uniform(0, math.tau), 3), round(rng.uniform(0.8, 1.3), 2)])
	return out


# --- meshing ---------------------------------------------------------------------

def grid_mesh(name: str, H: np.ndarray, step: int, x0: float, z0: float, sink: float, skirt: bool) -> bpy.types.Object:
	rows, cols = H.shape
	verts: list[tuple[float, float, float]] = []
	for j in range(rows):
		for i in range(cols):
			# Blender coords: (x, -z, height) -> glTF/Godot (x, height, z)
			verts.append((i * SPACING * step, -(j * SPACING * step), float(H[j, i]) - sink))
	faces: list[tuple[int, ...]] = []
	for j in range(rows - 1):
		for i in range(cols - 1):
			a = j * cols + i
			b = a + 1
			c = a + cols
			d = c + 1
			# alternate diagonals -> less directional artifacts in flat shading
			if (i + j) % 2 == 0:
				faces += [(a, c, b), (b, c, d)]
			else:
				faces += [(a, c, d), (a, d, b)]
	if skirt:
		border = ([(0, i) for i in range(cols)] + [(j, cols - 1) for j in range(rows)]
			+ [(rows - 1, i) for i in range(cols - 1, -1, -1)] + [(j, 0) for j in range(rows - 1, -1, -1)])
		ring = []
		for (j, i) in border:
			v = verts[j * cols + i]
			verts.append((v[0], v[1], v[2] - SKIRT))
			ring.append((j * cols + i, len(verts) - 1))
		for k in range(len(ring) - 1):
			(t0, b0), (t1, b1) = ring[k], ring[k + 1]
			if t0 == t1:
				continue
			faces.append((t0, t1, b1, b0))
	n_surface = rows * cols
	mesh = bpy.data.meshes.new(name)
	mesh.from_pydata(verts, [], faces)
	# vertex color R: 1 = surface, 0 = skirt (shader shades skirts like the ground above them)
	attr = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
	cols_rgba = [1.0, 1.0, 1.0, 1.0] * n_surface + [0.0, 0.0, 0.0, 1.0] * (len(verts) - n_surface)
	attr.data.foreach_set("color", cols_rgba)
	mesh.validate()
	mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))  # shared verts; shader facets
	obj = bpy.data.objects.new(name, mesh)
	bpy.context.scene.collection.objects.link(obj)
	obj.data.materials.append(terrain_material())
	return obj


def terrain_material() -> bpy.types.Material:
	m = bpy.data.materials.get("M_Terrain_Hushwold") or bpy.data.materials.new("M_Terrain_Hushwold")
	m.use_nodes = True
	m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.45, 0.2, 1)
	return m


def export(obj: bpy.types.Object, path: Path) -> None:
	bpy.ops.object.select_all(action="DESELECT")
	obj.select_set(True)
	bpy.context.view_layer.objects.active = obj
	bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
		export_apply=True, export_yup=True, export_normals=True, export_texcoords=False,
		export_vertex_color="ACTIVE",
		export_materials="EXPORT", export_animations=False)
	bpy.data.objects.remove(obj, do_unlink=True)


def main() -> None:
	args = common.parse_args("game/assets/terrain/hushwold", default_seed=2026)
	out = Path(args.out)
	out.mkdir(parents=True, exist_ok=True)
	common.reset_scene()
	H = build_heights(args.seed)
	print(f"[terrain] {N}x{N} samples, height {H.min():.1f}..{H.max():.1f} m")
	H.astype("<f4").tofile(out / "height.r32")

	total_tris = 0
	for cz in range(CHUNKS):
		for cx in range(CHUNKS):
			sub = H[cz * CHUNK_CELLS: cz * CHUNK_CELLS + CHUNK_CELLS + 1, cx * CHUNK_CELLS: cx * CHUNK_CELLS + CHUNK_CELLS + 1]
			obj = grid_mesh(f"chunk_{cx}_{cz}", sub, 1, 0, 0, 0.0, True)
			total_tris += sum(len(p.vertices) - 2 for p in obj.data.polygons)
			export(obj, out / f"chunk_{cx}_{cz}.glb")
	far = grid_mesh("far", H[::FAR_STEP, ::FAR_STEP], FAR_STEP, 0, 0, 1.5, False)
	export(far, out / "far.glb")

	meta = {
		"samples": N, "spacing": SPACING, "origin": [ORIGIN, ORIGIN], "chunk_cells": CHUNK_CELLS,
		"chunks": CHUNKS, "far_sink": 1.5, "seed": args.seed,
		"water": [
			{"name": "Lake", "center": [LAKE["center"][0], LAKE["center"][1]], "radius": LAKE["radius"] + 8, "surface": LAKE["water"], "depth": 12.0},
			{"name": "Sea", "center": [0.0, 0.0], "radius": 0.0, "surface": SEA_LEVEL, "depth": 20.0},
		],
		"landmarks": {
			"monastery": [MONASTERY[0], float(H[int((MONASTERY[1] - ORIGIN) / SPACING), int((MONASTERY[0] - ORIGIN) / SPACING)]) + 0.5, MONASTERY[1]],
			"bell_peak": [BELL_PEAK[0], float(H[int((BELL_PEAK[1] - ORIGIN) / SPACING), int((BELL_PEAK[0] - ORIGIN) / SPACING)]) + 1.0, BELL_PEAK[1]],
			"lake_shore": [LAKE["center"][0] + LAKE["radius"] + 14, 0.0, LAKE["center"][1]],
			"cliff_base": [0.0, 0.0, 420.0],
		},
		"scatter": scatter(H, args.seed),
	}
	for key in ("lake_shore", "cliff_base"):
		x, _, z = meta["landmarks"][key]
		meta["landmarks"][key][1] = float(H[int((z - ORIGIN) / SPACING), int((x - ORIGIN) / SPACING)]) + 0.5
	(out / "terrain.json").write_text(json.dumps(meta, indent=1))
	n_props = sum(len(v) for v in meta["scatter"].values())
	print(f"[terrain] {CHUNKS * CHUNKS} chunks, {total_tris} tris total (LOD0), {n_props} props")


if __name__ == "__main__":
	main()
