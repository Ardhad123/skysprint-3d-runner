extends Node
## Firebase Authentication, Cloud Functions HTTPS Callable client, and Remote Config sync.
## Strictly avoids fabricating responses: returns explicit OFFLINE_OR_UNCONFIGURED errors when unconfigured.

signal auth_state_changed(is_authenticated: bool, profile: Dictionary)
signal profile_updated(profile: Dictionary)
signal connectivity_changed(is_online: bool)

const RUNTIME_CONFIG_PATH := "res://config/firebase_runtime.json"
const RUNTIME_EXAMPLE_PATH := "res://config/firebase_runtime.example.json"

var config: Dictionary = {}
var id_token: String = ""
var uid: String = ""
var email: String = ""
var is_authenticated: bool = false
var is_online: bool = false
var is_guest_offline: bool = false
var player_profile: Dictionary = {}

var _android_firebase_plugin: Object = null

func _ready() -> void:
	_load_runtime_config()
	if Engine.has_singleton("SkySprintFirebase"):
		_android_firebase_plugin = Engine.get_singleton("SkySprintFirebase")
		if _android_firebase_plugin.has_signal("google_sign_in_result"):
			_android_firebase_plugin.connect("google_sign_in_result", _on_android_google_sign_in)

func _on_android_google_sign_in(success: bool, google_id_token: String, err_msg: String) -> void:
	if not success or google_id_token == "":
		auth_state_changed.emit(false, {"error": err_msg})
		SceneRouter.notify("Google Sign-In failed: " + err_msg, "error")
		return
	await sign_in_with_google_id_token(google_id_token)

func sign_in_with_email_password(user_email: String, password: String) -> Dictionary:
	return await _email_auth_request("accounts:signInWithPassword", user_email, password)

func sign_up_with_email_password(user_email: String, password: String) -> Dictionary:
	return await _email_auth_request("accounts:signUp", user_email, password)

func _email_auth_request(endpoint: String, user_email: String, password: String) -> Dictionary:
	var api_key := str(config.get("apiKey", ""))
	if api_key == "":
		return {"ok": false, "error": "FIREBASE_API_KEY_MISSING", "message": "Firebase API key is not configured."}
	var url := "https://identitytoolkit.googleapis.com/v1/%s?key=%s" % [endpoint, api_key]
	var body := JSON.stringify({"email": user_email, "password": password, "returnSecureToken": true})
	var req := HTTPRequest.new()
	req.timeout = 12.0
	add_child(req)
	var err := req.request(url, PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		req.queue_free()
		return {"ok": false, "error": "AUTH_HTTP_FAILED"}
	var result = await req.request_completed
	req.queue_free()
	var parsed = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or parsed.has("error"):
		var msg := str(parsed.get("error", {}).get("message", "Authentication failed")) if typeof(parsed) == TYPE_DICTIONARY else "Invalid auth response"
		return {"ok": false, "error": "FIREBASE_EMAIL_AUTH_FAILED", "message": msg}
	return await sign_in_with_email_token(str(parsed.get("idToken", "")), str(parsed.get("localId", "")), str(parsed.get("email", user_email)))

func sign_in_with_google_id_token(google_id_token: String) -> Dictionary:
	var api_key := str(config.get("apiKey", ""))
	if api_key == "":
		return {"ok": false, "error": "FIREBASE_API_KEY_MISSING"}
	var url := "https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=%s" % api_key
	var body := JSON.stringify({
		"postBody": "id_token=%s&providerId=google.com" % google_id_token,
		"requestUri": "http://localhost",
		"returnIdpCredential": true,
		"returnSecureToken": true
	})
	var req := HTTPRequest.new()
	req.timeout = 12.0
	add_child(req)
	var err := req.request(url, PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		req.queue_free()
		return {"ok": false, "error": "AUTH_HTTP_FAILED"}
	var result = await req.request_completed
	req.queue_free()
	var parsed = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or parsed.has("error"):
		return {"ok": false, "error": "FIREBASE_IDP_EXCHANGE_FAILED", "details": parsed}
	return await sign_in_with_email_token(str(parsed.get("idToken", "")), str(parsed.get("localId", "")), str(parsed.get("email", "")))

func _load_runtime_config() -> void:
	var path := RUNTIME_CONFIG_PATH if FileAccess.file_exists(RUNTIME_CONFIG_PATH) else RUNTIME_EXAMPLE_PATH
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		config = parsed

func is_backend_configured() -> bool:
	if bool(config.get("useEmulator", false)) and str(config.get("emulatorBaseUrl", "")) != "":
		return true
	return str(config.get("functionsBaseUrl", "")) != "" and str(config.get("apiKey", "")) != ""

func get_functions_base_url() -> String:
	if bool(config.get("useEmulator", false)):
		return str(config.get("emulatorBaseUrl", ""))
	return str(config.get("functionsBaseUrl", ""))

func sign_in_with_google() -> Dictionary:
	if _android_firebase_plugin != null:
		_android_firebase_plugin.call("signInWithGoogle")
		return {"ok": true, "pending": true}
	if not is_backend_configured():
		return {
			"ok": false,
			"error": "FIREBASE_NOT_CONFIGURED",
			"message": "Firebase runtime config is missing. Copy firebase_runtime.example.json to firebase_runtime.json or play in Offline Practice mode."
		}
	# Desktop / staging OAuth token exchange hook
	return await call_function("initPlayerProfile", {"platform": OS.get_name()})

func sign_in_with_email_token(token: String, user_uid: String, user_email: String = "") -> Dictionary:
	id_token = token
	uid = user_uid
	email = user_email
	is_authenticated = token != "" and user_uid != ""
	is_guest_offline = false
	if not is_authenticated:
		return {"ok": false, "error": "INVALID_TOKEN"}
	var res := await call_function("initPlayerProfile", {"email": user_email, "platform": OS.get_name()})
	if res.get("ok", false):
		is_online = true
		player_profile = res.get("data", {}).get("profile", {})
		auth_state_changed.emit(true, player_profile)
		profile_updated.emit(player_profile)
		connectivity_changed.emit(true)
		await sync_pending_offline_runs()
	return res

func enter_offline_practice_mode() -> void:
	is_authenticated = false
	is_online = false
	is_guest_offline = true
	uid = "offline_local"
	player_profile = {
		"uid": "offline_local",
		"username": "OfflineRunner",
		"avatar": "sky_runner",
		"playerLevel": 1,
		"xp": 0,
		"completedLevels": 0,
		"highestLocalScore": int(SaveManager.local_progress.get("highest_local_score", 0)),
		"offlineOnly": true
	}
	auth_state_changed.emit(false, player_profile)
	connectivity_changed.emit(false)

func sign_out() -> void:
	id_token = ""
	uid = ""
	email = ""
	is_authenticated = false
	is_online = false
	is_guest_offline = false
	player_profile = {}
	auth_state_changed.emit(false, {})

func call_function(fn_name: String, payload: Dictionary = {}) -> Dictionary:
	if not is_backend_configured():
		is_online = false
		connectivity_changed.emit(false)
		return {
			"ok": false,
			"error": "OFFLINE_OR_UNCONFIGURED",
			"message": "Online backend unavailable. Offline mode allows local practice only."
		}
	var base := get_functions_base_url().rstrip("/")
	var url := "%s/%s" % [base, fn_name]
	var headers := PackedStringArray(["Content-Type: application/json"])
	if id_token != "":
		headers.append("Authorization: Bearer %s" % id_token)

	var req := HTTPRequest.new()
	req.timeout = 12.0
	add_child(req)
	var body := JSON.stringify({"data": payload})
	var err := req.request(url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		req.queue_free()
		is_online = false
		connectivity_changed.emit(false)
		return {"ok": false, "error": "NETWORK_REQUEST_FAILED", "code": err}

	var result = await req.request_completed
	req.queue_free()
	var transport_err: int = result[0]
	var http_code: int = result[1]
	var raw_bytes: PackedByteArray = result[3]
	if transport_err != HTTPRequest.RESULT_SUCCESS:
		is_online = false
		connectivity_changed.emit(false)
		return {"ok": false, "error": "NETWORK_OFFLINE", "code": transport_err}

	is_online = true
	connectivity_changed.emit(true)
	var txt := raw_bytes.get_string_from_utf8()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "INVALID_JSON_RESPONSE", "httpCode": http_code}
	if http_code >= 400 or parsed.has("error"):
		return {
			"ok": false,
			"error": parsed.get("error", {}).get("status", "FUNCTION_ERROR"),
			"message": parsed.get("error", {}).get("message", "Server rejected request"),
			"httpCode": http_code
		}
	return {"ok": true, "data": parsed.get("result", parsed.get("data", parsed))}

func refresh_profile() -> Dictionary:
	if not is_authenticated:
		return {"ok": false, "error": "UNAUTHENTICATED"}
	var res := await call_function("getPlayerProfile", {})
	if res.get("ok", false):
		player_profile = res.get("data", {}).get("profile", player_profile)
		profile_updated.emit(player_profile)
	return res

func sync_pending_offline_runs() -> void:
	if not is_authenticated:
		return
	var pending := SaveManager.pop_pending_runs()
	for run_item in pending:
		var res := await call_function("submitGameplayResult", run_item)
		if not res.get("ok", false):
			# Re-queue only if transient network failure, discard if server rejected invalid run
			if str(res.get("error", "")) in ["NETWORK_OFFLINE", "NETWORK_REQUEST_FAILED"]:
				SaveManager.queue_offline_run(run_item)
