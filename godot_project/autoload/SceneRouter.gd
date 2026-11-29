extends Node
## Central navigation router managing all 22 application pages, bottom navigation bar, and transitions.

signal page_changed(page_id: String, params: Dictionary)
signal status_banner(message: String, kind: String)

const BOTTOM_NAV_PAGES := ["home", "shop", "leaderboards", "events", "profile"]

var current_page: String = "splash"
var page_history: Array[String] = []
var current_params: Dictionary = {}

var _app_root: Node = null

func register_app_root(root_node: Node) -> void:
	_app_root = root_node

func navigate(page_id: String, params: Dictionary = {}, record_history: bool = true) -> void:
	if record_history and current_page != "" and current_page != page_id and current_page != "splash" and current_page != "loading":
		page_history.append(current_page)
		if page_history.size() > 20:
			page_history.pop_front()
	current_page = page_id
	current_params = params
	AudioManager.play_sfx("click")
	page_changed.emit(page_id, params)

func go_back() -> void:
	if page_history.is_empty():
		navigate("home", {}, false)
		return
	var prev: String = page_history.pop_back()
	navigate(prev, {}, false)

func notify(message: String, kind: String = "info") -> void:
	status_banner.emit(message, kind)
