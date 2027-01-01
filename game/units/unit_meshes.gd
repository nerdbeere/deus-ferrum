class_name UnitMeshes
## Low poly models of all units and structures. They face +X. Saints and buildings are a
## `Rig`; the others are colored and moved by `unit.gdshader`.

const FORWARD := Vector3(0, 0, -90)

# Which way a part moves; `unit.gdshader` reads this from UV.x.
const BODY := 0.0
const LEFT_LEG := -1.0
const RIGHT_LEG := 1.0
const UPPER := 2.0
const CANNON := 3.0
## Lugs of a track, which run along with the ground.
const TRACK := 4.0
## Wings that beat.
const WING := 5.0
## Between two lugs of a track; `unit.gdshader` has the same number.
const LUG := 0.25


## Units with joints; `null` for all others.
static func rig(kind: int) -> Rig:
	match kind:
		GameSim.KILN:
			return KilnMesh.build()
		GameSim.SHRIKE:
			return ShrikeMesh.build()
		GameSim.PARAGON:
			return ParagonMesh.build()
		GameSim.BARROW:
			return BarrowMesh.build()
		GameSim.TEMPEST:
			return TempestMesh.build()
		GameSim.TOLL:
			return TollMesh.build()
		GameSim.BROOD:
			return BroodMesh.build()
		GameSim.BASTION:
			return BastionMesh.build()
		GameSim.BOT_WORKS, GameSim.TANK_WORKS, GameSim.AIR_WORKS:
			return WorksMesh.build(kind)
		GameSim.TURRET, GameSim.RADAR_TOWER, GameSim.REPAIR_PAD, GameSim.FACTORY:
			return StructureMesh.build(kind)
		GameSim.CORE:
			return CoreMesh.build()
		GameSim.COLOSSUS:
			return ColossusMesh.build()
		GameSim.BREAKER:
			return GiantsMesh.breaker()
		GameSim.WARDEN:
			return GiantsMesh.warden()
	return null


static func build(kind: int) -> ArrayMesh:
	match kind:
		GameSim.DRONE:
			return BroodMesh.drone()
		GameSim.BOT:
			return _bot()
		GameSim.ANTI_ARMOR:
			return _anti_armor()
		GameSim.TANK:
			return _tank()
		GameSim.ARTILLERY:
			return _artillery()
		GameSim.WASP:
			return _wasp()
		GameSim.STOKER:
			return SaintUnitsOne.stoker()
		GameSim.CRUCIBLE:
			return SaintUnitsOne.crucible()
		GameSim.GHOUL:
			return SaintUnitsOne.ghoul()
		GameSim.GRAVEDIGGER:
			return SaintUnitsOne.gravedigger()
		GameSim.STALKER:
			return SaintUnitsOne.stalker()
		GameSim.FALCON:
			return SaintUnitsOne.falcon()
		GameSim.SCRAP:
			return SaintUnitsOne.scrap()
		GameSim.CHERUB:
			return SaintUnitsTwo.cherub()
		GameSim.TEMPLAR:
			return SaintUnitsTwo.templar()
		GameSim.COIL:
			return SaintUnitsTwo.coil()
		GameSim.THUNDERHEAD:
			return SaintUnitsTwo.thunderhead()
		GameSim.BOMBARD:
			return SaintUnitsTwo.bombard()
		GameSim.SAPPER:
			return SaintUnitsTwo.sapper()
		GameSim.HATCHERY:
			return SaintUnitsTwo.hatchery()
		GameSim.WEAVER:
			return SaintUnitsTwo.weaver()
		GameSim.SMITH:
			return SaintUnitsOne.smith()
		GameSim.GRAPNEL:
			return SaintUnitsOne.grapnel()
		GameSim.SOWER:
			return SaintUnitsOne.sower()
		GameSim.SERAPH:
			return SaintUnitsOne.seraph()
		GameSim.ZEPHYR:
			return SaintUnitsTwo.zephyr()
		GameSim.RAMPART:
			return SaintUnitsTwo.rampart()
		GameSim.LEECH:
			return SaintUnitsTwo.leech()
	return null


static func _start(hip: float, stride: float) -> LowPoly:
	var mesh := LowPoly.new()
	mesh.uv2 = Vector2(hip, stride)
	mesh.hidden = [Vector3.DOWN]
	return mesh


## Everything that is added from now on moves like this and has this paint of `Rig`. The camera
## looks down, so nobody sees the faces below, nor those that are `hidden` in other shapes.
static func _part(mesh: LowPoly, moves: float, paint: float, hidden: Array[Vector3] = []) -> void:
	mesh.uv = Vector2(moves, paint)
	mesh.hidden = [Vector3.DOWN]
	mesh.hidden.append_array(hidden)


## Bent like the hind leg of an animal.
static func _leg(mesh: LowPoly, side: float, z: float, hip: float, thick: float, paint: float) -> void:
	var part := LEFT_LEG if side < 0.0 else RIGHT_LEG
	_part(mesh, part, Rig.IRON)
	mesh.beam(Vector3(-0.02, hip * 1.12, side * z), Vector3(hip * 0.30, hip * 0.58, side * z * 1.12), Vector2(thick * 1.3, thick * 1.2), Vector2(0.8, 0.85), 0.0, false)
	mesh.beam(Vector3(hip * 0.30, hip * 0.64, side * z * 1.12), Vector3(-hip * 0.14, hip * 0.12, side * z * 1.15), Vector2(thick, thick * 0.9), Vector2(0.7, 0.8), 0.0, false)
	_part(mesh, part, paint)
	mesh.beam(Vector3(-hip * 0.34, hip * 0.09, side * z * 1.15), Vector3(hip * 0.52, hip * 0.07, side * z * 1.15), Vector2(hip * 0.18, thick * 1.7), Vector2(0.4, 0.35))


## An acolyte: bent forward under a long hood, with a mask and two guns. There are thousands
## of these, so it has to do with few faces.
static func _bot() -> ArrayMesh:
	var mesh := _start(0.42, 0.3)
	for side: float in [-1.0, 1.0]:
		_leg(mesh, side, 0.17, 0.42, 0.11, Rig.STEEL)
		_part(mesh, CANNON, Rig.STEEL)
		mesh.beam(Vector3(-0.20, 0.72, side * 0.34), Vector3(0.68, 0.75, side * 0.32), Vector2(0.13, 0.11), Vector2(0.55, 0.6))
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0.0, 0.60, 0), Vector3(0, 0, -8)), Vector3(0.40, 0.34, 0.50), Vector2(0.8, 0.9), Vector2.ZERO, false)
	# The hood points back, so that one sees from above where it goes.
	_part(mesh, UPPER, Rig.TEAM)
	mesh.beam(Vector3(0.24, 0.76, 0), Vector3(-0.66, 0.98, 0), Vector2(0.30, 0.52), Vector2(0.12, 0.08))
	_part(mesh, UPPER, Rig.BRASS)
	mesh.beam(Vector3(0.27, 0.88, 0), Vector3(0.33, 0.50, 0), Vector2(0.10, 0.27), Vector2(0.5, 0.25))
	_part(mesh, UPPER, Rig.GLOW, [Vector3.LEFT])
	mesh.box(LowPoly.at(Vector3(0.335, 0.73, 0)), Vector3(0.05, 0.055, 0.20))
	return mesh.commit()


## A bearer: it bows under a rack with three rockets, and has more on its back.
static func _anti_armor() -> ArrayMesh:
	var mesh := _start(0.55, 0.35)
	for side: float in [-1.0, 1.0]:
		_leg(mesh, side, 0.22, 0.55, 0.17, Rig.STEEL)
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.02, 0.82, 0), Vector3(0, 0, -6)), Vector3(0.50, 0.50, 0.64), Vector2(0.85, 0.95))
	_part(mesh, UPPER, Rig.TEAM)
	# A plate for the free shoulder, and an apron.
	mesh.beam(Vector3(0.20, 1.16, -0.30), Vector3(-0.10, 0.74, -0.58), Vector2(0.52, 0.12), Vector2(0.6, 1))
	mesh.beam(Vector3(0.26, 0.76, 0), Vector3(0.30, 0.34, 0), Vector2(0.07, 0.36), Vector2(1, 0.35))
	_part(mesh, UPPER, Rig.BRASS)
	mesh.beam(Vector3(0.28, 1.20, -0.10), Vector3(0.36, 0.76, -0.10), Vector2(0.12, 0.30), Vector2(0.5, 0.3))
	_part(mesh, UPPER, Rig.GLOW, [Vector3.LEFT])
	mesh.box(LowPoly.at(Vector3(0.365, 1.02, -0.10)), Vector3(0.05, 0.065, 0.22))
	# Spare rockets.
	for z: float in [-0.22, 0.0]:
		_part(mesh, UPPER, Rig.STEEL)
		mesh.beam(Vector3(-0.36, 0.62, z), Vector3(-0.42, 1.30, z), Vector2(0.14, 0.14), Vector2(0.9, 0.9), 0.0, false)
		_part(mesh, UPPER, Rig.BRASS)
		mesh.prism(LowPoly.at(Vector3(-0.42, 1.29, z)), 4, 0.10, 0.0, 0.24)
	_part(mesh, CANNON, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.08, 1.30, 0.28)), Vector3(1.00, 0.27, 0.60), Vector2(0.95, 0.9))
	_part(mesh, CANNON, Rig.TEAM)
	mesh.beam(Vector3(0.36, 1.46, 0.28), Vector3(-0.78, 1.54, 0.28), Vector2(0.08, 0.56), Vector2(1, 0.35))
	for z: float in [0.09, 0.28, 0.47]:
		_part(mesh, CANNON, Rig.STEEL)
		mesh.prism(LowPoly.at(Vector3(0.38, 1.29, z), FORWARD), 5, 0.088, 0.088, 0.14, false)
		_part(mesh, CANNON, Rig.BRASS)
		mesh.prism(LowPoly.at(Vector3(0.52, 1.29, z), FORWARD), 5, 0.088, 0.0, 0.24, false)
	_part(mesh, CANNON, Rig.HOLE, [Vector3.RIGHT, Vector3.UP])
	mesh.box(LowPoly.at(Vector3(-0.60, 1.29, 0.28)), Vector3(0.05, 0.18, 0.46))
	return mesh.commit()


## The lugs lie open in front and behind, where one sees them run.
static func _tracks(mesh: LowPoly, length: float, z: float, width: float) -> void:
	for side: float in [-1.0, 1.0]:
		_part(mesh, BODY, Rig.IRON)
		mesh.box(LowPoly.at(Vector3(0, 0.17, side * z)), Vector3(length * 0.76, 0.34, width), Vector2(1.31, 1), Vector2.ZERO, false)
		mesh.box(LowPoly.at(Vector3(0, 0.44, side * z)), Vector3(length, 0.20, width), Vector2(0.86, 1))
		_part(mesh, TRACK, Rig.STEEL, [Vector3.FORWARD, Vector3.BACK])
		for i in int(length * 0.84 / LUG):
			mesh.box(LowPoly.at(Vector3(-length * 0.43 + i * LUG, 0.55, side * z)), Vector3(0.11, 0.05, width + 0.05))
		_part(mesh, BODY, Rig.STEEL, [Vector3.FORWARD * side])
		for x: float in [-0.31, 0.0, 0.31]:
			mesh.prism(LowPoly.at(Vector3(x * length, 0.25, side * (z + width * 0.5 - 0.02)), Vector3(side * 90, 0, 0)), 6, 0.19, 0.13, 0.08)


## A ram on tracks: the bow is a keel, the turret has horns.
static func _tank() -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	_tracks(mesh, 2.05, 0.76, 0.40)
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.15, 0.52, 0)), Vector3(1.70, 0.44, 1.12), Vector2(0.9, 0.9))
	_part(mesh, BODY, Rig.STEEL)
	mesh.beam(Vector3(0.55, 0.52, 0), Vector3(1.36, 0.34, 0), Vector2(0.44, 1.04), Vector2(0.25, 0.10))
	_part(mesh, BODY, Rig.TEAM)
	# Two plates that meet above the keel.
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.10, 0.80, side * 0.30), Vector3(1.10, 0.52, side * 0.12), Vector2(0.09, 0.54), Vector2(0.8, 0.3))
		mesh.box(LowPoly.at(Vector3(-0.22, 0.63, side * 0.80), Vector3(side * 8, 0, 0)), Vector3(1.05, 0.08, 0.46), Vector2(0.8, 0.85))
	# The engine burns under a grate.
	_part(mesh, BODY, Rig.FIRE, [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK])
	mesh.box(LowPoly.at(Vector3(-0.78, 0.76, 0)), Vector3(0.34, 0.06, 0.56))
	_part(mesh, BODY, Rig.IRON, [Vector3.FORWARD, Vector3.BACK])
	for x: float in [-0.90, -0.78, -0.66]:
		mesh.box(LowPoly.at(Vector3(x, 0.80, 0)), Vector3(0.05, 0.05, 0.66))
	_part(mesh, BODY, Rig.IRON)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.86, 0.60, side * 0.44), Vector3(-1.10, 1.18, side * 0.50), Vector2(0.17, 0.17), Vector2(0.8, 0.8))
	_part(mesh, UPPER, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.08, 0.76, 0)), 8, 0.52, 0.48, 0.12, false)
	mesh.box(LowPoly.at(Vector3(-0.12, 0.99, 0)), Vector3(1.08, 0.30, 0.90), Vector2(0.86, 0.86))
	_part(mesh, UPPER, Rig.TEAM)
	mesh.box(LowPoly.at(Vector3(-0.17, 1.22, 0)), Vector3(0.98, 0.22, 0.82), Vector2(0.55, 0.5), Vector2(-0.10, 0))
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(0.42, 0.98, side * 0.36), Vector3(-0.55, 1.06, side * 0.50), Vector2(0.34, 0.10), Vector2(0.8, 1))
	_part(mesh, UPPER, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.30, 1.14, side * 0.44), Vector3(-0.98, 1.58, side * 0.62), Vector2(0.17, 0.14), Vector2.ZERO, 0.0, false)
	_part(mesh, UPPER, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.28, 1.17, 0), Vector3(0, 0, -30)), Vector3(0.10, 0.06, 0.40))
	_part(mesh, CANNON, Rig.STEEL)
	mesh.box(LowPoly.at(Vector3(0.48, 1.02, 0)), Vector3(0.24, 0.30, 0.34), Vector2(0.7, 0.75))
	_part(mesh, CANNON, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(0.52, 1.03, 0), FORWARD), 6, 0.115, 0.085, 1.00, false)
	_part(mesh, CANNON, Rig.BRASS, [Vector3.LEFT])
	mesh.prism(LowPoly.at(Vector3(0.80, 1.03, 0), FORWARD), 6, 0.14, 0.14, 0.09)
	_part(mesh, CANNON, Rig.STEEL)
	mesh.box(LowPoly.at(Vector3(1.56, 1.03, 0)), Vector3(0.24, 0.20, 0.30), Vector2(1, 0.8))
	return mesh.commit()


## An organ of rockets: eight tubes in a rack that points at the sky.
static func _artillery() -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	_tracks(mesh, 2.15, 0.80, 0.36)
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.05, 0.54, 0)), Vector3(1.95, 0.40, 1.20), Vector2(0.92, 0.9))
	_part(mesh, BODY, Rig.TEAM)
	mesh.beam(Vector3(0.40, 0.78, 0), Vector3(1.22, 0.52, 0), Vector2(0.16, 1.06), Vector2(0.6, 0.55))
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(-0.15, 0.62, side * 0.82), Vector3(side * 8, 0, 0)), Vector3(1.10, 0.08, 0.40), Vector2(0.8, 0.85))
	_part(mesh, BODY, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.80, 0.77, 0), Vector3(0, 0, -18)), Vector3(0.10, 0.05, 0.44))
	# Spades that hold it when it fires.
	_part(mesh, BODY, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.85, 0.55, side * 0.42), Vector3(-1.55, 0.05, side * 0.52), Vector2(0.14, 0.30), Vector2(0.6, 1.2))
	_part(mesh, UPPER, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.15, 0.74, 0)), 8, 0.56, 0.48, 0.16, false)
	_part(mesh, UPPER, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.35, 0.80, side * 0.66), Vector3(-0.05, 1.42, side * 0.66), Vector2(0.24, 0.10), Vector2(0.7, 1), 0.0, false)
	mesh.frame = LowPoly.at(Vector3(-0.12, 1.22, 0), Vector3(0, 0, 42))
	_part(mesh, CANNON, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0.0, 0.0, 0)), Vector3(1.40, 0.56, 1.14))
	_part(mesh, CANNON, Rig.TEAM)
	# The cheeks rise to a point, as the pipes of an organ do.
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.72, 0.02, side * 0.62), Vector3(1.02, 0.16, side * 0.62), Vector2(0.72, 0.09), Vector2(0.35, 1))
	mesh.beam(Vector3(0.62, 0.32, 0), Vector3(-0.92, 0.36, 0), Vector2(0.08, 0.86), Vector2(1, 0.3))
	for row in 2:
		for i in 4:
			var z := (i - 1.5) * 0.265
			var y := -0.13 + row * 0.26
			_part(mesh, CANNON, Rig.STEEL)
			mesh.prism(LowPoly.at(Vector3(0.68, y, z), FORWARD), 5, 0.115, 0.115, 0.14, false)
			_part(mesh, CANNON, Rig.BRASS)
			mesh.prism(LowPoly.at(Vector3(0.82, y, z), FORWARD), 5, 0.09, 0.0, 0.24, false)
	_part(mesh, CANNON, Rig.HOLE)
	mesh.box(LowPoly.at(Vector3(-0.71, 0, 0)), Vector3(0.05, 0.44, 0.98))
	mesh.frame = Transform3D.IDENTITY
	return mesh.commit()


## An aircraft: a spearhead between four blades that beat.
static func _wasp() -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	_part(mesh, BODY, Rig.IRON)
	mesh.beam(Vector3(0.70, 0.60, 0), Vector3(-0.42, 0.68, 0), Vector2(0.44, 0.50), Vector2(0.9, 0.8))
	# A sting that hangs down behind.
	mesh.beam(Vector3(-0.38, 0.68, 0), Vector3(-1.15, 0.52, 0), Vector2(0.36, 0.38), Vector2(0.7, 0.6))
	_part(mesh, BODY, Rig.STEEL)
	mesh.beam(Vector3(-1.08, 0.52, 0), Vector3(-1.86, 0.12, 0), Vector2(0.26, 0.22), Vector2.ZERO, 0.0, false)
	_part(mesh, BODY, Rig.TEAM)
	mesh.beam(Vector3(0.62, 0.86, 0), Vector3(-0.90, 0.94, 0), Vector2(0.14, 0.60), Vector2(0.4, 0.15))
	_part(mesh, BODY, Rig.BRASS)
	mesh.beam(Vector3(0.66, 0.78, 0), Vector3(1.22, 0.40, 0), Vector2(0.32, 0.36), Vector2(0.3, 0.2))
	_part(mesh, BODY, Rig.GLOW)
	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(0.86, 0.70, side * 0.15), Vector3(0, side * 14, -34)), Vector3(0.26, 0.08, 0.09))
		_part(mesh, BODY, Rig.FIRE)
		mesh.box(LowPoly.at(Vector3(-0.42, 0.66, side * 0.24)), Vector3(0.24, 0.20, 0.06))
		_part(mesh, WING, Rig.STEEL)
		mesh.beam(Vector3(0.30, 0.90, side * 0.18), Vector3(-0.10, 1.04, side * 1.85), Vector2(0.05, 0.40), Vector2(0.6, 0.12))
		mesh.beam(Vector3(-0.12, 0.90, side * 0.18), Vector3(-0.95, 0.98, side * 1.40), Vector2(0.05, 0.34), Vector2(0.6, 0.12))
		_part(mesh, WING, Rig.TEAM)
		mesh.beam(Vector3(0.36, 0.93, side * 0.24), Vector3(0.12, 1.02, side * 1.10), Vector2(0.06, 0.16), Vector2(0.6, 0.3))
		_part(mesh, BODY, Rig.IRON)
		mesh.beam(Vector3(-0.30, 0.40, side * 0.30), Vector3(0.72, 0.36, side * 0.30), Vector2(0.15, 0.15), Vector2(0.7, 0.7))
		_part(mesh, BODY, Rig.GLOW)
	return mesh.commit()


## What casts the shadow of a common unit; `null` if its own mesh does. Fine parts do not show
## in a shadow, but they would cost as much there as in the picture.
static func build_shadow(kind: int) -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	match kind:
		GameSim.STOKER:
			return SaintUnitsOne.stoker_shadow()
		GameSim.CRUCIBLE:
			return SaintUnitsOne.crucible_shadow()
		GameSim.GHOUL:
			return SaintUnitsOne.ghoul_shadow()
		GameSim.GRAVEDIGGER:
			return SaintUnitsOne.gravedigger_shadow()
		GameSim.STALKER:
			return SaintUnitsOne.stalker_shadow()
		GameSim.FALCON:
			return SaintUnitsOne.falcon_shadow()
		GameSim.SCRAP:
			return SaintUnitsOne.scrap_shadow()
		GameSim.CHERUB:
			return SaintUnitsTwo.cherub_shadow()
		GameSim.TEMPLAR:
			return SaintUnitsTwo.templar_shadow()
		GameSim.COIL:
			return SaintUnitsTwo.coil_shadow()
		GameSim.THUNDERHEAD:
			return SaintUnitsTwo.thunderhead_shadow()
		GameSim.BOMBARD:
			return SaintUnitsTwo.bombard_shadow()
		GameSim.SAPPER:
			return SaintUnitsTwo.sapper_shadow()
		GameSim.HATCHERY:
			return SaintUnitsTwo.hatchery_shadow()
		GameSim.WEAVER:
			return SaintUnitsTwo.weaver_shadow()
		GameSim.SMITH:
			return SaintUnitsOne.smith_shadow()
		GameSim.GRAPNEL:
			return SaintUnitsOne.grapnel_shadow()
		GameSim.SOWER:
			return SaintUnitsOne.sower_shadow()
		GameSim.SERAPH:
			return SaintUnitsOne.seraph_shadow()
		GameSim.ZEPHYR:
			return SaintUnitsTwo.zephyr_shadow()
		GameSim.RAMPART:
			return SaintUnitsTwo.rampart_shadow()
		GameSim.LEECH:
			return SaintUnitsTwo.leech_shadow()
		GameSim.BOT:
			mesh = _start(0.42, 0.3)
			_legs_shadow(mesh, 0.18, 0.42, 0.16)
			_part(mesh, UPPER, Rig.IRON)
			mesh.beam(Vector3(0.32, 0.72, 0), Vector3(-0.60, 0.92, 0), Vector2(0.44, 0.52), Vector2(0.2, 0.1))
			_part(mesh, CANNON, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(0.25, 0.73, 0)), Vector3(0.80, 0.10, 0.74))
		GameSim.ANTI_ARMOR:
			mesh = _start(0.55, 0.35)
			_legs_shadow(mesh, 0.24, 0.55, 0.22)
			_part(mesh, UPPER, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(-0.08, 0.90, -0.04)), Vector3(0.66, 0.74, 0.76), Vector2(0.9, 0.7))
			_part(mesh, CANNON, Rig.IRON)
			mesh.beam(Vector3(-0.66, 1.34, 0.28), Vector3(0.70, 1.30, 0.28), Vector2(0.32, 0.60), Vector2(0.5, 0.9))
		GameSim.TANK:
			_part(mesh, BODY, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(0, 0.34, 0)), Vector3(2.0, 0.44, 1.92), Vector2(0.9, 1))
			mesh.beam(Vector3(0.55, 0.55, 0), Vector3(1.36, 0.36, 0), Vector2(0.44, 1.04), Vector2(0.25, 0.10))
			_part(mesh, UPPER, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(-0.14, 1.06, 0)), Vector3(1.08, 0.50, 0.94), Vector2(0.55, 0.6))
			_part(mesh, CANNON, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(1.08, 1.03, 0)), Vector3(1.20, 0.18, 0.20))
		GameSim.ARTILLERY:
			_part(mesh, BODY, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(0, 0.36, 0)), Vector3(2.15, 0.46, 1.96), Vector2(0.9, 1))
			mesh.beam(Vector3(-0.85, 0.55, 0), Vector3(-1.55, 0.05, 0), Vector2(0.14, 1.2))
			_part(mesh, UPPER, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(-0.15, 0.90, 0)), Vector3(0.80, 0.60, 1.30))
			mesh.frame = LowPoly.at(Vector3(-0.12, 1.22, 0), Vector3(0, 0, 42))
			_part(mesh, CANNON, Rig.IRON)
			mesh.beam(Vector3(-0.80, 0.02, 0), Vector3(1.0, 0.04, 0), Vector2(0.72, 1.28), Vector2(0.6, 0.95))
		GameSim.WASP:
			_part(mesh, BODY, Rig.IRON)
			mesh.beam(Vector3(0.90, 0.62, 0), Vector3(-1.86, 0.40, 0), Vector2(0.44, 0.56), Vector2(0.2, 0.2))
			_part(mesh, WING, Rig.IRON, [Vector3.UP])
			mesh.hidden.erase(Vector3.DOWN)
			for side: float in [-1.0, 1.0]:
				mesh.beam(Vector3(0.30, 0.90, side * 0.18), Vector3(-0.10, 1.04, side * 1.85), Vector2(0.05, 0.40), Vector2(0.6, 0.12), 0.0, false)
				mesh.beam(Vector3(-0.12, 0.90, side * 0.18), Vector3(-0.95, 0.98, side * 1.40), Vector2(0.05, 0.34), Vector2(0.6, 0.12), 0.0, false)
		_:
			return null
	return mesh.commit()


static func _legs_shadow(mesh: LowPoly, z: float, hip: float, thick: float) -> void:
	for side: float in [-1.0, 1.0]:
		_part(mesh, LEFT_LEG if side < 0.0 else RIGHT_LEG, Rig.IRON)
		mesh.beam(Vector3(0.05, hip * 1.12, side * z), Vector3(0.05, 0.03, side * z), Vector2(thick * 1.5, thick), Vector2(1.3, 1), 0.0, false)
