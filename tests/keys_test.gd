extends SceneTree
## Every key named on screen is the one actually bound: simulation texts carry {action}
## tags that each screen fills in, and no source text hard-codes a rebindable key.
##   godot --headless -s tests/keys_test.gd
const Data = preload("res://game/data.gd")
const Settings = preload("res://game/settings.gd")
const Game = preload("res://game/match.gd")
const Map = preload("res://game/map.gd")
const HUD = preload("res://game/ui/hud.gd")
var failed := 0

func check(ok:bool, detail:String):
	if not ok:
		failed += 1
		push_error("FALLO: " + detail)
	else: print("ok  ", detail)

func _initialize():
	# 1. tags take the player's own keys
	check(Data.keyed("Mantén {use}: reparar", {"use":"Z"}) == "Mantén Z: reparar", "Las etiquetas {acción} toman la tecla del jugador")
	check(Data.keyed("Mantén {use}: reparar") == "Mantén E: reparar", "Sin ajustes se usa la tecla por defecto")
	var hud = HUD.new()
	hud.keys = {"use":"Z", "medkit":"J", "claim":"K", "shop":"Y"}
	var g := Game.new()
	g.join(1, 0, "Ana")
	var p:Dictionary = g.players[1]
	p.p = Map.LOOT[0].p + Vector2(0, 0.8)
	var target:Dictionary = g.find_use_target(1, p)
	check(hud.kt(target.get("prompt", "")).begins_with("Mantén Z:"), "Rebuscar muestra la tecla de usar del jugador: " + hud.kt(target.get("prompt", "")))
	p.p = Map.BASE_CENTER + Vector2(0, 4.5)
	var hint:Dictionary = g.find_use_target(1, p)
	check(hud.kt(hint.get("prompt", "")).begins_with("Y:"), "Junto a la casa se indica su tecla de tienda: " + hud.kt(hint.get("prompt", "")))
	hud.toast("%s ha caído. ¡Levantadlo con {use}!" % "Ana")
	check(hud.kt(hud.toasts[-1][0]).ends_with("con Z!"), "Los avisos a todo el equipo usan la tecla de cada uno")
	hud.free()
	# 2. reserved keys
	var s := Settings.new()
	check(s.rebind("use", KEY_3) == "" and s.key_of("use") == KEY_E, "Los números 1–9 no se pueden asignar a otra acción")
	check(s.rebind("use", KEY_TAB) == "" and s.key_of("use") == KEY_E, "Tab (plano) no se puede asignar a otra acción")
	# 3. no hard-coded rebindable keys in texts shown on screen
	var bad := []
	var rx := RegEx.create_from_string("\"([EQGHNTCBMRFVX]: |[^\"]*(Mantén [A-ZÑ]\\b|[Pp]ulsa [A-ZÑ]\\b|con [EQGHNTCBMRFVX][ !).,]|\\([EQGHNTCBMRFVX]\\)|\\b[EQGHNTCBMRFVX] o Esc|\\b[FX] (mejorar|desmontar)))[^\"]*\"")
	for path in ["res://game/match.gd", "res://game/main.gd", "res://game/interface.gd", "res://game/ui/hud.gd"]:
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i in lines.size():
			var line:String = lines[i]
			if line.strip_edges().begins_with("#") or "KEY_" in line: continue
			var m := rx.search(line)
			if m: bad.append("%s:%d %s" % [path.get_file(), i + 1, m.get_string().left(70)])
	for b in bad: print("   tecla fija: ", b)
	check(bad.is_empty(), "Ningún texto de pantalla escribe una tecla reasignable a mano")
	print("%d fallos" % failed)
	quit(1 if failed else 0)
