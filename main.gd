extends Node2D
## Colour Cannon - Holi Street. Everything is drawn in code, so no assets are needed.

enum State { MENU, HELP, PLAY, PAUSE, OVER, INTRO }

var intro_time = 0.0

# Colour ids: the cannon loads one that matches a panel on screen.
const COLOURS = {
	1: Color("ff3b5c"), 2: Color("ffd23f"), 4: Color("2f8cff"),
	3: Color("ff8a1f"), 5: Color("a855f7"), 6: Color("2fd573")}
const NAMES = {0: "NONE", 1: "RED", 2: "YELLOW", 4: "BLUE", 3: "ORANGE", 5: "PURPLE", 6: "GREEN"}
const CANNON = Vector2(640, 668)
const LANES = [100.0, 235.0, 370.0]
const PANEL = Vector2(170, 108)
const SAVE_PATH = "user://highscore.cfg"

var state = State.MENU
var score = 0
var high = 0
var new_best = false
var lives = 3
var combo = 0
var elapsed = 0.0
var mix = 0
var cooldown = 0.0
var spawn_timer = 0.0
var spawn_count = 0
var panels = []
var shots = []
var particles = []
var buildings = []
var paint_order = []
var painted = 0
var shake = 0.0
var fade = 1.0
var rainbow = 0.0
var message = ""
var message_time = 0.0
var clock = 0.0
var sound_on = true
var buttons = []   # [Rect2, id] pairs, rebuilt every frame
var font: FontVariation
var sounds = {}
var players = []
var next_player = 0


func _ready():
	randomize()
	font = FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.8
	for i in 9:
		buildings.append({"rect": Rect2(i * 143, 560 - 190 - (i * 67) % 170, 136, 190 + (i * 67) % 170), "colour": 0})
	sounds = {"shoot": make_tone(220, 0.12, 400), "hit": make_tone(520, 0.18, 500),
		"bad": make_tone(160, 0.3, -90), "combo": make_tone(440, 0.55, 900), "click": make_tone(600, 0.06, 0)}
	for i in 6:
		var p = AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	var config = ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		high = config.get_value("game", "high", 0)


# ---------- Audio (generated in code) ----------
func make_tone(freq: float, length: float, slide: float) -> AudioStreamWAV:
	var rate = 22050
	var count = int(rate * length)
	var data = PackedByteArray()
	data.resize(count * 2)
	var phase = 0.0
	for i in count:
		var t = float(i) / count
		phase += TAU * (freq + slide * t) / rate
		data.encode_s16(i * 2, int(sin(phase) * (1.0 - t) * minf(1.0, i / 100.0) * 9000))
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


func play(sound_name: String):
	if sound_on:
		players[next_player].stream = sounds[sound_name]
		players[next_player].play()
		next_player = (next_player + 1) % players.size()


# ---------- Game flow ----------
func change_state(new_state):
	state = new_state
	if state == State.MENU:
		panels.clear()
		shots.clear()
		particles.clear()
		painted = 0
	fade = 0.6


func start_game():
	score = 0
	lives = 3
	combo = 0
	elapsed = 0.0
	mix = 0
	cooldown = 0.2
	spawn_timer = 0.3
	spawn_count = 0
	painted = 0
	rainbow = 0.0
	shake = 0.0
	new_best = false
	panels.clear()
	shots.clear()
	particles.clear()
	for b in buildings:
		b["colour"] = 0
	paint_order = range(buildings.size())
	paint_order.shuffle()
	say("Hit the panel that matches your cannon!")
	change_state(State.PLAY)


func end_game():
	new_best = score > high
	if new_best:
		high = score
		var config = ConfigFile.new()
		config.set_value("game", "high", high)
		config.save(SAVE_PATH)
	shots.clear()
	panels.clear()
	change_state(State.OVER)


func say(text: String):
	message = text
	message_time = 1.6


func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.PLAY:
		change_state(State.PAUSE)


func _process(delta):
	fade = maxf(0.0, fade - delta * 2.5)
	if state != State.PAUSE:
		clock += delta
		shake = maxf(0.0, shake - delta * 30)
		rainbow = maxf(0.0, rainbow - delta)
		message_time -= delta
		update_particles(delta)
	if state == State.INTRO:
		intro_time += delta
		update_cinematic()
		if intro_time >= 6.0:
			start_game()
	if state == State.PLAY:
		update_play(delta)
	queue_redraw()


func update_play(delta):
	cooldown -= delta
	spawn_timer -= delta
	elapsed += delta
	if int(elapsed / 30.0) > int((elapsed - delta) / 30.0):
		say("SPEED UP!")
	if elapsed >= 10.0 and elapsed - delta < 10.0:
		say("KITE ALERT! Shoot around it")
	if elapsed >= 35.0 and elapsed - delta < 35.0:
		say("TWO KITES NOW!")
	var speed = minf(70.0 + elapsed * 1.5, 330.0)
	if spawn_timer <= 0.0:
		spawn_panel(elapsed)
		spawn_timer = maxf(1.1, 2.8 - elapsed * 0.012)
	for p in panels.duplicate():
		p["x"] += speed * p["dir"] * delta
		if (p["dir"] > 0 and p["x"] > 1280) or (p["dir"] < 0 and p["x"] < -PANEL.x):
			panels.erase(p)
			lose_life("MISSED!")
	for s in shots.duplicate():
		s["t"] += delta / s["time"]
		var pos = CANNON.lerp(s["target"], minf(s["t"], 1.0))
		burst(pos, COLOURS[s["colour"]], 1, 40)
		var blocked = false
		for k in kite_positions():
			if pos.distance_to(k) < 38:
				blocked = true
		if blocked:
			shots.erase(s)
			burst(pos, COLOURS[s["colour"]], 20, 220)
			combo = 0
			say("Blocked by a kite!")
			play("bad")
		elif s["t"] >= 1.0:
			shots.erase(s)
			land_shot(s["target"], s["colour"])
	if not mix in visible_colours():
		swap_colour()
	if lives <= 0:
		end_game()


func spawn_panel(elapsed: float):
	var options = [1, 2, 4] if elapsed < 12.0 else [1, 2, 4, 3, 5, 6]
	var lane = spawn_count % 3
	var dir = -1 if lane == 1 else 1
	panels.append({"x": -PANEL.x if dir > 0 else 1280.0, "y": LANES[lane], "dir": dir, "colour": options.pick_random()})
	spawn_count += 1


func shoot(target: Vector2):
	if cooldown > 0.0 or target.y > 560:
		return
	if mix == 0:
		return
	cooldown = 0.25
	shots.append({"target": target, "colour": mix, "t": 0.0, "time": maxf(0.1, CANNON.distance_to(target) / 2200.0)})
	play("shoot")


func land_shot(pos: Vector2, colour: int):
	burst(pos, COLOURS[colour], 35, 320)
	for p in panels:
		if Rect2(p["x"], p["y"], PANEL.x, PANEL.y).grow(25).has_point(pos):
			if p["colour"] == colour:
				panels.erase(p)
				correct_hit(pos, colour)
			else:
				combo = 0
				say("Wrong colour - combo lost")
				play("bad")
			return


func correct_hit(pos: Vector2, colour: int):
	combo += 1
	var multiplier = mini(combo, 5)
	score += 100 * multiplier
	say("+%d" % (100 * multiplier))
	burst(pos, COLOURS[colour], 50, 450)
	shake = 6.0
	# Permanently paint the next building (repaints once all are done).
	var b = buildings[paint_order[painted % buildings.size()]]
	b["colour"] = colour
	painted += 1
	burst(b["rect"].position + Vector2(68, 30), COLOURS[colour], 25, 200)
	play("hit")
	if combo % 5 == 0:
		score += 500
		rainbow = 1.2
		shake = 10.0
		say("RAINBOW COMBO! +500")
		for c in COLOURS.values():
			burst(pos, c, 30, 600)
		play("combo")


func lose_life(reason: String):
	lives -= 1
	combo = 0
	shake = 12.0
	say(reason)
	play("bad")


func visible_colours() -> Array:
	var list = []
	for p in panels:
		var middle = p["x"] + PANEL.x / 2
		if middle > 0 and middle < 1280 and not p["colour"] in list:
			list.append(p["colour"])
	return list


func swap_colour():
	var list = visible_colours()
	if list.size() > 0:
		mix = list[(list.find(mix) + 1) % list.size()]


func burst(pos: Vector2, colour: Color, amount: int, power: float):
	for i in amount:
		var v = Vector2.from_angle(randf() * TAU) * randf_range(power * 0.1, power)
		var life = randf_range(0.25, 0.8)
		particles.append({"pos": pos, "vel": v, "life": life, "max": life, "size": randf_range(3, 9), "colour": colour})


func update_particles(delta):
	for p in particles:
		p["life"] -= delta
		p["pos"] = p["pos"] + p["vel"] * delta
		p["vel"] = p["vel"] * (1.0 - 3.0 * delta) + Vector2(0, 200 * delta)
	particles = particles.filter(func(p): return p["life"] > 0)


# ---------- Input ----------
func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var key = event.keycode
		if key in [KEY_P, KEY_ESCAPE]:
			if state == State.PLAY:
				change_state(State.PAUSE)
			elif state == State.PAUSE:
				change_state(State.PLAY)
			elif state == State.HELP:
				change_state(State.MENU)
		elif state == State.PLAY and key == KEY_SPACE:
			swap_colour()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT and state == State.PLAY:
			swap_colour()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var pos = get_local_mouse_position()
			for b in buttons:
				if b[0].has_point(pos):
					press(b[1])
					return
			if state == State.PLAY:
				shoot(pos)


func press(id: String):
	play("click")
	match id:
		"play":
			intro_time = 0.0
			change_state(State.INTRO)
		"skip_intro": start_game()
		"help": change_state(State.HELP)
		"menu": change_state(State.MENU)
		"pause": change_state(State.PAUSE)
		"resume": change_state(State.PLAY)
		"swap": swap_colour()
		"sound": sound_on = not sound_on


# ---------- Drawing ----------
func text(s: String, pos: Vector2, size: int, colour = Color.WHITE, centred = true):
	var p = pos
	if centred:
		p.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color("140c30"))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


func button(rect: Rect2, label: String, id: String, colour = Color("e8367f")):
	var hover = rect.has_point(get_local_mouse_position())
	draw_rect(Rect2(rect.position + Vector2(0, 5), rect.size), Color(0, 0, 0, 0.4))
	draw_rect(rect, colour.lightened(0.25) if hover else colour)
	draw_rect(rect, Color.WHITE, false, 3 if hover else 1)
	text(label, rect.get_center() + Vector2(0, 9), 24)
	buttons.append([rect, id])


func rangoli(centre: Vector2, radius: float, lit: bool):
	var keys = COLOURS.keys()
	for i in 8:
		var dir = Vector2.from_angle(TAU * i / 8 + clock * 0.15)
		var c = COLOURS[keys[i % 6]] if lit else Color("5d5875")
		draw_circle(centre + dir * radius, radius * 0.3, c)
		draw_circle(centre + dir * radius * 1.5, radius * 0.1, Color.WHITE)
	draw_circle(centre, radius * 0.45, Color("ffd23f") if lit else Color("77728f"))


func draw_background():
	var sky_top = Color("0d0a2b")
	var sky_low = Color("5b2a6e")
	draw_polygon(PackedVector2Array([Vector2(-20, -20), Vector2(1300, -20), Vector2(1300, 560), Vector2(-20, 560)]),
		PackedColorArray([sky_top, sky_top, sky_low, sky_low]))
	for i in 70:
		draw_circle(Vector2((i * 191) % 1280, 70 + (i * 83) % 250), 1.5, Color(1, 1, 1, 0.3 + 0.3 * sin(clock * 2 + i)))
	for r in [70, 52, 36]:
		draw_circle(Vector2(1130, 135), r, Color(1, 0.93, 0.75, 1.0 if r == 36 else 0.08))
	var festive = 1.0 if state in [State.MENU, State.HELP] else minf(1.0, painted / 12.0)
	var keys = COLOURS.keys()
	# Sky rainbow fades in as the street is painted.
	var glow = clampf((festive - 0.2) * 1.2, 0.0, 0.75)
	var bands = [1, 3, 2, 6, 4, 5]
	for i in bands.size():
		draw_arc(Vector2(640, 600), 520 - i * 16, PI, TAU, 96, Color(COLOURS[bands[i]], glow), 16, true)
	# Gulal clouds get stronger as the street is painted.
	for i in 12:
		var centre = Vector2((i * 263) % 1280 + sin(clock * 0.3 + i) * 25, 110 + (i * 97) % 300)
		for r in [90, 60, 35]:
			draw_circle(centre, r, Color(COLOURS[keys[i % 6]], 0.015 + 0.035 * festive))
	for i in buildings.size():
		var r: Rect2 = buildings[i]["rect"]
		var colour: int = buildings[i]["colour"]
		if state in [State.MENU, State.HELP]:
			colour = keys[i % 6]
		var wall = COLOURS[colour].darkened(0.4) if colour else Color("39364f")
		var trim = COLOURS[colour] if colour else Color("5d5875")
		draw_rect(r, wall)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 12)), trim)
		draw_circle(r.position + Vector2(68, 0), 30, trim)
		for y in range(int(r.position.y) + 40, 510, 65):
			for x in [22, 82]:
				draw_rect(Rect2(r.position.x + x, y, 30, 36), Color("ffdf8a") if colour else Color("22203a"))
				draw_circle(Vector2(r.position.x + x + 15, y), 15, trim)
	# Splashes left on painted walls
	for i in buildings.size():
		if buildings[i]["colour"]:
			var base = buildings[i]["rect"].position + Vector2(68, 90 + (i % 3) * 30)
			for j in 9:
				draw_circle(base + Vector2.from_angle(j * 2.4) * (j * 6), 15 - j, Color(COLOURS[keys[(i + 2) % 6]], 0.75))
	# Twinkling string lights
	for i in 48:
		draw_circle(Vector2(i * 27 + 6, 500 + sin(i * 0.7) * 9), 4, Color("ffd97a", 0.6 + 0.4 * sin(clock * 4 + i)))
	# Bunting
	for i in 33:
		var x = i * 40.0
		var y = 76 + sin(fmod(x, 320.0) / 320.0 * PI) * 22
		draw_line(Vector2(x, y), Vector2(x + 40, 76 + sin(fmod(x + 40, 320.0) / 320.0 * PI) * 22), Color.WHITE, 1)
		var flag = COLOURS[keys[i % 6]] if i / 33.0 < festive else Color("5d5875")
		draw_colored_polygon(PackedVector2Array([Vector2(x + 6, y), Vector2(x + 34, y), Vector2(x + 20, y + 28)]), flag)
	draw_rect(Rect2(-20, 560, 1320, 180), Color("241b45"))
	draw_line(Vector2(0, 562), Vector2(1280, 562), Color("ffb13b"), 4)
	for i in 17:
		rangoli(Vector2(i * 80, 564), 7, i / 17.0 < festive)
	# Crowd: people join in colour as the street comes alive.
	for i in 18:
		var x = 30 + i * 72
		if absf(x - 640) < 90:
			continue
		var shirt = COLOURS[keys[i % 6]] if i / 18.0 < festive else Color("6b6685")
		var head = Vector2(x, 578 + sin(clock * 5 + i) * 4 * festive)
		draw_line(head + Vector2(0, 8), head + Vector2(0, 36), shirt, 18)
		draw_line(head + Vector2(-4, 16), head + Vector2(-22, -2 + 18 * (i % 2)), shirt, 5)
		draw_line(head + Vector2(4, 16), head + Vector2(22, -2), shirt, 5)
		draw_circle(head, 10, Color("c98a62"))
		draw_circle(head + Vector2(0, -6), 7, Color("2b1a1a"))
	rangoli(Vector2(440, 650), 30, festive > 0.3)
	rangoli(Vector2(790, 650), 30, festive > 0.6)


func kite_positions() -> Array:
	var list = []
	if state in [State.PLAY, State.PAUSE]:
		if elapsed >= 10.0:
			list.append(Vector2(fposmod(clock * 130, 1480.0) - 100, 228 + sin(clock * 2) * 25))
		if elapsed >= 35.0:
			list.append(Vector2(1380 - fposmod(clock * 170, 1480.0), 355 + cos(clock * 3) * 20))
	return list


func draw_kites():
	for k in kite_positions():
		var top = k + Vector2(0, -42)
		var right = k + Vector2(34, 0)
		var bottom = k + Vector2(0, 42)
		var left = k + Vector2(-34, 0)
		draw_colored_polygon(PackedVector2Array([top, right, bottom]), Color("ff5c9a"))
		draw_colored_polygon(PackedVector2Array([top, bottom, left]), Color("19c6c6"))
		draw_polyline(PackedVector2Array([top, right, bottom, left, top, bottom]), Color.WHITE, 3, true)
		for i in 4:
			draw_circle(bottom + Vector2(sin(clock * 8 + i) * 7, 9 + i * 10), 4, Color("ffd23f"))


func draw_panels():
	for p in panels:
		var pos = Vector2(p["x"], p["y"])
		var colour = COLOURS[p["colour"]]
		draw_rect(Rect2(pos + Vector2(6, 8), PANEL), Color(0, 0, 0, 0.4))
		draw_line(pos + Vector2(20, 0), pos + Vector2(20, -18), Color("d9b98a"), 3)
		draw_line(pos + Vector2(150, 0), pos + Vector2(150, -18), Color("d9b98a"), 3)
		draw_rect(Rect2(pos - Vector2(6, 6), PANEL + Vector2(12, 12)), Color("8a5a32"))
		draw_rect(Rect2(pos, PANEL), Color("f4ecd8"))
		draw_rect(Rect2(pos + Vector2(5, 5), PANEL - Vector2(10, 10)), colour, false, 10)
		for j in 8:
			draw_circle(pos + Vector2(85, 45) + Vector2.from_angle(j * TAU / 8) * 27, 9, colour)
		draw_circle(pos + Vector2(85, 45), 22, colour)
		draw_circle(pos + Vector2(85, 45), 7, Color.WHITE)
		text(NAMES[p["colour"]], pos + Vector2(85, 93), 22)


func draw_hud():
	draw_rect(Rect2(0, 0, 1280, 66), Color(0.05, 0.03, 0.14, 0.92))
	text("SCORE %d" % score, Vector2(24, 43), 28, Color.WHITE, false)
	text("BEST %d" % high, Vector2(270, 43), 22, Color("b9b4d6"), false)
	text("TIME %d:%02d" % [int(elapsed) / 60, int(elapsed) % 60], Vector2(640, 45), 34)
	text("COMBO x%d" % mini(combo, 5), Vector2(830, 43), 26, Color("ffd23f"))
	text("LIVES", Vector2(975, 42), 22)
	for i in 3:
		draw_circle(Vector2(1040 + i * 36, 34), 13, Color("ff3b5c") if i < lives else Color("494463"))
	button(Rect2(1180, 12, 80, 42), "II", "pause", Color("4a3f7a"))
	button(Rect2(24, 630, 300, 60), "SWAP (Space / Right-click)", "swap", Color("4a3f7a"))
	if message_time > 0:
		text(message, Vector2(640, 540), 30, Color("ffe680"))


func draw_cannon():
	var aim = (get_local_mouse_position() - CANNON).angle()
	if aim > 0:
		aim = -PI if aim > PI / 2 else 0.0
	var paint = COLOURS.get(mix, Color("8a86a3"))
	draw_line(CANNON, CANNON + Vector2.from_angle(aim) * 82, Color.WHITE, 42)
	draw_line(CANNON, CANNON + Vector2.from_angle(aim) * 76, paint, 32)
	for side in [-48, 48]:
		draw_circle(CANNON + Vector2(side, 14), 26, Color("5a3620"))
		draw_arc(CANNON + Vector2(side, 14), 26, 0, TAU, 32, Color("ffb13b"), 4, true)
		draw_circle(CANNON + Vector2(side, 14), 7, Color("ffb13b"))
	draw_circle(CANNON, 40, Color("ffb13b"))
	draw_circle(CANNON, 29, paint)
	text(NAMES[mix], Vector2(640, 716), 20)


func overlay(title: String):
	draw_rect(Rect2(-20, -20, 1320, 760), Color(0.04, 0.02, 0.12, 0.6))
	text(title, Vector2(640, 190), 60, Color("ffd23f"))


func _draw():
	buttons.clear()
	if state == State.INTRO:
		draw_intro()
		return
	var offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake)) if state == State.PLAY else Vector2.ZERO
	draw_set_transform(offset)
	draw_background()
	draw_panels()
	draw_kites()
	for s in shots:
		draw_circle(CANNON.lerp(s["target"], s["t"]), 15, COLOURS[s["colour"]])
	for p in particles:
		draw_circle(p["pos"], p["size"], Color(p["colour"], p["life"] / p["max"]))
	if state in [State.PLAY, State.PAUSE]:
		draw_cannon()
	draw_set_transform(Vector2.ZERO)
	var sound_label = "SOUND: ON" if sound_on else "SOUND: OFF"
	match state:
		State.MENU:
			overlay("COLOUR CANNON")
			text("HOLI STREET", Vector2(640, 250), 40, Color("ff5c9a"))
			button(Rect2(490, 300, 300, 60), "PLAY", "play")
			button(Rect2(490, 380, 300, 60), "HOW TO PLAY", "help", Color("2f6fd0"))
			button(Rect2(490, 460, 300, 60), sound_label, "sound", Color("4a3f7a"))
			text("BEST %d" % high, Vector2(640, 580), 28)
		State.HELP:
			overlay("HOW TO PLAY")
			var lines = ["Your cannon is already loaded with a colour.",
				"Click on a panel of the SAME colour to splash it.",
				"Space or right-click swaps to another colour on screen.",
				"A panel that escapes costs a life. You have 3.",
				"5 hits in a row = rainbow bonus. P or Esc pauses.",
				"Kites block your paint and break your combo. Shoot around them."]
			for i in lines.size():
				text(lines[i], Vector2(640, 275 + i * 48), 26)
			button(Rect2(490, 540, 300, 60), "BACK", "menu")
		State.PLAY:
			draw_hud()
		State.PAUSE:
			draw_hud()
			buttons.clear()
			overlay("PAUSED")
			button(Rect2(490, 280, 300, 60), "RESUME", "resume")
			button(Rect2(490, 360, 300, 60), sound_label, "sound", Color("4a3f7a"))
			button(Rect2(490, 440, 300, 60), "MAIN MENU", "menu", Color("2f6fd0"))
		State.OVER:
			overlay("OUT OF LIVES")
			text("SCORE %d" % score, Vector2(640, 275), 46)
			text("NEW HIGH SCORE!" if new_best else "BEST %d" % high, Vector2(640, 325), 30, Color("2fd573"))
			text("Panels painted: %d   Survived: %d s" % [painted, int(elapsed)], Vector2(640, 370), 24)
			button(Rect2(490, 410, 300, 60), "REPLAY", "play")
			button(Rect2(490, 490, 300, 60), "MAIN MENU", "menu", Color("2f6fd0"))
	if rainbow > 0:
		var keys = COLOURS.keys()
		for i in 6:
			draw_arc(Vector2(640, 600), 250 + i * 22 + (1.2 - rainbow) * 200, PI, TAU, 64, Color(COLOURS[keys[i]], minf(rainbow, 0.6)), 20)
	if fade > 0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.07, 0.05, 0.18, fade))


# 3D cinematic rendered into a separate viewport; the arcade remains 2D.
var cinema: SubViewport
var cine_root: Node3D
var cine_camera: Camera3D
var cine_crayon: Node3D
var cine_walls: Array[StandardMaterial3D] = []
var cine_flags: Array[Node3D] = []
var cine_dust: Array[Node3D] = []
var cine_origins: Array[Vector3] = []
var cine_palette = [Color("ff467c"), Color("ffb52e"), Color("25c9bb"), Color("925bff"), Color("f86d37")]

func cine_mat(c: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.72
	return m

func cine_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var obj = MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = mat
	parent.add_child(obj)
	obj.position = pos
	return obj

func cine_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh = BoxMesh.new()
	mesh.size = size
	return cine_mesh(parent, mesh, pos, mat)

func cine_ball(parent: Node3D, pos: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	mesh.radial_segments = 12
	mesh.rings = 6
	return cine_mesh(parent, mesh, pos, mat)

func cine_cylinder(parent: Node3D, pos: Vector3, top: float, bottom: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh = CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 24
	return cine_mesh(parent, mesh, pos, mat)

func setup_cinematic():
	cinema = SubViewport.new()
	cinema.size = Vector2i(1280, 720)
	cinema.own_world_3d = true
	cinema.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(cinema)
	cine_root = Node3D.new()
	cinema.add_child(cine_root)
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("f5b58d")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("ffe2c7")
	e.ambient_light_energy = 0.65
	environment_setup(env, e)
	var sun = DirectionalLight3D.new()
	cine_root.add_child(sun)
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color("ffe1b3")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	cine_camera = Camera3D.new()
	cine_root.add_child(cine_camera)
	cine_camera.fov = 48
	var ground = cine_mat(Color("ba826e"))
	var trim = cine_mat(Color("ffe1a6"))
	var dark = cine_mat(Color("39304d"))
	var glass = cine_mat(Color("ffd17b"))
	cine_box(cine_root, Vector3(0,-0.18,0), Vector3(30,0.35,20), ground)
	cine_box(cine_root, Vector3(0,0.04,-1.1), Vector3(19,0.16,1.5), trim)
	for i in 5:
		var x = -6.0 + i * 3.0
		var h = 3.0 + (i % 3) * 0.65
		var wall = cine_mat(Color("d9c6b7"))
		cine_walls.append(wall)
		cine_box(cine_root, Vector3(x,h/2,-2.5), Vector3(2.8,h,2.1), wall)
		cine_box(cine_root, Vector3(x,h,-2.5), Vector3(3.05,0.22,2.35), trim)
		cine_box(cine_root, Vector3(x,0.95,-1.42), Vector3(0.9,1.9,0.12), dark)
		for j in 2:
			var wx = x - 0.72 + j * 1.44
			cine_box(cine_root, Vector3(wx,h-0.85,-1.38), Vector3(0.82,1.02,0.18), trim)
			cine_box(cine_root, Vector3(wx,h-0.85,-1.26), Vector3(0.62,0.8,0.12), glass)
			cine_box(cine_root, Vector3(wx,h-0.85,-1.17), Vector3(0.05,0.8,0.05), dark)
		cine_box(cine_root, Vector3(x,2.05,-1.1), Vector3(2.3,0.14,0.8), trim)
	for i in 19:
		var flag = Node3D.new()
		cine_root.add_child(flag)
		flag.position = Vector3(-7.2+i*0.8, 3.45 + 0.25*sin(i*0.35), 0.2)
		cine_box(flag, Vector3(0,-0.19,0), Vector3(0.48,0.38,0.045), cine_mat(cine_palette[i%5]))
		cine_flags.append(flag)
	for i in 7:
		var x = -5.5 + i*1.7
		cine_cylinder(cine_root, Vector3(x,0.18,1.1), 0.48, 0.32, 0.32, trim)
		cine_ball(cine_root, Vector3(x,0.34,1.1), 0.31, cine_mat(cine_palette[i%5]))
	cine_crayon = Node3D.new()
	cine_root.add_child(cine_crayon)
	var crayon = cine_cylinder(cine_crayon, Vector3(0,0.8,0), 0.17, 0.17, 1.3, cine_mat(cine_palette[0]))
	cine_cylinder(cine_crayon, Vector3(0,0.15,0), 0.17, 0.025, 0.3, cine_mat(cine_palette[0]))
	cine_cylinder(cine_crayon, Vector3(0,1.25,0), 0.18, 0.18, 0.14, trim)
	for i in 65:
		var dust = cine_ball(cine_root, Vector3.ZERO, 0.07 + (i%4)*0.025, cine_mat(cine_palette[i%5]))
		dust.visible = false
		cine_dust.append(dust)
		cine_origins.append(Vector3(cos(i*2.4)*(1+i%5*0.3), 0.4+(i%9)*0.22, sin(i*2.4)*(1+i%4*0.2)))

func environment_setup(node: WorldEnvironment, env: Environment):
	cine_root.add_child(node)
	node.environment = env

func update_cinematic():
	if cinema == null:
		setup_cinematic()
	var t = clampf(intro_time / 6.0, 0.0, 1.0)
	cine_camera.position = Vector3(7.5 - t*3.5, 5.0 + t*0.6, 12.0 - t*2.0)
	cine_camera.look_at(Vector3(0,1.8,-1.4), Vector3.UP)
	var sweep = clampf(intro_time / 4.6, 0.0, 0.999)
	var index = mini(int(sweep*5), 4)
	var local = fmod(sweep*5, 1.0)
	for i in cine_walls.size():
		var a = clampf(sweep*5-i, 0.0, 1.0)
		cine_walls[i].albedo_color = Color("d9c6b7").lerp(cine_palette[i], a)
	cine_crayon.visible = intro_time < 4.8
	cine_crayon.position = Vector3(-6.0 + index*3.0 - 0.8 + local*1.6, 1.5 + sin(intro_time*9)*0.25, -0.65)
	cine_crayon.rotation_degrees = Vector3(15, 0, -35)
	for i in cine_flags.size():
		cine_flags[i].rotation.z = sin(intro_time*3+i*0.4)*0.15
	for i in cine_dust.size():
		var p = clampf((intro_time-4.5)/1.5, 0.0, 1.0)
		cine_dust[i].visible = p > 0 and p < 1
		cine_dust[i].position = Vector3(0,1.2,0) + cine_origins[i]*p*2.4
		cine_dust[i].scale = Vector3.ONE * maxf(0.01, 1.0-p)

func draw_intro():
	if cinema != null:
		draw_texture_rect(cinema.get_texture(), Rect2(0,0,1280,720), false)
	else:
		draw_rect(Rect2(0,0,1280,720), Color("17102e"))
	draw_rect(Rect2(0,0,1280,76), Color(0.08,0.04,0.15,0.8))
	text("HOLI  /  A STREET IN COLOUR", Vector2(640,51), 30)
	button(Rect2(1000,632,185,52), "SKIP INTRO", "skip_intro", Color("4a3f7a"))
