extends Rig
## A rig that can put all that follows to another place, with its joints. So BARROW can use parts of
## `barrow_parts.gd` somewhere else and in another size.

var _base := Transform3D.IDENTITY
var _place := Transform3D.IDENTITY


func _init(scale := 1.0) -> void:
	super(scale)
	_base = frame


## Turns, size and place for what is added from now on. Without one, it is as it was made.
func put(place := Transform3D.IDENTITY) -> void:
	_place = place
	frame = _base * place


## The same, around a point that stays where it is, and then `shift`.
func put_around(point: Vector3, basis: Basis, shift := Vector3.ZERO) -> void:
	put(Transform3D(basis, point + shift - basis * point))


func bone(parent: int, pivot: Vector3, moves := {}) -> int:
	var turned := moves.duplicate()
	var turn := _place.basis.orthonormalized()
	turned["axis"] = turn * (moves.get("axis", Vector3.BACK) as Vector3)
	turned["way"] = turn * (moves.get("way", Vector3.UP) as Vector3)
	return super(parent, _place * pivot / _place.basis.get_scale().x, turned)


## The joint that was added last.
func last() -> int:
	return _arrays.pivot.size() - 1
