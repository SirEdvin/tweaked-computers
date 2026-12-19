"""Render the selected Blender scene at 128 px/tile. Run with Blender 4.0.2."""
import json
import math
from pathlib import Path
import bpy

art = Path(__file__).resolve().parent
model = art.parent / 'extra-artifacts/programmable-drones/06-10/08-Rookery.blend'
bpy.ops.wm.open_mainfile(filepath=str(model), load_ui=False)
scene = bpy.context.scene
scene.camera.location = (0, -60, 60)
roles = {'Station': 'drone_station', 'Dock': 'drone_dock', 'Worker': 'drone'}
assert not bpy.data.libraries and all(scene.objects[name].children for name in roles)

# Convert Blender +Y north to Factorio +Y south before projecting each wire.
contacts = {}
for color in ('red', 'green'):
    cap = scene.objects[color + ' / Barrel']
    assert cap.parent.name == 'Station'
    x, y, z = cap.location
    contacts[color] = [round(x, 4), round(-y, 4), round(z, 4)]
(art / 'rookery-contacts.json').write_text(json.dumps(contacts, indent=2) + '\n')


def fit_pipe(role):
    root = scene.objects[role]
    # Replace the concept's narrow four-piece stub, not the feed under the deck.
    stub = [o for o in root.children if o.location.y > 1.1 and o.location.x == 0
            and abs(o.location.z - .27) < .001]
    assert len(stub) == 4 and all('Barrel' in o.name for o in stub)
    for part in stub:
        bpy.data.objects.remove(part, do_unlink=True)

    def cylinder(y, radius, length, material, x=0, z=0, sides=24):
        bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=length)
        part = bpy.context.object
        part.name = 'Manifold / ' + material
        part.users_collection[0].objects.unlink(part)
        bpy.data.collections[role].objects.link(part)
        part.parent = root
        part.location = (x, y, z)
        part.rotation_euler.x = math.pi / 2
        part.data.materials.append(bpy.data.materials[material])
        bevel = part.modifiers.new('Worn rim', 'BEVEL')
        bevel.width = min(.012, length / 4)
        bevel.segments = 2

    # Pipe art straddles the floor line. The mating face is at the 3x3 tile edge.
    cylinder(1.02, .38, .24, 'cast', z=.13)
    cylinder(1.26, .30, .44, 'nickel')
    cylinder(1.33, .34, .06, 'oxide')
    cylinder(1.42, .385, .14, 'bruised')
    cylinder(1.49, .35, .055, 'rub')
    cylinder(1.52, .265, .02, 'void')
    for i in range(10):
        a = i * math.tau / 10
        cylinder(1.41, .042, .22, 'rub', .345 * math.cos(a), .345 * math.sin(a), 6)


for building in ('Station', 'Dock'):
    fit_pipe(building)

stretch = bpy.data.objects.new('Tile projection', None)
scene.collection.objects.link(stretch)
stretch.scale.y = math.sqrt(2)
bpy.ops.mesh.primitive_plane_add(size=16)
plane = bpy.context.object
plane.is_shadow_catcher = True
for role, kind in roles.items():
    for name in roles:
        bpy.data.collections[name].hide_render = name != role
    root = scene.objects[role]
    root.parent = stretch
    root.location = (0, 0, 0)
    tiles = 3 if role == 'Worker' else 6
    scene.camera.data.ortho_scale = tiles
    scene.render.resolution_x = scene.render.resolution_y = 128 * tiles
    directions = ('north', 'east', 'south', 'west')
    if role == 'Worker':
        directions = ('north', 'ne', 'east', 'se', 'south', 'sw', 'west', 'nw')
    for i, direction in enumerate(directions):
        root.rotation_euler.z = -i * math.tau / len(directions)
        for layer in ('body', 'shadow'):
            plane.hide_render = layer == 'body'
            for part in root.children:
                part.visible_camera = layer == 'body'
            scene.cycles.samples = 24 if layer == 'body' else 12
            scene.render.filepath = str(art / 'renders' / f'{kind}-{direction}-{layer}.png')
            bpy.ops.render.render(write_still=True)
