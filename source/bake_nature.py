"""Blender source for the coastline scans, and the baked fir canopy used at distance.
Run with blender --background --factory-startup --python bake_nature.py -- <asset_id> ...
"""
import bpy, math, sys, json
from pathlib import Path
from mathutils import Vector
base=Path(__file__).resolve().parent
out=base.parent/'game'/'assets'/'env'
def init(m):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=str(base/'downloads'/m/(m+'.gltf')), merge_vertices=False)
    obs=sorted([a for a in scene.objects if a.type=='MESH'],key=lambda x:x.location.x)
    for o in obs: print(o.name,tuple(o.dimensions))
    return scene,obs
def scan(m,target):
    scene,obs=init(m)
    obj=obs[0]
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active=obj
    if target:
        mod=obj.modifiers.new("Game mesh","DECIMATE")
        mod.ratio=min(1.0,target/len(obj.data.polygons))
        mod.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    print('Final',obj.name,len(obj.data.polygons),flush=True)
    bpy.ops.export_scene.gltf(filepath=str(out/(m+'.glb')),export_format="GLB",use_selection=True,export_animations=False,export_yup=True)
def bake(m,num,height,width):
    scene,obs=init(m)
    for mask in (base/'downloads'/m/'textures').glob('*alpha_1k.png'):
        slot=mask.name.replace(m+'_','').split('alpha')[0].strip('_')
        data=bpy.data.images.load(str(mask))
        data.colorspace_settings.name='Non-Color'
        for mat in bpy.data.materials:
            if not mat.use_nodes or slot and slot not in mat.name.lower():continue
            nt=mat.node_tree
            bs=next((node for node in nt.nodes if node.type=='BSDF_PRINCIPLED'),None)
            if bs:
                tex=nt.nodes.new('ShaderNodeTexImage')
                tex.image=data
                nt.links.new(tex.outputs['Color'],bs.inputs['Alpha'])
                print('Cutout:',mat.name,data.name,flush=True)
    if m in ['wild_rooibos_bush','grass_medium_02','grass_bermuda_01','shrub_02']:
        obs.sort(key=lambda o:o.dimensions.z,reverse=True)
    scene.render.engine='CYCLES'
    prefs=bpy.context.preferences.addons['cycles'].preferences
    try:
        prefs.compute_device_type='OPTIX'
        prefs.get_devices()
        for d in prefs.devices:d.use=d.type=='OPTIX'
        scene.cycles.device='GPU'
    except Exception as e:print(e)
    scene.cycles.samples=16
    scene.cycles.transparent_max_bounces=32
    scene.cycles.max_bounces=2
    scene.cycles.use_denoising=True
    scene.render.resolution_percentage=100
    scene.render.resolution_x=width
    scene.render.resolution_y=height
    scene.render.film_transparent=True
    scene.render.image_settings.file_format='PNG'
    scene.render.image_settings.color_mode='RGBA'
    scene.view_settings.view_transform='Standard'
    scene.world=bpy.data.worlds.new('Sky bounce')
    scene.world.color=(.79,.87,.98)
    sun=bpy.data.lights.new('Rim','SUN')
    sun.energy=4.3
    sun.angle=math.radians(9)
    sun.color=(1,.82,.56)
    key=bpy.data.objects.new('RimLight',sun)
    scene.collection.objects.link(key)
    key.rotation_euler=Vector((1,-.25,-.62)).to_track_quat('-Z','Y').to_euler()
    cam=bpy.data.cameras.new("Orthographic")
    camera=bpy.data.objects.new("Camera",cam)
    scene.collection.objects.link(camera)
    cam.type='ORTHO'
    camera.rotation_euler=(math.pi/2,0,0)
    scene.camera=camera
    for i,o in enumerate(obs[:num]):
        for y in obs:y.hide_render=(y!=o)
        o.location=(0,0,0)
        bpy.context.view_layer.update()
        bb=[o.matrix_world@Vector(v) for v in o.bound_box]
        top=max(p.z for p in bb)
        bottom=min(p.z for p in bb)
        cam.ortho_scale=max((top-bottom)*1.035,(max(v.x for v in bb)-min(v.x for v in bb))*1.02*height/width)*max(1,width/height)
        camera.location=((max(p.x for p in bb)+min(p.x for p in bb))/2,-55,(top+bottom)*.5)
        scene.render.filepath=str(out/(m+'_'+str(i)+'.png'))
        print('Bake',scene.render.filepath,top,bottom,cam.ortho_scale,flush=True)
        bpy.ops.render.render(write_still=True)
if __name__=='__main__':
    for a in sys.argv[sys.argv.index('--')+1:]:
        if a=='fir_tree_01':bake(a,3,1536,640)
        elif a=='fir_sapling_medium':bake(a,2,1024,576)
        elif a=='island_tree_01':bake(a,1,1024,1088)
        elif a in ['shrub_01','shrub_02','wild_rooibos_bush','fern_02','grass_bermuda_01']:bake(a,1,704,960)
        elif a in ['shrub_03','shrub_04','grass_medium_02']:bake(a,1,512,640)
        else:scan(a,{'namaqualand_boulder_06':2200,'coast_rocks_03':11000,'coastal_cliff_02':16000,'coastal_cliff_01':12000}[a])
