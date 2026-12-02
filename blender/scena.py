"""Zkušební scéna pro E0: korková podložka na dřevěném stole, dráha kamery řízená průběhem 0..1.

Spuštění: python scena.py <sada: pc|tel> <od> <do> <pocet> [vzorky]
Vykreslí snímky od..do (včetně) z celkového počtu `pocet` do složky render/<sada>/.
"""
import bpy, math, sys, time, os
from mathutils import Vector

sada, od, do, pocet = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4])
vzorky = int(sys.argv[5]) if len(sys.argv) > 5 else 8

bpy.ops.wm.read_factory_settings(use_empty=True)
s = bpy.context.scene
s.render.engine = 'CYCLES'
s.cycles.device = 'CPU'
s.cycles.samples = vzorky
s.cycles.use_denoising = True
s.cycles.denoiser = 'OPENIMAGEDENOISE'
s.cycles.max_bounces = 4
s.render.use_persistent_data = True
s.view_settings.view_transform = 'AgX'
if sada == 'pc':
    s.render.resolution_x, s.render.resolution_y = 1600, 900
else:
    s.render.resolution_x, s.render.resolution_y = 720, 1280
s.render.image_settings.file_format = 'PNG'


def uzel(strom, typ, **vlastnosti):
    n = strom.nodes.new(typ)
    for k, v in vlastnosti.items():
        setattr(n, k, v)
    return n


def material_korek():
    m = bpy.data.materials.new('korek'); m.use_nodes = True
    t = m.node_tree; b = t.nodes['Principled BSDF']
    sum = uzel(t, 'ShaderNodeTexNoise'); sum.inputs['Scale'].default_value = 90; sum.inputs['Detail'].default_value = 8
    vor = uzel(t, 'ShaderNodeTexVoronoi'); vor.inputs['Scale'].default_value = 140
    mix = uzel(t, 'ShaderNodeMix', data_type='RGBA'); mix.inputs[0].default_value = 0.5
    ramp = uzel(t, 'ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (0.28, 0.15, 0.07, 1)
    ramp.color_ramp.elements[1].color = (0.74, 0.52, 0.31, 1)
    t.links.new(sum.outputs['Fac'], mix.inputs[6]); t.links.new(vor.outputs['Distance'], mix.inputs[7])
    t.links.new(mix.outputs[2], ramp.inputs['Fac']); t.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
    bump = uzel(t, 'ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.6
    t.links.new(vor.outputs['Distance'], bump.inputs['Height']); t.links.new(bump.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value = 0.9
    return m


def material_drevo():
    m = bpy.data.materials.new('drevo'); m.use_nodes = True
    t = m.node_tree; b = t.nodes['Principled BSDF']
    vl = uzel(t, 'ShaderNodeTexWave', wave_type='BANDS'); vl.inputs['Scale'].default_value = 3
    vl.inputs['Distortion'].default_value = 6; vl.inputs['Detail'].default_value = 6
    ramp = uzel(t, 'ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = (0.16, 0.08, 0.035, 1)
    ramp.color_ramp.elements[1].color = (0.42, 0.24, 0.12, 1)
    t.links.new(vl.outputs['Fac'], ramp.inputs['Fac']); t.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = 0.55
    return m


def material(nazev, barva, drsnost):
    m = bpy.data.materials.new(nazev); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*barva, 1); b.inputs['Roughness'].default_value = drsnost
    return m


# Stůl
bpy.ops.mesh.primitive_plane_add(size=14, location=(0, 0, 0))
bpy.context.object.data.materials.append(material_drevo())
# Řezací podložka
bpy.ops.mesh.primitive_cube_add(size=1, location=(0.6, 0.3, 0.01)); p = bpy.context.object
p.scale = (2.6, 1.8, 0.01); p.data.materials.append(material('podlozka', (0.09, 0.22, 0.13), 0.7))
# Korková podložka
bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=0.06, vertices=128, location=(0, 0, 0.05))
korek = bpy.context.object; korek.data.materials.append(material_korek())
bpy.ops.object.modifier_add(type='BEVEL'); korek.modifiers['Bevel'].width = 0.01; korek.modifiers['Bevel'].segments = 3
bpy.ops.object.shade_smooth()
# Tužka a hrnek – kvůli členitosti obrazu
bpy.ops.mesh.primitive_cylinder_add(radius=0.025, depth=1.2, vertices=6, location=(1.3, -0.4, 0.045), rotation=(0, math.radians(90), math.radians(25)))
bpy.context.object.data.materials.append(material('tuzka', (0.85, 0.55, 0.08), 0.5))
bpy.ops.mesh.primitive_cylinder_add(radius=0.32, depth=0.75, vertices=64, location=(-1.4, 0.9, 0.375))
bpy.context.object.data.materials.append(material('hrnek', (0.82, 0.8, 0.74), 0.25))

# Světla: teplé boční plošné + slabé protisvětlo
bpy.ops.object.light_add(type='AREA', location=(3.2, -2.4, 3.0)); l = bpy.context.object
l.data.energy = 650; l.data.size = 2.5; l.data.color = (1.0, 0.82, 0.62)
l.rotation_euler = (math.radians(48), 0, math.radians(53))
bpy.ops.object.light_add(type='AREA', location=(-3, 3, 2)); l2 = bpy.context.object
l2.data.energy = 120; l2.data.size = 4; l2.data.color = (0.7, 0.8, 1.0)
l2.rotation_euler = (math.radians(-55), 0, math.radians(-135))
w = bpy.data.worlds.new('svet'); s.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.012, 0.01, 0.008, 1)

# Kamera a cíl
bpy.ops.object.empty_add(location=(0, 0, 0)); cil = bpy.context.object
bpy.ops.object.camera_add(); kam = bpy.context.object; s.camera = kam
c = kam.constraints.new('TRACK_TO'); c.target = cil; c.track_axis = 'TRACK_NEGATIVE_Z'; c.up_axis = 'UP_Y'
kam.data.lens = 35 if sada == 'pc' else 28


def hladce(t):
    return t * t * (3 - 2 * t)


def kamera_v(t):
    """Průběh 0..1: shora nad stolem → nízko u hrany podložky, kamera obkrouží kus kruhu."""
    u = hladce(t)
    uhel = math.radians(-90 + 140 * u)
    vzdal = 5.2 - 3.6 * u
    vyska = 5.0 - 4.65 * u
    poz = Vector((math.cos(uhel) * vzdal * (0.15 + 0.85 * u), math.sin(uhel) * vzdal * (0.15 + 0.85 * u), vyska))
    cil_poz = Vector((0.0, 0.0, 0.05 * u))
    return poz, cil_poz


os.makedirs(f'render/{sada}', exist_ok=True)
start = time.time()
for i in range(od, do + 1):
    t = i / (pocet - 1)
    poz, cpoz = kamera_v(t)
    kam.location = poz; cil.location = cpoz
    korek.rotation_euler = (0, 0, math.radians(35 * t))
    s.render.filepath = f'render/{sada}/f_{i:04d}.png'
    bpy.ops.render.render(write_still=True)
n = do - od + 1
print('SEC_PER_FRAME', sada, round((time.time() - start) / n, 2))
