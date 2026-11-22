extends KFTestCase
## Presentation rules that are easy to break silently: where decorations grow,
## display-font metrics, and menu layouts on common phone screens.

## UI sizes in art pixels: 1920x1080 (x5), 1480x720 (x3), 2340x1080 (x5),
## 2400x1080 (x5) and 1600x720 (x3).
const SCREENS: Array[Vector2] = [Vector2(384, 216), Vector2(493, 240), Vector2(468, 216), Vector2(480, 216), Vector2(533, 240)]


func test_decorations_grow_only_on_open_ground() -> void:
	var w: KFWorldGrid = flat_world(60, 30, 10)
	var grown: int = 0
	for x: int in 60:
		check(KFTerrainView.deco_for(w, x, 12) == -1, "no decoration inside the ground")
		if KFTerrainView.deco_for(w, x, 9) >= 0:
			grown += 1
		check(KFTerrainView.deco_for(w, x, 5) == -1, "no decoration floating in the air")
	check(grown > 10 and grown < 50, "a meadow, not a carpet (%d of 60 cells)" % grown)
	var spot: int = -1
	for x: int in 60:
		if KFTerrainView.deco_for(w, x, 9) >= 0:
			spot = x
			break
	eq(KFTerrainView.deco_for(w, spot, 9), KFTerrainView.deco_for(w, spot, 9), "the same cell always gets the same sprite")
	w.set_block(spot, 10, KFBlocks.AIR)
	eq(KFTerrainView.deco_for(w, spot, 9), -1, "digging the ground away removes its decoration")
	w.set_block(spot, 10, KFBlocks.WOOD_BLOCK)
	eq(KFTerrainView.deco_for(w, spot, 9), -1, "nothing grows on built blocks")
	w.set_block(spot, 10, KFBlocks.DIRT)
	w.set_wall(spot, 9, KFBlocks.Wall.DIRT)
	eq(KFTerrainView.deco_for(w, spot, 9), -1, "nothing grows in caves (cells with a back wall)")


func test_display_font_metrics() -> void:
	eq(KFPixelText.big_glyph_width("I"), 3, "I is narrow")
	eq(KFPixelText.big_glyph_width("W"), 5, "W is full width")
	eq(KFPixelText.width_big("II"), 7, "glyphs are separated by one pixel")
	eq(KFPixelText.width_big(""), 0, "empty text has no width")
	eq(KFPixelText.width_big("play"), KFPixelText.width_big("PLAY"), "text is drawn in capitals")
	for digit: String in "0123456789":
		eq(KFPixelText.big_glyph_width(digit), 5, "digit %s is monospaced so clocks do not jitter" % digit)


func test_menu_buttons_fit_and_do_not_overlap() -> void:
	for screen_size: Vector2 in SCREENS:
		for which: int in [KFOverlay.Screen.MENU, KFOverlay.Screen.PAUSE, KFOverlay.Screen.RESULTS,
				KFOverlay.Screen.HELP, KFOverlay.Screen.DEAD]:
			var overlay: KFOverlay = KFOverlay.new()
			overlay.size = screen_size
			overlay.show_screen(which)
			var rects: Array = overlay._buttons.values()
			var ids: Array = overlay._buttons.keys()
			var screen_rect: Rect2 = Rect2(Vector2.ZERO, screen_size)
			for i: int in rects.size():
				var r: Rect2 = rects[i]
				check(screen_rect.encloses(r), "%s fits on %s (screen %d)" % [ids[i], str(screen_size), which])
				for j: int in range(i + 1, rects.size()):
					check(not r.intersects(rects[j] as Rect2), "%s and %s do not overlap on %s" % [ids[i], ids[j], str(screen_size)])
			overlay.free()


func test_button_labels_fit_inside_their_buttons() -> void:
	var overlay: KFOverlay = KFOverlay.new()
	overlay.size = Vector2(384, 216)
	for which: int in [KFOverlay.Screen.MENU, KFOverlay.Screen.PAUSE, KFOverlay.Screen.RESULTS, KFOverlay.Screen.HELP]:
		overlay.show_screen(which)
		for id: String in overlay._buttons:
			var r: Rect2 = overlay._buttons[id]
			var label: String = overlay._labels[id]
			if id.begins_with("mode_") or id.begins_with("class_") or label.contains("\n"):
				continue
			var w: int = KFPixelText.width_big(label) if r.size.y >= 16.0 else KFPixelText.width(label)
			check(w + 4 <= r.size.x, "the %s label fits its button (%d of %d px)" % [id, w, int(r.size.x)])
	overlay.free()


func test_every_mood_has_music() -> void:
	for track: String in ["music_menu", "music_build", "music_battle", "music_siege", "music_victory", "music_defeat"]:
		var path: String = KFAudio.music_path(track)
		check(ResourceLoader.exists(path), "%s plays %s" % [track, path])
		check(path.begins_with(KFAudio.MUSIC_DIR), "%s uses the studio version" % track)
