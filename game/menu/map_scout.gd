class_name MapScout
extends RefCounted
## Gets the real map of a lobby before the match starts. Only a match knows its map. Thus the
## scout starts a second match on this computer, which stands still after its first tick.

var _session := Session.new()
var _map: int
var _own: int
var _has_asked := false


## `own` is the team whose color is blue.
static func create(map: int, own: int) -> MapScout:
	var scout := MapScout.new()
	scout._map = map
	scout._own = own
	scout._session.host("", false, Session.MODE_LANES)
	return scout


## Call this every frame. Null until the map is ready.
func sim() -> GameSim:
	if _session.phase() == Session.IN_LOBBY and not _has_asked:
		_has_asked = true
		# The server applies these changes in this order.
		_session.set_map(_map)
		_session.set_fog(false)
		_session.set_team(0, _own)
		_session.add_bot(1 - _own, 0)
		_session.start_stepped()
	return _session.game()
