class_name Relics
## What the sun and its workshops left behind. All of it lies in the melt or between the rocks, never on
## open ground, where players would take it for a wreck. Everything points down and to the
## middle of the map, and nothing says why.

## Surface of the melt, a little below so that nothing floats.
const SUNK := -0.4
## They were built for giants. In a small pool they are smaller, so that none reaches ashore.
const LARGEST := 1.45
const PER_DEPTH := 0.105


static func build(land: Land, level: float) -> ArrayMesh:
	var mesh := Salvage.new()
	var middle := land.size * 0.5
	var pools := land.pools()
	pools.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(middle) < b.distance_squared_to(middle))
	# No pool shows the same as the one on the other side.
	for i in pools.size():
		var at := pools[i]
		var place := _facing(land, at, middle, level)
		match i % 4:
			0: _halo(mesh, place)
			1: _hand(mesh, place)
			2: _ladle(mesh, place)
			3: _moulds(mesh, place)
		_chains(mesh, land, at, middle, level)
	_coast(mesh, land, middle, level)
	return mesh.commit()


## X points to the middle of the map.
static func _facing(land: Land, at: Vector2, middle: Vector2, level: float) -> Transform3D:
	var size := minf(land.melt(at) * PER_DEPTH, LARGEST)
	var angle := (middle - at).angle()
	return Transform3D(Basis(Vector3.UP, -angle).scaled(Vector3.ONE * size), Vector3(at.x, level, at.y))


## Off the long coasts in the north and south, where the camera sees them.
static func _coast(mesh: Salvage, land: Land, middle: Vector2, level: float) -> void:
	var stops := [[0.30, 0, 2], [0.70, 1, 3], [0.43, 1, 1], [0.60, 0, 3], [0.17, 1, 3], [0.84, 0, 2]]
	for stop: Array in stops:
		var x: float = land.size.x * stop[0]
		var is_south: bool = stop[1] == 1
		var y := middle.y
		var step := 1.0 if is_south else -1.0
		while absf(y - middle.y) < land.size.y * 0.5 + 40.0:
			y += step
			# Beyond the pools: from here on there is only melt.
			if absf(y - middle.y) > land.size.y * 0.36 and land.melt(Vector2(x, y)) > 11.0:
				break
		var at := Vector2(x, y)
		if land.melt(at) < 8.0:
			continue
		var place := _facing(land, at, middle, level)
		match stop[2]:
			1: _hand(mesh, place)
			2: _ladle(mesh, place)
			3: _moulds(mesh, place)
		_chains(mesh, land, at, middle, level)


## Pulled tight, from below the crust into the melt.
static func _chains(mesh: Salvage, land: Land, at: Vector2, middle: Vector2, level: float) -> void:
	var way := (middle - at).normalized()
	for side: float in [-0.42, 0.30]:
		var direction := way.rotated(side)
		var from := at + direction * 1.5
		var to := from
		while land.melt(to) > -0.2 and to.distance_to(from) < 40.0:
			to += direction * 0.5
		if to.distance_to(from) > 30.0:
			continue
		var start := Vector3(from.x, level - 0.9, from.y)
		var end := Vector3(to.x, level + 0.75, to.y)
		var count := int(start.distance_to(end) / 1.7)
		for i in count:
			var a := start.lerp(end, (i + 0.02) / count)
			var b := start.lerp(end, (i + 1.12) / count)
			mesh.metal(Salvage.IRON.lerp(Salvage.COPPER, 0.35 * (1.0 - float(i) / count)))
			# Every other link is turned.
			var along := (b - a).normalized()
			var across := along.cross(Vector3.UP).normalized() if i % 2 == 0 else along.cross(along.cross(Vector3.UP)).normalized()
			# Two bars and two ends make a link that one can look through.
			for bar: float in [-0.42, 0.42]:
				mesh.beam(a + across * bar, b + across * bar, Vector2(0.27, 0.27))
			for end_of: Vector3 in [a, b]:
				mesh.beam(end_of - across * 0.55, end_of + across * 0.55, Vector2(0.27, 0.27))


## A broken halo of brass, half sunk. One per map.
static func _halo(mesh: Salvage, place: Transform3D) -> void:
	const PARTS := 18
	const RADIUS := 5.4
	var leaning := place * Transform3D(Basis(Vector3.FORWARD, deg_to_rad(28.0)) * Basis(Vector3.RIGHT, deg_to_rad(62.0)), Vector3(0, 0.9, 0))
	for i in PARTS:
		if i in [4, 5, 11]:
			continue
		mesh.metal(Salvage.CHAR if i in [3, 10, 12] else Salvage.BRASS)
		var angle := TAU * i / PARTS
		var from := Vector3(sin(angle), cos(angle), 0) * RADIUS
		var to := Vector3(sin(angle + TAU / PARTS), cos(angle + TAU / PARTS), 0) * RADIUS
		mesh.beam(leaning * from, leaning * to, Vector2(0.8, 0.8), Vector2.ONE)
		mesh.metal(Salvage.BRASS)
		mesh.beam(leaning * (from * 1.04), leaning * (from * (1.42 if i % 2 == 0 else 1.22)), Vector2(0.5, 0.5), Vector2.ZERO)
		if i in [1, 8, 14]:
			mesh.metal(Salvage.COPPER)
			mesh.beam(leaning * from.lerp(to, 0.25), leaning * from.lerp(to, 0.75), Vector2(1.12, 1.12))


## An arm of a giant that went under. Clearly a machine.
static func _hand(mesh: Salvage, place: Transform3D) -> void:
	mesh.metal(Salvage.CHAR)
	mesh.prism(place * LowPoly.at(Vector3(-2.6, SUNK - 1.0, 0), Vector3(0, 0, -24)), 8, 1.5, 1.3, 4.2)
	mesh.metal(Salvage.COPPER)
	mesh.prism(place * LowPoly.at(Vector3(-1.35, 1.7, 0), Vector3(0, 0, -24)), 8, 1.62, 1.62, 0.5)
	mesh.metal(Salvage.IRON)
	mesh.box(place * LowPoly.at(Vector3(-0.2, 3.5, 0), Vector3(0, 0, -52)), Vector3(3.0, 1.3, 3.2), Vector2(0.85, 0.9))
	for i in 4:
		# Fingers with a joint, spread; one is gone.
		if i == 2:
			continue
		var z := -1.25 + i * 0.83
		var knuckle := Vector3(0.9, 4.2, z)
		var joint := knuckle + Vector3(1.7, 0.7 - 0.2 * i, z * 0.35)
		var tip := joint + Vector3(1.0, -1.5, z * 0.15)
		mesh.metal(Salvage.IRON)
		mesh.beam(place * knuckle, place * joint, Vector2(0.72, 0.72), Vector2(0.9, 0.9))
		mesh.metal(Salvage.CHAR)
		mesh.beam(place * joint, place * tip, Vector2(0.62, 0.62), Vector2(0.45, 0.45))
	mesh.metal(Salvage.IRON)
	mesh.beam(place * Vector3(-0.6, 3.0, 1.7), place * Vector3(0.9, 2.6, 3.0), Vector2(0.8, 0.8), Vector2(0.6, 0.6))
	mesh.wound(place * LowPoly.at(Vector3(-1.55, 0.35, 1.30), Vector3(84, 0, 62)), 1.7, 0.5)
	mesh.clamp_at(place * LowPoly.at(Vector3(-1.45, 0.45, 1.42), Vector3(84, 0, -26)), 1.5, 0.24)
	# The shoulder looks out behind it.
	mesh.metal(Salvage.CHAR)
	mesh.prism(place * LowPoly.at(Vector3(-6.4, SUNK - 1.2, 1.0), Vector3(8, 0, 12)), 8, 3.0, 2.3, 1.7)
	mesh.metal(Salvage.COPPER)
	mesh.prism(place * LowPoly.at(Vector3(-6.52, SUNK + 0.42, 1.05), Vector3(8, 0, 12)), 8, 2.42, 2.36, 0.3)
	mesh.metal(Salvage.CHAR)
	mesh.prism(place * LowPoly.at(Vector3(-6.58, SUNK + 0.7, 1.1), Vector3(8, 0, 12)), 8, 2.25, 1.1, 0.95)
	mesh.metal(Salvage.IRON)
	mesh.prism(place * LowPoly.at(Vector3(-6.75, SUNK + 1.6, 1.2), Vector3(8, 0, 12)), 8, 1.1, 0.35, 0.4)


## As large as a house, tipped over, with its last pour in front of it.
static func _ladle(mesh: Salvage, place: Transform3D) -> void:
	var tipped := place * LowPoly.at(Vector3(-2.4, 1.4, 0), Vector3(0, 0, -78))
	mesh.metal(Salvage.IRON)
	mesh.prism(tipped * LowPoly.at(Vector3(0, -2.4, 0)), 10, 2.3, 3.0, 4.6)
	mesh.metal(Salvage.COPPER)
	mesh.prism(tipped * LowPoly.at(Vector3(0, -1.2, 0)), 10, 2.62, 2.68, 0.4)
	mesh.prism(tipped * LowPoly.at(Vector3(0, 1.9, 0)), 10, 3.2, 3.25, 0.5)
	mesh.metal(Salvage.CHAR)
	mesh.prism(tipped * LowPoly.at(Vector3(0, 2.38, 0)), 10, 2.6, 2.6, 0.06)
	mesh.metal(Salvage.IRON)
	mesh.torn(tipped * LowPoly.at(Vector3(0, 2.4, 0)), 3.1, 1.1, 10, 7)
	mesh.clamp_at(tipped * LowPoly.at(Vector3(-2.62, 0.5, 0.5), Vector3(0, 0, 92)), 2.2, 0.34)
	for side: float in [-1.0, 1.0]:
		mesh.metal(Salvage.IRON)
		mesh.beam(tipped * Vector3(0, 0.3, side * 2.7), tipped * Vector3(0, 0.3, side * 3.9), Vector2(0.9, 0.9), Vector2.ONE)
	# The pour froze where it ran.
	mesh.metal(Color(0.205, 0.180, 0.172))
	mesh.prism(place * LowPoly.at(Vector3(2.6, SUNK - 0.3, 0), Vector3(0, 20, -4)), 7, 2.3, 1.7, 1.3)
	mesh.prism(place * LowPoly.at(Vector3(5.0, SUNK - 0.3, 0.9), Vector3(0, 50, -3)), 7, 1.7, 1.2, 0.95)
	mesh.fire(0.6)
	mesh.beam(place * Vector3(1.2, 1.02, 0), place * Vector3(4.6, 0.60, 0.7), Vector2(0.30, 0.10), Vector2(0.5, 1))


## Rows of empty moulds in the shape of engines, on a raft that still holds.
static func _moulds(mesh: Salvage, place: Transform3D) -> void:
	var raft := place * LowPoly.at(Vector3(0, SUNK, 0), Vector3(3, 0, -5))
	for row in 2:
		for column in 4:
			if row == 1 and column == 3:
				continue
			var at := raft * LowPoly.at(Vector3((column - 1.5) * 3.1, 0.12 * column, (row - 0.5) * 4.2))
			mesh.enamel([Salvage.CLAY, Salvage.IVORY, Salvage.CLAY.lerp(Salvage.CHAR, 0.5)][(row + column) % 3])
			mesh.box(at * LowPoly.at(Vector3(0, 0.35, 0)), Vector3(2.7, 0.9, 3.8), Vector2(0.95, 0.97))
			# The hollow: two tracks, a hull, a turret and a long gun.
			mesh.metal(Salvage.HOLE)
			for side: float in [-0.78, 0.78]:
				mesh.box(at * LowPoly.at(Vector3(side, 0.80, 0.35)), Vector3(0.42, 0.05, 2.5))
			mesh.box(at * LowPoly.at(Vector3(0, 0.80, 0.35)), Vector3(0.95, 0.05, 1.9))
			mesh.prism(at * LowPoly.at(Vector3(0, 0.82, 0.45)), 8, 0.72, 0.72, 0.05)
			mesh.box(at * LowPoly.at(Vector3(0, 0.80, -0.95)), Vector3(0.24, 0.05, 1.5))
