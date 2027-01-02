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


## Units with joints, but not the saints, see `UnitLook`. `null` for all others.
static func rig(kind: int) -> Rig:
	match kind:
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


## In the order of SECOND in `paint.gdshaderinc`, from 1 on.
const OF_SAINT: Dictionary[int, int] = {
	GameSim.STOKER: 1, GameSim.CRUCIBLE: 1, GameSim.SMITH: 1,
	GameSim.STALKER: 2, GameSim.FALCON: 2, GameSim.SOWER: 2,
	GameSim.CHERUB: 3, GameSim.TEMPLAR: 3, GameSim.SERAPH: 3,
	GameSim.GHOUL: 4, GameSim.GRAVEDIGGER: 4, GameSim.GRAPNEL: 4, GameSim.SCRAP: 4,
	GameSim.COIL: 5, GameSim.THUNDERHEAD: 5, GameSim.ZEPHYR: 5,
	GameSim.BOMBARD: 6, GameSim.SAPPER: 6, GameSim.RAMPART: 6,
	GameSim.HATCHERY: 7, GameSim.WEAVER: 7, GameSim.LEECH: 7, GameSim.DRONE: 7,
}


static func build(kind: int, is_close := true) -> ArrayMesh:
	var mesh := _build(kind, is_close)
	return _in_colors_of(mesh, OF_SAINT[kind]) if kind in OF_SAINT else mesh


## Units of a saint have its second color and its ember. The color of the team stays.
static func _in_colors_of(mesh: ArrayMesh, saint: int) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var parts: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in parts.size():
		parts[i].y += 16.0 * saint
	arrays[Mesh.ARRAY_TEX_UV] = parts
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## A common engine. From close by it has all its detail. From far away it only keeps its shape and
## its colors, because thousands of them are in the picture, and fine parts would flicker.
static func _build(kind: int, is_close := true) -> ArrayMesh:
	match kind:
		GameSim.DRONE:
			return _drone(is_close)
		GameSim.BOT:
			return _bot(is_close)
		GameSim.ANTI_ARMOR:
			return _anti_armor(is_close)
		GameSim.TANK:
			return _tank(is_close)
		GameSim.ARTILLERY:
			return _artillery(is_close)
		GameSim.WASP:
			return _wasp(is_close)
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


# ------------------------------------------------------------------------ shapes


## A pointed arch across the way it faces, for hoods and roofs: half its width, and the height of
## its hem, its shoulders and its ridge.
static func arch(x: float, half: float, hem: float, shoulder: float, ridge: float) -> PackedVector3Array:
	return [Vector3(x, hem, -half), Vector3(x, shoulder, -half * 0.80), Vector3(x, ridge, 0), Vector3(x, shoulder, half * 0.80), Vector3(x, hem, half)]


## A round slice of a body that lies along the way it faces.
static func _slice(x: float, y: float, high: float, wide: float, sides: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in sides:
		var angle := TAU * (i + 0.5) / sides
		ring.append(Vector3(x, y + sin(angle) * high, cos(angle) * wide))
	return ring


## A mask with a sharp nose and a pointed chin.
static func mask(mesh: LowPoly, x: float, top: float, chin: float, half: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for level: Vector3 in [Vector3(top, 0.72, 0.03), Vector3(lerpf(top, chin, 0.36), 1.0, 0.08), Vector3(chin, 0.12, 0.05)]:
		rings.append(PackedVector3Array([Vector3(x, level.x, -half * level.y), Vector3(x + level.z, level.x, 0), Vector3(x, level.x, half * level.y)]))
	mesh.loft(rings)


## Torn cloth: it narrows to its hem. Its ends need no faces where they are inside or too thin to see.
static func _rag(mesh: LowPoly, from: Vector3, to: Vector3, width: float, hem := 0.35, closed := true) -> void:
	mesh.beam(from, to, Vector2(0.03, width), Vector2(1, hem), 0.0, closed)


## A place torn open in the furnace: a ragged hole with a crack that runs on, and the fire
## inside. `place` lies on the skin, its y points out. All are flat pyramids without a floor,
## so the far mesh can afford them.
static func _wound(mesh: LowPoly, moves: float, place: Transform3D, long: float, wide: float) -> void:
	_part(mesh, moves, Rig.HOLE)
	_shard(mesh, place, Vector3.ZERO, Vector2(long, wide) * 0.5, 5, 17.0)
	_shard(mesh, place, Vector3(long * 0.25, 0.002, wide * 0.24), Vector2(long * 0.55, wide * 0.18), 3, 26.0)
	_part(mesh, moves, Rig.FIRE)
	_shard(mesh, place, Vector3(-long * 0.04, 0.015, -wide * 0.03), Vector2(long * 0.36, wide * 0.20), 3, -24.0)


static func _shard(mesh: LowPoly, place: Transform3D, offset: Vector3, half: Vector2, sides: int, turn: float) -> void:
	var shape := Basis(Vector3.UP, deg_to_rad(turn)) * Basis.from_scale(Vector3(half.x, 1, half.y))
	mesh.prism(place * Transform3D(shape, offset), sides, 1.0, 0.0, 0.012, false)


static func _nail(mesh: LowPoly, from: Vector3, to: Vector3, width: float) -> void:
	mesh.beam(from, to, Vector2(width, width), Vector2.ZERO, 0.0, false)


# ------------------------------------------------------------------------- walkers


## Bent like the hind leg of an animal.
static func _leg(mesh: LowPoly, side: float, z: float, hip: float, thick: float, is_close: bool, capped := true) -> void:
	var part := LEFT_LEG if side < 0.0 else RIGHT_LEG
	var knee := Vector3(hip * 0.30, hip * 0.60, side * z * 1.12)
	var ankle := Vector3(-hip * 0.14, hip * 0.12, side * z * 1.15)
	_part(mesh, part, Rig.IRON)
	mesh.beam(Vector3(-0.02, hip * 1.12, side * z), knee, Vector2(thick * 1.3, thick * 1.2), Vector2(0.8, 0.85), 0.0, false)
	mesh.beam(knee + Vector3(0, hip * 0.04, 0), ankle, Vector2(thick, thick * 0.9), Vector2(0.7, 0.8), 0.0, false)
	_part(mesh, part, Rig.STEEL)
	if not is_close:
		mesh.beam(Vector3(-hip * 0.34, hip * 0.09, side * z * 1.15), Vector3(hip * 0.52, hip * 0.07, side * z * 1.15), Vector2(hip * 0.18, thick * 1.7), Vector2(0.4, 0.35), 0.0, capped)
		return
	# A greave that rises to a point above the knee.
	mesh.beam(ankle + Vector3(hip * 0.14, hip * 0.02, 0), knee + Vector3(hip * 0.16, hip * 0.20, 0), Vector2(thick * 0.45, thick * 1.35), Vector2(0.6, 0.15))
	for toe: float in [-1.0, 1.0]:
		mesh.beam(ankle + Vector3(0, -hip * 0.02, toe * thick * 0.25), Vector3(hip * 0.56, hip * 0.05, ankle.z + toe * thick * 0.95), Vector2(hip * 0.17, thick * 0.75), Vector2(0.3, 0.3))
	_nail(mesh, ankle, Vector3(-hip * 0.52, hip * 0.05, ankle.z), thick * 0.8)
	_part(mesh, part, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(knee.x, knee.y, knee.z - thick * 0.72), Vector3(90, 0, 0)), 6, thick * 0.52, thick * 0.52, thick * 1.44)


## An acolyte: bent forward under a long hood, with a mask and two guns. Torn cloth hangs from
## its belt, and two pipes smoulder on its back.
static func _bot(is_close: bool) -> ArrayMesh:
	var mesh := _start(0.42, 0.3)
	for side: float in [-1.0, 1.0]:
		_leg(mesh, side, 0.17, 0.42, 0.11, is_close, false)
		_bot_arm(mesh, side, is_close)
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(0.0, 0.60, 0), Vector3(0, 0, -8)), Vector3(0.40, 0.34, 0.46), Vector2(0.8, 0.9), Vector2.ZERO, false)
	# The hood points back, so that one sees from above where it goes.
	_part(mesh, UPPER, Rig.TEAM)
	if is_close:
		mesh.loft([
			arch(0.38, 0.21, 0.66, 0.89, 1.03), arch(0.22, 0.29, 0.60, 0.89, 1.08), arch(-0.16, 0.27, 0.64, 0.92, 1.08),
			arch(-0.52, 0.14, 0.80, 0.96, 1.05), arch(-0.84, 0.015, 1.0, 1.03, 1.06),
		])
	else:
		mesh.loft([arch(0.36, 0.25, 0.63, 0.89, 1.06), arch(-0.16, 0.27, 0.64, 0.92, 1.08), arch(-0.82, 0.02, 0.96, 1.01, 1.05)])
	_part(mesh, UPPER, Rig.CLOTH)
	_rag(mesh, Vector3(-0.20, 0.62, 0), Vector3(-0.44, 0.12, 0), 0.34, 0.35, false)
	# The hood is burnt through on its left.
	_wound(mesh, UPPER, LowPoly.at(Vector3(-0.09, 0.998, -0.135), Vector3(-36, 0, 0)), 0.52, 0.27)
	_part(mesh, UPPER, Rig.BRASS)
	mask(mesh, 0.385, 0.90, 0.46, 0.14)
	_part(mesh, UPPER, Rig.GLOW, [Vector3.LEFT])
	if not is_close:
		mesh.box(LowPoly.at(Vector3(0.44, 0.745, 0)), Vector3(0.05, 0.055, 0.20))
		return mesh.commit()

	for side: float in [-1.0, 1.0]:
		mesh.box(LowPoly.at(Vector3(0.435, 0.745, side * 0.070), Vector3(side * 20, side * -24, 0)), Vector3(0.05, 0.034, 0.095))
	_part(mesh, UPPER, Rig.HOLE, [Vector3.LEFT])
	mesh.loft([arch(0.37, 0.17, 0.66, 0.86, 0.975), arch(0.39, 0.17, 0.66, 0.86, 0.975)])
	_part(mesh, UPPER, Rig.BRASS)
	for k in 3:
		_nail(mesh, Vector3(0.18 - k * 0.27, 1.05, 0), Vector3(0.06 - k * 0.29, 1.21 - k * 0.02, 0), 0.055)
	mesh.box(LowPoly.at(Vector3(0.02, 0.49, 0)), Vector3(0.44, 0.07, 0.46), Vector2(0.94, 0.94))
	_part(mesh, UPPER, Rig.CLOTH)
	_rag(mesh, Vector3(0.23, 0.50, 0), Vector3(0.30, 0.12, 0), 0.20, 0.35, false)
	for side: float in [-1.0, 1.0]:
		_rag(mesh, Vector3(-0.16, 0.56, side * 0.17), Vector3(-0.34, 0.20, side * 0.25), 0.15, 0.2, false)
		_part(mesh, UPPER, Rig.STEEL)
		mesh.beam(Vector3(0.16, 0.66, side * 0.235), Vector3(0.10, 0.50, side * 0.20), Vector2(0.09, 0.05), Vector2(0.7, 1))
		# Pipes beside the end of the hood.
		if side < 0.0:
			# The left one broke off.
			_part(mesh, UPPER, Rig.BURNT)
			mesh.tube(Vector3(-0.18, 0.62, -0.15), Vector3(-0.31, 0.84, -0.18), 0.050, 0.054, 6)
			_part(mesh, UPPER, Rig.CLOTH)
			continue
		_part(mesh, UPPER, Rig.IRON)
		mesh.tube(Vector3(-0.18, 0.62, side * 0.15), Vector3(-0.46, 1.10, side * 0.21), 0.050, 0.058, 6)
		_part(mesh, UPPER, Rig.FIRE)
		mesh.tube(Vector3(-0.455, 1.09, side * 0.209), Vector3(-0.464, 1.107, side * 0.211), 0.026, 0.024, 6)
		_part(mesh, UPPER, Rig.CLOTH)
	# A strap holds the torn hood together.
	_part(mesh, UPPER, Rig.STEEL)
	mesh.beam(Vector3(-0.27, 0.95, -0.25), Vector3(-0.22, 1.10, -0.01), Vector2(0.06, 0.03), Vector2.ONE, 0.0, false)
	return mesh.commit()


static func _bot_arm(mesh: LowPoly, side: float, is_close: bool) -> void:
	var z := side * 0.34
	_part(mesh, CANNON, Rig.STEEL)
	if not is_close:
		mesh.beam(Vector3(-0.20, 0.72, z), Vector3(0.78, 0.74, z * 0.94), Vector2(0.14, 0.12), Vector2(0.35, 0.45), 0.0, false)
		return
	mesh.tube(Vector3(0.16, 0.74, z), Vector3(0.60, 0.74, z * 0.97), 0.050, 0.044, 5)
	# A blade under the barrel; the left one is snapped.
	if side > 0.0:
		mesh.beam(Vector3(0.30, 0.66, z), Vector3(0.94, 0.69, z * 0.95), Vector2(0.085, 0.03), Vector2.ZERO, 0.0, false)
	else:
		mesh.beam(Vector3(0.30, 0.66, z), Vector3(0.52, 0.67, z), Vector2(0.085, 0.03), Vector2(0.7, 1))
	_part(mesh, CANNON, Rig.IRON)
	mesh.beam(Vector3(-0.24, 0.71, z), Vector3(0.20, 0.73, z), Vector2(0.16, 0.13), Vector2(0.85, 0.85))
	mesh.tube(Vector3(0.58, 0.74, z * 0.97), Vector3(0.68, 0.74, z * 0.965), 0.060, 0.068, 5)
	_part(mesh, CANNON, Rig.BRASS)
	mesh.tube(Vector3(0.34, 0.74, z), Vector3(0.39, 0.74, z), 0.066, -1.0, 5)
	# A plate for the shoulder, with a nail.
	_part(mesh, UPPER, Rig.TEAM)
	mesh.plate(LowPoly.at(Vector3(-0.04, 0.855, side * 0.36), Vector3(side * 26, 0, 4)), Vector3(0.34, 0.08, 0.22), 0.03, Vector2(0.9, 0.9))
	_part(mesh, UPPER, Rig.STEEL)
	_nail(mesh, Vector3(-0.05, 0.86, side * 0.41), Vector3(-0.14, 1.04, side * 0.53), 0.06)


## A bearer: it bows under a shrine with three rockets, and has more on its back.
static func _anti_armor(is_close: bool) -> ArrayMesh:
	var mesh := _start(0.55, 0.35)
	for side: float in [-1.0, 1.0]:
		_leg(mesh, side, 0.22, 0.55, 0.17, is_close, false)
	_part(mesh, UPPER, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.02, 0.82, 0), Vector3(0, 0, -6)), Vector3(0.50, 0.50, 0.64), Vector2(0.85, 0.95))
	_part(mesh, UPPER, Rig.BRASS)
	mesh.frame = LowPoly.at(Vector3(0, 0, -0.13))
	mask(mesh, 0.37, 1.24, 0.74, 0.16)
	_part(mesh, UPPER, Rig.GLOW, [Vector3.LEFT])
	if is_close:
		for side: float in [-1.0, 1.0]:
			mesh.box(LowPoly.at(Vector3(0.425, 1.065, side * 0.085), Vector3(side * 16, side * -24, 0)), Vector3(0.05, 0.05, 0.12))
	else:
		mesh.box(LowPoly.at(Vector3(0.43, 1.065, 0)), Vector3(0.05, 0.065, 0.22))
	# A cowl behind the mask.
	_part(mesh, UPPER, Rig.TEAM)
	mesh.loft([arch(0.37, 0.20, 0.94, 1.18, 1.34), arch(0.02, 0.25, 0.92, 1.18, 1.36), arch(-0.40, 0.08, 1.06, 1.20, 1.30)])
	mesh.frame = Transform3D.IDENTITY
	# Plates for the free shoulder, one below the other.
	for k in 3 if is_close else 1:
		var at := Vector3(0.02 - k * 0.02, 1.10 - k * 0.14, -0.46 - k * 0.075)
		if is_close:
			mesh.plate(LowPoly.at(at, Vector3(-38 - k * 12, 0, 0)), Vector3(0.52 - k * 0.06, 0.09, 0.26), 0.035, Vector2(0.9, 0.9))
		else:
			mesh.beam(Vector3(0.0, 1.18, -0.34), Vector3(-0.06, 0.74, -0.64), Vector2(0.52, 0.12), Vector2(0.7, 1), 0.0, false)
	_part(mesh, UPPER, Rig.CLOTH)
	_rag(mesh, Vector3(0.26, 0.70, 0), Vector3(0.34, 0.20, 0), 0.34, 0.35, false)
	_rag(mesh, Vector3(-0.27, 0.66, 0), Vector3(-0.46, 0.18, 0), 0.44, 0.35, false)
	# Spare rockets. The outer one burnt out; only its torn case is left.
	_part(mesh, UPPER, Rig.BURNT)
	mesh.tube(Vector3(-0.36, 0.56, -0.26), Vector3(-0.41, 0.98, -0.26), 0.085, 0.095, 7 if is_close else 4)
	for z: float in [-0.03]:
		_part(mesh, UPPER, Rig.STEEL)
		mesh.tube(Vector3(-0.36, 0.56, z), Vector3(-0.44, 1.26, z), 0.085, -1.0, 7 if is_close else 4)
		_part(mesh, UPPER, Rig.BRASS)
		mesh.tube(Vector3(-0.438, 1.25, z), Vector3(-0.468, 1.52, z), 0.090, 0.0, 7 if is_close else 4)
	if is_close:
		_bearer_details(mesh)
	mesh.frame = LowPoly.at(Vector3(0, 0, 0.28))
	_shrine(mesh, is_close)
	mesh.frame = Transform3D.IDENTITY
	return mesh.commit()


static func _bearer_details(mesh: LowPoly) -> void:
	_part(mesh, UPPER, Rig.STEEL)
	# Ribs on the chest, and a nail on the shoulder.
	for k in 3:
		mesh.box(LowPoly.at(Vector3(0.255 - k * 0.006, 0.70 + k * 0.11, 0.10), Vector3(0, 0, -6)), Vector3(0.06, 0.045, 0.42 - k * 0.03))
	for x: float in [-0.14, 0.16]:
		_nail(mesh, Vector3(x, 1.12, -0.50), Vector3(x - 0.06, 1.42, -0.66), 0.075)
	# Fins of the spare rocket that is left.
	for turn: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.38, 0.78, -0.03 + turn * 0.05), Vector3(-0.36, 0.54, -0.03 + turn * 0.13), Vector2(0.14, 0.02), Vector2(1, 1))
	_part(mesh, UPPER, Rig.IRON)
	for y: float in [0.80, 1.08]:
		mesh.box(LowPoly.at(Vector3(-0.39 - (y - 0.80) * 0.11, y, -0.145), Vector3(0, 0, 6)), Vector3(0.22, 0.05, 0.46))
	# What lifts the shrine.
	_part(mesh, UPPER, Rig.POLISHED)
	mesh.tube(Vector3(-0.20, 0.80, 0.42), Vector3(0.22, 1.20, 0.46), 0.045, -1.0, 6)
	_part(mesh, UPPER, Rig.BRASS)
	mesh.box(LowPoly.at(Vector3(0.0, 0.60, 0)), Vector3(0.56, 0.09, 0.62), Vector2(0.94, 0.94))
	for side: float in [-1.0, 1.0]:
		_part(mesh, UPPER, Rig.CLOTH)
		_rag(mesh, Vector3(0.02, 0.60, side * 0.32), Vector3(-0.04, 0.24, side * 0.40), 0.20, 0.2, false)


## The rack is a small chapel: a steep roof, a gable, and the rockets in front of it.
static func _shrine(mesh: LowPoly, is_close: bool) -> void:
	_part(mesh, CANNON, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.08, 1.30, 0)), Vector3(1.00, 0.27, 0.60), Vector2(0.95, 0.9), Vector2.ZERO, is_close)
	_part(mesh, CANNON, Rig.TEAM)
	mesh.loft([arch(0.44, 0.33, 1.38, 1.50, 1.72), arch(-0.36, 0.31, 1.38, 1.52, 1.78), arch(-0.86, 0.12, 1.44, 1.58, 1.76)])
	# The left tube is burnt out and empty, the ember still in it.
	_part(mesh, CANNON, Rig.BURNT)
	mesh.tube(Vector3(0.38, 1.29, -0.19), Vector3(0.52, 1.29, -0.19), 0.095, 0.105, 8 if is_close else 5)
	_part(mesh, CANNON, Rig.FIRE)
	mesh.prism(LowPoly.at(Vector3(0.523, 1.29, -0.19), FORWARD), 5, 0.070, 0.0, 0.006, false)
	for z: float in [0.0, 0.19]:
		_part(mesh, CANNON, Rig.STEEL)
		mesh.tube(Vector3(0.38, 1.29, z), Vector3(0.54, 1.29, z), 0.092, -1.0, 8 if is_close else 5)
		_part(mesh, CANNON, Rig.BRASS)
		mesh.tube(Vector3(0.53, 1.29, z), Vector3(0.78, 1.29, z), 0.080, 0.0, 8 if is_close else 5)
	_part(mesh, CANNON, Rig.HOLE, [Vector3.RIGHT, Vector3.UP])
	mesh.box(LowPoly.at(Vector3(-0.60, 1.29, 0)), Vector3(0.05, 0.18, 0.46))
	# The roof is torn open on the same side.
	_wound(mesh, CANNON, LowPoly.at(Vector3(-0.16, 1.665, -0.145), Vector3(-45, 0, 0)), 0.66, 0.34)
	if not is_close:
		return
	_part(mesh, CANNON, Rig.BRASS)
	mesh.beam(Vector3(0.48, 1.73, 0), Vector3(-0.84, 1.79, 0), Vector2(0.055, 0.055))
	for k in 3:
		_nail(mesh, Vector3(0.44 - k * 0.30, 1.73 + k * 0.014, 0), Vector3(0.38 - k * 0.32, 1.92, 0), 0.06)
	# A clamp across the tear.
	_part(mesh, CANNON, Rig.STEEL)
	mesh.beam(Vector3(-0.44, 1.53, -0.29), Vector3(-0.40, 1.80, -0.01), Vector2(0.07, 0.035), Vector2.ONE, 0.0, false)
	_part(mesh, CANNON, Rig.BRASS)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(0.46, 1.42, side * 0.34), Vector3(0.46, 1.76, side * 0.01), Vector2(0.06, 0.06))
		_part(mesh, CANNON, Rig.STEEL)
		for x: float in [0.28, -0.05, -0.38]:
			# One buttress of the left wall is gone.
			if side < 0.0 and x == -0.05:
				continue
			mesh.beam(Vector3(x, 1.16, side * 0.33), Vector3(x, 1.46, side * 0.30), Vector2(0.09, 0.08), Vector2(0.6, 0.5))
		_part(mesh, CANNON, Rig.BRASS)
	# A window in the gable.
	_part(mesh, CANNON, Rig.GLOW, [Vector3.LEFT])
	mesh.box(LowPoly.at(Vector3(0.445, 1.54, 0)), Vector3(0.03, 0.15, 0.07), Vector2(1, 0.3))


# ------------------------------------------------------------------------- tracks


## The lugs lie open in front and behind, where one sees them run.
static func _tracks(mesh: LowPoly, length: float, z: float, width: float, is_close: bool, inner := true) -> void:
	var half := length * 0.5
	for side: float in [-1.0, 1.0]:
		_part(mesh, BODY, Rig.IRON)
		# A wall against the hull is never seen.
		if not inner:
			mesh.hidden.append(Vector3(0, 0, -side))
		var rings: Array[PackedVector3Array] = []
		for edge: float in [-0.5, 0.5]:
			var ring := PackedVector3Array()
			for point: Vector2 in [Vector2(-0.74, 0), Vector2(0.74, 0), Vector2(0.94, 0.12), Vector2(1, 0.32), Vector2(0.88, 0.54), Vector2(-0.88, 0.54), Vector2(-1, 0.32), Vector2(-0.94, 0.12)]:
				ring.append(Vector3(point.x * half, point.y, side * z + edge * width))
			rings.append(ring)
		mesh.loft(rings)
		_part(mesh, TRACK, Rig.STEEL, [Vector3.FORWARD, Vector3.BACK])
		for i in int(length * 0.84 / LUG):
			mesh.box(LowPoly.at(Vector3(-length * 0.43 + i * LUG, 0.55, side * z)), Vector3(0.11, 0.05, width + 0.05))
		var wheels := 5 if is_close else 3
		var outside := side * (z + width * 0.5 - 0.02)
		for i in wheels:
			var x := lerpf(-0.34, 0.34, i / (wheels - 1.0)) * length
			_part(mesh, BODY, Rig.STEEL, [Vector3.FORWARD * side])
			mesh.prism(LowPoly.at(Vector3(x, 0.21 if is_close else 0.25, outside), Vector3(side * 90, 0, 0)), 8 if is_close else 6, 0.175, 0.135, 0.07)
			if is_close:
				_part(mesh, BODY, Rig.BRASS, [Vector3.FORWARD * side])
				mesh.prism(LowPoly.at(Vector3(x, 0.21, outside + side * 0.06), Vector3(side * 90, 0, 0)), 5, 0.06, 0.03, 0.06)


## Plates above a track, one over the other, and pennants of iron that hang in front of its wheels.
static func _skirts(mesh: LowPoly, from: float, to: float, z: float, width: float, is_close: bool) -> void:
	for side: float in [-1.0, 1.0]:
		_part(mesh, BODY, Rig.TEAM)
		if not is_close:
			mesh.box(LowPoly.at(Vector3((from + to) * 0.5, 0.63, side * z), Vector3(side * 8, 0, 0)), Vector3(to - from, 0.08, width), Vector2(0.8, 0.85))
			continue
		var long := (to - from) / 3.0
		for k in 3:
			var x := from + long * (k + 0.5)
			_part(mesh, BODY, Rig.TEAM)
			mesh.plate(LowPoly.at(Vector3(x, 0.645, side * z), Vector3(side * 9, 0, -5)), Vector3(long * 1.04, 0.10, width), 0.035)
			# One pennant of the left side is lost.
			if side > 0.0 or k != 1:
				mesh.beam(Vector3(x, 0.62, side * (z + width * 0.5)), Vector3(x, 0.26, side * (z + width * 0.5 + 0.05)), Vector2(long * 0.84, 0.045), Vector2(0.30, 1))
			_part(mesh, BODY, Rig.BRASS)
			mesh.box(LowPoly.at(Vector3(x, 0.55, side * (z + width * 0.5 + 0.03))), Vector3(0.07, 0.07, 0.05))


## A ram on tracks: the bow is a ploughshare, and the turret is a horned helmet.
static func _tank(is_close: bool) -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	_tracks(mesh, 2.05, 0.76, 0.40, is_close, false)
	_skirts(mesh, -0.78, 0.36, 0.80, 0.46, is_close)
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.15, 0.52, 0)), Vector3(1.70, 0.44, 1.12), Vector2(0.9, 0.9))
	_part(mesh, BODY, Rig.STEEL)
	mesh.beam(Vector3(0.55, 0.52, 0), Vector3(1.36, 0.34, 0), Vector2(0.44, 1.04), Vector2(0.25, 0.10), 0.0, is_close)
	_part(mesh, BODY, Rig.TEAM)
	# Two plates that meet above the keel.
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.05, 0.83, side * 0.28), Vector3(1.16, 0.55, side * 0.11), Vector2(0.10, 0.54), Vector2(0.8, 0.3), 0.0, is_close)
	# The engine burns under a grate.
	_part(mesh, BODY, Rig.FIRE, [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK])
	mesh.box(LowPoly.at(Vector3(-0.78, 0.76, 0)), Vector3(0.34, 0.06, 0.56))
	_part(mesh, BODY, Rig.IRON, [Vector3.FORWARD, Vector3.BACK])
	for x: float in [-0.90, -0.78, -0.66]:
		mesh.box(LowPoly.at(Vector3(x, 0.80, 0)), Vector3(0.05, 0.05, 0.66))
	_part(mesh, BODY, Rig.IRON)
	mesh.tube(Vector3(-0.84, 0.60, 0.44), Vector3(-1.12, 1.26, 0.52), 0.10, 0.085, 7 if is_close else 4)
	# The left stack is broken off short.
	_part(mesh, BODY, Rig.BURNT)
	mesh.tube(Vector3(-0.84, 0.60, -0.44), Vector3(-0.97, 0.91, -0.478), 0.10, 0.11, 7 if is_close else 4)
	if is_close:
		_ram_details(mesh)
	_helmet(mesh, is_close)
	_tank_gun(mesh, is_close)
	return mesh.commit()


static func _ram_details(mesh: LowPoly) -> void:
	# The edge of the plough, and teeth below it.
	_part(mesh, BODY, Rig.POLISHED)
	mesh.beam(Vector3(0.66, 0.84, 0), Vector3(1.50, 0.24, 0), Vector2(0.14, 0.07), Vector2(0.7, 0.5))
	_part(mesh, BODY, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		for k in 4:
			var root := Vector3(1.20 - k * 0.19, 0.30 + k * 0.02, side * (0.13 + k * 0.125))
			_nail(mesh, root, root + Vector3(0.26, -0.18, side * 0.09), 0.11)
	# Bolts on the right plate of the bow; across the left one, a strap over a crack.
	for k in 3:
		mesh.box(LowPoly.at(Vector3(0.14 + k * 0.30, 0.845 - k * 0.07, 0.42 - k * 0.075), Vector3(0, 0, -13)), Vector3(0.07, 0.05, 0.07))
	_part(mesh, BODY, Rig.BURNT)
	mesh.beam(Vector3(0.34, 0.815, -0.52), Vector3(0.62, 0.765, -0.03), Vector2(0.055, 0.17), Vector2(1, 0.8))
	for side: float in [-1.0, 1.0]:
		if side > 0.0:
			_part(mesh, BODY, Rig.BRASS)
			mesh.tube(Vector3(-0.965, 0.90, 0.475), Vector3(-0.995, 0.97, 0.484), 0.118, -1.0, 7)
			_part(mesh, BODY, Rig.IRON)
			mesh.tube(Vector3(-1.10, 1.22, 0.515), Vector3(-1.15, 1.35, 0.53), 0.095, 0.130, 7)
			_part(mesh, BODY, Rig.FIRE)
			mesh.tube(Vector3(-1.148, 1.345, 0.529), Vector3(-1.155, 1.362, 0.531), 0.055, 0.05, 7)
		else:
			# The torn mouth of the broken stack.
			_part(mesh, BODY, Rig.FIRE)
			mesh.prism(LowPoly.at(Vector3(-0.971, 0.912, -0.478), Vector3(-7, 0, 23)), 5, 0.075, 0.0, 0.01, false)
			_part(mesh, BODY, Rig.BURNT)
			_nail(mesh, Vector3(-1.02, 0.86, -0.54), Vector3(-1.09, 1.06, -0.57), 0.08)
		_part(mesh, BODY, Rig.STEEL)
		# Hooks at the back, and the chain between them.
		mesh.beam(Vector3(-0.96, 0.56, side * 0.34), Vector3(-1.12, 0.40, side * 0.34), Vector2(0.12, 0.10), Vector2(0.5, 0.8))
		for k in 3:
			mesh.beam(Vector3(-1.10, 0.43 - k * 0.045, side * (0.34 - k * 0.11)), Vector3(-1.10, 0.39 - k * 0.035, side * (0.25 - k * 0.11)), Vector2(0.05, 0.05) if k % 2 else Vector2(0.03, 0.08))


## Eight corners around the turret, seen from above, with a blunt beak in front.
static func _crown(y: float, scale: float, back := 0.0) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for point: Vector2 in [Vector2(0.56, -0.19), Vector2(0.56, 0.19), Vector2(0.18, 0.50), Vector2(-0.50, 0.46), Vector2(-0.72, 0.20), Vector2(-0.72, -0.20), Vector2(-0.50, -0.46), Vector2(0.18, -0.50)]:
		ring.append(Vector3((point.x + 0.08) * scale - 0.08 - back, y, point.y * scale))
	return ring


static func _helmet(mesh: LowPoly, is_close: bool) -> void:
	_part(mesh, UPPER, Rig.IRON)
	mesh.loft([_crown(0.76, 0.78), _crown(0.88, 0.96), _crown(1.08, 1.0)], false)
	_part(mesh, UPPER, Rig.TEAM)
	# Steep like the roof of a chapel, up to one sharp ridge.
	var ridge := _crown(1.50, 1.0)
	for i in ridge.size():
		ridge[i] = Vector3(ridge[i].x * 0.58 - 0.12, 1.50, ridge[i].z * 0.06)
	mesh.loft([_crown(1.07, 1.03), _crown(1.19, 0.98), ridge])
	# Cheeks that reach forward past the gun, and plates behind them.
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(0.12, 0.98, side * 0.58), Vector3(0.70, 0.94, side * 0.235), Vector2(0.32, 0.09), Vector2(0.75, 1), 0.0, is_close)
		mesh.beam(Vector3(0.10, 1.00, side * 0.555), Vector3(-0.52, 1.03, side * 0.51), Vector2(0.30, 0.09), Vector2(0.8, 1), 0.0, is_close)
	_part(mesh, UPPER, Rig.STEEL)
	if is_close:
		mesh.horn(Vector3(-0.26, 1.16, 0.34), Vector3(-0.50, 1.24, 1.06), Vector3(-0.98, 1.88, 0.66), 0.28)
	else:
		mesh.beam(Vector3(-0.28, 1.14, 0.44), Vector3(-0.98, 1.74, 0.74), Vector2(0.19, 0.16), Vector2.ZERO, 0.0, false)
	# The left horn is broken off, and the roof beside it is torn open.
	_part(mesh, UPPER, Rig.BURNT)
	mesh.beam(Vector3(-0.28, 1.14, -0.42), Vector3(-0.48, 1.27, -0.76), Vector2(0.23, 0.21), Vector2(0.75, 0.75))
	_wound(mesh, UPPER, LowPoly.at(Vector3(-0.17, 1.352, -0.262), Vector3(-34.5, 0, 0)), 0.64, 0.48)
	_part(mesh, UPPER, Rig.GLOW)
	mesh.box(LowPoly.at(Vector3(0.455, 1.275, 0), Vector3(0, 0, 47)), Vector3(0.05, 0.07, 0.30))
	_part(mesh, UPPER, Rig.CLOTH)
	_rag(mesh, Vector3(-0.78, 1.14, 0), Vector3(-1.02, 0.62, 0), 0.46, 0.5, false)
	if not is_close:
		return
	_part(mesh, UPPER, Rig.IRON)
	# A portcullis in front of the light.
	for z: float in [-0.10, 0.0, 0.10]:
		mesh.box(LowPoly.at(Vector3(0.465, 1.285, z), Vector3(0, 0, 47)), Vector3(0.07, 0.13, 0.03))
	_part(mesh, UPPER, Rig.BRASS)
	# One blade from the visor over the ridge.
	mesh.beam(Vector3(0.40, 1.36, 0), Vector3(0.18, 1.53, 0), Vector2(0.07, 0.10), Vector2(1, 0.8))
	mesh.beam(Vector3(0.22, 1.51, 0), Vector3(-0.56, 1.51, 0), Vector2(0.07, 0.07))
	for k in 3:
		_nail(mesh, Vector3(0.12 - k * 0.28, 1.53, 0), Vector3(0.0 - k * 0.30, 1.72 + k * 0.03, 0), 0.08)
	mesh.tube(Vector3(-0.27, 1.165, 0.40), Vector3(-0.29, 1.185, 0.49), 0.125, 0.115, 7)
	# What is left of the horn ends in a splinter, and the torn plate of the roof stands up.
	_part(mesh, UPPER, Rig.BURNT)
	_nail(mesh, Vector3(-0.46, 1.26, -0.73), Vector3(-0.66, 1.46, -0.82), 0.10)
	mesh.beam(Vector3(-0.42, 1.33, -0.27), Vector3(-0.54, 1.57, -0.38), Vector2(0.03, 0.22), Vector2(1, 0.25), 0.0, false)
	_part(mesh, UPPER, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		for k in 4:
			mesh.box(LowPoly.at(Vector3(0.06 - k * 0.17, 1.10 + k * 0.004, side * (0.600 - k * 0.012))), Vector3(0.05, 0.05, 0.05))


static func _tank_gun(mesh: LowPoly, is_close: bool) -> void:
	_part(mesh, CANNON, Rig.STEEL)
	mesh.box(LowPoly.at(Vector3(0.50, 1.02, 0)), Vector3(0.26, 0.30, 0.34), Vector2(0.7, 0.75))
	_part(mesh, CANNON, Rig.IRON)
	var sides := 8 if is_close else 6
	mesh.prism(LowPoly.at(Vector3(0.52, 1.03, 0), FORWARD), sides, 0.115, 0.085, 1.00, false)
	_part(mesh, CANNON, Rig.BRASS, [Vector3.LEFT])
	mesh.prism(LowPoly.at(Vector3(0.84, 1.03, 0), FORWARD), sides, 0.14, 0.14, 0.09)
	_part(mesh, CANNON, Rig.STEEL)
	if not is_close:
		mesh.box(LowPoly.at(Vector3(1.56, 1.03, 0)), Vector3(0.24, 0.20, 0.30), Vector2(1, 0.8))
		return
	# The muzzle is a bell with two slots on each side.
	mesh.prism(LowPoly.at(Vector3(1.40, 1.03, 0), FORWARD), 8, 0.10, 0.135, 0.10)
	mesh.prism(LowPoly.at(Vector3(1.56, 1.03, 0), FORWARD), 8, 0.125, 0.175, 0.14)
	mesh.prism(LowPoly.at(Vector3(0.60, 1.03, 0), FORWARD), 8, 0.155, 0.13, 0.22)
	_part(mesh, CANNON, Rig.HOLE)
	mesh.prism(LowPoly.at(Vector3(1.695, 1.03, 0), FORWARD), 8, 0.11, 0.11, 0.012)
	_part(mesh, CANNON, Rig.BRASS)
	mesh.prism(LowPoly.at(Vector3(1.18, 1.03, 0), FORWARD), 8, 0.118, 0.118, 0.06)


## An organ of rockets: eight pipes in a rack that points at the sky.
static func _artillery(is_close: bool) -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	_tracks(mesh, 2.15, 0.80, 0.36, is_close, false)
	_skirts(mesh, -0.72, 0.42, 0.82, 0.40, is_close)
	_part(mesh, BODY, Rig.IRON)
	mesh.box(LowPoly.at(Vector3(-0.05, 0.54, 0)), Vector3(1.95, 0.40, 1.20), Vector2(0.92, 0.9))
	_part(mesh, BODY, Rig.TEAM)
	# The bow is the front of a chapel, with a steep roof.
	mesh.loft([arch(0.26, 0.46, 0.60, 0.76, 1.06), arch(1.10, 0.46, 0.44, 0.68, 1.00)])
	_part(mesh, BODY, Rig.GLOW, [Vector3.LEFT])
	if is_close:
		for z: float in [-0.19, 0.0, 0.19]:
			var high := 0.28 if z == 0.0 else 0.18
			mesh.box(LowPoly.at(Vector3(1.11, 0.52 + high * 0.5, z)), Vector3(0.04, high, 0.06), Vector2(1, 0.3))
	else:
		mesh.box(LowPoly.at(Vector3(1.12, 0.66, 0)), Vector3(0.05, 0.16, 0.34), Vector2(1, 0.4))
	# Spades that hold it when it fires.
	_part(mesh, BODY, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.85, 0.55, side * 0.42), Vector3(-1.55, 0.05, side * 0.52), Vector2(0.14, 0.30), Vector2(0.6, 1.2))
	_part(mesh, UPPER, Rig.IRON)
	mesh.prism(LowPoly.at(Vector3(-0.15, 0.74, 0)), 8, 0.56, 0.48, 0.16, false)
	_part(mesh, UPPER, Rig.STEEL)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.35, 0.80, side * 0.66), Vector3(-0.05, 1.42, side * 0.66), Vector2(0.24, 0.10), Vector2(0.7, 1), 0.0, false)
	if is_close:
		_organ_cart_details(mesh)
	mesh.frame = LowPoly.at(Vector3(-0.12, 1.22, 0), Vector3(0, 0, 42))
	_organ(mesh, is_close)
	mesh.frame = Transform3D.IDENTITY
	return mesh.commit()


static func _organ_cart_details(mesh: LowPoly) -> void:
	_part(mesh, BODY, Rig.BRASS)
	mesh.beam(Vector3(0.40, 1.055, 0), Vector3(1.16, 1.01, 0), Vector2(0.06, 0.06))
	_nail(mesh, Vector3(1.10, 1.00, 0), Vector3(1.16, 1.28, 0), 0.09)
	# A plate riveted over a crack in the left of the bow.
	_part(mesh, BODY, Rig.BURNT)
	mesh.beam(Vector3(0.62, 1.00, -0.06), Vector3(0.70, 0.74, -0.45), Vector2(0.24, 0.035), Vector2(0.8, 1))
	_part(mesh, BODY, Rig.BRASS)
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(1.13, 0.66, side * 0.41), Vector3(1.13, 1.03, side * 0.01), Vector2(0.06, 0.06))
		_part(mesh, BODY, Rig.STEEL)
		# Buttresses that end in points, and teeth below the front.
		if side > 0.0:
			mesh.beam(Vector3(1.12, 0.34, 0.46), Vector3(1.10, 0.92, 0.46), Vector2(0.13, 0.10), Vector2(0.3, 0.3))
		else:
			mesh.beam(Vector3(1.12, 0.34, -0.46), Vector3(1.11, 0.60, -0.47), Vector2(0.13, 0.10), Vector2(0.8, 0.8))
		for k in 2:
			_nail(mesh, Vector3(1.06, 0.44, side * (0.11 + k * 0.20)), Vector3(1.38, 0.24, side * (0.12 + k * 0.24)), 0.11)
		_part(mesh, BODY, Rig.BRASS)
	# The claws of the spades, and the pistons that push them down.
	for side: float in [-1.0, 1.0]:
		_part(mesh, BODY, Rig.STEEL)
		for k in 3:
			mesh.beam(Vector3(-1.44, 0.16, side * 0.52 + (k - 1) * 0.12), Vector3(-1.72, 0.0, side * 0.54 + (k - 1) * 0.15), Vector2(0.09, 0.08), Vector2(0.2, 0.3), 0.0, false)
		_part(mesh, BODY, Rig.POLISHED)
		mesh.tube(Vector3(-0.80, 0.70, side * 0.42), Vector3(-1.28, 0.36, side * 0.48), 0.05, -1.0, 6)
		# The wheel that raises the pipes.
		_part(mesh, UPPER, Rig.BRASS)
		var wheel := LowPoly.at(Vector3(-0.12, 1.20, side * 0.72), Vector3(side * 90, 0, 0))
		mesh.prism(wheel, 10, 0.25, 0.25, 0.06)
		# The left wheel has lost teeth.
		for k in 8 if side > 0.0 else 5:
			var angle := TAU * k / 8.0
			mesh.box(wheel * LowPoly.at(Vector3(cos(angle) * 0.27, 0.03, sin(angle) * 0.27), Vector3(0, -rad_to_deg(angle), 0)), Vector3(0.07, 0.06, 0.07))
		_part(mesh, UPPER, Rig.STEEL)
		mesh.prism(wheel, 6, 0.10, 0.06, 0.11)
	# The fire that lights the fuses.
	_part(mesh, BODY, Rig.FIRE, [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK])
	mesh.box(LowPoly.at(Vector3(-0.90, 0.735, 0)), Vector3(0.16, 0.05, 0.50))
	_part(mesh, BODY, Rig.IRON, [Vector3.FORWARD, Vector3.BACK])
	for k in 4:
		mesh.box(LowPoly.at(Vector3(-0.90, 0.77, (k - 1.5) * 0.14)), Vector3(0.22, 0.04, 0.035))


static func _organ(mesh: LowPoly, is_close: bool) -> void:
	_part(mesh, CANNON, Rig.IRON)
	mesh.box(LowPoly.at(Vector3.ZERO), Vector3(1.40, 0.56, 1.14))
	_part(mesh, CANNON, Rig.TEAM)
	# The cheeks rise to a point, as the case of an organ does.
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.72, 0.02, side * 0.62), Vector3(1.10, 0.18, side * 0.62), Vector2(0.72, 0.09), Vector2(0.30, 1), 0.0, is_close)
	mesh.loft([arch(0.64, 0.50, 0.26, 0.31, 0.42), arch(-0.40, 0.34, 0.26, 0.33, 0.48), arch(-0.98, 0.08, 0.27, 0.32, 0.42)])
	var sides := 8 if is_close else 4
	for row in 2:
		for i in 4:
			var z := (i - 1.5) * 0.265
			var y := -0.13 + row * 0.26
			# The pipes in the middle are the longest.
			var long := 0.10 if absf(i - 1.5) < 1.0 else 0.0
			# One pipe of the upper row burst: a short torn stub with the ember inside.
			if row == 1 and i == 0:
				_part(mesh, CANNON, Rig.BURNT)
				mesh.prism(LowPoly.at(Vector3(0.68, y, z), FORWARD), sides, 0.115, 0.135, 0.09, false)
				_part(mesh, CANNON, Rig.FIRE)
				mesh.prism(LowPoly.at(Vector3(0.72, y, z), FORWARD), sides, 0.12, 0.0, 0.01, false)
				continue
			_part(mesh, CANNON, Rig.STEEL)
			mesh.prism(LowPoly.at(Vector3(0.68, y, z), FORWARD), sides, 0.115, 0.115, 0.14 + long, false)
			_part(mesh, CANNON, Rig.BRASS)
			mesh.prism(LowPoly.at(Vector3(0.81 + long, y, z), FORWARD), sides, 0.105, 0.0, 0.26, false)
	_part(mesh, CANNON, Rig.HOLE)
	mesh.box(LowPoly.at(Vector3(-0.71, 0, 0)), Vector3(0.05, 0.44, 0.98))
	# The roof of the case is burnt through on the same side.
	_wound(mesh, CANNON, LowPoly.at(Vector3(-0.24, 0.432, -0.17), Vector3(-29, 0, 0)), 0.86, 0.40)
	if not is_close:
		return
	_part(mesh, CANNON, Rig.BRASS)
	mesh.beam(Vector3(0.66, 0.43, 0), Vector3(-0.96, 0.44, 0), Vector2(0.06, 0.06))
	for side: float in [-1.0, 1.0]:
		mesh.beam(Vector3(-0.70, 0.38, side * 0.62), Vector3(1.12, 0.29, side * 0.62), Vector2(0.06, 0.13), Vector2(0.8, 0.8))
		_part(mesh, CANNON, Rig.STEEL)
		# Spires at the corners, and buttresses on the cheeks.
		if side > 0.0:
			_nail(mesh, Vector3(-0.62, 0.36, 0.60), Vector3(-0.86, 0.86, 0.66), 0.13)
		else:
			mesh.beam(Vector3(-0.62, 0.36, -0.60), Vector3(-0.71, 0.55, -0.63), Vector2(0.13, 0.13), Vector2(0.7, 0.7))
		for k in 3:
			mesh.beam(Vector3(-0.42 + k * 0.40, -0.28 + k * 0.05, side * 0.68), Vector3(-0.42 + k * 0.40, 0.30 - k * 0.02, side * 0.67), Vector2(0.10, 0.07), Vector2(0.5, 0.6), 0.0, false)
		_part(mesh, CANNON, Rig.BRASS)
	# What burns behind each rocket.
	_part(mesh, CANNON, Rig.FIRE)
	for i in 4:
		mesh.box(LowPoly.at(Vector3(-0.735, 0.0, (i - 1.5) * 0.25)), Vector3(0.02, 0.26, 0.07), Vector2(1, 1))


# ------------------------------------------------------------------------ aircraft


## An aircraft: a spearhead between four blades that beat.
static func _wasp(is_close: bool) -> ArrayMesh:
	var mesh := _start(1.0, 0.0)
	var sides := 8 if is_close else 5
	_part(mesh, BODY, Rig.IRON)
	mesh.loft([_slice(0.74, 0.60, 0.17, 0.18, sides), _slice(0.34, 0.66, 0.25, 0.28, sides), _slice(-0.30, 0.68, 0.24, 0.26, sides), _slice(-0.48, 0.68, 0.14, 0.15, sides)], false)
	# A sting that hangs down behind.
	mesh.loft([_slice(-0.44, 0.68, 0.13, 0.14, sides), _slice(-0.72, 0.66, 0.21, 0.22, sides), _slice(-1.14, 0.53, 0.13, 0.13, sides)], false)
	_part(mesh, BODY, Rig.STEEL)
	if is_close:
		mesh.horn(Vector3(-1.06, 0.55, 0), Vector3(-1.62, 0.46, 0), Vector3(-1.86, -0.02, 0), 0.24)
	else:
		mesh.beam(Vector3(-1.08, 0.55, 0), Vector3(-1.86, 0.08, 0), Vector2(0.24, 0.22), Vector2.ZERO, 0.0, false)
	_part(mesh, BODY, Rig.TEAM)
	mesh.loft([arch(0.66, 0.13, 0.72, 0.80, 0.90), arch(0.20, 0.31, 0.74, 0.90, 1.04), arch(-0.34, 0.24, 0.76, 0.92, 1.04), arch(-1.00, 0.03, 0.82, 0.90, 0.96)])
	_part(mesh, BODY, Rig.BRASS)
	mesh.beam(Vector3(0.66, 0.78, 0), Vector3(1.22, 0.40, 0), Vector2(0.32, 0.36), Vector2(0.3, 0.2))
	for side: float in [-1.0, 1.0]:
		_part(mesh, BODY, Rig.GLOW)
		mesh.box(LowPoly.at(Vector3(0.86, 0.70, side * 0.15), Vector3(0, side * 14, -34)), Vector3(0.26, 0.08, 0.09))
		_part(mesh, BODY, Rig.FIRE)
		mesh.box(LowPoly.at(Vector3(-0.30, 0.66, side * 0.265)), Vector3(0.24, 0.16, 0.06))
		_part(mesh, WING, Rig.STEEL)
		mesh.beam(Vector3(0.30, 0.90, side * 0.18), Vector3(-0.10, 1.04, side * 1.85), Vector2(0.05, 0.40), Vector2(0.6, 0.12), 0.0, false)
		if side > 0.0:
			mesh.beam(Vector3(-0.12, 0.90, 0.18), Vector3(-0.95, 0.98, 1.40), Vector2(0.05, 0.34), Vector2(0.6, 0.12), 0.0, false)
		else:
			# The rear left blade is broken off.
			_part(mesh, WING, Rig.BURNT)
			mesh.beam(Vector3(-0.12, 0.90, -0.18), Vector3(-0.50, 0.936, -0.74), Vector2(0.05, 0.34), Vector2(0.6, 0.8))
		_part(mesh, WING, Rig.TEAM)
		mesh.beam(Vector3(0.36, 0.93, side * 0.24), Vector3(0.12, 1.02, side * 1.10), Vector2(0.06, 0.16), Vector2(0.6, 0.3), 0.0, false)
		_part(mesh, BODY, Rig.IRON)
		if is_close:
			mesh.tube(Vector3(-0.34, 0.40, side * 0.30), Vector3(0.10, 0.38, side * 0.30), 0.105, 0.09, 7)
			mesh.tube(Vector3(0.08, 0.38, side * 0.30), Vector3(0.84, 0.36, side * 0.30), 0.055, 0.045, 7)
		else:
			mesh.beam(Vector3(-0.30, 0.40, side * 0.30), Vector3(0.78, 0.36, side * 0.30), Vector2(0.16, 0.16), Vector2(0.6, 0.6), 0.0, false)
	# Its back is torn open on the left.
	_wound(mesh, BODY, LowPoly.at(Vector3(-0.10, 0.985, -0.125), Vector3(-31, 0, 0)), 0.70, 0.28)
	if is_close:
		_wasp_details(mesh)
	return mesh.commit()


static func _wasp_details(mesh: LowPoly) -> void:
	# Hoops around its tail.
	_part(mesh, BODY, Rig.BRASS)
	for hoop: Array in [[-0.60, 0.665, 0.190], [-0.80, 0.637, 0.205], [-0.98, 0.58, 0.175]]:
		mesh.loft([_slice(hoop[0] + 0.03, hoop[1], hoop[2], hoop[2], 8), _slice(hoop[0] - 0.03, hoop[1] - 0.01, hoop[2], hoop[2], 8)])
	for k in 3:
		_nail(mesh, Vector3(0.14 - k * 0.26, 1.01, 0), Vector3(-0.02 - k * 0.28, 1.22 - k * 0.03, 0), 0.065)
	for side: float in [-1.0, 1.0]:
		_part(mesh, BODY, Rig.BRASS)
		mesh.tube(Vector3(0.14, 0.38, side * 0.30), Vector3(0.20, 0.38, side * 0.30), 0.085, -1.0, 7)
		mesh.tube(Vector3(0.74, 0.362, side * 0.30), Vector3(0.84, 0.36, side * 0.30), 0.06, 0.075, 7)
		_part(mesh, BODY, Rig.STEEL)
		# Jaws, and legs that are drawn in.
		if side > 0.0:
			mesh.horn(Vector3(0.94, 0.50, 0.12), Vector3(1.30, 0.40, 0.34), Vector3(1.50, 0.20, 0.03), 0.10)
		else:
			_nail(mesh, Vector3(0.94, 0.50, -0.12), Vector3(1.19, 0.43, -0.27), 0.10)
		for k in 2 if side > 0.0 else 1:
			mesh.beam(Vector3(0.20 - k * 0.36, 0.52, side * 0.22), Vector3(-0.02 - k * 0.38, 0.28, side * 0.50), Vector2(0.06, 0.06), Vector2(0.7, 0.7), 0.0, false)
			_nail(mesh, Vector3(-0.02 - k * 0.38, 0.30, side * 0.49), Vector3(-0.34 - k * 0.38, 0.12, side * 0.40), 0.05)
		_part(mesh, BODY, Rig.IRON)
		# Shutters in front of the fire.
		for k in 2:
			mesh.box(LowPoly.at(Vector3(-0.26 - k * 0.09, 0.66, side * 0.295)), Vector3(0.025, 0.20, 0.03))
		# Ribs that carry the blades, and hooks at their ends.
		_part(mesh, WING, Rig.IRON)
		mesh.beam(Vector3(0.14, 0.955, side * 0.30), Vector3(-0.10, 1.075, side * 1.80), Vector2(0.04, 0.05), Vector2(0.6, 0.4))
		if side > 0.0:
			mesh.beam(Vector3(-0.22, 0.945, 0.30), Vector3(-0.90, 1.01, 1.32), Vector2(0.04, 0.05), Vector2(0.6, 0.4))
		else:
			# The bare rib sticks out of the stump.
			mesh.beam(Vector3(-0.22, 0.945, -0.30), Vector3(-0.72, 0.99, -0.90), Vector2(0.04, 0.05), Vector2(0.6, 0.4))
		_part(mesh, WING, Rig.BRASS)
		mesh.tube(Vector3(0.30, 0.90, side * 0.24), Vector3(0.02, 0.94, side * 0.25), 0.065, -1.0, 6)
		_part(mesh, WING, Rig.STEEL)
		for k in 3:
			var z := side * (0.62 + k * 0.38)
			_nail(mesh, Vector3(0.02 - k * 0.055, 0.96 + k * 0.03, z), Vector3(-0.30 - k * 0.05, 0.96 + k * 0.03, z + side * 0.10), 0.05)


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
			mesh.beam(Vector3(0.36, 0.76, 0), Vector3(-0.82, 0.98, 0), Vector2(0.50, 0.54), Vector2(0.15, 0.08), 0.0, false)
			_part(mesh, CANNON, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(0.26, 0.74, 0)), Vector3(0.88, 0.10, 0.78))
		GameSim.ANTI_ARMOR:
			mesh = _start(0.55, 0.35)
			_legs_shadow(mesh, 0.24, 0.55, 0.22)
			_part(mesh, UPPER, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(-0.08, 0.90, -0.04)), Vector3(0.66, 0.74, 0.76), Vector2(0.9, 0.7))
			_part(mesh, CANNON, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(-0.08, 1.45, 0.28)), Vector3(1.36, 0.58, 0.62), Vector2(0.84, 0.12))
		GameSim.TANK:
			_part(mesh, BODY, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(0, 0.34, 0)), Vector3(2.0, 0.44, 1.92), Vector2(0.9, 1))
			mesh.beam(Vector3(0.55, 0.55, 0), Vector3(1.36, 0.36, 0), Vector2(0.44, 1.04), Vector2(0.25, 0.10), 0.0, false)
			_part(mesh, UPPER, Rig.IRON)
			mesh.box(LowPoly.at(Vector3(-0.10, 1.09, 0)), Vector3(1.24, 0.56, 1.00), Vector2(0.5, 0.5))
			mesh.beam(Vector3(-0.28, 1.14, 0.44), Vector3(-0.98, 1.78, 0.74), Vector2(0.20, 0.17), Vector2.ZERO, 0.0, false)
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
			mesh.beam(Vector3(1.10, 0.62, 0), Vector3(-1.86, 0.36, 0), Vector2(0.50, 0.56), Vector2(0.2, 0.2))
			_part(mesh, WING, Rig.IRON, [Vector3.UP])
			mesh.hidden.erase(Vector3.DOWN)
			for side: float in [-1.0, 1.0]:
				mesh.beam(Vector3(0.30, 0.90, side * 0.18), Vector3(-0.10, 1.04, side * 1.85), Vector2(0.05, 0.40), Vector2(0.6, 0.12), 0.0, false)
				if side > 0.0:
					mesh.beam(Vector3(-0.12, 0.90, 0.18), Vector3(-0.95, 0.98, 1.40), Vector2(0.05, 0.34), Vector2(0.6, 0.12), 0.0, false)
				else:
					mesh.beam(Vector3(-0.12, 0.90, -0.18), Vector3(-0.50, 0.936, -0.74), Vector2(0.05, 0.34), Vector2(0.6, 0.8), 0.0, false)
		_:
			return null
	return mesh.commit()


static func _legs_shadow(mesh: LowPoly, z: float, hip: float, thick: float) -> void:
	for side: float in [-1.0, 1.0]:
		_part(mesh, LEFT_LEG if side < 0.0 else RIGHT_LEG, Rig.IRON)
		mesh.beam(Vector3(0.05, hip * 1.12, side * z), Vector3(0.05, 0.03, side * z), Vector2(thick * 1.5, thick), Vector2(1.3, 1), 0.0, false)


## Few faces, because there are many: a seed pod of cast iron between two blades, split along
## its ridge so that it glows.
static func _drone(is_close: bool) -> ArrayMesh:
	var mesh := LowPoly.new()
	mesh.uv2 = Vector2(0.4, 0.0)
	# Its front end is inside of the beak.
	mesh.hidden = [Vector3.DOWN, Vector3.RIGHT]
	mesh.uv = Vector2(UPPER, Rig.TEAM)
	# A shell that is pointed at both ends, like a seed, with a bare beak.
	mesh.loft([arch(0.26, 0.19, 0.60, 0.72, 0.84), arch(-0.20, 0.22, 0.62, 0.78, 0.91), arch(-0.46, 0.12, 0.66, 0.76, 0.84)], is_close)
	mesh.hidden = [Vector3.DOWN]
	mesh.uv = Vector2(UPPER, Rig.BURNT)
	mesh.loft([arch(0.72, 0.01, 0.54, 0.56, 0.58), arch(0.25, 0.15, 0.60, 0.69, 0.79)], false)
	# The seam that the fire split, wider on the left.
	mesh.uv = Vector2(UPPER, Rig.MELT)
	mesh.loft([_seam(0.27, 0.845, 0.0, 0.0), _seam(-0.14, 0.915, -0.11, 0.05), _seam(-0.46, 0.848, 0.0, 0.0)], false)
	mesh.uv = Vector2(UPPER, Rig.STEEL)
	# One blade is whole, the other broke off.
	mesh.beam(Vector3(0.05, 0.72, 0.14), Vector3(-0.55, 0.95, 0.72), Vector2(0.1, 0.34), Vector2.ZERO, 0.0, false)
	mesh.beam(Vector3(0.05, 0.72, -0.14), Vector3(-0.32, 0.86, -0.50), Vector2(0.1, 0.34), Vector2(0.8, 0.6), 0.0, is_close)
	mesh.uv = Vector2(UPPER, Rig.GLOW)
	mesh.beam(Vector3(-0.38, 0.72, 0), Vector3(-0.62, 0.74, 0), Vector2(0.2, 0.26), Vector2(0.4, 0.4), 0.0, is_close)
	if not is_close:
		return mesh.commit()
	for side: float in [-1.0, 1.0]:
		mesh.uv = Vector2(UPPER, Rig.GLOW)
		mesh.box(LowPoly.at(Vector3(0.36, 0.68, side * 0.085), Vector3(side * 30, side * 16, -22)), Vector3(0.12, 0.025, 0.035))
		mesh.uv = Vector2(UPPER, Rig.STEEL)
		# Jaws, and a second pair of blades below the first. The left side has lost both tips.
		if side > 0.0:
			mesh.horn(Vector3(0.28, 0.60, 0.14), Vector3(0.66, 0.56, 0.28), Vector3(0.86, 0.46, 0.04), 0.075)
		else:
			_nail(mesh, Vector3(0.28, 0.60, -0.14), Vector3(0.52, 0.56, -0.24), 0.075)
		mesh.beam(Vector3(-0.10, 0.66, side * 0.14), Vector3(-0.72, 0.60, side * 0.52), Vector2(0.06, 0.20), Vector2.ZERO, 0.0, false)
	mesh.uv = Vector2(UPPER, Rig.BRASS)
	mesh.beam(Vector3(0.10, 0.765, 0.17), Vector3(-0.50, 0.965, 0.68), Vector2(0.05, 0.05), Vector2.ZERO, 0.0, false)
	# A clamp of cast iron keeps the pod from bursting.
	mesh.uv = Vector2(UPPER, Rig.IRON)
	mesh.loft([arch(0.08, 0.225, 0.62, 0.775, 0.915), arch(0.01, 0.23, 0.62, 0.78, 0.925)], false)
	mesh.tube(Vector3(-0.36, 0.73, 0), Vector3(-0.48, 0.74, 0), 0.17, 0.15, 6)
	return mesh.commit()


## A cut through the glowing seam of the drone: as wide as `half` to each side of `z`.
static func _seam(x: float, y: float, z: float, half: float) -> PackedVector3Array:
	var low := y - 0.012 - absf(z) * 0.25
	return [Vector3(x, low, z - half), Vector3(x, y + 0.008, z * 0.5), Vector3(x, low, z + half)]
