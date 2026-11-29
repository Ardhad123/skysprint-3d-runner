extends Control
## Root application controller mounting all 22 pages, 3D Gameplay scene, BottomNavBar, and status toast.

var _page_container: Control
var _gameplay_holder: Node
var _bottom_nav: BottomNavBar
var _toast_label: Label
var _toast_timer: float = 0.0
var _current_page_node: Node = null
var _active_gameplay: LevelSession = null

const PAGE_SCRIPTS := {
	"splash": "res://scripts/ui/SplashScreen.gd",
	"loading": "res://scripts/ui/LoadingScreen.gd",
	"login": "res://scripts/ui/LoginScreen.gd",
	"home": "res://scripts/ui/HomeScreen.gd",
	"profile": "res://scripts/ui/ProfileScreen.gd",
	"shop": "res://scripts/ui/ShopScreen.gd",
	"upgrades": "res://scripts/ui/UpgradesScreen.gd",
	"skins": "res://scripts/ui/SkinsScreen.gd",
	"utilities": "res://scripts/ui/UtilitiesScreen.gd",
	"settings": "res://scripts/ui/SettingsScreen.gd",
	"leaderboards": "res://scripts/ui/LeaderboardsScreen.gd",
	"events": "res://scripts/ui/EventsScreen.gd",
	"missions": "res://scripts/ui/MissionsScreen.gd",
	"achievements": "res://scripts/ui/AchievementsScreen.gd",
	"friends": "res://scripts/ui/FriendsScreen.gd",
	"inbox": "res://scripts/ui/InboxScreen.gd",
	"pause": "res://scripts/ui/PauseOverlay.gd",
	"level_complete": "res://scripts/ui/LevelCompleteScreen.gd",
	"level_failed": "res://scripts/ui/LevelFailedScreen.gd",
	"account_settings": "res://scripts/ui/AccountSettingsScreen.gd",
	"privacy_support": "res://scripts/ui/PrivacySupportScreen.gd"
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SceneRouter.register_app_root(self)

	var bg := ColorRect.new()
	bg.color = Color("#0B1120")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_gameplay_holder = Node.new()
	_gameplay_holder.name = "GameplayHolder"
	_gameplay_holder.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_gameplay_holder)

	_page_container = Control.new()
	_page_container.name = "PageContainer"
	_page_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_page_container)

	_bottom_nav = BottomNavBar.new()
	_bottom_nav.visible = false
	add_child(_bottom_nav)

	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_label.offset_top = 12
	_toast_label.offset_bottom = 48
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.visible = false
	add_child(_toast_label)

	SceneRouter.page_changed.connect(_on_page_changed)
	SceneRouter.status_banner.connect(_on_status_banner)
	if "--smoke-test" in OS.get_cmdline_user_args():
		call_deferred("_run_smoke_test")
	else:
		SceneRouter.navigate("splash", {}, false)

func _run_smoke_test() -> void:
	print("SMOKE: starting")
	FirebaseClient.enter_offline_practice_mode()
	var tested := 0
	for page_id: String in PAGE_SCRIPTS.keys():
		if page_id in ["splash", "loading"]:
			continue
		print("SMOKE: page ", page_id)
		SceneRouter.navigate(page_id, {"level": 1, "mode": 0, "score": 500, "coins": 20, "distance": 150, "won": true, "canRevive": true}, false)
		await get_tree().process_frame
		if _current_page_node == null:
			push_error("Smoke test failed to mount page: " + page_id)
			get_tree().quit(1)
			return
		tested += 1

	print("SMOKE: mounting gameplay")
	SceneRouter.navigate("gameplay", {"level": 1, "mode": 0}, false)
	await get_tree().process_frame
	if _active_gameplay == null or _active_gameplay.player == null or _active_gameplay.track_gen == null:
		push_error("Smoke test failed to initialize 3D Gameplay")
		get_tree().quit(1)
		return

	_active_gameplay.player._move_lane(-1)
	_active_gameplay.player._request_jump()
	await get_tree().process_frame
	_active_gameplay.player._request_slide()
	_active_gameplay.player.activate_powerup("shield")
	_active_gameplay.player.activate_powerup("coin_magnet")
	await get_tree().process_frame
	_active_gameplay.queue_free()
	_active_gameplay = null
	print("SMOKE_TEST_PASSED pages=", tested)
	get_tree().quit(0)

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false

func _on_status_banner(msg: String, kind: String) -> void:
	_toast_label.text = msg
	_toast_label.modulate = Color("#FF8A80") if kind == "error" else Color("#80CBC4")
	_toast_label.visible = true
	_toast_timer = 3.2

func _on_page_changed(page_id: String, params: Dictionary) -> void:
	if page_id != "pause" and get_tree().paused:
		get_tree().paused = false

	if page_id == "gameplay":
		_clear_ui_page()
		_mount_gameplay(params)
		return

	if page_id != "pause" and _active_gameplay != null and page_id not in ["level_complete", "level_failed"]:
		_active_gameplay.queue_free()
		_active_gameplay = null

	_clear_ui_page()
	var script_path: String = PAGE_SCRIPTS.get(page_id, "")
	if script_path == "":
		return
	var scr: Script = load(script_path)
	if scr == null:
		return
	var page: Node = scr.new()
	_page_container.add_child(page)
	_current_page_node = page
	if page.has_method("setup"):
		page.setup(params)

func _clear_ui_page() -> void:
	if _current_page_node != null:
		_current_page_node.queue_free()
		_current_page_node = null

func _mount_gameplay(params: Dictionary) -> void:
	if _active_gameplay != null:
		_active_gameplay.queue_free()
	var scene := load("res://scenes/gameplay/Gameplay.tscn") as PackedScene
	_active_gameplay = scene.instantiate() as LevelSession
	_gameplay_holder.add_child(_active_gameplay)
	_active_gameplay.start_session(params)

func get_active_gameplay() -> LevelSession:
	return _active_gameplay
