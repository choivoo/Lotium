import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from model import *
import addon_utils; addon_utils.enable('cycles')
def setup(w=900, h=1100, spp=24, bg=(1, 1, 1, 1)):
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = spp; sc.cycles.use_denoising = False; sc.cycles.use_adaptive_sampling = False
    sc.cycles.max_bounces = 0; sc.cycles.transparent_max_bounces = 48; sc.cycles.pixel_filter_type = 'BLACKMAN_HARRIS'; sc.cycles.filter_width = 1.4
    sc.render.resolution_x = w; sc.render.resolution_y = h; sc.view_settings.view_transform = 'Standard'; sc.render.use_persistent_data = True
    wo = bpy.data.worlds.new('W'); sc.world = wo; wo.use_nodes = True; wo.node_tree.nodes['Background'].inputs[0].default_value = bg; return sc
def cam(target, az, el, dist, ortho=None, lens=70):
    c = bpy.data.objects.get('Cam')
    if not c: c = bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')); bpy.context.collection.objects.link(c); bpy.context.scene.camera = c
    a, e = rad(az), rad(el); d = V(math.sin(a)*math.cos(e), -math.cos(a)*math.cos(e), math.sin(e)); c.location = V(*target)+d*dist
    c.rotation_euler = Vector(-d).to_track_quat('-Z', 'Y').to_euler(); c.data.lens = lens
    if ortho: c.data.type = 'ORTHO'; c.data.ortho_scale = ortho
    else: c.data.type = 'PERSP'
def shot(path): bpy.context.scene.render.filepath = path; bpy.ops.render.render(write_still=True)
def expr(**k):
    f = bpy.data.objects['FS_Face']
    for n in ('Blink', 'Sing', 'Blush'): f.data.shape_keys.key_blocks[n].value = k.get(n, 0)
if __name__ == '__main__':
    import time; t = time.time(); O = sys.argv[1]; arm = build(); print('build', time.time()-t); setup(800, 900, 12)
    for n, tg, az, el, o in (('f', (0, 0, 2.8), 0, 0, 6.6), ('h', (0, 0, 4.75), 0, 0, 2.4), ('q', (0, .1, 4.75), 38, 4, 2.4), ('s', (0, .4, 2.8), 90, 0, 6.6)):
        cam(tg, az, el, 12, o); shot(f'{O}/{n}.png')
    print('done', time.time()-t)
