"""Faceted boulder (also a climbing rest spot). Run: tools/blender/run.sh tools/blender/assets/env/rock_boulder.py"""
from __future__ import annotations

import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

import bpy  # noqa: F401
import bmesh
from mathutils import Matrix, Vector

from lib import common

BUDGET = {"_LOD0": 400}


def main() -> None:
	args = common.parse_args("game/assets/models/environment", default_seed=11)
	rng = random.Random(args.seed)
	common.reset_scene()
	bm = bmesh.new()
	bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
	common.jitter_verts(bm, rng, 0.18)
	for v in bm.verts:
		v.co.x *= 1.5
		v.co.y *= 1.2
		v.co.z = v.co.z * 0.9 + 0.55
		if v.co.z < 0.0:
			v.co.z *= 0.3  # flat-ish base sits into the ground
	rock = common.new_object("rock_boulder_LOD0", bm)
	rock.data.materials.append(common.toon_material("Rock", "rock"))
	col_bm = bmesh.new()
	bmesh.ops.create_icosphere(col_bm, subdivisions=1, radius=1.0,
		matrix=Matrix.Diagonal(Vector((1.45, 1.15, 0.85, 1.0))) @ Matrix.Translation(Vector((0, 0, 0.6))))
	col = common.new_object("rock_boulder-convcolonly", col_bm)
	ok = common.report([rock, col], BUDGET)
	common.export_glb(Path(args.out) / "rock_boulder.glb", [rock, col])
	if not ok:
		raise SystemExit(1)


if __name__ == "__main__":
	main()
