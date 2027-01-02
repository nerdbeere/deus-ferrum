extends RefCounted
## The front of Brood: the iron frame of her chest with the crucible that feeds the moulds, the
## arms, the child that she carries, and the mask. See `brood_parts.gd`.

const Beast := preload("res://tools/saints/hide.gd")

const UP := Vector3.UP
const FORWARD := Vector3.RIGHT
const SIDES: Array[float] = [-1.0, 1.0]


## A seed of iron between blades, and it still glows in its seams. `place` has its nose at X.
static func child(b: Beast, bone: int, place: Transform3D) -> void:
	b.on(bone, Beast.EMBER)
	b.limb([place * Vector3(-0.40, 0, 0), place * Vector3(-0.1, 0, 0), place * Vector3(0.22, 0, 0), place * Vector3(0.44, 0, 0)], [0.03, 0.13, 0.12, 0.02], 5, 4, place.basis.y)
	b.on(bone, Beast.COLD)
	for k in 4:
		var out := Basis(FORWARD, (k + 0.5) * TAU / 4.0) * UP
		b.shard(place * (Vector3(0.52, 0, 0) + out * 0.02), place * (Vector3(-0.48, 0, 0) + out * 0.09), 0.20, place.basis * out, 0.17, 0.04, 0.42)
	b.on(bone, Beast.STEEL)
	for side in SIDES:
		# The wings are folded.
		b.shard(place * Vector3(0.12, 0.16, side * 0.10), place * Vector3(-0.78, 0.20, side * 0.34), 0.22, place.basis * Vector3(0, 1, side * 0.5), 0.05, 0.03, 0.55)


static func _frame(b: Beast, chest: int, spine: Beast.Spine) -> void:
	b.on(chest, Beast.COLD)
	b.skin(spine, 6, 7, 0.44, 1.0)
	# Plates down her back, each with a nail.
	for k in 4:
		var from := 0.90 - k * 0.105
		var rows := []
		for r in 3:
			var row := PackedVector3Array()
			for c in 5:
				var v := c / 2.0 - 1.0
				row.append(spine.point(from - r / 2.0 * 0.135 + 0.03 * absf(v) * r * 0.5, v * 1.35, 0.05 + 0.06 * r + (0.05 if c == 2 else 0.0)))
			rows.append(row)
		b.on(chest, Beast.TEAM)
		b.patch(rows, spine.place(from - 0.07).origin, 0.07)
	# Ribs that hold the fire.
	for k in 4:
		var y := 2.98 + k * 0.36
		var wide: float = [0.64, 0.82, 0.88, 0.76][k]
		for side in SIDES:
			b.on(chest, Beast.IRON if side > 0.0 else Beast.BURNT)
			b.limb([Vector3(1.05, y + 0.10, side * 0.20), Vector3(1.25, y + 0.12, side * wide), Vector3(1.75, y - 0.02, side * (wide + 0.02)), Vector3(2.10, y - 0.16, side * 0.26), Vector3(2.16, y - 0.18, side * -0.06)], [0.08, 0.10, 0.10, 0.08, 0.06], 5, 6, UP)
	# The breastbone ends below the crucible, so that nothing crosses its light.
	b.on(chest, Beast.COLD)
	b.limb([Vector3(2.02, 2.58, 0), Vector3(2.16, 2.88, 0), Vector3(2.18, 3.22, 0)], [0.03, 0.09, 0.06], 5, 4, FORWARD)


## Her ember. It swings in the frame.
static func _crucible(b: Beast, chest: int) -> void:
	var at := Vector3(1.62, 3.10, 0)
	var pot := b.bone(chest, at + Vector3(0, 0.62, 0), { "cast": Vector4(0.25, 0.3, 0.2, 0.4), "idle": 0.04, "walk": 0.05, "late": 0.07, "loose": 0.3, "jolt": 0.03, "brace": 0.10 })
	var place := Transform3D(Basis.IDENTITY, at)
	b.on(pot, Beast.COLD)
	b.lathe(place, [Vector2(0, 0), Vector2(0.30, 0.02), Vector2(0.46, 0.24), Vector2(0.50, 0.58)], 10)
	b.on(pot, Beast.BRASS)
	b.lathe(place, [Vector2(0.50, 0.50), Vector2(0.57, 0.54), Vector2(0.57, 0.64), Vector2(0.44, 0.64), Vector2(0.42, 0.54)], 10)
	b.on(pot, Beast.EMBER)
	b.lathe(place, [Vector2(0.44, 0.60), Vector2(0.24, 0.68), Vector2(0, 0.72)], 10)


## The needle on her right: what it hits, her children find.
static func _needle(b: Beast, chest: int) -> void:
	var shoulder := Vector3(1.20, 4.25, 0.35)
	var z := 1.42
	var mount := Vector3(1.20, 4.25, z)
	b.on(chest, Beast.COLD)
	b.limb([shoulder, Vector3(1.05, 4.62, 0.85), mount], [0.14, 0.18, 0.13], 7, 7, FORWARD)
	var gun := b.bone(chest, mount, { "axis": Vector3(0, 0.2, 1), "way": FORWARD, "pull": -0.45, "attack": 0.05, "push": Vector4(0, 0, 0.9, 0), "cast": Vector4(0.25, 0.1, -0.22, 0.45), "idle": 0.015, "late": 0.01, "loose": 0.1 })
	var place := Transform3D(Basis(Vector3.BACK, -PI / 2 - 0.02), mount)
	b.on(gun, Beast.COLD)
	b.lathe(place, [Vector2(0, -0.85), Vector2(0.14, -0.80), Vector2(0.24, -0.45), Vector2(0.25, 0.25), Vector2(0.15, 0.75), Vector2(0.10, 1.05)], 8)
	b.on(gun, Beast.TEAM)
	b.shard(mount + Vector3(0.80, 0.14, 0), mount + Vector3(-1.10, 0.52, 0), 0.52, UP, 0.14, 0.08, 0.45)
	b.on(gun, Beast.BRASS)
	for k in 3:
		var y := 0.52 + k * 0.26
		b.lathe(place, [Vector2(0.12, y), Vector2(0.24 - k * 0.03, y), Vector2(0.24 - k * 0.03, y + 0.10), Vector2(0.10, y + 0.10)], 8)
	b.on(gun, Beast.POLISHED)
	b.lathe(place, [Vector2(0.085, 1.0), Vector2(0.065, 2.1), Vector2(0.03, 2.75)], 6)
	for side in SIDES:
		b.beam(place * Vector3(0, 2.05, 0), place * Vector3(side * 0.24, 1.72, 0), Vector2(0.09, 0.07), Vector2.ZERO)
	b.on(gun, Beast.GLOW)
	b.lathe(place, [Vector2(0.045, 2.68), Vector2(0.0, 3.15)], 6)


## The casting tongs on her left lift the next child out.
static func _tongs(b: Beast, chest: int) -> void:
	var shoulder := Vector3(1.20, 4.25, -0.35)
	var elbow := Vector3(1.55, 5.05, -1.55)
	var wrist := Vector3(2.60, 4.75, -1.70)
	var arm := b.bone(chest, shoulder, { "axis": Vector3(0, -0.25, 1), "cast": Vector4(0.45, 0.25, 0.35, 0.65), "attack": 0.07, "walk": 0.03, "idle": 0.03, "rate": 0.9, "late": 0.04, "loose": 0.15, "jolt": -0.02 })
	b.on(arm, Beast.COLD)
	b.limb([shoulder, shoulder.lerp(elbow, 0.5) + Vector3(0, 0.14, 0), elbow], [0.14, 0.18, 0.12], 7, 7, FORWARD)
	b.limb([elbow, elbow.lerp(wrist, 0.5) + Vector3(0, 0.08, 0), wrist], [0.12, 0.15, 0.10], 7, 6)
	b.on(arm, Beast.BURNT)
	b.shard(shoulder + Vector3(0, 0.18, -0.10), elbow + Vector3(-0.12, 0.42, -0.25), 0.50, Vector3(-0.3, 1, 0), 0.14, 0.08, 0.5)
	b.on(arm, Beast.BRASS)
	b.joint(elbow, 0.17, 0.32)
	b.tube(wrist + Vector3(0, 0.14, 0), wrist - Vector3(0, 0.14, 0), 0.16, -1.0, 8)
	for side in SIDES:
		var jaw := b.bone(arm, wrist, { "axis": UP, "cast": Vector4(-0.45, -0.2, -0.40, -0.5) * side, "attack": -0.10 * side, "idle": 0.05 * side, "late": 0.08, "loose": 0.2 })
		b.on(jaw, Beast.STEEL)
		b.limb([wrist - Vector3(0.50, -0.1, side * 0.16), wrist, wrist + Vector3(0.45, -0.14, side * 0.30), wrist + Vector3(0.90, -0.34, side * 0.24), wrist + Vector3(1.15, -0.48, side * 0.10)], [0.05, 0.12, 0.10, 0.09, 0.09], 6, 8)
		b.beam(wrist + Vector3(1.05, -0.43, side * 0.11), wrist + Vector3(1.85, -0.92, side * 0.10), Vector2(0.26, 0.11), Vector2(0.6, 0.8))
