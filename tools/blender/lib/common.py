"""Shared helpers for headless Lotium asset generation."""
from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path

import bpy
import bmesh

from lib.palette import color


def parse_args(default_out: str, default_seed: int = 1) -> argparse.Namespace:
	argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
	p = argparse.ArgumentParser()
	p.add_argument("--out", default=default_out)
	p.add_argument("--seed", type=int, default=default_seed)
	return p.parse_args(argv)


def reset_scene() -> None:
	bpy.ops.wm.read_factory_settings(use_empty=True)


def toon_material(name: str, palette_key: str, foliage: bool = False) -> bpy.types.Material:
	"""Material name prefix drives Godot import (M_Toon_ / M_Foliage_)."""
	full = f"{'M_Foliage_' if foliage else 'M_Toon_'}{name}"
	mat = bpy.data.materials.get(full) or bpy.data.materials.new(full)
	mat.use_nodes = True
	bsdf = mat.node_tree.nodes.get("Principled BSDF")
	bsdf.inputs["Base Color"].default_value = color(palette_key)
	bsdf.inputs["Roughness"].default_value = 1.0
	return mat


def new_object(name: str, bm: bmesh.types.BMesh) -> bpy.types.Object:
	mesh = bpy.data.meshes.new(name)
	bm.to_mesh(mesh)
	bm.free()
	obj = bpy.data.objects.new(name, mesh)
	bpy.context.scene.collection.objects.link(obj)
	for poly in mesh.polygons:
		poly.use_smooth = False
	return obj


def jitter_verts(bm: bmesh.types.BMesh, rng: random.Random, amount: float) -> None:
	for v in bm.verts:
		v.co.x += rng.uniform(-amount, amount)
		v.co.y += rng.uniform(-amount, amount)
		v.co.z += rng.uniform(-amount, amount)


def tri_count(obj: bpy.types.Object) -> int:
	return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def make_lod(src: bpy.types.Object, name: str, ratio: float) -> bpy.types.Object:
	dup = src.copy()
	dup.data = src.data.copy()
	dup.name = name
	bpy.context.scene.collection.objects.link(dup)
	mod = dup.modifiers.new("decimate", "DECIMATE")
	mod.decimate_type = "COLLAPSE"
	mod.ratio = ratio
	bpy.context.view_layer.objects.active = dup
	dup.select_set(True)
	bpy.ops.object.modifier_apply(modifier=mod.name)
	dup.select_set(False)
	return dup


def join(objs: list[bpy.types.Object], name: str) -> bpy.types.Object:
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		o.select_set(True)
	bpy.context.view_layer.objects.active = objs[0]
	bpy.ops.object.join()
	obj = bpy.context.view_layer.objects.active
	obj.name = name
	obj.data.name = name
	return obj


def export_glb(path: Path, objs: list[bpy.types.Object]) -> None:
	path.parent.mkdir(parents=True, exist_ok=True)
	bpy.ops.object.select_all(action="DESELECT")
	for o in objs:
		o.select_set(True)
	bpy.context.view_layer.objects.active = objs[0]
	bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
	bpy.ops.export_scene.gltf(
		filepath=str(path), export_format="GLB", use_selection=True,
		export_apply=True, export_yup=True, export_normals=True,
		export_texcoords=True, export_materials="EXPORT",
		export_animations=False, export_cameras=False, export_lights=False,
	)


def report(objs: list[bpy.types.Object], budget: dict[str, int]) -> bool:
	ok = True
	for o in objs:
		if o.type != "MESH":
			continue
		t = tri_count(o)
		limit = next((v for k, v in budget.items() if o.name.endswith(k)), None)
		status = "" if limit is None else ("OK" if t <= limit else f"OVER BUDGET ({limit})")
		if limit is not None and t > limit:
			ok = False
		print(f"[asset] {o.name:28s} tris={t:6d} {status}")
	return ok


TAU = math.tau
