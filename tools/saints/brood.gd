extends RefCounted
## Brood after the furnace took her children: the arch of her moulds is broken and hangs behind
## her, held by chains on a crooked mast. One mould is torn away down to its hoops. One leg is
## gone, one is a stilt, one ends in casting tongs. Her mask is wired together.

const Kit := preload("res://tools/saints/brood_kit.gd")
const Beast := preload("res://tools/saints/hide.gd")
const Brood := preload("res://tools/saints/brood_parts.gd")
const Front := preload("res://tools/saints/brood_front.gd")

const UP := Vector3.UP
const FORWARD := Vector3.RIGHT
const SIDES: Array[float] = [-1.0, 1.0]
const CUTS: Array[float] = [0.13, 0.29, 0.44, 0.60, 0.74, 0.88]
## Her front hangs lower than it was built.
const BOWED := Vector3(-0.35, -0.75, 0)
const MAST := Vector3(-0.75, 5.75, 0.55)


static func rig() -> Rig:
	var b := Kit.new(Rig.SAINT)
	# She limps: short steps, and a body that falls into each of them.
	b.gait = Vector4(0.66, 0.70, 0.50, 0.11)
	b.weight = Vector4(0.10, 0.045, 0.02, 0.10)
	b.temper = Vector4(0.15, 1.8, 0.14, 0.44)
	var body := Kit.body_bone(b, Vector3(-0.2, 2.2, 0))
	_thorax(b, body)
	_abdomen(b, body)
	b.put(Transform3D(Basis(Vector3.BACK, -0.10) * Basis(FORWARD, -0.12), BOWED))
	var chest := Kit.chest_bone(b, body, Vector3(0.65, 2.75, 0))
	Front._frame(b, chest, Brood.trunk())
	# It hangs askew, on the side that burnt.
	var bowed: Transform3D = b._shift
	b.put(bowed * Transform3D(Basis(FORWARD, -0.35), Vector3(0.0, -0.35, 0.80)))
	Front._crucible(b, chest)
	b.put(bowed)
	Kit.cradle(b, chest)
	Front._needle(b, chest)
	Front._tongs(b, chest)
	_head(b, chest)
	b.put()
	_legs(b, body)
	return b


static func _abdomen(b: Kit, body: int) -> void:
	# It rises, breaks at its highest place, and its end hangs down behind her to her left.
	var spine := Kit.arch([
		[Vector3(-4.55, 1.95, -1.15), 0.24, 0.22, 0.22], [Vector3(-4.65, 2.85, -1.10), 0.62, 0.46, 0.46], [Vector3(-4.35, 3.95, -0.90), 0.98, 0.66, 0.70], [Vector3(-3.55, 4.80, -0.60), 1.16, 0.72, 0.80],
		[Vector3(-2.50, 4.65, -0.28), 1.20, 0.74, 0.82], [Vector3(-1.80, 3.60, -0.06), 1.00, 0.62, 0.68], [Vector3(-1.35, 2.62, 0), 0.52, 0.36, 0.40], [Vector3(-0.85, 2.15, 0), 0.24, 0.20, 0.22],
	], Vector3(-2.95, 2.50, -0.55))
	b.on(body, Beast.COLD)
	b.skin(spine, 5, 8, 0.85, 1.0)
	var rings := Kit.rings(b, body, Vector3(-1.1, 2.4, 0), 5, 0.55)
	for i in 5:
		var t0 := CUTS[i]
		var t1 := CUTS[i + 1]
		var mid := (t0 + t1) * 0.5
		var ring := rings[i]
		b.on(ring, Beast.STEEL if i == 2 else Beast.COLD)
		Brood._collar(b, spine, t0, 0.20, -0.22, 0.14, 14)
		if i == 2:
			_torn(b, ring, spine, t0, t1)
			continue
		if i == 4:
			Brood._collar(b, spine, t1, 0.16, -0.25, 0.12, 12)
		Kit.core(b, ring, spine, t0, t1)
		b.on(ring, Beast.TEAM if i in [1, 4] else Beast.BURNT)
		Kit.shell(b, spine, t0 + 0.012, t1 - 0.012, -0.65, 0.65, { "columns": 4 })
		b.on(ring, Beast.BURNT if i == 1 else Beast.IRON)
		Kit.shell(b, spine, t0 + 0.012, t1 - 0.012, 2.67, TAU - 2.67, { "columns": 4, "lift": 0.02 })
		if i != 1:
			Kit.runner(b, ring, spine, t0, t1, 0.24, 0.06)
		Brood._cup(b, ring, spine, mid, 0.20)
		for side in SIDES:
			_mould(b, ring, spine, i, side)
	_patches(b, rings, spine)
	Brood._spout(b, rings[0], spine)
	# The mast was a casting hook once. It carries what her back can not.
	b.on(body, Beast.STEEL)
	b.limb([Vector3(-0.35, 2.0, 0.30), Vector3(-0.60, 3.4, 0.50), MAST, MAST + Vector3(-0.45, 0.50, -0.05), MAST + Vector3(-1.00, 0.20, -0.15), MAST + Vector3(-0.95, -0.15, -0.14)], [0.15, 0.14, 0.11, 0.10, 0.08, 0.0], 6, 12, FORWARD)
	b.on(body, Beast.RUST)
	for y: float in [2.7, 3.0, 4.9]:
		b.tube(Vector3(-0.57, y, 0.44), Vector3(-0.60, y + 0.12, 0.45), 0.20, -1.0, 7)
	b.on(body, Beast.STEEL)
	var hook := MAST + Vector3(-0.75, 0.35, -0.10)
	b.chain(hook, spine.point(CUTS[3], PI, 0.10), 0.26)
	b.chain(hook, spine.point(CUTS[1], PI, 0.10), 0.26)


## Nothing is left of this one but hoops, and the melt that runs through to the next.
static func _torn(b: Kit, ring: int, spine: Beast.Spine, t0: float, t1: float) -> void:
	b.on(ring, Beast.MELT)
	var path := []
	for k in 5:
		path.append(spine.point(lerpf(t0, t1, k / 4.0), k * 1.7, -0.55))
	b.limb(path, [0.20, 0.13, 0.24, 0.12, 0.20], 7, 8, Vector3.BACK)
	for k in 7:
		var angle := 0.45 + k * TAU / 7.0
		b.on(ring, Beast.BURNT if k % 2 else Beast.STEEL)
		if k in [1, 4]:
			# This bar has burst.
			b.beam(spine.point(t0, angle, 0.02), spine.point(lerpf(t0, t1, 0.40), angle + 0.15, 0.40), Vector2(0.14, 0.10), Vector2(0.3, 0.3))
			b.beam(spine.point(t1, angle, 0.02), spine.point(lerpf(t0, t1, 0.65), angle - 0.12, 0.30), Vector2(0.14, 0.10), Vector2(0.3, 0.3))
			continue
		b.limb([spine.point(t0, angle, 0.0), spine.point((t0 + t1) * 0.5, angle, 0.16), spine.point(t1, angle, 0.0)], [0.075, 0.085, 0.075], 5, 4, Vector3.BACK)
	# A child still hangs in it.
	var place := Kit.nest(spine, (t0 + t1) * 0.5, -1.0, -0.20)
	var child := Kit.flier(b, ring, place, Vector4(0, 0, 2.8, 2.6))
	Front.child(b, child, place * Transform3D(Basis.from_scale(Vector3.ONE * 1.15), Vector3.ZERO))


static func _mould(b: Kit, ring: int, spine: Beast.Spine, i: int, side: float) -> void:
	var t0 := CUTS[i] + 0.012
	var t1 := CUTS[i + 1] - 0.012
	var left := side < 0.0
	var mid := (t0 + t1) * 0.5
	var place := Kit.nest(spine, mid, side)
	if i == 1 and left:
		# The lid is gone. What is left of it stands up like broken teeth.
		b.on(ring, Beast.BURNT)
		for k in 4:
			var t := lerpf(t0, t1, (k + 0.5) / 4.0)
			b.shard(spine.point(t, -2.60, 0.10), spine.point(t + 0.01, -1.95 - 0.25 * (k % 2), 0.42), 0.34, spine.point(t, -2.3, 1.0) - spine.point(t, -2.3), 0.05, 0.08, 0.3)
		Kit.bed(b, ring, place, 1.3)
		Front.child(b, ring, place * Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3(0, 0.14, 0)))
		return
	if i == 4 and left:
		# Empty for nine years.
		b.on(ring, Beast.HOLE)
		b.limb([place * Vector3(-0.38, 0, 0), place * Vector3(0, 0.02, 0), place * Vector3(0.38, 0, 0)], [0.04, 0.28, 0.04], 7, 5, place.basis.y)
		return
	# One lid hangs from a single hinge.
	var ajar := 1.55 if i == 3 and not left else 0.35 if i == 1 else 0.0
	var opens: Vector4 = Vector4(1.2, 0, 0, 1.3) if i == 1 else Vector4(0.2, -0.4, 0.3, 0.4) if i == 3 else Vector4.ZERO
	Kit.lid(b, ring, spine, t0, t1, side, ajar, opens, { "paint": Beast.BURNT if left else Beast.TEAM, "straps": [0.5] if i != 0 else [], "strap_paint": Beast.STEEL, "columns": 5 })
	if opens == Vector4.ZERO:
		return
	Kit.bed(b, ring, place, 1.2)
	var bone := Kit.flier(b, ring, place, Vector4(3.0, 0, 0, 2.4)) if i == 1 else ring
	Front.child(b, bone, place * Transform3D(Basis.from_scale(Vector3.ONE * (0.85 if i == 1 else 1.15)), Vector3(0, 0.05, 0)))


## Plates from other machines, nailed over the worst places.
static func _patches(b: Kit, rings: Array[int], spine: Beast.Spine) -> void:
	for spot: Array in [[3, 0.64, 1.9, 0.34, 0.5], [3, 0.70, 2.7, 0.30, -0.3], [4, 0.80, 1.5, 0.36, 0.2], [0, 0.20, 1.7, 0.30, -0.4], [1, 0.36, 2.3, 0.34, 0.35], [3, 0.66, -1.5, 0.38, 0.3]]:
		var place := spine.place(spot[1])
		var at := spine.point(spot[1], spot[2], 0.33)
		var out := (at - place.origin).normalized()
		var along := place.basis.x.rotated(out, spot[4])
		var turn := Basis(along, out, along.cross(out)).orthonormalized()
		var half: float = spot[3]
		b.on(rings[spot[0]], Beast.STEEL)
		b.plate(Transform3D(turn, at), Vector3(half * 2.3, 0.10, half * 1.7), 0.04)
		b.on(rings[spot[0]], Beast.BRASS)
		for x: float in [-0.9, 0.9]:
			for z: float in [-0.6, 0.6]:
				var root := at + turn * Vector3(x * half, 0.03, z * half)
				b.beam(root, root + out * 0.14, Vector2(0.10, 0.10), Vector2(0.4, 0.4))


static func _thorax(b: Kit, body: int) -> void:
	b.put(Transform3D(Basis.IDENTITY, Vector3(0, -0.40, 0)))
	Brood._thorax(b, body)
	b.put()


static func _head(b: Kit, chest: int) -> void:
	var head := Kit.head_bone(b, chest, Vector3(1.65, 4.95, 0))
	# It hangs to her left.
	var before: Transform3D = b._shift
	b.put(before * Transform3D(Basis(FORWARD, -0.22) * Basis(Vector3.BACK, -0.22), Vector3(-0.95, 0.50, 0.80)))
	var middle := Vector3(1.60, 5.10, 0)
	var face := Kit.Face.new([0.10, 0.60, 0.72, 0.60, 0.40, 0.08], [Vector3(1.85, 6.20, 0), Vector3(2.48, 5.25, 0), Vector3(2.52, 4.10, 0)])
	b.on(head, Beast.COLD)
	b.skin(Beast.Spine.new([[Vector3(1.20, 5.05, 0), 0.16, 0.16, 0.16], [Vector3(1.52, 5.22, 0), 0.46, 0.38, 0.34], [Vector3(1.84, 5.08, 0), 0.42, 0.34, 0.44]]), 4, 8)
	b.on(head, Beast.GLOW)
	b.patch(face.plate(0.375, 0.46, 1, 6, -0.05, Vector2(0.08, 0.08)), middle, 0.05)
	b.on(head, Beast.COLD)
	b.patch(face.plate(0.0, 0.405, 3, 6, 0.10, Vector2(0.0, 0.08)), middle, 0.14)
	# The right half of her face is whole. From the left one only the upper cheek is there, and
	# behind it is the fire.
	b.patch(face.plate(0.43, 1.0, 4, 4, 0.0, Vector2(0.08, 0.0), -0.12, 1.0), middle, 0.12)
	b.on(head, Beast.BURNT)
	b.patch(face.plate(0.43, 0.66, 2, 3, -0.03, Vector2(0.08, -0.10), -1.0, -0.16), middle, 0.12)
	b.on(head, Beast.EMBER)
	b.limb([face.point(0.62, -0.5, -0.22), face.point(0.76, -0.35, -0.16), face.point(0.92, -0.15, -0.14)], [0.06, 0.15, 0.05], 6, 5, FORWARD)
	# Wire, wound around it again and again.
	b.on(head, Beast.STEEL)
	for turn: Vector3 in [Vector3(0.52, 0.66, 0), Vector3(0.66, 0.54, 0), Vector3(0.22, 0.30, 0)]:
		var loop := []
		for k in 7:
			var v := k / 3.0 - 1.0
			loop.append(face.point(lerpf(turn.x, turn.y, k / 6.0), v, 0.10 if k % 2 else 0.14))
		loop.append(Vector3(1.50, loop[6].y + 0.05, loop[6].z * 0.7))
		loop.push_front(Vector3(1.50, loop[0].y + 0.05, loop[0].z * 0.7))
		b.limb(loop, [0.03, 0.03, 0.035, 0.03, 0.03, 0.035, 0.03, 0.03, 0.03], 4, 12, UP)
	Kit.mandibles(b, head, Vector3(2.05, 4.60, 0.42), Vector3(2.72, 4.20, 0.48), Vector3(2.80, 3.75, 0.14))
	# Most nails of her crown are bent or broken.
	for k in 8:
		var angle := (k - 3.5) * 0.38
		var out := Vector3(-0.50, cos(angle), sin(angle)).normalized()
		var from := Vector3(1.70, 5.30, 0) + out * 0.36
		var long: float = [0.45, 1.05, 0.35, 0.70, 1.65, 1.35, 0.40, 1.10][k]
		b.on(head, Beast.BURNT if k < 4 else Beast.BRASS)
		if long < 0.5:
			b.beam(from, from + out * long, Vector2(0.16, 0.16), Vector2(0.8, 0.8))
		elif k in [1, 3]:
			b.horn(from, from + out * long, from + out * long * 0.9 + Vector3(-0.5, -0.2, -0.3), 0.17)
		else:
			b.beam(from, from + out * long, Vector2(0.17, 0.17), Vector2.ZERO)
	# The veil is only rags.
	for k in 7:
		var v := (k - 3) * 0.75
		var long: float = [1.9, 3.0, 2.2, 3.4, 1.7, 3.1, 2.4][k]
		var rows := []
		for r in 6:
			var down := r / 5.0
			var at := Vector3(1.40 - 1.30 * sin(down * 1.4) + 0.14 * absf(v), 5.55 - down * long, v * (0.26 + 0.16 * down))
			var half := (0.20 - 0.05 * (k % 2)) * (1.0 - 0.85 * down * down * down) * (1.0 if r % 2 else 0.8)
			rows.append([at + Vector3(0.03, 0, -half), at + Vector3(-0.06, -0.04, 0), at + Vector3(0.03, 0.03, half)])
		b.on(head, Beast.CLOTH)
		b.hang(5.3, 2.2)
		b.sheet(rows)
	b.put(before)


static func _legs(b: Kit, body: int) -> void:
	var low := Vector3(0, -0.38, 0)
	for i in 4:
		for side in SIDES:
			var across := Vector3(1, 1, side)
			var hip: Vector3 = ([Vector3(0.72, 2.66, 0.50), Vector3(0.32, 2.56, 0.62), Vector3(-0.12, 2.54, 0.62), Vector3(-0.48, 2.54, 0.50)][i] + low) * across
			if i == 2 and side < 0.0:
				# This one burnt off. The stump still glows.
				b.on(body, Beast.BURNT)
				b.limb([hip, hip + Vector3(-0.15, 0.50, -0.55), hip + Vector3(-0.25, 0.85, -0.95)], [0.22, 0.20, 0.15], 6, 5, FORWARD)
				for k in 4:
					var away := Basis(Vector3(-0.2, 0.6, -0.7).normalized(), k * 1.6) * FORWARD
					b.beam(hip + Vector3(-0.22, 0.78, -0.88) + away * 0.10, hip + Vector3(-0.34, 1.20, -1.25) + away * 0.24, Vector2(0.12, 0.08), Vector2.ZERO)
				b.on(body, Beast.MELT)
				b.tube(hip + Vector3(-0.24, 0.82, -0.92), hip + Vector3(-0.27, 0.92, -1.04), 0.11, 0.05, 6)
				continue
			var knee: Vector3 = ([Vector3(2.10, 4.30, 2.15), Vector3(1.00, 4.75, 2.60), Vector3(-0.75, 4.80, 2.70), Vector3(-1.75, 4.25, 2.60)][i] + low) * across
			var foot: Vector3 = [Vector3(3.20, 0.95, 2.80), Vector3(1.50, 0.95, 3.45), Vector3(-1.25, 0.95, 3.50), Vector3(-2.70, 0.95, 3.50)][i] * across
			var kind := 1 if i == 1 and side < 0.0 else 2 if i == 0 and side > 0.0 else 0
			if kind == 1:
				knee.y -= 0.35
				foot.y = 0.20
			# The left legs have to carry for the one that is missing.
			if i == 3 and side < 0.0:
				foot.x += 0.55
				knee.x += 0.35
			var leg := b.leg(hip, knee, foot, fposmod(i * 0.22 + (0.5 if side > 0.0 else 0.0), 1.0), [0.9, 0.6, 0.5, 0.7][i], [2, 1, 0, 3][i])
			var look := { "paint": Beast.BURNT if side < 0.0 else Beast.IRON, "thorns": [0.32, 0.50], "blade": 0.34, "nail": [0.25, 0.7, 0.5, 0.15][i], "joint": Beast.RUST }
			var out := Kit.thigh(b, leg, hip, knee, look)
			match kind:
				0:
					Kit.shin(b, leg, knee, foot, out, look)
				1:
					_stilt(b, leg, knee, foot, out)
				2:
					_tongs_leg(b, leg, knee, foot, out)
			if i % 2 == 0 or kind == 1:
				# Wire holds the plates where the bolts have gone.
				b.on_leg(leg, Beast.THIGH, Beast.STEEL)
				for share: float in [0.34, 0.40, 0.62]:
					b.ring(hip + out * 0.12, knee + out * 0.05, share, 0.24 - share * 0.08, 0.05, 6)


## A piece of a girder with a plate under it.
static func _stilt(b: Kit, leg: int, knee: Vector3, foot: Vector3, out: Vector3) -> void:
	var pin := out.cross(UP)
	b.on_leg(leg, Beast.SHIN, Beast.RUST)
	for side in SIDES:
		b.beam(knee + pin * side * 0.15 + UP * 0.35, foot + pin * side * 0.15, Vector2(0.13, 0.11))
	b.on_leg(leg, Beast.SHIN, Beast.STEEL)
	for k in 6:
		var side := -1.0 if k % 2 else 1.0
		b.beam(knee.lerp(foot, k / 6.0) + pin * side * 0.15, knee.lerp(foot, (k + 1) / 6.0) - pin * side * 0.15, Vector2(0.07, 0.07))
	b.on_leg(leg, Beast.FOOT, Beast.STEEL)
	b.prism(LowPoly.at(Vector3(foot.x, 0, foot.z)), 7, 0.42, 0.34, 0.12)
	b.prism(LowPoly.at(Vector3(foot.x, 0.10, foot.z)), 6, 0.20, 0.16, 0.18)


## She walks on the tongs with which she took the others out.
static func _tongs_leg(b: Kit, leg: int, knee: Vector3, foot: Vector3, out: Vector3) -> void:
	var pin := out.cross(UP)
	var cross_ := knee.lerp(foot, 0.52)
	for side in SIDES:
		b.on_leg(leg, Beast.SHIN, Beast.STEEL)
		b.limb([knee + pin * side * 0.12, knee.lerp(cross_, 0.5) + pin * side * 0.26, cross_, cross_.lerp(foot, 0.55) - pin * side * 0.30, foot - pin * side * 0.12], [0.08, 0.085, 0.10, 0.09, 0.08], 6, 9, out)
		b.on_leg(leg, Beast.FOOT, Beast.POLISHED)
		b.beam(foot - pin * side * 0.12 + UP * 0.1, Vector3(foot.x, 0, foot.z) - pin * side * 0.10, Vector2(0.20, 0.13), Vector2(0.35, 0.5))
	b.on_leg(leg, Beast.SHIN, Beast.RUST)
	b.tube(cross_ - out * 0.18, cross_ + out * 0.18, 0.15, -1.0, 7)
