"""Low-poly tiered pine for high ground. Run: tools/blender/run.sh tools/blender/assets/env/tree_pine.py"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

import bpy  # noqa: F401
import bmesh
from mathutils import Matrix, Vector

from lib import common

BUDGET = {"_LOD0": 600}


def cone(rng: random.Random, base_z: float, height: float, radius: float, segs: int) -> bmesh.types.BMesh:
	bm = bmesh.new()
	bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=radius, radius2=0.0, depth=height,
		matrix=Matrix.Translation(Vector((0, 0, base_z + height * 0.5))))
	for v in bm.verts:
		if v.co.z < base_z + 0.01:
			a = math.atan2(v.co.y, v.co.x)
			r = radius * (1.0 + 0.12 * math.sin(a * 3 + rng.uniform(0, 6)))
			v.co.x, v.co.y = math.cos(a) * r, math.sin(a) * r
			v.co.z += rng.uniform(-0.12, 0.05)
	return bm


def main() -> None:
	args = common.parse_args("game/assets/models/environment", default_seed=7)
	rng = random.Random(args.seed)
	common.reset_scene()
	trunk_bm = bmesh.new()
	bmesh.ops.create_cone(trunk_bm, cap_ends=True, segments=6, radius1=0.24, radius2=0.12, depth=2.2,
		matrix=Matrix.Translation(Vector((0, 0, 1.1))))
	trunk = common.new_object("trunk", trunk_bm)
	trunk.data.materials.append(common.toon_material("Bark", "bark"))
	tiers = []
	keys = ["leaf_dark", "leaf_mid", "leaf_dark", "leaf_mid"]
	for i, (z, h, r) in enumerate([(1.3, 2.4, 1.9), (2.6, 2.2, 1.5), (3.8, 2.0, 1.1), (4.9, 1.7, 0.7)]):
		o = common.new_object(f"tier_{i}", cone(rng, z, h, r, 8))
		k = keys[i]
		o.data.materials.append(common.toon_material(k.replace("leaf_", "Leaf").title().replace("_", ""), k, foliage=True))
		tiers.append(o)
	lod0 = common.join([trunk, *tiers], "tree_pine_LOD0")
	col_bm = bmesh.new()
	bmesh.ops.create_cone(col_bm, cap_ends=True, segments=6, radius1=0.26, radius2=0.26, depth=3.0,
		matrix=Matrix.Translation(Vector((0, 0, 1.5))))
	col = common.new_object("tree_pine-convcolonly", col_bm)
	ok = common.report([lod0, col], BUDGET)
	common.export_glb(Path(args.out) / "tree_pine.glb", [lod0, col])
	if not ok:
		raise SystemExit(1)


if __name__ == "__main__":
	main()
