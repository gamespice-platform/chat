extends Node

## Shared stand-ins for the GameSpice Chat self-test: no transport, no other addon.

## A stand-in for GameSpice Moderation's manager, which this addon never names.
##
## It answers one duck-typed method, which is the whole integration.
class FakeMuteSource extends Node:
	var gagged: Array[int] = []

	func is_chat_muted(peer: int) -> bool:
		return gagged.has(peer)


## A backbone that records what it was sent and answers what it was told to.
## Duck-typed: a script naming `GSBackboneClient` fails to compile without GameSpice Auth.
class FakeBackbone extends RefCounted:
	var posted: Array[Dictionary] = []
	var outbound: Array[Dictionary] = []
	var newest: String = ""
	var queries: Array[Dictionary] = []
	var fail_post: bool = false
	## A line with this body is refused as a bad request, as the site refuses one too long.
	var refuse_body: String = ""

	func post_integration(path: String, body: Dictionary) -> GSResult:
		if fail_post:
			return GSResult.fail(GSError.CODE_NETWORK, "nope")
		if refuse_body != "" and str(body.get("body", "")) == refuse_body:
			return GSResult.failure(GSError.from_http(400))
		posted.append({"path": path, "body": body})
		return GSResult.success({"ok": true, "id": str(posted.size())})

	func get_integration(path: String, query: Dictionary = {}) -> GSResult:
		queries.append({"path": path, "query": query.duplicate(true)})
		var rows := outbound.duplicate(true)
		outbound.clear()
		return GSResult.success({
			"ok": true, "messages": rows, "newest": newest,
		})


class FakeWorld extends RefCounted:
	var names: Dictionary = {}
	var keys: Dictionary = {}
	var teams: Dictionary = {}
	var places: Dictionary = {}
	var admins: Array[int] = []
	var sent: Array[Dictionary] = []

	func add(
		peer: int, name: String, team: StringName = &"", at: Vector3 = Vector3.ZERO
	) -> void:
		names[peer] = name
		keys[peer] = "u_%d" % peer
		teams[peer] = team
		places[peer] = at

	func peers() -> PackedInt32Array:
		var out := PackedInt32Array()
		var ids: Array = names.keys()
		ids.sort()
		for id in ids:
			out.append(int(id))
		return out

	func wire_up(router: GSChatRouter) -> void:
		router.peers_fn = peers
		router.name_fn = func(peer: int) -> String: return str(names.get(peer, ""))
		router.key_fn = func(peer: int) -> String: return str(keys.get(peer, ""))
		router.team_fn = func(peer: int) -> StringName:
			return StringName(str(teams.get(peer, &"")))
		router.position_fn = func(peer: int) -> Vector3:
			return places.get(peer, Vector3.ZERO)
		router.is_admin_fn = func(peer: int) -> bool: return admins.has(peer)
		router.send_fn = func(wire: Dictionary, to: PackedInt32Array) -> void:
			sent.append({"wire": wire.duplicate(true), "to": Array(to)})
