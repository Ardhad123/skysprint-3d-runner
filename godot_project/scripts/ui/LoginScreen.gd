extends Control
## 3. Google Login Screen: Firebase Google Sign-In, staging token connect, and explicit Offline Practice entry.

var _status_lbl: Label
var _email_input: LineEdit
var _password_input: LineEdit
var _token_input: LineEdit
var _uid_input: LineEdit

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Sign In to SkySprint 3D", false)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	var card := UITheme.make_card(
		content,
		"Online Platform Account",
		"Sign in with Google to enable cloud saves, global leaderboards, live events, friends, shop purchases, and server-validated rewards."
	)

	var google_btn := UITheme.make_primary_button("Continue with Google Sign-In", _on_google_sign_in)
	card.add_child(google_btn)

	_status_lbl = UITheme.make_state_banner(
		card,
		"Backend Configured: %s" % ("Yes" if FirebaseClient.is_backend_configured() else "Not configured (Offline Practice available)"),
		"info"
	)

	var email_card := UITheme.make_card(
		content,
		"Firebase Email & Password",
		"Sign in or create an online SkySprint 3D account via Firebase Authentication."
	)
	_email_input = LineEdit.new()
	_email_input.placeholder_text = "Email address"
	email_card.add_child(_email_input)

	_password_input = LineEdit.new()
	_password_input.placeholder_text = "Password (6+ chars)"
	_password_input.secret = true
	email_card.add_child(_password_input)

	var email_row := HBoxContainer.new()
	email_row.add_theme_constant_override("separation", 8)
	email_row.add_child(UITheme.make_primary_button("Sign In", func(): _on_email_auth(false)))
	email_row.add_child(UITheme.make_primary_button("Create Account", func(): _on_email_auth(true)))
	email_card.add_child(email_row)

	var staging_card := UITheme.make_card(
		content,
		"Staging / Emulator Sign-In",
		"For QA against a local Firebase Emulator or staging Auth token."
	)
	_uid_input = LineEdit.new()
	_uid_input.placeholder_text = "Test UID (e.g. player_001)"
	staging_card.add_child(_uid_input)

	_token_input = LineEdit.new()
	_token_input.placeholder_text = "Firebase ID Token"
	_token_input.secret = true
	staging_card.add_child(_token_input)

	staging_card.add_child(UITheme.make_primary_button("Connect Staging Session", _on_staging_connect))

	var offline_card := UITheme.make_card(
		content,
		"Play Offline Practice",
		"Play 3D Endless & Level practice locally. Note: Global rankings, friends, shop purchases, and finalized wallet rewards require an online account."
	)
	offline_card.add_child(UITheme.make_primary_button("Enter Offline Practice", _on_offline_practice))

	content.add_child(UITheme.make_primary_button("Privacy Policy & Terms", func(): SceneRouter.navigate("privacy_support")))

func _on_google_sign_in() -> void:
	_status_lbl.text = "Starting Google Sign-In..."
	var res := await FirebaseClient.sign_in_with_google()
	if res.get("ok", false):
		if not res.get("pending", false):
			await LiveOpsClient.refresh_live_content()
			SceneRouter.navigate("home", {}, false)
		else:
			_status_lbl.text = "Waiting for Android Google Sign-In prompt..."
	else:
		_status_lbl.text = str(res.get("message", res.get("error", "Sign-In failed")))
		_status_lbl.modulate = Color("#FF8A80")

func _on_email_auth(create_account: bool) -> void:
	var em := _email_input.text.strip_edges()
	var pw := _password_input.text
	if em == "" or pw.length() < 6:
		_status_lbl.text = "Enter a valid email and password (at least 6 characters)."
		_status_lbl.modulate = Color("#FFD180")
		return
	_status_lbl.text = "Creating account..." if create_account else "Signing in..."
	var res := await (FirebaseClient.sign_up_with_email_password(em, pw) if create_account else FirebaseClient.sign_in_with_email_password(em, pw))
	if res.get("ok", false):
		await LiveOpsClient.refresh_live_content()
		SceneRouter.navigate("home", {}, false)
	else:
		_status_lbl.text = str(res.get("message", res.get("error", "Auth failed")))
		_status_lbl.modulate = Color("#FF8A80")

func _on_staging_connect() -> void:
	var u := _uid_input.text.strip_edges()
	var t := _token_input.text.strip_edges()
	if u == "" or t == "":
		_status_lbl.text = "Enter both UID and ID Token for staging auth."
		_status_lbl.modulate = Color("#FFD180")
		return
	_status_lbl.text = "Authenticating..."
	var res := await FirebaseClient.sign_in_with_email_token(t, u)
	if res.get("ok", false):
		await LiveOpsClient.refresh_live_content()
		SceneRouter.navigate("home", {}, false)
	else:
		_status_lbl.text = str(res.get("message", res.get("error", "Auth failed")))
		_status_lbl.modulate = Color("#FF8A80")

func _on_offline_practice() -> void:
	FirebaseClient.enter_offline_practice_mode()
	SceneRouter.navigate("home", {}, false)
