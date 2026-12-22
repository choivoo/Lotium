"""model .blend(애니메이션 포함) + .glb 저장. 사용: export.py 출력폴더"""
from dance import *
O = sys.argv[1]; os.makedirs(O, exist_ok=True); arm = build(); P = Pose(arm); setup(1280, 800, 32); look(0, (1, 1, 1), 0); cam((0, .15, 2.95), 0, 4, 16, lens=80)
bake(P); arm.animation_data.action.name = 'Dance_Loop'; bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(f'{O}/femme_soule.blend'), compress=True)
me = [o for o in bpy.data.objects if o.type == 'MESH']; print('verts', sum(len(o.data.vertices) for o in me), 'polys', sum(len(o.data.polygons) for o in me), 'bones', len(arm.data.bones), 'meshes', len(me))
for o in me:                                                                  # GLB: 외곽선 모디파이어 제외, 기본색만
    for m in [m for m in o.modifiers if m.type == 'SOLIDIFY']: o.modifiers.remove(m)
for n, m in MATS.items():
    if n == '_ol': continue
    t = m.node_tree; t.nodes.clear(); e = t.nodes.new('ShaderNodeBsdfPrincipled'); e.inputs['Base Color'].default_value = m.diffuse_color; e.inputs['Roughness'].default_value = 1; u = t.nodes.new('ShaderNodeOutputMaterial'); t.links.new(e.outputs[0], u.inputs[0])
bpy.ops.export_scene.gltf(filepath=os.path.abspath(f'{O}/femme_soule.glb'), export_format='GLB', export_animations=True, export_cameras=False)
