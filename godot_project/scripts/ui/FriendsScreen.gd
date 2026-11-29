extends Control
## 15. Friends Screen: search by UID, requests, accept/reject, remove, compare stats, block & report.

var _uid_input: LineEdit
var _list_box: VBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Friends", true)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	var search_card := UITheme.make_card(content, "Find Player by UID", "Add friends, compare stats, or manage safety controls.")
	_uid_input = LineEdit.new()
	_uid_input.placeholder_text = "Enter Friend UID"
	search_card.add_child(_uid_input)
	search_card.add_child(UITheme.make_primary_button("Send Friend Request", _on_send_request))

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 8)
	content.add_child(_list_box)
	_load_friends()

func _load_friends() -> void:
	for c in _list_box.get_children():
		c.queue_free()
	if not FirebaseClient.is_authenticated:
		UITheme.make_state_banner(_list_box, "Offline: Friends list and requests require online sign-in.", "warn")
		return
	var res := await FirebaseClient.call_function("getFriendsOverview", {})
	if not res.get("ok", false):
		UITheme.make_state_banner(_list_box, str(res.get("message", "Could not load friends")), "error")
		return

	var data: Dictionary = res.get("data", {})
	var reqs: Array = data.get("requests", [])
	for r in reqs:
		var from_uid := str(r.get("fromUid", ""))
		var card := UITheme.make_card(_list_box, "Friend Request: " + str(r.get("fromUsername", from_uid)), "UID: " + from_uid)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)
		row.add_child(UITheme.make_primary_button("Accept", func(): _respond_req(from_uid, true)))
		row.add_child(UITheme.make_primary_button("Reject", func(): _respond_req(from_uid, false)))

	var friends: Array = data.get("friends", [])
	if friends.is_empty() and reqs.is_empty():
		UITheme.make_state_banner(_list_box, "No friends added yet. Search by UID above.", "info")
	for f in friends:
		var fuid := str(f.get("uid", ""))
		var card := UITheme.make_card(
			_list_box,
			str(f.get("username", fuid)),
			"Lv.%d  |  Best Score: %d  |  Completed: %d" % [int(f.get("playerLevel", 1)), int(f.get("highestScore", 0)), int(f.get("completedLevels", 0))]
		)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)
		row.add_child(UITheme.make_primary_button("Remove", func(): _friend_action("removeFriend", fuid)))
		row.add_child(UITheme.make_primary_button("Block", func(): _friend_action("blockUser", fuid)))
		row.add_child(UITheme.make_primary_button("Report", func(): _friend_action("reportUser", fuid)))

func _on_send_request() -> void:
	var target := _uid_input.text.strip_edges()
	if target == "":
		return
	var res := await FirebaseClient.call_function("sendFriendRequest", {"targetUid": target})
	SceneRouter.notify("Request sent!" if res.get("ok", false) else str(res.get("message", "Failed")), "ok" if res.get("ok", false) else "error")
	_load_friends()

func _respond_req(from_uid: String, accept: bool) -> void:
	var res := await FirebaseClient.call_function("respondFriendRequest", {"fromUid": from_uid, "accept": accept})
	SceneRouter.notify("Updated!" if res.get("ok", false) else str(res.get("message", "Failed")), "ok" if res.get("ok", false) else "error")
	_load_friends()

func _friend_action(fn: String, target_uid: String) -> void:
	var res := await FirebaseClient.call_function(fn, {"targetUid": target_uid, "reason": "player_report"})
	SceneRouter.notify("Completed." if res.get("ok", false) else str(res.get("message", "Failed")), "ok" if res.get("ok", false) else "error")
	_load_friends()
