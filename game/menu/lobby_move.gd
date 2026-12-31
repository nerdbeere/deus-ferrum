class_name LobbyMove
extends RefCounted
## Moves a lobby from LAN to online, or from online to LAN. The old lobby stays open until
## the new lobby is ready. If the new lobby fails, the host keeps the old one.

enum State { OPENING, READY, FAILED }

var is_lan: bool
## The number of other people that the host agreed to leave.
var left_behind: int

var _next := Session.new()
var _old: Dictionary
var _me: Dictionary
var _bots: Array
var _is_prepared := false


## `server` is only for a game online.
static func create(lobby: Dictionary, to_lan: bool, server: String, name: String) -> LobbyMove:
	var move := LobbyMove.new()
	move.is_lan = to_lan
	move._old = lobby
	move._me = _own_slot(lobby)
	move._bots = lobby.slots.filter(func(slot: Dictionary) -> bool: return slot.is_bot)
	move.left_behind = count_others(lobby)
	if to_lan:
		move._next.host(name, true, Session.MODE_LANES)
	else:
		move._next.create_room(server, name, false)
	return move


static func count_others(lobby: Dictionary) -> int:
	return lobby.slots.filter(func(slot: Dictionary) -> bool: return not slot.is_bot and not slot.is_me).size()


## Call this every frame.
func state() -> State:
	match _next.phase():
		Session.OFFLINE:
			return State.FAILED
		Session.CONNECTING:
			return State.OPENING
	var lobby := _next.lobby()
	if not _is_prepared:
		_is_prepared = true
		_prepare(lobby)
	return State.READY if _is_like_before(lobby) else State.OPENING


func error() -> String:
	return _next.error()


func finish(session: Session) -> void:
	session.take_over(_next)


## The server applies these changes in this order. Thus we do not wait for each answer.
func _prepare(lobby: Dictionary) -> void:
	var place: int = lobby.slots.find(_own_slot(lobby))
	_next.set_map(_old.map)
	_next.set_fog(_old.fog)
	_next.set_team(place, _me.team)
	_next.set_commander(place, _me.commander)
	for i in _bots.size():
		_next.add_bot(_bots[i].team, _bots[i].skill)
		_next.set_commander(lobby.slots.size() + i, _bots[i].commander)


## A person can join a LAN game immediately. Thus the new lobby can have more people.
func _is_like_before(lobby: Dictionary) -> bool:
	var me := _own_slot(lobby)
	return (
		lobby.map == _old.map and lobby.fog == _old.fog
		and me.team == _me.team and me.commander == _me.commander
		and lobby.slots.size() > _bots.size()
	)


static func _own_slot(lobby: Dictionary) -> Dictionary:
	return lobby.slots.filter(func(slot: Dictionary) -> bool: return slot.is_me)[0]
