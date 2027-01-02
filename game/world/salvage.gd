class_name Salvage
extends LowPoly
## Builds what stands and lies on the map, in the metals of the saints and with the same wounds: torn
## rims, clamps across cracks, and holes in which a fire still burns. For `scenery.gdshader`.

const IRON := Color(0.255, 0.230, 0.222)
const CHAR := Color(0.138, 0.120, 0.113)
const HOLE := Color(0.045, 0.036, 0.033)
## Enamel. It comes off in pieces.
const CLAY := Color(0.375, 0.188, 0.140)
const PATINA := Color(0.195, 0.325, 0.280)
const IVORY := Color(0.475, 0.425, 0.360)
## Bare metal.
const COPPER := Color(0.465, 0.280, 0.178)
const BRASS := Color(0.49, 0.345, 0.155)
const HOT := Color(1.0, 0.42, 0.10)


func metal(paint: Color) -> void:
	color = paint
	uv = Vector2.ZERO


func enamel(paint: Color) -> void:
	color = paint
	uv = Vector2(1, 0)


func fire(strength := 1.0, paint := HOT) -> void:
	color = paint
	uv = Vector2(0, strength)


## Where a tube broke off: points of different height around the rim, and a dark hole. `place` is the
## middle of the rim.
func torn(place: Transform3D, radius: float, height: float, sides: int, seed_: int, is_hot := false) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed_
	for i in sides:
		var angle := TAU * (i + 0.5) / sides
		var high := height * random.randf_range(0.15, 1.0)
		var wide := TAU * radius / sides
		if i % 4 == seed_ % 4:
			# A piece that bent outward.
			slab(place, angle, radius * 0.94, radius * 1.36, high * 0.5, wide, 0.3)
		else:
			slab(place, angle, radius * 0.94, radius * 0.98, high, wide * 1.05, 0.25)
	var before := [color, uv]
	metal(HOLE)
	prism(place * at(Vector3(0, -0.02, 0)), sides, radius * 0.86, radius * 0.86, 0.03)
	if is_hot:
		fire(0.75)
		prism(place * at(Vector3(0, 0.0, 0)), sides, radius * 0.55, radius * 0.48, 0.05)
	color = before[0]
	uv = before[1]


## A bar with two feet that holds a crack together. X is its long side, Y looks away from the wall.
func clamp_at(place: Transform3D, length: float, width := 0.2) -> void:
	metal(CHAR)
	box(place * at(Vector3(0, width * 0.55, 0)), Vector3(length, width * 0.6, width))
	metal(COPPER)
	for side: float in [-1.0, 1.0]:
		prism(place * at(Vector3(side * length * 0.42, 0, 0)), 6, width * 0.75, width * 0.6, width * 1.15)


## A crack with fire in it and bent lips. X is its long side, Y looks away from the wall.
func wound(place: Transform3D, length: float, width: float) -> void:
	metal(HOLE)
	box(place, Vector3(length, 0.06, width), Vector2(0.9, 0.7))
	fire()
	box(place * at(Vector3(0, 0.03, 0)), Vector3(length * 0.86, 0.05, width * 0.34), Vector2(0.8, 0.4))
	metal(CHAR)
	for i in 3:
		var x := (i - 1) * length * 0.31
		for side: float in [-1.0, 1.0]:
			var tall := width * (0.60 + 0.30 * sin(i * 2.3 + side))
			box(place * at(Vector3(x, tall * 0.4, side * width * 0.62), Vector3(side * 32, 0, 0)), Vector3(length * 0.33, tall, 0.06), Vector2(0.35, 1))


## Links that one can look through. `hang` is how deep it sags in the middle.
func chain(from: Vector3, to: Vector3, link := 0.5, hang := 0.0) -> void:
	var count := maxi(1, int(from.distance_to(to) / (link * 0.78)))
	for i in count:
		var ends: Array[Vector3] = []
		for share: float in [(i + 0.02) / count, (i + 1.1) / count]:
			ends.append(from.lerp(to, share) - Vector3(0, hang * 4.0 * share * (1.0 - share), 0))
		var along := (ends[1] - ends[0]).normalized()
		var flat := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var across := flat if i % 2 == 0 else along.cross(flat).normalized()
		var thick := link * 0.16
		for bar: float in [-0.25, 0.25]:
			beam(ends[0] + across * bar * link, ends[1] + across * bar * link, Vector2(thick, thick))
		for end: Vector3 in ends:
			beam(end - across * link * 0.32, end + across * link * 0.32, Vector2(thick, thick))


## A plate that leans on the side of a tube, from its radius `bottom` to its radius `top`. `tip` scales
## the width of its upper edge.
func slab(place: Transform3D, angle: float, bottom: float, top: float, height: float, width: float, tip := 1.0, thick := 0.09) -> void:
	var tall := Vector2(top - bottom, height).length()
	var lean := atan2(bottom - top, height)
	var side := Transform3D(Basis(Vector3.UP, -angle) * Basis(Vector3.BACK, lean), Vector3(cos(angle), 0, sin(angle)) * (bottom + top) * 0.5 + Vector3(0, height * 0.5, 0))
	box(place * side, Vector3(thick, tall, width), Vector2(1, tip))


## Plates around a tube, as a mail. Some are gone.
func plates(place: Transform3D, sides: int, bottom: float, top: float, height: float, seed_: int, missing := 0.2) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed_
	for i in sides:
		if random.randf() < missing:
			continue
		var angle := TAU * i / sides
		# Some have come loose at the top.
		var loose := random.randf_range(0.0, 0.10)
		slab(place, angle, bottom + 0.05, top + 0.05 + loose, height * random.randf_range(0.90, 1.0), TAU * bottom / sides * 0.95, top / maxf(bottom, 0.01))
