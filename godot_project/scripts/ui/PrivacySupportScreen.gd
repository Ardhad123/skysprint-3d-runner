extends Control
## 22. Privacy and Support Screen: Privacy Policy, Terms of Service, consent, support ticket submission.

var _subject_input: LineEdit
var _msg_input: TextEdit
var _status_lbl: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var ui := UITheme.make_scroll_page("Privacy & Support", true)
	add_child(ui["root"])
	var content: VBoxContainer = ui["content"]

	UITheme.make_card(
		content,
		"Privacy Policy & Terms of Service",
		"SkySprint 3D collects only account UID, username, gameplay telemetry for anti-cheat validation, and purchase receipts.\n\nPrivacy URL: %s\nTerms URL: %s\nSupport Email: %s\nApp Version: %s" % [
			str(GameConfig.remote_config.get("privacyPolicyUrl", "")),
			str(GameConfig.remote_config.get("termsUrl", "")),
			str(GameConfig.remote_config.get("supportEmail", "")),
			GameConfig.APP_VERSION
		]
	)

	var ticket_card := UITheme.make_card(content, "Submit Support Ticket", "Need help with purchases, account recovery, or bug reports?")
	_subject_input = LineEdit.new()
	_subject_input.placeholder_text = "Subject"
	ticket_card.add_child(_subject_input)

	_msg_input = TextEdit.new()
	_msg_input.placeholder_text = "Describe your issue..."
	_msg_input.custom_minimum_size = Vector2(0, 110)
	ticket_card.add_child(_msg_input)

	_status_lbl = UITheme.make_state_banner(ticket_card, "", "info")
	ticket_card.add_child(UITheme.make_primary_button("Send Support Request", _on_submit_ticket))

func _on_submit_ticket() -> void:
	var subj := _subject_input.text.strip_edges()
	var msg := _msg_input.text.strip_edges()
	if subj == "" or msg == "":
		_status_lbl.text = "Please provide both subject and description."
		_status_lbl.modulate = Color("#FFD180")
		return
	var res := await FirebaseClient.call_function("submitSupportTicket", {"subject": subj, "message": msg})
	if res.get("ok", false):
		_status_lbl.text = "Support ticket submitted! ID: " + str(res.get("data", {}).get("ticketId", ""))
		_status_lbl.modulate = Color("#80CBC4")
		_subject_input.text = ""
		_msg_input.text = ""
	else:
		_status_lbl.text = str(res.get("message", "Online connection required to submit ticket."))
		_status_lbl.modulate = Color("#FF8A80")
