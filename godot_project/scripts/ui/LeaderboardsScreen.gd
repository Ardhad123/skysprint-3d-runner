extends Control
## 11. Global Leaderboards Screen: strictly online-only, 8 categories, pagination, and player rank lookup.

const CATEGORIES := [
	["all_time", "All-Time"],
	["weekly", "Weekly"],
	["monthly", "Monthly"],
	["highest_score", "Highest Score"],
	["most_levels", "Most Levels"],
	["highest_xp", "Highest XP"],
	["event", "Event Rankings"],
	["friends", "Friends Rankings"]
]

var _selected_cat := "all_time"
var _page := 0
var _list_box: VBoxContainer
var _my_rank_lbl: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Global Leaderboards", false)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	var cat_scroll := ScrollContainer.new()
	cat_scroll.custom_minimum_size = Vector2(0, 46)
	cat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(cat_scroll)

	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	cat_scroll.add_child(cat_row)
	for c in CATEGORIES:
		var cid: String = c[0]
		var btn := Button.new()
		btn.text = c[1]
		btn.pressed.connect(func():
			_selected_cat = cid
			_page = 0
			_load_rankings()
		)
		cat_row.add_child(btn)

	_my_rank_lbl = UITheme.make_state_banner(content, "Loading online global rank...", "info")

	var page_row := HBoxContainer.new()
	page_row.add_theme_constant_override("separation", 8)
	content.add_child(page_row)
	page_row.add_child(UITheme.make_primary_button("< Prev Page", func():
		if _page > 0:
			_page -= 1
			_load_rankings()
	))
	page_row.add_child(UITheme.make_primary_button("Next Page >", func():
		_page += 1
		_load_rankings()
	))

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 8)
	content.add_child(_list_box)

	_load_rankings()

func _load_rankings() -> void:
	for c in _list_box.get_children():
		c.queue_free()

	if not FirebaseClient.is_authenticated:
		_my_rank_lbl.text = "Offline: Global Leaderboards require an online signed-in account."
		_my_rank_lbl.modulate = Color("#FF8A80")
		UITheme.make_state_banner(_list_box, "Never substitutes local scores for global rankings. Sign in online to view verified rankings.", "warn")
		return

	_my_rank_lbl.text = "Fetching %s rankings (Page %d)..." % [_selected_cat, _page + 1]
	_my_rank_lbl.modulate = Color("#90CAF9")

	var rank_res := await LiveOpsClient.fetch_player_rank(_selected_cat)
	if rank_res.get("ok", false):
		var rd: Dictionary = rank_res.get("data", {})
		_my_rank_lbl.text = "Your Rank: #%s  |  Score: %s" % [str(rd.get("rank", "Unranked")), str(rd.get("value", 0))]
		_my_rank_lbl.modulate = Color("#80CBC4")

	var res := await LiveOpsClient.fetch_leaderboard(_selected_cat, _page, 25)
	if not res.get("ok", false):
		UITheme.make_state_banner(_list_box, "Could not load online rankings: " + str(res.get("message", res.get("error", "Offline"))), "error")
		return

	var entries: Array = res.get("data", {}).get("entries", [])
	if entries.is_empty():
		UITheme.make_state_banner(_list_box, "No entries on this leaderboard page yet.", "info")
		return

	for e in entries:
		UITheme.make_card(
			_list_box,
			"#%d  %s" % [int(e.get("rank", 0)), str(e.get("username", "Runner"))],
			"Value: %d  |  UID: %s" % [int(e.get("value", 0)), str(e.get("uid", ""))]
		)
