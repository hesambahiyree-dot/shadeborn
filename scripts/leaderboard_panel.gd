extends "res://scripts/menu_modal.gd"


func _ready() -> void:
	super._ready()
	heading("leaderboard.title")
	var records := SaveStore.leaderboard()
	if records.is_empty():
		var empty := STYLE.label(I18n.t("leaderboard.empty"), 17)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_color_override("font_color", STYLE.MUTED)
		content.add_child(empty)
	else:
		for i in records.size():
			var rec: Dictionary = records[i]
			var card_row := PanelContainer.new()
			card_row.add_theme_stylebox_override("panel", STYLE.plate(Color(0.10, 0.14, 0.21, 0.92), 12))
			var dur := int(roundf(float(rec.get("duration", 0.0))))
			var mins := dur / 60
			var secs := dur % 60
			var outcome_key := "leaderboard.victory" if str(rec.get("outcome", "")) == "victory" else "leaderboard.defeat"
			var row_lbl := STYLE.label(I18n.t("leaderboard.row", {
				"rank": str(i + 1),
				"name": str(rec.get("player_name", "Vessel")),
				"score": str(rec.get("score", 0)),
				"time": "%02d:%02d" % [mins, secs],
				"outcome": I18n.t(outcome_key),
			}), 16)
			if i == 0:
				row_lbl.add_theme_color_override("font_color", STYLE.GOLD)
			card_row.add_child(row_lbl)
			content.add_child(card_row)
	add_close_button()
