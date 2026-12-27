"""Gera as cenas editáveis da travessia do Ocaso e dos desafios extras dos Jardins.

Rode na raiz do projeto: python3 procedural/build_adventure.py
As cenas podem ser ajustadas no editor. Rodar de novo substitui esses ajustes.
"""
import math
import random

EXP = "res://worlds/world_01/level_01/expansion/"
ADV = "res://environment/adventure/"
RES = {
    "Island": EXP + "FloatingPlatform.tscn", "Moving": EXP + "MovingPlatform.tscn",
    "Falling": "res://environment/movement/falling_platform.gd",
    "Checkpoint": EXP + "Checkpoint.tscn", "Crate": EXP + "SurpriseCrate.tscn",
    "Heart": EXP + "RecoveryHeart.tscn", "Lantern": ADV + "LanternBlock.tscn",
    "Spring": ADV + "SpringFlower.tscn", "Switch": ADV + "SunSwitch.tscn",
    "Echo": ADV + "EchoPlatform.tscn", "Avalanche": ADV + "Avalanche.tscn",
    "Hopper": "res://enemies/variants/Hopper.tscn", "Crawler": "res://enemies/mushroom/Mushroom.tscn",
    "Shell": "res://enemies/variants/StoneShell.tscn",
    "Flyer": "res://enemies/variants/flyer.tscn", "Coin": "res://collectibles/Coin.tscn",
    "Gold": "res://collectibles/Sunstone.tscn", "Cannon": "res://collectibles/cannon/Cannon.tscn",
    "Burrow": ADV + "Burrow.tscn", "Medal": "res://collectibles/SunMedal.tscn",
    "Comet": "res://collectibles/items/CometCarrot.tscn",
    "Stone": "res://shaders/dusk_stone.gdshader", "Cloud": "res://shaders/cloud.gdshader",
    "Horizon": "res://environment/Horizon.glb", "Arch": "res://environment/Arch.glb",
    "Pillar": "res://environment/Pillar.glb", "Maple": "res://environment/Maple.glb",
}


def num(value):
    return f"{value:.4g}" if abs(value) < 1000 else str(value)


def vec(*values):
    return f"Vector{len(values)}({', '.join(num(v) for v in values)})"


class Scene:
    def __init__(self, root):
        self.root, self.used, self.subs, self.nodes, self.names = root, [], [], [], set()

    def use(self, key):
        if key not in self.used:
            self.used.append(key)
        return f'ExtResource("{key}")'

    def sub(self, kind, name, body):
        self.subs.append(f'[sub_resource type="{kind}" id="{name}"]\n{body}\n')
        return f'SubResource("{name}")'

    def node(self, name, scene=None, at=None, parent=".", kind="Node3D", groups=(), **props):
        base, index = name, 2
        while (parent, name) in self.names:
            name, index = f"{base}{index}", index + 1
        self.names.add((parent, name))
        head = f'[node name="{name}" parent="{parent}"'
        head += f" instance={self.use(scene)}" if scene else f' type="{kind}"'
        if groups:
            head += " groups=[" + ", ".join(f'"{g}"' for g in groups) + "]"
        lines = [head + "]"]
        if at is not None:
            lines.append(f"position = {vec(*at, *([0] * (3 - len(at))))}")
        lines += [f"{key} = {value}" for key, value in props.items()]
        self.nodes.append("\n".join(lines) + "\n")
        return name if parent == "." else f"{parent}/{name}"

    def island(self, name, left, right, y, height=3.4, depth=4.0, parent="."):
        return self.node(name, "Island", ((left + right) / 2, y), parent,
                         dimensions=vec(right - left, height, depth), meadow="true")

    def enemy(self, kind, name, x, y, reach, **props):
        self.node(name, kind, (x, y), limits=vec(x - reach, x + reach), **props)

    def lantern(self, name, x, floor, coins=1, prize=None, parent="."):
        extra = {"prize": self.use(prize)} if prize else {"coins": coins}
        self.node(name, "Lantern", (x, floor + 2.75), parent, **extra)

    def coins(self, name, points, parent="."):
        for x, y in points:
            self.node(name, "Coin", (x, y), parent)

    def medal(self, number, x, y):
        self.node(f"SunMedal{number}", "Medal", (x, y), medal_id=f'"sol_{number}"')

    def block(self, name, left, right, bottom, top, material, depth=3.0, z=0.0, solid=True, shadow=True):
        size = f"Vector3({num(right - left)}, {num(top - bottom)}, {num(depth)})"
        body = self.node(name, at=((left + right) / 2, (top + bottom) / 2, z), kind="StaticBody3D" if solid else "Node3D")
        mesh = self.sub("BoxMesh", name + "Mesh", f"size = {size}\nmaterial = {material}")
        self.node("Mesh", parent=body, kind="MeshInstance3D", mesh=mesh, **({} if shadow else {"cast_shadow": 0}))
        if solid:
            shape = self.sub("BoxShape3D", name + "Shape", f"size = {size}")
            self.node("Collision", parent=body, kind="CollisionShape3D", shape=shape)

    def room(self, center, tint, dark):
        """A closed burrow, 14 m wide, far to the left of the level."""
        earth = self.sub("ShaderMaterial", "RoomEarth", f'shader = {self.use("Stone")}\nshader_parameter/tint = Color({tint}, 1)')
        far = self.sub("ShaderMaterial", "RoomShade", f'shader = {self.use("Stone")}\nshader_parameter/tint = Color({dark}, 1)')
        a, b = center - 7, center + 7
        self.block("RoomFloor", a - 3, b + 3, -3, 0, earth)
        self.block("RoomRoof", a - 3, b + 3, 6.4, 10, earth, shadow=False)
        self.block("RoomLeft", a - 3, a, 0, 6.4, earth)
        self.block("RoomRight", b, b + 3, 0, 6.4, earth)
        self.block("RoomBack", a - 3, b + 3, -3, 10, far, depth=.5, z=-2.2, solid=False)
        return earth

    def burrows(self, entry, exit, center):
        middle = vec(center, 0, 0)
        self.node("BurrowIn", "Burrow", entry, destination='NodePath("../RoomEntry")')
        self.node("RoomEntry", "Burrow", (center - 5.9, 0), destination='NodePath("../BurrowIn")', room="true", room_center=middle)
        self.node("RoomExit", "Burrow", (center + 5.9, 0), destination='NodePath("../BurrowOut")', room="true", room_center=middle)
        self.node("BurrowOut", "Burrow", exit, destination='NodePath("../RoomExit")')

    def write(self, path):
        kinds = {"tscn": "PackedScene", "glb": "PackedScene", "gd": "Script", "gdshader": "Shader"}
        out = ["[gd_scene format=3]\n"]
        out += [f'[ext_resource type="{kinds[RES[k].rsplit(".", 1)[1]]}" path="{RES[k]}" id="{k}"]' for k in self.used]
        out += ["", *self.subs, f'[node name="{self.root}" type="Node3D"]\n', *self.nodes]
        open(path, "w").write("\n".join(out))


def arc(start, angle, speed, count):
    """Points on a guided cannon flight at the player's chest height."""
    points = []
    for index in range(1, count + 1):
        t = .16 + index * .13
        points.append((start[0] + speed * math.cos(math.radians(angle)) * t,
                       start[1] + .7 + speed * math.sin(math.radians(angle)) * t - 11.5 * t * t))
    return points


def garden():
    s = Scene("Adventure")
    s.lantern("StartLantern", 12.3, .65, 3)
    s.node("SunSwitch", "Switch", (56.4, 2.3), path='NodePath("../SunPath")', duration=9.0)
    s.node("SunPath")
    for x, y in ((58.9, 4.4), (61.5, 5.6), (64.1, 6.8)):
        s.node("Step", "Echo", (x, y), "SunPath")
        s.coins("StepCoin", [(x - .5, y + .8), (x + .5, y + .8)], "SunPath")
    s.lantern("BigLantern", 64.1, 6.8, 8, parent="SunPath")
    s.enemy("Hopper", "TempleHopper", 65.2, 2.3, 1.2)
    s.node("MeadowSpring", "Spring", (67.3, 2.3))
    s.coins("SpringCoin", [(67.7, 4.7), (68.6, 5.7), (69.6, 6.0), (70.6, 5.7), (71.5, 4.7)])
    s.lantern("CorridorLantern", 177.4, 3.45, prize="Comet")
    s.burrows((75.9, 2.3), (94.2, 2.3), -60)
    earth = s.room(-60, "0.66, 0.45, 0.28", "0.27, 0.17, 0.12")
    s.block("CoinLedge", -62.6, -57.4, 1.75, 2.1, earth, 2.0)
    s.node("RoomSpring", "Spring", (-55.9, 0), launch_speed=11.5)
    s.coins("RoomCoin", [(-63.4 + i * .85, .7) for i in range(8)] + [(-62.2 + i * .85, 2.8) for i in range(6)])
    s.lantern("RoomLantern", -64.2, 0, 6)
    s.medal(1, 32.0, 3.7)
    s.medal(2, -60.0, 4.5)
    s.medal(3, 112.0, 5.1)
    s.medal(4, 142.9, 11.2)
    s.medal(5, 199.6, 6.3)
    for x in (181.9, 183.3, 184.7):
        s.enemy("Crawler", "RollLine", x, 2.73, .3, speed=.4)
    s.lantern("EntranceLantern", 188.4, 2.73, 5)
    s.lantern("GuardianLantern", 210.4, 3.9, prize="Heart")
    s.enemy("Shell", "BowlingShell", 177.7, 3.45, .15, chase_margin=.3)
    s.write("worlds/world_01/level_01/expansion/Adventure.tscn")


def dusk_path():
    s = Scene("DuskPath")
    stone = s.sub("ShaderMaterial", "RoofStone",
                  f'shader = {s.use("Stone")}\nshader_parameter/tint = Color(0.52, 0.4, 0.6, 1)')
    # Lantern garden and Sun Switch.
    s.island("LanternGarden", 50.5, 61.5, 2.82)
    s.lantern("Lantern", 53.1, 2.82, 1)
    s.lantern("Lantern", 54.0, 2.82, 5)
    s.lantern("CometLantern", 54.9, 2.82, prize="Comet")
    s.burrows((60.8, 2.82), (82.2, 3.2), -60)
    earth = s.room(-60, "0.5, 0.4, 0.68", "0.17, 0.13, 0.27")
    s.node("RoomSwitch", "Switch", (-63.6, 0), path='NodePath("../RoomPath")', duration=7.0)
    s.node("RoomPath")
    for x, y in ((-61.4, 1.9), (-58.8, 3.1)):
        s.node("RoomStep", "Echo", (x, y), "RoomPath")
        s.coins("RoomCoin", [(x - .5, y + .7), (x + .5, y + .7)], "RoomPath")
    for i in range(5):
        s.node("RoomGold", "Gold", (-61.8 + i * 1.1, .75))
    s.enemy("Hopper", "RoomHopper", -59.2, 0, 2.2)
    s.lantern("RoomLantern", -56.2, 0, 6)
    s.medal(1, 18.9, 4.2)
    s.medal(2, -56.7, 4.4)
    s.medal(3, 98.8, 12.7)
    s.medal(4, 125.0, 11.7)
    s.medal(5, 181.4, 9.7)
    for x in (56.6, 58.0, 59.4):
        s.enemy("Crawler", "RollLine", x, 2.82, .3, speed=.4)
    s.island("SwitchIsland", 63.2, 69.1, 2.82)
    s.node("SwitchCheckpoint", "Checkpoint", (64.4, 3.27))
    s.node("SunSwitch", "Switch", (67.6, 2.82), path='NodePath("../SunPath")', duration=8.0)
    s.node("SunPath")
    for x, y in ((71.2, 3.3), (74.0, 4.1), (76.8, 3.9), (79.6, 3.4)):
        s.node("Step", "Echo", (x, y), "SunPath")
        s.coins("StepCoin", [(x, y + .8)], "SunPath")
    # Twilight climb.
    s.island("SpringIsland", 81.2, 90.0, 3.2)
    s.lantern("ClimbLantern", 84.1, 3.2, prize="Heart")
    s.enemy("Hopper", "ClimbHopper", 84.8, 3.2, 1.9)
    s.node("ClimbSpring", "Spring", (88.9, 3.2), launch_speed=14.0)
    s.coins("ClimbCoin", [(89.2, 5.0), (89.8, 6.4), (90.5, 7.6)])
    s.island("ClimbLedge", 90.4, 93.2, 6.6, 1.8, 3.0)
    s.node("ClimbLift", "Moving", (95.5, 8.0), dimensions=vec(2.3, 1.2, 3), travel=vec(0, 1.1, 0), period=4.4)
    s.island("ClimbRest", 97.6, 100.0, 9.4, 1.8, 3.0)
    s.node("ClimbFlyer", "Flyer", (98.8, 11.4), amplitude=vec(1.1, .3))
    shape = s.sub("BoxShape3D", "FallSensor", "size = Vector3(2, 0.32, 1.5)")
    for index, (x, y) in enumerate(((101.6, 9.9), (104.0, 10.3))):
        name = s.node("FallStep", "Moving", (x, y), script=s.use("Falling"), dimensions=vec(1.7, .85, 2.0))
        s.node("Sensor", at=(0, .14), parent=name, kind="Area3D", collision_layer=0)
        s.node("Collision", parent=name + "/Sensor", kind="CollisionShape3D", shape=shape)
    # Avalanche run.
    s.island("BoulderPerch", 102.5, 105.0, 14.6, 1.5, 2.6)
    s.island("RunStart", 105.6, 115.4, 10.6)
    s.node("RunCheckpoint", "Checkpoint", (107.2, 11.05))
    s.enemy("Crawler", "RunCrawler", 113.6, 10.6, .4, speed=.5)
    s.island("RunDrop", 115.2, 124.0, 9.5)
    s.node("RunCrate", "Crate", (118.6, 9.5))
    for x in (120.9, 122.3):
        s.enemy("Crawler", "RunCrawler", x, 9.5, .3, speed=.4)
    s.island("RunTunnel", 125.9, 136.0, 8.5)
    s.node("TunnelRoof", kind="StaticBody3D", at=(130.6, 9.79))
    roof = s.sub("BoxMesh", "RoofMesh", f"size = Vector3(5, 0.38, 2.6)\nmaterial = {stone}")
    shape = s.sub("BoxShape3D", "RoofShape", "size = Vector3(5, 0.38, 2.6)")
    s.node("Mesh", parent="TunnelRoof", kind="MeshInstance3D", mesh=roof)
    s.node("Collision", parent="TunnelRoof", kind="CollisionShape3D", shape=shape)
    for x in (129.6, 131.2):
        s.enemy("Crawler", "RunCrawler", x, 8.5, .3, speed=.4)
    s.island("RunEnd", 137.9, 147.0, 7.3)
    s.node("RunCrate", "Crate", (140.6, 7.3))
    s.enemy("Hopper", "RunHopper", 143.8, 7.3, 1.5)
    run = [(126.6, 9.3), (127.4, 9.3), (136.8, 9.6), (145.6, 8.1), (146.4, 8.1), (148.1, 8.9)]
    s.coins("RunCoin", [(111, 11.4), (112, 11.4), (116.5, 10.3), *run])
    route = [103.7, 14.6, 105.0, 14.6, 105.2, 10.6, 115.3, 10.6, 115.8, 9.5, 124.0, 9.5, 126.0, 8.5,
             127.5, 8.5, 128.2, 9.98, 133.1, 9.98, 133.8, 8.5, 136.0, 8.5, 137.9, 7.3, 147.3, 7.3]
    s.node("Avalanche", "Avalanche", route=f"PackedVector2Array({', '.join(map(num, route))})",
           trigger_x=110.2, finish_x=149.2, speed=4.4)
    # Cannon constellation.
    s.island("SafeIsland", 149.2, 156.2, 6.6)
    s.node("SafeCheckpoint", "Checkpoint", (150.7, 7.05))
    s.lantern("SafeLantern", 152.7, 6.6, prize="Heart")
    shots = [("FirstCannon", 155.0, 7.22, 50, 0), ("SecondCannon", 164.3, 7.7, 60, .4), ("ThirdCannon", 172.1, 8.1, 46, .4)]
    for index, (name, x, y, angle, delay) in enumerate(shots):
        if index:
            s.island(name + "Base", x - 1.1, x + 1.1, y - .62, 1.5, 2.2)
        s.node(name, "Cannon", (x, y), launch_speed=15.0, fixed_angle=float(angle), auto_fire=float(delay))
        s.coins("StarCoin", arc((x, y), angle, 15, 6))
    # Guardian antechamber.
    s.island("Antechamber", 178.8, 187.6, 6.4)
    s.lantern("GuardianLantern", 184.4, 6.4, prize="Heart")
    s.coins("HallCoin", [(186 + i, 7.2) for i in range(2)])
    s.enemy("Shell", "SpringShell", 87, 3.2, .4)
    s.write("worlds/world_01/level_02/sections/DuskPath.tscn")


def dusk_sky():
    rng = random.Random(7)
    s = Scene("DuskSky")
    plane = s.sub("QuadMesh", "Plane", "size = Vector2(1, 1)")
    cloud = s.sub("ShaderMaterial", "CloudColor",
                  f'shader = {s.use("Cloud")}\nshader_parameter/light_color = Color(1, 0.62, 0.5, 1)')
    for index in range(34):
        far = index % 3 == 0
        depth = rng.uniform(-46, -36) if far else rng.uniform(-28, -17)
        s.node("Cloud", kind="MeshInstance3D", at=(-20 + index * 7.0 + rng.uniform(-2, 2), rng.uniform(-6, 17), depth),
               mesh=plane, material_override=cloud, cast_shadow=0,
               scale=vec(rng.uniform(8, 15), rng.uniform(2.6, 4.4), 1))
    for index in range(17):
        x, y, z = -8 + index * 13.0 + rng.uniform(-3, 3), rng.uniform(-1, 9), rng.uniform(-27, -14)
        scale = rng.uniform(.7, 1.25)
        name = s.node("FarIsland", "Horizon", (x, y, z), scale=vec(scale, scale, scale))
        prop = ("Arch", "Pillar", "Maple")[index % 3]
        s.node(prop, prop, (rng.uniform(-1.4, 1.4), 0, 0), name)
    s.write("worlds/world_01/level_02/sections/DuskSky.tscn")


garden()
dusk_path()
dusk_sky()
