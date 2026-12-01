extends CanvasLayer
## Interface: menus, HUD, shop, build bar, minimap, pause and end screens.

signal launch(mode:String, role:int, address:String, name:String)
signal settings_changed(settings:Dictionary)
signal leave
signal resume
signal action(name:String, args:Array)
signal build_pick(kind:int)
signal rematch
signal close_map

const Data = preload("res://game/data.gd")
const Map = preload("res://game/map.gd")
const P := Data.Phase
const St = preload("res://game/ui/style.gd")
const Map3D = preload("res://game/ui/map3d.gd")
const HUD = preload("res://game/ui/hud.gd")

const CORAL := Color("ff6b6b")
const MINT := Color("06d6a0")
const SKY := Color("4cc9f0")
const PINK := Color("f78fb3")
const SLOT_COLORS = ["ffd166", "4cc9f0", "f78fb3", "06d6a0"]

var theme_res := Theme.new()
var root := Control.new()
var menu := Control.new()
var menu_panel := PanelContainer.new()
var role_cards := []
var role := 0
var name_edit := LineEdit.new()
var address := LineEdit.new()
var status := Label.new()
var settings_panel := PanelContainer.new()
var help_panel := PanelContainer.new()
var settings := {"quality":2, "fullscreen":false, "volume":0.8, "music":0.6, "sfx":1.0, "shake":true, "flashes":true, "numbers":false, "sensitivity":1.0, "ui_scale":1.0, "captions":true, "colorblind":false}
var prefs
var profile
var hero:VBoxContainer
var festoon:Control
var menu_clock := 0.0
var hero_rest := Vector2.ZERO
var choices:HBoxContainer
var modal_shade := ColorRect.new()
var utility:HBoxContainer
var solo_entry:Button
var coop_entry:Button
var menu_scroll:ScrollContainer
var setup_content:VBoxContainer
var setup_title:Label
var network_tabs:HBoxContainer
var rules_row:HBoxContainer
var join_row:VBoxContainer
var start_button:Button
var setup_mode := "solo"
var role_ability:Label
var role_rank:Label
var role_desc:Label
var record_label:Label
var continue_button:Button
var variant := 0
var variant_desc:Label
var settings_list := VBoxContainer.new()
var bind_buttons := {}
var waiting_bind := ""
var help_text:Label
var orbit_reticle := Label.new()

var hud := Control.new()
var canvas = HUD.new()
var board := PanelContainer.new()
var board_list := VBoxContainer.new()
var build_bar := PanelContainer.new()
var build_cards := []
var build_hint := Label.new()
var shop := PanelContainer.new()
var shop_list := VBoxContainer.new()
var shop_tab := 0
var shop_tabs := []
var shop_sig := ""
var board_sig := ""
var map_panel := PanelContainer.new()
var map_closing := false
var colorblind := false    # shrinking back into the minimap
var map_info := Label.new()
var minimap:Control
var minimap_panel := PanelContainer.new()
var map3d = Map3D.new()
var bigmap:Control
var pause := PanelContainer.new()
var over := PanelContainer.new()
var over_title := Label.new()
var over_text := Label.new()
var rematch_button:Button
var can_rematch := true
var over_wait := 0.0
var last_state := {}
var my_id := 0
var build_kind := -1
var mm_data := {}

func _exit_tree():
	## Let go of the viewport textures so the renderer can free them at exit.
	St._fonts.clear()

func _ready():
	layer = 5
	build_theme()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = theme_res
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	build_menu()
	add_child(map3d)
	build_hud()
	build_settings()
	build_help()
	settings_panel.visibility_changed.connect(sync_menu_modal)
	help_panel.visibility_changed.connect(sync_menu_modal)
	build_pause()
	build_over()
	hud.hide()

func _process(delta:float):
	if not menu.visible or menu_panel.visible: return
	menu_clock += delta
	hero.position = hero_rest + Vector2(0,sin(menu_clock*0.75)*2.0)
	festoon.queue_redraw()

# ================================================================== theme
func box(c:Color, radius:int = 14, margin:int = 12, border:Color = Color(0, 0, 0, 0), bw:int = 0) -> StyleBoxFlat:
	var s := St.card(c, radius, border, bw, 4 if bw > 0 else 0)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.7
	s.content_margin_bottom = margin * 0.7
	return s

func paper_box(c:Color = St.PAPER, radius:int = 22, margin:int = 18, border:Color = St.INK) -> StyleBoxFlat:
	## Cream paper card with a plum ink outline and a solid drop shadow.
	var s := St.card(c, radius, border, 3, 6)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin * 0.8
	s.content_margin_bottom = margin * 0.8
	return s

func title(parent:Control, text:String, color:Color = St.INK, size:int = 32) -> Label:
	## Rounded title font with a coloured underline ribbon drawn below.
	var l := label(parent, text, size, color)
	l.add_theme_font_override("font", St.font("title", 600))
	return l

func build_theme():
	theme_res.default_font_size = 18
	theme_res.default_font = St.font("body", 750)
	var btn := func(fill:Color, border:Color = St.INK, shadow:int = 4) -> StyleBoxFlat:
		var b := St.card(fill, 14, border, 3, shadow)
		b.content_margin_left = 14
		b.content_margin_right = 14
		b.content_margin_top = 6
		b.content_margin_bottom = 6
		return b
	theme_res.set_stylebox("panel", "PanelContainer", paper_box())
	theme_res.set_stylebox("normal", "Button", btn.call(St.CARD))
	theme_res.set_stylebox("hover", "Button", btn.call(St.SUN))
	theme_res.set_stylebox("pressed", "Button", btn.call(St.CORAL, St.INK, 1))
	theme_res.set_stylebox("hover_pressed", "Button", btn.call(St.CORAL.lightened(0.1), St.INK, 1))
	theme_res.set_stylebox("disabled", "Button", btn.call(St.PAPER_DARK, Color(St.INK, 0.35), 0))
	theme_res.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme_res.set_font("font", "Button", St.font("title", 550))
	theme_res.set_color("font_color", "Button", St.INK)
	theme_res.set_color("font_hover_color", "Button", St.INK)
	theme_res.set_color("font_pressed_color", "Button", Color.WHITE)
	theme_res.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	theme_res.set_color("font_focus_color", "Button", St.INK)
	theme_res.set_color("font_disabled_color", "Button", Color(St.INK, 0.4))
	theme_res.set_stylebox("normal", "LineEdit", box(Color.WHITE, 12, 12, St.INK, 3))
	theme_res.set_stylebox("focus", "LineEdit", box(Color.WHITE, 12, 12, St.CORAL, 3))
	theme_res.set_color("font_color", "LineEdit", St.INK)
	theme_res.set_color("caret_color", "LineEdit", St.CORAL)
	theme_res.set_color("font_placeholder_color", "LineEdit", Color(St.INK, 0.4))
	theme_res.set_color("font_color", "Label", St.INK)
	theme_res.set_color("font_outline_color", "Label", St.INK)
	theme_res.set_constant("outline_size", "Label", 0)
	theme_res.set_stylebox("background", "ProgressBar", box(Color(St.INK, 0.15), 8, 0))
	theme_res.set_stylebox("fill", "ProgressBar", box(St.MINT, 8, 0))
	theme_res.set_stylebox("normal", "OptionButton", btn.call(St.CARD))
	theme_res.set_stylebox("hover", "OptionButton", btn.call(St.SUN))
	theme_res.set_stylebox("pressed", "OptionButton", btn.call(St.SUN, St.INK, 1))
	theme_res.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	theme_res.set_color("font_color", "OptionButton", St.INK)
	theme_res.set_color("font_hover_color", "OptionButton", St.INK)
	theme_res.set_color("font_pressed_color", "OptionButton", St.INK)
	theme_res.set_color("font_focus_color", "OptionButton", St.INK)
	theme_res.set_color("font_color", "CheckButton", St.INK)
	theme_res.set_color("font_hover_color", "CheckButton", St.INK)
	theme_res.set_color("font_pressed_color", "CheckButton", St.INK)
	theme_res.set_color("font_hover_pressed_color", "CheckButton", St.INK)
	theme_res.set_color("font_focus_color", "CheckButton", St.INK)
	theme_res.set_stylebox("focus", "CheckButton", StyleBoxEmpty.new())
	theme_res.set_stylebox("slider", "HSlider", box(Color(St.INK, 0.18), 6, 0))
	theme_res.set_stylebox("grabber_area", "HSlider", box(St.CORAL, 6, 0))
	theme_res.set_stylebox("grabber_area_highlight", "HSlider", box(St.CORAL, 6, 0))
	theme_res.set_stylebox("panel", "PopupMenu", paper_box(St.CARD, 14, 8))
	theme_res.set_color("font_color", "PopupMenu", St.INK)
	theme_res.set_color("font_hover_color", "PopupMenu", St.INK)
	theme_res.set_stylebox("hover", "PopupMenu", box(St.SUN, 8, 4))
	theme_res.set_stylebox("panel", "TooltipPanel", paper_box(St.CARD, 12, 10))
	theme_res.set_color("font_color", "TooltipLabel", St.INK)
	theme_res.set_stylebox("scroll", "VScrollBar", box(Color(St.INK, 0.1), 6, 0))
	theme_res.set_stylebox("grabber", "VScrollBar", box(St.WOOD, 6, 0))
	theme_res.set_stylebox("grabber_highlight", "VScrollBar", box(St.CORAL, 6, 0))
	theme_res.set_stylebox("grabber_pressed", "VScrollBar", box(St.CORAL, 6, 0))

func label(parent:Control, text:String, size:int = 18, color:Color = St.INK, outline:int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", St.INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func button(parent:Control, text:String, cb:Callable, height:int = 44) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = height
	b.pressed.connect(cb)
	b.pressed.connect(func(): action.emit("ui_click", []))
	parent.add_child(b)
	return b

func bar(parent:Control, fill:Color, h:int = 14) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_stylebox_override("fill", box(fill, 8, 0))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	return b

func vbox(parent:Control, sep:int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)
	return v

func hbox(parent:Control, sep:int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	return h

func panel(parent:Control, c:Color = St.CARD, radius:int = 16, margin:int = 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(c, radius, margin, St.INK, 2))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func anchor(c:Control, ax:float, ay:float, off:Vector2):
	## Pin a control to a point of the screen; it grows away from the nearest edges.
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = off.x
	c.offset_right = off.x
	c.offset_top = off.y
	c.offset_bottom = off.y
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH if ax == 0.5 else (Control.GROW_DIRECTION_BEGIN if ax == 1.0 else Control.GROW_DIRECTION_END)
	c.grow_vertical = Control.GROW_DIRECTION_BOTH if ay == 0.5 else (Control.GROW_DIRECTION_BEGIN if ay == 1.0 else Control.GROW_DIRECTION_END)

# ================================================================== menu
func build_menu():
	root.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := TextureRect.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("231931ed"), Color("281e387a"), Color("241b320c")])
	gradient.offsets = PackedFloat32Array([0.0,0.43,1.0])
	var wash := GradientTexture2D.new()
	wash.gradient = gradient
	tint.texture = wash
	tint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(tint)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	festoon = Control.new()
	festoon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	festoon.draw.connect(draw_title_doodle)
	menu.add_child(festoon)
	festoon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero = vbox(menu, 8)
	hero.alignment = BoxContainer.ALIGNMENT_CENTER
	var emblem := Control.new()
	emblem.custom_minimum_size = Vector2(260,42)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(emblem)
	emblem.draw.connect(func(): St.bunting(emblem,Vector2(8,6),Vector2(emblem.size.x-8,4),11,8,13,1))
	var lockup := vbox(hero,-19)
	lockup.alignment = BoxContainer.ALIGNMENT_CENTER
	var title_top := title(lockup, "La última", St.PAPER, 48)
	title_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title_main := title(lockup, "Verbena", St.SUN, 108)
	title_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_main.add_theme_constant_override("outline_size",5)
	title_main.add_theme_color_override("font_outline_color",St.INK)
	var strapline := label(hero, "La noche es larga. El barrio resiste unido.", 21, St.PAPER)
	strapline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strapline.add_theme_font_override("font",St.font("body",800))
	strapline.add_theme_constant_override("outline_size",3)
	strapline.add_theme_color_override("font_outline_color",St.INK)
	var promise := hbox(hero,8)
	promise.alignment = BoxContainer.ALIGNMENT_CENTER
	for item in [["moon","DE DÍA, PREPÁRATE"],["house","DE NOCHE, DEFIENDE"]]:
		var badge := hbox(promise,4)
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(26,28)
		badge.add_child(mark)
		mark.draw.connect(func(): St.icon(mark,item[0],mark.size*0.5,19,Color.WHITE))
		var copy := label(badge,item[1],12,St.INK)
		copy.add_theme_font_override("font",St.font("title",600))
		copy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var gap := Control.new()
	gap.custom_minimum_size.y = 5
	hero.add_child(gap)
	continue_button = button(hero,"",func(): emit_launch("continue"),50)
	continue_button.hide()
	continue_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	continue_button.custom_minimum_size.x = 370
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	choices = hbox(hero,14)
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	solo_entry = mode_button(choices,"En solitario","Jugar por tu cuenta","house","solo",St.SUN)
	coop_entry = mode_button(choices,"Cooperativo","Crear o unirse · 1–4","bulb","host",St.PAPER)
	for entry in [solo_entry,coop_entry]:
		entry.custom_minimum_size = Vector2(254,82)
	solo_entry.add_theme_stylebox_override("normal",box(St.SUN,18,14,St.INK,3))

	utility = hbox(menu,10)
	for item in [["Cómo jugar",help_panel],["Ajustes",settings_panel]]:
		var target:Control = item[1]
		button(utility,item[0],toggle_panel.bind(target),40)
	button(utility,"Salir",func(): get_tree().quit(),40)
	for b in utility.get_children():
		b.add_theme_stylebox_override("normal",box(Color("30263ce8"),11,14,Color(St.PAPER,0.55),1))
		b.add_theme_color_override("font_color",St.PAPER)
		b.add_theme_font_size_override("font_size",17)

	menu.add_child(menu_panel)
	menu_panel.add_theme_stylebox_override("panel",paper_box(St.PAPER,24,24))
	menu_scroll = ScrollContainer.new()
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.follow_focus = true
	menu_panel.add_child(menu_scroll)
	setup_content = vbox(menu_scroll,12)
	var col := setup_content
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := hbox(col,12)
	setup_title = title(heading,"En solitario",St.INK,32)
	setup_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(heading,"Volver",close_setup,38)
	network_tabs = hbox(col,8)
	for item in [["Crear sala","host"],["Unirse","join"]]:
		var tab := button(network_tabs,item[0],open_setup.bind(item[1]),40)
		tab.toggle_mode = true
		tab.add_theme_stylebox_override("pressed",box(St.INK,12,12,St.INK,2))
		tab.add_theme_stylebox_override("hover_pressed",box(St.INK_SOFT,12,12,St.INK,2))
		tab.add_theme_color_override("font_pressed_color",St.PAPER)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var identity := hbox(col,12)
	label(identity,"Tu nombre",17,St.INK)
	identity.add_child(name_edit)
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.placeholder_text = "Nombre en el barrio"
	name_edit.max_length = 14
	title(col,"Elige tu oficio",St.INK,22)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	col.add_child(grid)
	for i in Data.ROLES.size():
		var card := button(grid,Data.ROLES[i].name,pick_role.bind(i),42)
		card.toggle_mode = true
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var color := Color(Data.ROLES[i].color)
		card.add_theme_stylebox_override("pressed",box(color.lightened(0.45),12,10,St.INK,3))
		card.add_theme_stylebox_override("hover_pressed",box(color.lightened(0.35),12,10,St.INK,3))
		card.add_theme_color_override("font_pressed_color",St.INK)
		card.add_theme_color_override("font_hover_pressed_color",St.INK)
		var symbol:String = ["plank","medkit","traca","sprout"][i]
		card.draw.connect(func(): St.icon(card,symbol,Vector2(25,card.size.y*0.5),23))
		role_cards.append(card)
	var detail := vbox(panel(col,St.CARD,14,12),3)
	var detail_row := hbox(detail,8)
	role_ability = title(detail_row,"",St.INK,18)
	role_ability.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	role_rank = label(detail_row,"",14,St.INK_SOFT)
	role_desc = label(detail,"",16,St.INK_SOFT)
	role_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_row = hbox(col,12)
	label(rules_row,"Reglas",17)
	var vopt := OptionButton.new()
	for v in Data.VARIANTS: vopt.add_item(v.name)
	vopt.item_selected.connect(func(i):
		variant = i
		variant_desc.text = Data.VARIANTS[i].desc
		variant_desc.visible = i>0 and setup_mode!="join")
	vopt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules_row.add_child(vopt)
	variant_desc = label(col,"",15,St.INK_SOFT)
	variant_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	variant_desc.hide()
	join_row = vbox(col,4)
	label(join_row,"Dirección del anfitrión",17)
	join_row.add_child(address)
	address.placeholder_text = "Ej. 192.168.1.20"
	address.text_submitted.connect(func(_value): emit_launch("join"))
	start_button = button(col,"Empezar partida",func(): emit_launch(setup_mode),52)
	start_button.add_theme_stylebox_override("normal",box(St.SUN,14,12,St.INK,2))
	record_label = label(col,"",14,St.INK_SOFT)
	record_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_color",Color("933d43"))
	# The session controller writes connection and checkpoint errors directly here.
	menu_panel.hide()
	root.add_child(modal_shade)
	modal_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_shade.color = Color("21192e8c")
	modal_shade.hide()
	menu.resized.connect(layout_menu)
	col.minimum_size_changed.connect(layout_menu)
	pick_role(0)
	var ring := St.card(Color.TRANSPARENT,14,St.SKY.darkened(0.35),3,0)
	for control in menu.find_children("*","BaseButton",true,false):
		control.add_theme_stylebox_override("focus",ring)
	layout_menu()

func draw_title_doodle():
	var center := festoon.size.x*0.5
	var y := 94.0
	var sway := sin(menu_clock*0.7)*3.0
	for side in [-1.0,1.0]:
		var pos := Vector2(center+side*235,y+sway)
		St.icon(festoon,"bulb",pos,23,Color(St.SUN,0.8))
		festoon.draw_arc(pos,20,0,TAU,24,Color(St.PAPER,0.48),1.2,true)
	for i in 6:
		var side := -1.0 if i%2==0 else 1.0
		var x := center+side*(170+(i/2)*43)
		var twinkle := 1.4+absf(sin(menu_clock*1.6+i))*1.8
		festoon.draw_circle(Vector2(x,154+(i%3)*24),twinkle,Color(St.PAPER,0.8))

func mode_button(parent:Control, caption:String, subtitle:String, icon_name:String, mode:String, fill:Color) -> Button:
	var b := button(parent,"",open_setup.bind(mode),76)
	b.custom_minimum_size.x = 232
	b.accessibility_name = caption
	b.accessibility_description = subtitle
	b.add_theme_stylebox_override("normal",box(fill,18,14,St.INK,2))
	b.add_theme_stylebox_override("hover",box(fill.lightened(0.22),18,14,St.INK,3))
	b.draw.connect(func():
		b.draw_circle(Vector2(31,b.size.y/2),20,St.INK,true,-1,true)
		St.icon(b,icon_name,Vector2(31,b.size.y/2),28,St.SUN)
		St.text(b,Vector2(62,b.size.y/2-1),caption,22,St.INK,"title",600)
		St.text(b,Vector2(62,b.size.y/2+21),subtitle,15,St.INK_SOFT))
	return b

func layout_menu():
	var w := menu.size.x
	var h := menu.size.y
	var margin := clampf(w*0.045,20,76)
	var compact := w < 1080
	hero.visible = not menu_panel.visible or not compact
	choices.visible = not menu_panel.visible
	var hero_width := minf(810,w-48)
	hero.size = Vector2(hero_width,h-220)
	hero.position = Vector2((w-hero_width)*0.5,clampf((h-hero.get_combined_minimum_size().y)*0.43,145,h*0.42))
	hero_rest = hero.position
	festoon.queue_redraw()
	utility.position = Vector2((w-utility.get_combined_minimum_size().x)*0.5,h-utility.get_combined_minimum_size().y-25)
	var panel_width := minf(528,w-2*margin)
	var panel_height := minf(setup_content.get_combined_minimum_size().y + 50,h-100)
	menu_panel.custom_minimum_size = Vector2(panel_width,panel_height)
	menu_panel.size = menu_panel.custom_minimum_size
	menu_panel.position = Vector2((w-panel_width)*0.5 if compact else w-margin-panel_width,(h-panel_height)*0.5)
	utility.visible = not compact or not menu_panel.visible

func open_setup(mode:String):
	setup_mode = mode
	var coop := mode != "solo"
	setup_title.text = "Cooperativo" if coop else "En solitario"
	network_tabs.visible = coop
	for i in network_tabs.get_child_count():
		network_tabs.get_child(i).set_pressed_no_signal(mode == ["host","join"][i])
	rules_row.visible = mode != "join"
	variant_desc.visible = rules_row.visible and variant > 0
	join_row.visible = mode == "join"
	start_button.text = {"solo":"Empezar partida","host":"Crear partida","join":"Unirse a la partida"}[mode]
	status.text = ""
	menu_panel.show()
	layout_menu()
	menu_scroll.scroll_vertical = 0
	if mode=="join": address.grab_focus()
	else: role_cards[role].grab_focus()

func close_setup():
	menu_panel.hide()
	layout_menu()
	if setup_mode=="solo": solo_entry.grab_focus()
	else: coop_entry.grab_focus()

func _input(event:InputEvent):
	if not menu.is_visible_in_tree(): return
	if settings_panel.visible and event is InputEventKey and event.pressed and not event.echo:
		if capture_key(event.physical_keycode):
			get_viewport().set_input_as_handled()
			return
	if not event.is_action_pressed("ui_cancel"): return
	if settings_panel.visible: settings_panel.hide()
	elif help_panel.visible: help_panel.hide()
	elif menu_panel.visible: close_setup()
	else: return
	get_viewport().set_input_as_handled()

func sync_menu_modal():
	var active := menu.visible and (settings_panel.visible or help_panel.visible)
	modal_shade.visible = active
	menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if active else Control.FOCUS_BEHAVIOR_INHERITED
	if active:
		var modal := settings_panel if settings_panel.visible else help_panel
		var buttons := modal.find_children("CloseDialog","Button",true,false)
		if not buttons.is_empty(): buttons[0].grab_focus()
	elif menu.is_visible_in_tree():
		if menu_panel.visible: role_cards[role].grab_focus()
		elif continue_button.visible: continue_button.grab_focus()
		else: solo_entry.grab_focus()


func refresh_profile():
	## Role cards show the rank earned in previous matches and the perks it gives.
	if profile == null: return
	role_desc.text = kd(Data.ROLES[role].desc)
	var goal:int = profile.next_goal(role)
	role_rank.text = "Rango %d%s" % [profile.rank(role), "" if goal < 0 else " · %d/%d" % [profile.role_xp[role], goal]]
	for i in role_cards.size():
		role_cards[i].tooltip_text = "Ventajas: " + (", ".join(profile.unlocked(i)) if profile.unlocked(i).size() else "aún ninguna") + "\nRango 2: %s · Rango 3: %s" % [profile.UNLOCKS[i][0], profile.UNLOCKS[i][1]]
	var saved:Dictionary = preload("res://game/checkpoint.gd").peek()
	continue_button.visible = not saved.is_empty()
	if continue_button.visible:
		var names:Array = saved.players.slice(0, 3)
		continue_button.text = "Continuar · noche %d · %s%s" % [saved.wave - 1, ", ".join(names), " (en red)" if saved.mode == "host" else ""]
	if prefs != null and name_edit.text == "": name_edit.text = prefs.values.get("name", "")
	record_label.visible = profile.matches > 0
	record_label.text = "Partidas %d   ·   Victorias %d   ·   Mejor noche %d" % [profile.matches,profile.wins,profile.best_night]
	continue_button.tooltip_text = continue_button.text

func pick_role(i:int):
	role = i
	for j in role_cards.size(): role_cards[j].set_pressed_no_signal(j == i)
	role_ability.text = Data.ROLES[i].ability
	role_desc.text = kd(Data.ROLES[i].desc)
	refresh_profile()

func emit_launch(mode:String):
	status.text = ""
	if mode == "continue" and not menu_panel.visible:
		open_setup("solo")
	if mode == "join" and address.text.strip_edges().is_empty():
		status.text = "Introduce la dirección del anfitrión para unirte."
		address.grab_focus()
		return
	launch.emit(mode, role, address.text.strip_edges(), name_edit.text.strip_edges())

func toggle_panel(p:Control):
	var show := not p.visible
	for q in [settings_panel, help_panel]: q.visible = false
	p.visible = show
	if show: p.move_to_front()
	waiting_bind = ""

# ================================================================== settings & help
func build_settings():
	root.add_child(settings_panel)
	settings_panel.visible = false
	settings_panel.add_theme_stylebox_override("panel", paper_box(St.PAPER, 24, 24))
	settings_panel.custom_minimum_size = Vector2(620, 0)
	anchor(settings_panel, 0.5, 0.5, Vector2.ZERO)
	var col := vbox(settings_panel, 10)
	title(col, "Ajustes", St.INK, 34)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0,minf(560,root.size.y-190))
	root.resized.connect(func(): scroll.custom_minimum_size.y = clampf(root.size.y-190,140,560))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	settings_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_list.add_theme_constant_override("separation", 10)
	scroll.add_child(settings_list)
	button(col, "Cerrar", func(): settings_panel.hide()).name = "CloseDialog"

func sync_settings():
	## Rebuild the settings controls from the saved preferences.
	if prefs != null: settings = prefs.values
	for c in settings_list.get_children(): c.queue_free()
	bind_buttons.clear()
	var col := settings_list
	label(col, "Imagen", 20, SKY)
	var q := OptionButton.new()
	for n in ["Baja (portátiles)", "Media", "Alta", "Ultra (niebla volumétrica y desenfoque)"]: q.add_item(n)
	q.selected = settings.quality
	q.item_selected.connect(func(i): set_setting("quality", i))
	row_with(col, "Calidad gráfica", q)
	var fs := CheckButton.new()
	fs.button_pressed = settings.fullscreen
	fs.toggled.connect(func(v): set_setting("fullscreen", v))
	row_with(col, "Pantalla completa", fs)
	label(col, "Sonido", 20, SKY)
	for item in [["volume", "Volumen general", 0.0, 1.0], ["sfx", "Efectos", 0.0, 1.0], ["music", "Música", 0.0, 1.0]]:
		slider_row(col, item[0], item[1], item[2], item[3], 0.05)
	label(col, "Comodidad y accesibilidad", 20, SKY)
	slider_row(col, "sensitivity", "Sensibilidad de la cámara", 0.3, 2.5, 0.1)
	slider_row(col, "ui_scale", "Tamaño de la interfaz", 0.8, 1.4, 0.05)
	for item in [["shake", "Sacudidas de cámara"], ["flashes", "Destellos y relámpagos"], ["numbers", "Números de daño"],
			["captions", "Subtítulos de sonidos"], ["colorblind", "Colores para daltonismo"]]:
		var c := CheckButton.new()
		c.button_pressed = settings[item[0]]
		c.toggled.connect(func(v): set_setting(item[0], v))
		row_with(col, item[1], c)
	label(col, "Controles (clic y pulsa una tecla)", 20, SKY)
	if prefs != null:
		for a in prefs.ACTIONS:
			var b := Button.new()
			b.custom_minimum_size = Vector2(150, 34)
			b.focus_mode = Control.FOCUS_NONE
			b.text = prefs.key_name(a[0])
			b.pressed.connect(func():
				waiting_bind = a[0]
				refresh_binds())
			row_with(col, a[1], b)
			bind_buttons[a[0]] = b
		button(col, "Restaurar teclas", func():
			prefs.reset_binds()
			refresh_binds()
			settings_changed.emit(settings), 36)
	refresh_help()

func slider_row(col:Control, key:String, text:String, lo:float, hi:float, step:float):
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = settings[key]
	s.custom_minimum_size = Vector2(220, 24)
	s.value_changed.connect(func(v): set_setting(key, v))
	row_with(col, text, s)

func refresh_binds():
	for k in bind_buttons:
		bind_buttons[k].text = "Pulsa una tecla…" if waiting_bind == k else prefs.key_name(k)
	refresh_help()

func capture_key(code:int) -> bool:
	## While a binding is being edited, the next key goes to it (Esc cancels).
	if waiting_bind == "": return false
	if code != KEY_ESCAPE and prefs.reserved(code):
		say("Esa tecla está reservada: Esc, F1, Tab y los números 1–9 (armas y defensas)", St.CORAL)
	elif code != KEY_ESCAPE:
		var swapped:String = prefs.rebind(waiting_bind, code)
		if swapped != "": say("«%s» pasa a %s" % [swapped, prefs.key_name(swapped)], St.SUN)
	waiting_bind = ""
	refresh_binds()
	settings_changed.emit(settings)
	return true

func k(action:String) -> String:
	return prefs.key_name(action) if prefs != null else str(Data.DEFAULT_KEYS.get(action, "?"))

func kd(text:String) -> String:
	## Texts written with {action} tags, shown with this player's keys.
	var names := {}
	for action in Data.DEFAULT_KEYS: names[action] = k(action)
	return Data.keyed(text, names)

func row_with(parent:Control, text:String, ctl:Control):
	var r := hbox(parent, 12)
	var l := label(r, text, 18)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(ctl)

func set_setting(key:String, value):
	settings[key] = value
	settings_changed.emit(settings)

func build_help():
	root.add_child(help_panel)
	help_panel.visible = false
	help_panel.add_theme_stylebox_override("panel", paper_box(St.PAPER, 24, 24))
	anchor(help_panel, 0.5, 0.5, Vector2(0, 0))
	help_panel.custom_minimum_size = Vector2(860, 0)
	var col := vbox(help_panel, 10)
	title(col, "Cómo se juega", St.INK, 34)
	help_text = label(col, "", 16)
	help_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_text.custom_minimum_size.x = 810
	button(col, "Cerrar", func(): help_panel.hide()).name = "CloseDialog"

# ================================================================== HUD
func refresh_help():
	if help_text == null: return
	help_text.text = """De día rebusca materiales y fichas, rescata vecinos, conquista propiedades y prepara defensas alrededor de la casa de la verbena. De noche los brotados atacan por los frentes anunciados: aguanta hasta que no quede ninguno. Si cae la casa o todo el equipo, se acaba la fiesta.

%s%s%s%s moverse · Ratón apuntar · Clic izquierdo disparar · %s voltereta · %s correr · Rueda acercar o alejar la cámara
Arrastra con el botón derecho para girar la cámara · Clic derecho corto o %s sartenazo · %s recargar · 1–7 cambiar de arma (en el orden de compra)
%s (mantener) rebuscar, reparar, reanimar o liberar · %s habilidad del oficio · %s traca · %s botiquín · %s tienda en la casa
%s construir (1–8 o rueda elige, clic coloca, %s mejora, %s desmonta) · %s conquistar · %s o Tab plano (clic en él para señalar)
%s señales: un toque marca «¡Aquí!»; mantén y elige con el ratón «¡Peligro!», «Necesito munición» o «Voy a por la pieza» (también si has caído) · Clic central señalar el punto del cursor · %s listo para la noche · Esc pausa

Materiales: compartidos por todo el equipo. Fichas: personales, para armas, mejoras y objetos.
Cada propiedad conquistada aporta una ventaja al amanecer, pero los brotados también irán a por su estandarte.
Barricada y alambrada se saltan; bobina, torreta y foco necesitan corriente durante un apagón (generador o Gasolinera).
Si una defensa cae, el aviso de brecha indica el acceso hasta que construyáis otra en ese lado.""" % [
		k("up"), k("left"), k("down"), k("right"), k("roll"), k("sprint"), k("melee"), k("reload"), k("use"), k("ability"),
		k("grenade"), k("medkit"), k("shop"), k("build"), k("grenade"), k("demolish"), k("claim"), k("map"), k("ping"), k("ready")]

func build_hud():
	root.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(canvas)
	hud.add_child(orbit_reticle)
	orbit_reticle.text = "+"
	orbit_reticle.add_theme_font_size_override("font_size", 34)
	orbit_reticle.add_theme_constant_override("outline_size", 8)
	orbit_reticle.add_theme_color_override("font_outline_color", St.INK)
	orbit_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor(orbit_reticle, 0.5, 0.5, Vector2.ZERO)
	orbit_reticle.visible = false
	# small map in a paper frame with bunting
	var mmp := minimap_panel
	mmp.add_theme_stylebox_override("panel", paper_box(St.CARD, 22, 8))
	mmp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(mmp)
	anchor(mmp, 1.0, 0.0, Vector2(-24, 22))
	minimap = Control.new()
	minimap.custom_minimum_size = Vector2(196, 176)
	minimap.clip_contents = true
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.draw.connect(func(): draw_map(minimap, false))
	mmp.add_child(minimap)
	var deco := Control.new()
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deco.draw.connect(func(): St.bunting(deco, Vector2(10, -2), Vector2(deco.size.x - 10, -2), 8, 6, 12, 2))
	mmp.add_child(deco)
	build_buildbar()
	build_shop()
	build_map()
	hud.add_child(board)
	board.add_theme_stylebox_override("panel", paper_box(Color("f3d9b0"), 22, 22, Color("8b5e3c")))
	board.custom_minimum_size = Vector2(660, 0)
	anchor(board, 0.5, 0.5, Vector2.ZERO)
	var bcol := vbox(board, 10)
	title(bcol, "Tablón de encargos", Color("8b5e3c"))
	label(bcol, "Uno corto cerca de la plaza y otro ambicioso lejos. Caducan al anochecer.", 15, St.INK_SOFT)
	bcol.add_child(board_list)
	board_list.add_theme_constant_override("separation", 10)
	var close := button(bcol, "Cerrar", func(): board.visible = false, 40)
	close.focus_mode = Control.FOCUS_NONE
	board.visible = false

var build_chips := []         # [label, action, pattern]: the build bar's key hints follow the bindings
var build_icons := []          # 3D portraits of each defence, set by main
var build_sel := -1
var build_costs := []
var build_mat := 0
var build_info:Label
var build_title:Label
var build_stats:Label
var build_row:HBoxContainer

func build_buildbar():
	## A hotbar of cards (3D photo, key, name, cost) with an info strip for the
	## selected one. The chosen card lifts up; ones you cannot afford are greyed.
	hud.add_child(build_bar)
	build_bar.add_theme_stylebox_override("panel", paper_box(St.PAPER, 24, 14))
	anchor(build_bar, 0.5, 1.0, Vector2(0, -12))
	var col := vbox(build_bar, 10)
	# info strip: name, description, stats, context hint
	var info := hbox(col, 14)
	var text := vbox(info, 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_title = title(text, "", St.INK, 24)
	build_info = label(text, "", 15, St.INK_SOFT)
	build_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	build_info.custom_minimum_size.x = 600
	build_stats = label(text, "", 14, St.INK)
	build_stats.add_theme_font_override("font", St.font("body", 850))
	col.add_child(build_hint)
	build_hint.add_theme_font_size_override("font_size", 15)
	build_hint.add_theme_color_override("font_color", Color("b8473f"))
	build_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	build_hint.custom_minimum_size.x = 600
	build_row = hbox(col, 8)
	build_row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in Data.STRUCTURES.size() + 1:
		var b := Button.new()
		b.custom_minimum_size = Vector2(94, 128)
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(func():
			action.emit("ui_click", [])
			build_pick.emit(i))
		build_row.add_child(b)
		var card := Control.new()
		card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.draw.connect(draw_build_card.bind(card, b, i))
		b.add_child(card)
		build_cards.append([b, card])
	# controls row
	var keys := hbox(col, 16)
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	build_chips.clear()
	for item in [["", "Clic", "colocar"], ["grenade", "%s", "mejorar"], ["demolish", "9 · %s", "desmontar"], ["", "1–8 · rueda", "elegir"], ["build", "%s · clic dcho.", "salir"]]:
		var chip := hbox(keys, 6)
		var kp := panel(chip, St.CARD, 8, 6)
		var kl := label(kp, item[1], 13, St.INK)
		if item[0] != "": build_chips.append([kl, item[0], item[1]])
		kl.add_theme_font_override("font", St.font("title", 600))
		label(chip, item[2], 13, St.INK_SOFT)
	build_bar.visible = false

func draw_build_card(c:Control, b:Button, i:int):
	var demolish := i >= Data.STRUCTURES.size()
	var sel := i == build_sel
	var hover := b.is_hovered()
	var cost:int = build_costs[i] if i < build_costs.size() else 0
	var afford := demolish or build_mat >= cost
	var lift := -12.0 if sel else (-4.0 if hover else 0.0)
	var r := Rect2(Vector2(2, 14 + lift), Vector2(c.size.x - 4, c.size.y - 16))
	if sel: c.draw_circle(r.get_center() + Vector2(0, -20), 46, Color(St.SUN, 0.25))
	var accent := St.CORAL if demolish else Color(["c98a55", "9aa7b8", "4cc9c0", "e85d5d", "f2c14e", "fff2c0", "c98a55", "e8463c"][i])
	var fill := St.SUN.lightened(0.55) if sel else (St.CARD if afford else St.PAPER_DARK)
	if demolish: fill = St.CORAL.lightened(0.35 if sel else 0.6)
	c.draw_style_box(St.card(fill, 16, St.SUN.darkened(0.3) if sel else St.INK, 4 if sel else 2, 5 if sel else 3), r)
	# coloured band at the top of the card
	c.draw_style_box(St.card(Color(accent, 0.55), 12, Color(0, 0, 0, 0), 0, 0), Rect2(r.position + Vector2(5, 5), Vector2(r.size.x - 10, 58)))
	# the 3D photo, or a hammer for demolishing
	var photo := Rect2(r.position + Vector2(r.size.x * 0.5 - 42, -14), Vector2(84, 84))
	if demolish:
		St.icon(c, "hammer", photo.get_center() + Vector2(0, 6), 52)
	elif i < build_icons.size():
		c.draw_texture_rect(build_icons[i], photo, false, Color(1, 1, 1, 1.0 if afford else 0.55))
	# key cap
	St.keycap(c, r.position + Vector2(15, 16), str(i + 1), 24, St.SUN if sel else St.CARD)
	# name
	var name := "Desmontar" if demolish else String(Data.STRUCTURES[i].name)
	if name == "Banco de taller": name = "Banco"
	if name == "Mina de petardos": name = "Mina"
	St.text(c, Vector2(r.position.x, r.position.y + 84), name, 14, St.INK if afford else St.INK_SOFT, "title", 600, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# cost chip
	var chip := Rect2(Vector2(r.position.x + r.size.x * 0.5 - 30, r.end.y - 22), Vector2(60, 22))
	if demolish:
		St.text(c, Vector2(chip.position.x - 10, chip.position.y + 16), "+½ coste", 13, Color("8a2f2a"), "body", 900, HORIZONTAL_ALIGNMENT_CENTER, chip.size.x + 20)
	else:
		c.draw_style_box(St.card(St.CARD if afford else St.CORAL.lightened(0.5), 11, St.INK, 2, 0), chip)
		St.icon(c, "plank", chip.position + Vector2(16, 11), 18)
		St.text(c, chip.position + Vector2(28, 16), str(cost), 15, St.INK if afford else Color("a3302a"), "title", 600)

func refresh_build_bar(s:Dictionary, local:Dictionary):
	var sel:int = local.get("build", -1)
	var costs:Array = local.get("costs", [])
	var changed:bool = sel != build_sel or costs != build_costs or s.mat != build_mat
	build_sel = sel
	build_costs = costs
	build_mat = s.mat
	for c in build_cards: c[1].queue_redraw()
	if not changed: return
	if sel >= Data.STRUCTURES.size():
		build_title.text = "Desmontar"
		build_info.text = "Quita una construcción y devuelve la mitad de su coste, según lo dañada que esté. Úsalo para mover defensas a otro acceso."
		build_stats.text = ""
		build_stats.visible = false
		return
	var d:Dictionary = Data.STRUCTURES[sel]
	build_title.text = d.name
	build_info.text = kd(d.desc)
	var bits := ["Resistencia %d" % int(d.hp[0]), "%d nivel%s" % [d.hp.size(), "" if d.hp.size() == 1 else "es"]]
	if d.block: bits.append("bloquea el paso")
	if d.vault: bits.append("se puede saltar")
	if d.electric: bits.append("necesita corriente en un apagón")
	if sel == Data.S_TURRET: bits.append("apilable hasta triple")
	build_stats.text = " · ".join(bits)
	build_stats.visible = true

const SHOP_SIZE := Vector2(1060, 700)
const SHOP_TABS = [["Armas", "gun"], ["Equipo", "medkit"], ["Barrio", "house"], ["Vender", "coin"]]
var gun_icons := []          # 3D portraits of each weapon, set by main
var wallet := {"coins":0, "mat":0, "sale":false}
var shop_wallet := Control.new()
var shop_foot:Label

func build_shop():
	## A fairground stall: a striped awning with its sign, a wallet, four tabs and
	## a grid of item cards with 3D photos, stat bars and price buttons.
	hud.add_child(shop)
	var frame := paper_box(St.PAPER, 26, 22)
	frame.content_margin_top = 102
	shop.add_theme_stylebox_override("panel", frame)
	anchor(shop, 0.5, 0.5, Vector2(0, 0))
	shop.custom_minimum_size = SHOP_SIZE
	var awning := Control.new()
	awning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	awning.draw.connect(func(): draw_awning(awning))
	shop.add_child(awning)
	var col := vbox(shop, 12)
	var head := hbox(col, 10)
	var hint := label(head, "Las fichas son tuyas · los materiales, del equipo", 15, St.INK_SOFT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shop_wallet.custom_minimum_size = Vector2(420, 46)
	shop_wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_wallet.draw.connect(func(): draw_wallet(shop_wallet))
	head.add_child(shop_wallet)
	var tabs := hbox(col, 10)
	shop_tabs.clear()
	for i in SHOP_TABS.size():
		var b := Button.new()
		b.text = SHOP_TABS[i][0]
		b.toggle_mode = true
		b.button_pressed = i == 0
		b.custom_minimum_size.y = 48
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_override("font", St.font("title", 600))
		b.add_theme_font_size_override("font_size", 20)
		for st in [["normal", St.CARD, 4], ["hover", St.SUN.lightened(0.5), 4], ["pressed", St.CORAL, 2], ["hover_pressed", St.CORAL.lightened(0.1), 2]]:
			var sb := box(st[1], 16, 12, St.INK, 3)
			sb.shadow_size = 0
			sb.shadow_offset = Vector2(0, st[2])
			sb.shadow_color = St.INK
			sb.content_margin_left = 40
			b.add_theme_stylebox_override(st[0], sb)
		for c in ["font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(c, Color.WHITE)
		var ic := Control.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var icon_name:String = SHOP_TABS[i][1]
		ic.draw.connect(func():
			var w := St.text_width(b.text, 20, "title", 600)
			St.icon(ic, icon_name, Vector2(ic.size.x * 0.5 - w * 0.5 - 4, ic.size.y * 0.5 - (1 if b.button_pressed else 2)), 26))
		b.add_child(ic)
		b.toggled.connect(func(_v): ic.queue_redraw())
		b.pressed.connect(func():
			shop_tab = i
			for j in shop_tabs.size(): shop_tabs[j].button_pressed = j == i
			action.emit("ui_click", [])
			refresh_shop(true))
		tabs.add_child(b)
		shop_tabs.append(b)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	scroll.add_child(shop_list)
	shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_list.add_theme_constant_override("separation", 14)
	shop_foot = label(col, "", 14, St.INK_SOFT)
	var foot := shop_foot
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop.visible = false

func draw_awning(c:Control):
	## Red and cream stripes with a scalloped edge, and the stall's wooden sign.
	var top := -99.0
	var left := -19.0
	var width := c.size.x + 38.0
	var h := 46.0
	var stripes := 14
	var sw := width / stripes
	c.draw_style_box(St.card(St.CORAL, 23, Color(0, 0, 0, 0), 0, 0), Rect2(left, top, width, h + 6))
	for i in stripes:
		if i % 2 == 1 and i > 0 and i < stripes - 1: c.draw_rect(Rect2(left + i * sw, top, sw, h), St.CARD)
	for i in stripes:
		var cx := left + (i + 0.5) * sw
		var col := St.CARD if i % 2 == 1 and i > 0 and i < stripes - 1 else St.CORAL
		c.draw_circle(Vector2(cx, top + h), sw * 0.5, col)
		c.draw_arc(Vector2(cx, top + h), sw * 0.5, 0.0, PI, 14, St.INK, 3.0, true)
	c.draw_line(Vector2(left, top + h), Vector2(left + width, top + h), Color(St.INK, 0.25), 2.0)
	St.bunting(c, Vector2(left + 30, top + h + sw * 0.5 + 6), Vector2(left + width - 30, top + h + sw * 0.5 + 6), 22, 8, 14, 3)
	# the sign hanging from the awning
	var name := "Puesto de la verbena"
	var tw := St.text_width(name, 32, "title", 650) + 60
	var sign := Rect2(Vector2(c.size.x * 0.5 - tw * 0.5, top + 8), Vector2(tw, 50))
	for x in [sign.position.x + 26, sign.end.x - 26]: c.draw_line(Vector2(x, top), Vector2(x, sign.position.y + 4), St.INK, 3.0)
	c.draw_style_box(St.card(St.SUN, 14, St.INK, 3, 5), sign)
	c.draw_style_box(St.card(Color(0, 0, 0, 0), 10, Color(St.INK, 0.25), 2, 0), sign.grow(-5))
	for x in [sign.position.x + 14, sign.end.x - 14]: c.draw_circle(Vector2(x, sign.get_center().y), 3.5, St.INK)
	St.text(c, sign.position + Vector2(0, 36), name, 32, St.INK, "title", 650, HORIZONTAL_ALIGNMENT_CENTER, sign.size.x)

func draw_wallet(c:Control):
	## Your tokens, the team's materials and the stall-keeper's discount, as chips.
	var x := c.size.x
	var chips := [["plank", "%d materiales" % wallet.mat, Color("f0d6b4")], ["coin", "%d fichas" % wallet.coins, St.SUN]]
	for item in chips:
		var w := St.text_width(item[1], 19, "title", 600) + 58
		x -= w
		var r := Rect2(Vector2(x, 2), Vector2(w, 40))
		c.draw_style_box(St.card(item[2], 20, St.INK, 3, 3), r)
		St.icon(c, item[0], r.position + Vector2(24, 20), 28)
		St.text(c, r.position + Vector2(42, 28), item[1], 19, St.INK, "title", 600)
		x -= 10
	if wallet.sale:
		var t := "−20 % feriante"
		var w := St.text_width(t, 15, "body", 900) + 22
		var r := Rect2(Vector2(x - w, 9), Vector2(w, 28))
		c.draw_style_box(St.card(St.MINT, 14, St.INK, 2, 2), r)
		St.text(c, r.position + Vector2(11, 20), t, 15, St.INK, "body", 900)

func shop_grid(columns:int = 3) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_list.add_child(g)
	return g

func shop_card(parent:Control, width:float = 318.0, fill:Color = St.CARD) -> VBoxContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(width, 0)
	var sb := box(fill, 18, 12, St.INK, 2)
	sb.content_margin_top = 10
	card.add_theme_stylebox_override("panel", sb)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(card)
	return vbox(card, 6)

func shop_button(parent:Control, text:String, enabled:bool, cb:Callable, accent:Color, icon:String = "coin", height:int = 42) -> Button:
	## A price button: a ticket in the item's colour with a coin (or plank) icon.
	var b := button(parent, text, cb, height)
	b.disabled = not enabled
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", St.font("title", 600))
	b.add_theme_font_size_override("font_size", 17)
	for st in [["normal", accent.lightened(0.35)], ["hover", accent.lightened(0.55)], ["pressed", accent], ["disabled", St.PAPER_DARK]]:
		var sb := box(st[1], 14, 10, St.INK if st[0] != "disabled" else Color(St.INK, 0.35), 3 if st[0] != "disabled" else 2)
		if icon != "": sb.content_margin_left = 38
		if st[0] == "pressed": sb.shadow_offset = Vector2(0, 1)
		b.add_theme_stylebox_override(st[0], sb)
	b.add_theme_color_override("font_disabled_color", Color(St.INK_SOFT, 0.7))
	if icon != "":
		var ic := Control.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ic.draw.connect(func(): St.icon(ic, icon, Vector2(24, ic.size.y * 0.5 - 1), 24, Color.WHITE if enabled else Color(1, 1, 1, 0.5)))
		b.add_child(ic)
	return b

func photo(parent:Control, height:float, painter:Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): painter.call(c))
	parent.add_child(c)
	return c

func backdrop(c:Control, col:Color):
	## The coloured stage behind an item: rounded, with soft diagonal stripes.
	var r := Rect2(Vector2.ZERO, c.size)
	c.draw_style_box(St.card(col.lightened(0.55), 14, Color(0, 0, 0, 0), 0, 0), r)
	var k := 0.0
	while k < r.size.x + r.size.y:
		var a := Vector2(maxf(0.0, k - r.size.y), minf(r.size.y, k))
		var b := Vector2(minf(r.size.x, k), maxf(0.0, k - r.size.x))
		c.draw_line(a, b, Color(1, 1, 1, 0.28), 9.0)
		k += 26.0
	c.draw_style_box(St.card(Color(0, 0, 0, 0), 14, Color(col.darkened(0.25), 0.6), 2, 0), r)

func ribbon(c:Control, at:Vector2, text:String, fill:Color, fg:Color = St.INK):
	var w := St.text_width(text, 13, "body", 900) + 18
	var r := Rect2(at, Vector2(w, 24))
	c.draw_style_box(St.card(fill, 12, St.INK, 2, 2), r)
	St.text(c, r.position + Vector2(9, 17), text, 13, fg, "body", 900)

func stars(c:Control, right:Vector2, filled:int, total:int = 3):
	for i in total:
		St.icon(c, "star", right - Vector2(i * 22, 0), 22, Color.WHITE if total - i <= filled else Color(1, 1, 1, 0.18))

func weapon_stats(c:Control, g:int, lvl:int, preview:bool):
	## Damage, rate, range and magazine as bars; the next level shows as a lighter extension.
	var w:Dictionary = Data.WEAPONS[g]
	var col := Color(w.color)
	var mult := 1.0 + 0.25 * (lvl - 1)
	var dmg:float = w.dmg * w.pellets
	var rows := [["Daño", dmg * mult / 130.0, dmg * (mult + 0.25) / 130.0 if preview else 0.0, str(roundi(dmg * mult))],
		["Cadencia", sqrt((1.0 / w.rate) / 16.7), 0.0, "%.1f/s" % (1.0 / w.rate)],
		["Alcance", w.range / 28.0, 0.0, "%d m" % w.range],
		["Cargador", sqrt(w.mag / 90.0), 0.0, str(w.mag)]]
	for i in rows.size():
		var y := 4.0 + i * 17.0
		var row:Array = rows[i]
		St.text(c, Vector2(0, y + 11), row[0], 12, St.INK_SOFT, "body", 850)
		var bar := Rect2(Vector2(70, y + 2), Vector2(c.size.x - 70 - 52, 10))
		c.draw_style_box(St.card(Color(St.INK, 0.12), 5, Color(0, 0, 0, 0), 0, 0), bar)
		if row[2] > 0.0:
			c.draw_style_box(St.card(Color(col, 0.35), 5, Color(0, 0, 0, 0), 0, 0), Rect2(bar.position, Vector2(bar.size.x * clampf(row[2], 0.06, 1.0), bar.size.y)))
		c.draw_style_box(St.card(col, 5, St.INK, 1, 0), Rect2(bar.position, Vector2(bar.size.x * clampf(row[1], 0.06, 1.0), bar.size.y)))
		St.text(c, Vector2(bar.end.x + 6, y + 11), row[3], 12, St.INK, "body", 900)

func weapon_card(grid:Control, g:int, p:Dictionary, s:Dictionary, pr:Callable, selling:bool = false):
	var w:Dictionary = Data.WEAPONS[g]
	var owned:bool = p.guns.has(g)
	var lvl:int = p.guns.get(g, 1)
	var locked:bool = w.req >= 0 and not s.si[w.req][0]
	var in_use:bool = owned and p.gun == g
	var v := shop_card(grid)
	photo(v, 118, func(c:Control):
		backdrop(c, Color(w.color))
		if g < gun_icons.size():
			var side := 190.0
			c.draw_texture_rect(gun_icons[g], Rect2(Vector2(c.size.x * 0.5 - side * 0.5, c.size.y * 0.5 - side * 0.5), Vector2(side, side)), false, Color(1, 1, 1, 0.45 if locked else 1.0))
		if owned: stars(c, Vector2(c.size.x - 16, 18), lvl)
		var slot := Data.slots(p.guns).find(g) + 1
		if in_use: ribbon(c, Vector2(8, 8), "EN USO · tecla %d" % slot, St.MINT)
		elif owned: ribbon(c, Vector2(8, 8), "TUYA · tecla %d" % slot, St.SKY)
		if locked:
			c.draw_style_box(St.card(Color(St.INK, 0.35), 14, Color(0, 0, 0, 0), 0, 0), Rect2(Vector2.ZERO, c.size))
			St.icon(c, "lock", c.size * 0.5 + Vector2(0, -10), 40)
			var t := "Necesita %s" % Data.SITES[w.req].name
			ribbon(c, Vector2(c.size.x * 0.5 - (St.text_width(t, 13, "body", 900) + 18) * 0.5, c.size.y - 32), t, St.SUN))
	var name_row := hbox(v, 6)
	var t := title(name_row, w.name, St.INK, 20)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if owned and not selling: label(name_row, "nivel %d" % lvl, 13, St.INK_SOFT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var d := label(v, w.desc, 13, St.INK_SOFT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(292, 36)
	if not selling:
		# the trick it learns at level 3, lit once it is unlocked
		var perk:Array = Data.PERKS[g]
		var pk := label(v, "★ Nivel 3 · %s: %s" % [perk[0], perk[1]], 12, Color("2a7a52") if owned and lvl >= 3 else Color(St.INK_SOFT, 0.75))
		pk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pk.custom_minimum_size = Vector2(292, 32)
		pk.add_theme_font_override("font", St.font("body", 900 if owned and lvl >= 3 else 750))
		var stats := photo(v, 70, func(c:Control): weapon_stats(c, g, lvl, owned and lvl < 3))
		stats.custom_minimum_size.x = 292
	var row := hbox(v, 8)
	if selling:
		var value := sell_value(p, g)
		shop_button(row, "Vender · +%d" % value, true, func(): action.emit("sell_gun", [g]), St.CORAL)
		return
	if not owned:
		var price:int = pr.call(w.price)
		shop_button(row, "Comprar · %d" % price, not locked and p.coins >= price, func(): action.emit("buy_gun", [g]), Color(w.color))
	elif lvl < 3:
		var cost:int = pr.call(w.up[lvl - 1])
		shop_button(row, "Mejorar · %d" % cost, p.coins >= cost, func(): action.emit("up_gun", [g]), Color(w.color))
	else:
		shop_button(row, "En uso" if in_use else "Equipar", not in_use, func(): action.emit("switch", [g]), Color(w.color), "")
	if owned and w.reserve > 0:
		var ammo:int = pr.call(w.ammo_price)
		var b := shop_button(row, "Rellenar · %d" % ammo, p.coins >= ammo and p.res[g] < 9999, func(): action.emit("ammo", [g]), St.WOOD)
		b.tooltip_text = "Munición en reserva: %d" % p.res[g]
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.custom_minimum_size.x = 128

func item_card(grid:Control, icon:String, col:Color, name:String, desc:String, have:int, most:int, btn:String, enabled:bool, cb:Callable, btn_icon:String = "coin", btn_col:Color = Color(0, 0, 0, 0)):
	## Equipment and other goods: a big icon on its stage and how many you carry.
	var v := shop_card(grid)
	photo(v, 104, func(c:Control):
		backdrop(c, col)
		St.icon(c, icon, c.size * 0.5 + Vector2(0, -4), 70)
		if most > 0:
			var x0 := c.size.x * 0.5 - (most - 1) * 11.0
			for i in most:
				var at := Vector2(x0 + i * 22.0, c.size.y - 14)
				c.draw_circle(at, 8, St.INK)
				c.draw_circle(at, 6, col if i < have else St.CARD))
	var t := title(v, name, St.INK, 20)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var d := label(v, desc, 13, St.INK_SOFT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(292, 54)
	var row := hbox(v, 8)
	shop_button(row, btn, enabled, cb, btn_col if btn_col.a > 0 else col, btn_icon)

func site_card(grid:Control, i:int, claimed:bool):
	var col := Color(Data.SITES[i].color)
	var v := shop_card(grid, 318.0, St.CARD if claimed else St.PAPER)
	photo(v, 46, func(c:Control):
		backdrop(c, col)
		# the property's banner
		var pole := Vector2(26, 6)
		c.draw_line(pole, pole + Vector2(0, 36), St.INK, 3.0)
		var flag := PackedVector2Array([pole, pole + Vector2(30, 6), pole + Vector2(0, 14)])
		c.draw_colored_polygon(flag, col if claimed else Color("b8b0c4"))
		flag.append(flag[0])
		c.draw_polyline(flag, St.INK, 2.0, true)
		St.text(c, Vector2(66, 31), Data.SITES[i].name, 20, St.INK, "title", 600)
		if claimed: ribbon(c, Vector2(c.size.x - 112, 11), "DEL BARRIO ✓", St.MINT)
		else: ribbon(c, Vector2(c.size.x - 92, 11), "LIBRE", St.CARD))
	var d := label(v, Data.SITES[i].bonus, 13, St.INK_SOFT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(292, 36)
	if not claimed: label(v, "Conquístala en su estandarte (%s)" % k("claim"), 13, Color("a3302a"))

func house_card(s:Dictionary, p:Dictionary, pr:Callable):
	var lvl:int = s.clvl
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", box(St.CARD, 18, 14, St.INK, 2))
	shop_list.add_child(card)
	var h := hbox(card, 16)
	photo(h, 150, func(c:Control):
		backdrop(c, St.SKY)
		if canvas.house_tex: c.draw_texture_rect(canvas.house_tex, Rect2(Vector2(c.size.x * 0.5 - 80, -6), Vector2(160, 160)), false)
		stars(c, Vector2(c.size.x - 16, 18), lvl)).custom_minimum_size.x = 200
	var v := vbox(h, 6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title(v, "Casa de la verbena · refuerzo %d de 3" % lvl, St.INK, 22)
	var d := label(v, "Tapiar ventanas y apuntalar: +50 de resistencia máxima y reparación inmediata. Es una mejora de todo el equipo: pagas tus fichas y materiales comunes." if lvl < 3 else "La casa está reforzada al máximo.", 14, St.INK_SOFT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 560
	var bar := photo(v, 18, func(c:Control):
		St.pill(c, Rect2(Vector2(0, 2), Vector2(c.size.x, 14)), St.MINT, float(s.core) / maxf(1.0, s.cmax))
		St.text(c, Vector2(8, 14), "Resistencia %d / %d" % [int(s.core), int(s.cmax)], 12, St.INK, "body", 900))
	bar.custom_minimum_size.x = 560
	if lvl < 3:
		var m:int = Data.CORE_UPGRADE.mat[lvl]
		var cc:int = Data.CORE_UPGRADE.coins[lvl]
		var row := hbox(v, 8)
		var b := shop_button(row, "%d mat. + %d fichas" % [m, cc], s.mat >= m and p.coins >= cc, func(): action.emit("core_up", []), St.WOOD, "plank")
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.custom_minimum_size.x = 260

func shop_signature(s:Dictionary, p:Dictionary) -> String:
	var claimed := []
	for si in s.si: claimed.append(si[0])
	return var_to_str([shop_tab, p.coins, s.mat, p.guns, p.gun, p.med, p.tr, p.res, s.clvl, claimed, s.pl.size(), s.get("cm", []), s.get("cp", []), int(s.core / 10.0) if shop_tab == 2 else 0])

func refresh_shop(force:bool = false):
	## Rebuilt only when something it shows changes, so a click never lands on a
	## button that was replaced between pressing and releasing the mouse.
	var s := last_state
	if s.is_empty() or not s.pl.has(my_id): return
	var p:Dictionary = s.pl[my_id]
	var sig := shop_signature(s, p)
	if sig == shop_sig and not force: return
	shop_sig = sig
	for c in shop_list.get_children():
		shop_list.remove_child(c)
		c.queue_free()
	var cm:Array = s.get("cm", [])
	var cp:Array = s.get("cp", [])
	var pr := func(base:int) -> int: return Data.shop_price(base, cm, cp)
	wallet = {"coins":p.coins, "mat":s.mat, "sale":Data.at_home(cm, cp, 5) > 0}
	shop_wallet.queue_redraw()
	match shop_tab:
		0:
			var grid := shop_grid()
			for g in Data.WEAPONS.size(): weapon_card(grid, g, p, s, pr)
		1:
			var grid := shop_grid()
			var med:int = pr.call(Data.MEDKIT.price)
			var tr:int = pr.call(Data.GRENADE.price)
			item_card(grid, "medkit", St.MINT, "Botiquín", "%s para curarte 55 de salud. Si caes, te levanta." % k("medkit"), p.med, 3, "Comprar · %d" % med, p.coins >= med and p.med < 3, func(): action.emit("buy_medkit", []))
			item_card(grid, "traca", St.CORAL, "Traca", "%s para lanzarla: explota en área. También se fabrican en el banco de taller." % k("grenade"), p.tr, 6, "Comprar · %d" % tr, p.coins >= tr and p.tr < 6, func(): action.emit("buy_traca", []))
			item_card(grid, "gift", St.SKY, "Lote para el equipo", "Munición, un botiquín, una traca y 40 de salud en el porche para un compañero." if s.pl.size() > 1 else "Solo con compañeros: se deja en el porche para ellos.", 0, 0, "Preparar · 4 mat.", s.mat >= 4 and s.pl.size() > 1, func(): action.emit("bundle", []), "plank")
		2:
			house_card(s, p, pr)
			title(shop_list, "Propiedades del barrio", St.INK, 20)
			var grid := shop_grid()
			for i in Data.SITES.size(): site_card(grid, i, s.si[i][0])
		3:
			var grid := shop_grid()
			var any := false
			for g in Data.WEAPONS.size():
				if g == 0 or not p.guns.has(g): continue
				any = true
				weapon_card(grid, g, p, s, pr, true)
			if p.med > 0: item_card(grid, "medkit", St.MINT, "Botiquín", "Véndelo si andas corto de fichas.", p.med, 3, "Vender · +%d" % (Data.MEDKIT.price / 2), true, func(): action.emit("sell_item", ["medkit"]), "coin", St.CORAL)
			if p.tr > 0: item_card(grid, "traca", St.CORAL, "Traca", "Véndela si andas corto de fichas.", p.tr, 6, "Vender · +%d" % (Data.GRENADE.price / 2), true, func(): action.emit("sell_item", ["traca"]), "coin", St.CORAL)
			if not any and p.med == 0 and p.tr == 0:
				var l := label(shop_list, "No tienes nada que vender todavía. El lanzacorchos se queda contigo.", 16, St.INK_SOFT)
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			elif any:
				label(shop_list, "Al vender un arma te devuelven la mitad de lo invertido en ella y en sus mejoras.", 14, St.INK_SOFT)

func sell_value(p:Dictionary, g:int) -> int:
	## Mirrors Match.sell_value so the button shows the exact refund.
	if not p.guns.has(g) or g == 0: return 0
	var w:Dictionary = Data.WEAPONS[g]
	var spent:int = w.price
	for i in int(p.guns[g]) - 1: spent += int(w.up[i])
	return spent / 2

const BIG_MAP := Vector2(1000, 640)
var close_button:Button
var map_tween:Tween

func build_map():
	## The big map is the minimap grown large: a paper frame with the same 3D
	## model of the neighbourhood, opening out of the minimap's corner in a blink.
	hud.add_child(map_panel)
	map_panel.add_theme_stylebox_override("panel", paper_box(St.CARD, 26, 10))
	anchor(map_panel, 0.5, 0.5, Vector2(0, 0))
	bigmap = Control.new()
	bigmap.custom_minimum_size = BIG_MAP
	bigmap.clip_contents = true
	bigmap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bigmap.draw.connect(func(): draw_map(bigmap, true))
	map_panel.add_child(bigmap)
	map3d.set_sizes(map3d.mini_size, BIG_MAP)
	var deco := Control.new()
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deco.draw.connect(func():
		St.bunting(deco, Vector2(30, -4), Vector2(deco.size.x - 30, -4), 18, 10, 18, 1)
		var tw := St.text_width("El barrio", 22, "title", 650) + 44
		deco.draw_style_box(St.card(St.SUN, 12, St.INK, 3, 3), Rect2(Vector2(24, deco.size.y - 26), Vector2(tw, 38)))
		St.text(deco, Vector2(24, deco.size.y + 1), "El barrio", 22, St.INK, "title", 650, HORIZONTAL_ALIGNMENT_CENTER, tw))
	map_panel.add_child(deco)
	close_button = Button.new()
	close_button.text = "✕"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(48, 48)
	close_button.tooltip_text = "Cerrar el plano"
	for st in ["normal", "hover", "pressed"]:
		close_button.add_theme_stylebox_override(st, St.card(St.CORAL if st != "hover" else St.CORAL.lightened(0.2), 24, St.INK, 3, 4 if st != "pressed" else 1))
	close_button.add_theme_font_override("font", St.font("title", 700))
	close_button.add_theme_font_size_override("font_size", 26)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]: close_button.add_theme_color_override(c, Color.WHITE)
	close_button.pressed.connect(func():
		action.emit("ui_click", [])
		close_map.emit())
	deco.add_child(close_button)
	deco.resized.connect(func(): close_button.position = Vector2(deco.size.x - 30, -18))
	map_panel.visible = false

func map_poses() -> Array:
	## [resting position, position tucked against the minimap] of the big map.
	var full := BIG_MAP + Vector2(20, 14)
	map_panel.pivot_offset = Vector2(full.x, 0)
	var from := minimap_panel.get_global_rect()
	var rest := get_viewport().get_visible_rect().size * 0.5 / maxf(0.1, get_tree().root.content_scale_factor) - full * 0.5
	return [rest, rest + (from.end - Vector2(0, from.size.y) - (rest + Vector2(full.x, 0))) * 0.6]

func show_map(open:bool):
	## The big map grows out of the minimap in the top-right corner and shrinks back into it.
	if open == (map_panel.visible and not map_closing): return
	if map_tween: map_tween.kill()
	var poses := map_poses()
	if open:
		map_closing = false
		if not map_panel.visible:
			map_panel.scale = Vector2(0.2, 0.2)
			map_panel.modulate.a = 0.0
			map_panel.position = poses[1]
		map_panel.visible = true
		map_tween = create_tween().set_parallel(true)
		map_tween.tween_property(map_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		map_tween.tween_property(map_panel, "position", poses[0], 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		map_tween.tween_property(map_panel, "modulate:a", 1.0, 0.12)
		return
	if not map_panel.visible: return
	map_closing = true
	map_tween = create_tween().set_parallel(true)
	map_tween.tween_property(map_panel, "scale", Vector2(0.2, 0.2), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	map_tween.tween_property(map_panel, "position", poses[1], 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	map_tween.tween_property(map_panel, "modulate:a", 0.0, 0.1).set_delay(0.08)
	map_tween.chain().tween_callback(func():
		map_closing = false
		map_panel.visible = false)

func hide_map_now():
	if map_tween: map_tween.kill()
	map_closing = false
	map_panel.visible = false

func build_pause():
	root.add_child(pause)
	pause.add_theme_stylebox_override("panel", paper_box(St.PAPER, 26, 26))
	anchor(pause, 0.5, 0.5, Vector2(0, 0))
	pause.custom_minimum_size = Vector2(400, 0)
	var col := vbox(pause, 12)
	var t := title(col, "Pausa", St.INK, 38)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button(col, "Reanudar", func(): resume.emit())
	button(col, "Ajustes", func(): toggle_panel(settings_panel))
	button(col, "Cómo se juega", func(): toggle_panel(help_panel))
	button(col, "Abandonar partida", func(): leave.emit())
	pause.visible = false

func build_over():
	root.add_child(over)
	over.add_theme_stylebox_override("panel", paper_box(St.PAPER, 28, 28))
	anchor(over, 0.5, 0.5, Vector2(0, 0))
	over.custom_minimum_size = Vector2(600, 0)
	var col := vbox(over, 12)
	col.add_child(over_title)
	over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_title.add_theme_font_size_override("font_size", 40)
	over_title.add_theme_font_override("font", St.font("title", 650))
	col.add_child(over_text)
	over_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	over_text.custom_minimum_size.x = 540
	rematch_button = button(col, "Revancha con el mismo grupo", func(): rematch.emit())
	button(col, "Volver al menú", func(): leave.emit())
	over.visible = false

# ================================================================== HUD updates
func show_menu(v:bool):
	menu.visible = v
	hud.visible = not v
	if v:
		sync_menu_modal()
		over.visible = false
		pause.visible = false
		shop.visible = false
		hide_map_now()

func say(text:String, c:Color = St.SUN):
	canvas.toast(text, c)

func big(title_text:String, sub:String, c:Color = St.SUN, time:float = 3.5):
	canvas.announce(title_text, sub, c, time)

func show_report(lines:Array):
	canvas.report(lines)

func toggle_shop(open:bool):
	shop.visible = open
	if shop_foot: shop_foot.text = "%s o Esc para cerrar" % k("shop")
	if open: refresh_shop(true)

func fmt_time(t:float) -> String:
	var s := ceili(maxf(0.0, t))
	return "%d:%02d" % [s / 60, s % 60]

func render(s:Dictionary, id:int, local:Dictionary, dt:float):
	last_state = s
	my_id = id
	if not s.pl.has(id): return
	var p:Dictionary = s.pl[id]
	local["notes"] = notes_for(s, p)
	if prefs != null:
		for a in prefs.ACTIONS: canvas.keys[a[0]] = prefs.key_name(a[0])
		for chip in build_chips: chip[0].text = chip[2] % k(chip[1])
	canvas.indicators = mm_data.get("indicators", [])
	canvas.feed(s, id, local, dt)
	# build bar
	build_bar.visible = local.get("build", -1) >= 0
	if build_bar.visible:
		refresh_build_bar(s, local)
		build_hint.text = local.get("build_hint", "")
		build_hint.visible = build_hint.text != ""
	if board.visible and Engine.get_process_frames() % 15 == 0: refresh_board(false)
	if shop.visible: refresh_shop()
	if map_panel.visible:
		bigmap.queue_redraw()
	map3d.update(s, mm_data.get("me", Vector2.ZERO), mm_data.get("yaw", 0.0), minimap_panel.visible, map_panel.visible)
	minimap.queue_redraw()
	minimap_panel.visible = s.ph != P.OVER
	over_wait = over_wait + dt if s.ph == P.OVER else 0.0
	var settle := 5.0 if s.get("vic", false) else (5.5 if s.get("core", 1.0) <= 0 else 1.5)
	if s.ph == P.OVER and not over.visible and over_wait > settle:
		over.visible = true
		var won:bool = s.get("vic", false)
		over_title.text = "¡La verbena está encendida!" if won else "Se acabó la verbena"
		over_title.add_theme_color_override("font_color", St.SUN.darkened(0.25) if won else St.CORAL)
		rematch_button.visible = can_rematch
		rematch_button.text = "Revancha con el mismo grupo" if can_rematch else "Esperando al anfitrión…"
		var lines := []
		lines.append(str(s.rep[0]) if s.rep.size() > 0 else "")
		lines.append("Aguantasteis %d noches · %d brotados derrotados · %d vecinos rescatados" % [s.stats.nights, s.stats.kills, s.stats.rescued])
		var installed := 0
		for x in s.get("pc", []): if x[0] == 4: installed += 1
		if not won: lines.append("Piezas de la verbena instaladas: %d de 4" % installed)
		if str(s.get("best", "")) != "": lines.append("⭐ Mejor momento: %s" % s.best)
		lines.append("")
		for q in s.pl.values(): lines.append(player_summary(q))
		over_text.text = "\n".join(lines)

static func player_summary(q:Dictionary) -> String:
	## One line per neighbour on the end screen: what each one did for the team.
	var tl:Dictionary = q.get("tl", {})
	var parts := ["%d derribos" % q.kills]
	var shots:int = tl.get("shots", 0)
	if shots > 0: parts.append("precisión %d %%" % roundi(100.0 * tl.get("hits", 0) / shots))
	var counts := [["built", "defensa construida", "defensas construidas"], ["freed", "vecino liberado", "vecinos liberados"],
		["revived", "compañero levantado", "compañeros levantados"]]
	for c in counts:
		var n:int = tl.get(c[0], 0)
		if n > 0: parts.append("%d %s" % [n, c[1] if n == 1 else c[2]])
	var lots:int = q.get("helped", 0)
	if lots > 0: parts.append("%d %s" % [lots, "lote recogido por otros" if lots == 1 else "lotes recogidos por otros"])
	return "%s (%s, nivel %d): %s" % [q.name, Data.ROLES[q.role].name, q.lvl, " · ".join(parts)]

func notes_for(s:Dictionary, p:Dictionary) -> Array:
	## The paper note: the first-day checklist and the jobs you have taken.
	var lines:Array = first_day_steps(s, p)
	var jobs := []
	for j in s.get("jobs", []):
		if j[5] != 1: continue
		var d := roundi(p.p.distance_to(Vector2(j[3], j[4])))
		var where:String = j[11]
		match j[1]:
			"relevo": jobs.append("▢ Relevo en %s%s" % [where, "" if j[12] else " (sin localizar)"])
			"defensa": jobs.append("▢ Aguanta en %s · %d/%d s" % [where, int(j[8]), int(Data.JOB_DEFENSE_TIME)])
			"transporte": jobs.append("▢ %s · %d m" % ["Lleva la caja al porche" if j[9] == my_id else "Trae la caja de " + where, d])
			_: jobs.append("▢ Busca en %s · %d m" % [where, d])
	if jobs.is_empty(): return lines
	if lines.is_empty(): return ["Encargos"] + jobs
	return lines + jobs

func jobs_text(s:Dictionary, p:Dictionary) -> String:
	var lines := []
	for j in s.get("jobs", []):
		if j[5] != 1: continue
		var d := roundi(p.p.distance_to(Vector2(j[3], j[4])))
		var extra := ""
		if j[1] == "defensa": extra = " · %d/%d s" % [int(j[8]), int(Data.JOB_DEFENSE_TIME)]
		if j[1] == "transporte" and j[9] >= 0: extra = " · de camino al porche"
		if j[1] == "relevo":
			if not j[12]:
				lines.append("▢ Relevo eléctrico en algún lugar de %s · sin localizar (la exploradora lo encuentra con %s)" % [j[11], k("ability")])
				continue
			extra = " · llévalo al cuadro de la casa" if j[9] >= 0 else " · localizado"
		lines.append("▢ %s en %s · %d m%s" % [Data.JOBS[j[1]].name, j[11], d, extra])
	return "\n".join(lines)

func toggle_board():
	board.visible = not board.visible
	if board.visible: refresh_board()

func refresh_board(force:bool = true):
	var s := last_state
	if s.is_empty() or not s.pl.has(my_id): return
	var p:Dictionary = s.pl[my_id]
	var jobs_sig := []
	for j in s.get("jobs", []): jobs_sig.append([j[0], j[5], j[12], roundi(p.p.distance_to(Vector2(j[3], j[4])) / 10.0)])
	var sig := var_to_str([jobs_sig, s.get("cm", []), s.get("cp", []), s.si])
	if sig == board_sig and not force: return
	board_sig = sig
	for c in board_list.get_children():
		board_list.remove_child(c)
		c.queue_free()
	for j in s.get("jobs", []):
		var card := panel(board_list, St.CARD, 14, 12)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var r := hbox(card, 12)
		var info := vbox(r, 2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := "%s %s · %s" % ["Encargo corto:" if j[2] == "corto" else "Encargo ambicioso:", Data.JOBS[j[1]].name.to_lower(), j[11]]
		label(info, title, 19, St.INK if j[2] == "corto" else St.CORAL.darkened(0.3))
		var d := roundi(p.p.distance_to(Vector2(j[3], j[4])))
		if not j[12]: d = roundi(p.p.distance_to(Vector2(j[3], j[4])) / 10.0) * 10
		var how:String = kd(Data.JOBS[j[1]].desc) + (" durante %d s" % int(Data.JOB_DEFENSE_TIME) if j[1] == "defensa" else "")
		var l := label(info, "%s. A %d m · riesgo %s · recompensa +%d materiales y +%d fichas para todos" % [how, d, j[10], j[6], j[7]], 14, St.INK_SOFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 420
		var id:int = j[0]
		match int(j[5]):
			0: button(r, "Aceptar", func(): action.emit("job_accept", [id]), 40).custom_minimum_size.x = 120
			1: button(r, "Abandonar", func(): action.emit("job_abandon", [id]), 40).custom_minimum_size.x = 120
			2: label(r, "✔ Cumplido", 16, St.MINT.darkened(0.3))
			3: label(r, "✘ Fallido", 16, St.CORAL.darkened(0.2))
	var cm:Array = s.get("cm", [])
	if cm.is_empty(): return
	title(board_list, "Comunidad: ¿dónde trabaja cada vecino?", Color("8b5e3c"), 20)
	var cp:Array = s.get("cp", [])
	for m in cm.size():
		var row := hbox(board_list, 10)
		var kind:int = cm[m]
		var where:int = cp[m] if m < cp.size() else -1
		var l2 := label(row, "%s · en casa: %s" % [Data.SURVIVORS[kind].name, Data.SURVIVORS[kind].desc.to_lower()], 14, St.INK_SOFT)
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l2.custom_minimum_size.x = 380
		l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var opt := OptionButton.new()
		opt.add_item("En casa", -1)
		for i in Data.SITES.size():
			if s.si[i][0]: opt.add_item("En %s (+50 %%)" % Data.SITES[i].name, i)
		for idx in opt.item_count:
			if opt.get_item_id(idx) == where: opt.select(idx)
		var member := m
		opt.item_selected.connect(func(idx): action.emit("assign", [member, opt.get_item_id(idx)]))
		opt.focus_mode = Control.FOCUS_NONE
		row.add_child(opt)

func goal_text(s:Dictionary) -> String:
	var pcs:Array = s.get("pc", [])
	if pcs.is_empty(): return ""
	if s.get("vic", false): return "✦ ¡La verbena está encendida!"
	if s.get("fin", -1.0) > 0: return "✦ ¡La gran verbena! Aguantad %d s" % ceili(s.fin)
	var done := 0
	var missing := []
	for i in pcs.size():
		if pcs[i][0] == 4: done += 1
		else: missing.append(Data.SITES[Data.PIECES[i].site].name)
	if done == pcs.size(): return "✦ Verbena lista: encendedla en el escenario (%s)" % k("use")
	return "✦ Verbena %d/%d · piezas en %s" % [done, pcs.size(), ", ".join(missing)]

func first_day_steps(s:Dictionary, p:Dictionary) -> Array:
	## Checklist for the first afternoon so new players always know a next step.
	if s.w != 1 or s.ph != P.PREP: return []
	var looted := false
	for v in s.lo: if not v: looted = true
	var front:int = s.fr[0] if s.fr.size() > 0 else 2
	var built := false
	var st:PackedInt32Array = s.st
	for i in range(0, st.size(), 8):
		var c := Vector2(st[i] % 74 - 37 + 0.5, st[i] / 74 - 33 + 0.5)
		var d := c - Map.BASE_CENTER
		var sec := (1 if d.x > 0 else 3) if absf(d.x) > absf(d.y) else (2 if d.y > 0 else 0)
		if sec == front: built = true
	var risky:bool = s.cm.size() > 0 or s.sv.any(func(v): return v[4] == 1)
	for si in s.si: if si[0]: risky = true
	var lines := ["Primer día"]
	lines.append(("✔ " if looted else "▢ ") + "Rebusca donde brilla ✦")
	lines.append(("✔ " if built else "▢ ") + "Construye al %s (%s)" % [Map.FRONT_NAMES[front], k("build")])
	lines.append(("✔ " if risky else "▢ ") + "Rescata o conquista (%s)" % k("claim"))
	lines.append(("✔ " if p.ready else "▢ ") + "Toca la campana (%s)" % k("ready"))
	return lines

func alert_text(s:Dictionary) -> String:
	## Most urgent warning first: the house, then open breaches, then defences under attack.
	var lines := []
	var br:Array = s.get("br", [])
	for i in range(0, br.size(), 3):
		if br[i + 2] > 0: lines.append("⚠ ¡Golpean la casa por el %s!" % Map.FRONT_NAMES[i / 3])
	for i in range(0, br.size(), 3):
		if br[i + 1] > 0: lines.append("⚠ Brecha al %s: reconstruid una defensa" % Map.FRONT_NAMES[i / 3])
	for i in range(0, br.size(), 3):
		if br[i] > 0 and br[i + 1] == 0: lines.append("Defensa del %s bajo ataque" % Map.FRONT_NAMES[i / 3])
	var sh:Array = s.get("sh", [])
	for i in sh.size():
		if sh[i] > 0: lines.append("Atacan el estandarte de %s" % Data.SITES[i].name)
	return "\n".join(lines.slice(0, 3))

func weakest_access(s:Dictionary) -> String:
	## Sum of standing defence health per side of the house.
	var hp := [0, 0, 0, 0]
	var count := [0, 0, 0, 0]
	var st:PackedInt32Array = s.st
	for i in range(0, st.size(), 8):
		if not Data.STRUCTURES[st[i + 1]].block and st[i + 1] != Data.S_WIRE: continue
		var c := Vector2(st[i] % 74 - 37 + 0.5, st[i] / 74 - 33 + 0.5)
		if c.distance_to(Map.BASE_CENTER) > Map.BASE_BUILD_RADIUS + 1: continue
		var d := c - Map.BASE_CENTER
		var sec := (1 if d.x > 0 else 3) if absf(d.x) > absf(d.y) else (2 if d.y > 0 else 0)
		hp[sec] += st[i + 3]
		count[sec] += 1
	var weakest := 0
	for i in 4: if hp[i] < hp[weakest]: weakest = i
	return "Acceso más débil: %s (%d defensas, %d de resistencia)" % [Map.FRONT_NAMES[weakest], count[weakest], hp[weakest]]

func bigmap_world(pos:Vector2):
	## World point under a screen position on the big map, or null outside it.
	if not map_panel.visible or map_closing or map_panel.scale.x < 0.98: return null
	var r := bigmap.get_global_rect()
	if not r.has_point(pos): return null
	return map3d.ground_at(true, pos - r.position)

func map_text(s:Dictionary) -> String:
	var lines := []
	for i in Data.SITES.size():
		var si:Array = s.si[i]
		lines.append("%s %s\n   %s" % ["★" if si[0] else "·", Data.SITES[i].name + (" (%d%%)" % int(100.0 * si[1] / si[2]) if si[0] else ""), Data.SITES[i].bonus])
	lines.append("")
	lines.append(goal_text(s))
	lines.append("Cada pieza aparece al conquistar su propiedad: llevadla al escenario de la plaza.")
	lines.append(weakest_access(s))
	lines.append("Conquistar cuesta %d materiales (%s junto al estandarte, de día y sin brotados cerca)." % [s.cc, k("claim")])
	lines.append("")
	lines.append("Norte arriba · ◇ estandarte · • brotado · ✚ compañero caído")
	lines.append("Clic en el plano para señalar · %s pedir apoyo · %s para cerrar" % [k("ping"), k("map")])
	if s.cm.size() > 0:
		var names := []
		for k in s.cm: names.append(Data.SURVIVORS[k].name)
		lines.append("Comunidad: " + ", ".join(names))
	return "\n".join(lines)

# ================================================================== drawing
func world_to_map(_c:Control, p:Vector2, big:bool, h:float = 0.6) -> Vector2:
	## Projects a world point through the 3D map camera.
	return map3d.project(big, Vector3(p.x, h, p.y))

func proj_ring(c:Control, big:bool, center:Vector2, radius:float, col:Color, width:float, a0:float = 0.0, a1:float = TAU):
	var pts := PackedVector2Array()
	var steps := maxi(8, int(absf(a1 - a0) / TAU * 48.0))
	for i in steps + 1:
		var a := a0 + (a1 - a0) * i / steps
		pts.append(world_to_map(c, center + Vector2(cos(a), sin(a)) * radius, big, 0.15))
	c.draw_polyline(pts, col, width, true)

func map_dot(c:Control, pos:Vector2, r:float, col:Color):
	c.draw_circle(pos + Vector2(0, 1.5), r + 1.5, Color(St.INK, 0.35))
	c.draw_circle(pos, r + 1.5, St.INK)
	c.draw_circle(pos, r, col)

func draw_map(c:Control, big:bool):
	var s := last_state
	if s.is_empty(): return
	c.draw_texture_rect(map3d.texture(big), Rect2(Vector2.ZERO, c.size), false)
	var k := map3d.scale_at(big, Vector2.ZERO if big else mm_data.get("me", Vector2.ZERO))
	var kk := clampf(k / 9.0, 0.7, 1.6)
	for i in Map.SITES.size():
		var si:Array = s.si[i]
		var col := Color(Data.SITES[i].color) if si[0] else Color("8a8f9c")
		var b := world_to_map(c, Map.SITES[i].beacon, big, 1.0)
		if si[0]: proj_ring(c, big, Map.SITES[i].beacon, Map.SITE_BUILD_RADIUS, Color(1, 1, 1, 0.7), 2.0)
		map_dot(c, b, (7.0 if big else 4.5) * kk, col.lightened(0.3))
		if big: St.text(c, b + Vector2(10, -8), Data.SITES[i].name, 14, Color.WHITE, "title", 600, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, St.INK)
	proj_ring(c, big, Map.BASE_CENTER, Map.BASE_BUILD_RADIUS, Color(1, 1, 1, 0.55), 2.0)
	if big:
		for i in Map.LOOT.size():
			if s.lo[i]: c.draw_circle(world_to_map(c, Map.LOOT[i].p, big, 0.4), 3.0, Color("fff3b0"))
	for f in s.fr:
		for pt in Map.FRONTS[f]:
			var m := world_to_map(c, pt.clamp(Vector2(-36, -32), Vector2(36, 32)), big)
			c.draw_circle(m, (7.0 if big else 4.5) * kk, Color(1, 0.3, 0.3, 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)))
	var en:PackedFloat32Array = s.en
	for i in range(0, en.size(), 8):
		var kind := int(en[i + 1])
		var ep := world_to_map(c, Vector2(en[i + 2], en[i + 3]), big, 0.8 if kind != 7 else 2.0)
		var ecol := Color("ff4d6d") if int(en[i + 6]) & 4 == 0 else Color("b07a8a")
		if kind == 8: ecol = Color("b9a6ff")
		if kind == Data.SOWER: ecol = Color("c8f08a")
		if kind == Data.ARMORED: ecol = Color("b9c2cc")
		var er := 6.0 if kind == 7 else (4.0 if kind in [8, Data.SOWER, Data.ARMORED] else (1.8 if kind == Data.SEEDLING else 2.6))
		c.draw_circle(ep, er * kk * (1.3 if big else 1.0), St.INK)
		c.draw_circle(ep, (er - 1.0) * kk * (1.3 if big else 1.0), ecol)
	# sprouts: little green buds that turn orange before hatching
	for sp in s.get("sp", []):
		var sm := world_to_map(c, Vector2(sp[1], sp[2]), big, 0.5)
		c.draw_circle(sm, 3.6 * kk * (1.3 if big else 1.0), St.INK)
		c.draw_circle(sm, 2.6 * kk * (1.3 if big else 1.0), Color("9fe07a").lerp(Color("ff9a6a"), clampf(sp[3], 0.0, 1.0)))
	for sv in s.sv: St.text(c, world_to_map(c, Vector2(sv[1], sv[2]), big, 2.0) + Vector2(-5, 7), "!", 20, St.SUN, "title", 700, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, St.INK)
	for d in s.dr: map_dot(c, world_to_map(c, Vector2(d[1], d[2]), big, 0.8), 5.0 * kk, Color("4cc9f0"))
	var stage_pos := world_to_map(c, Map.STAGE, big, 0.6)
	c.draw_style_box(St.card(Color("e8665a"), 4, St.INK, 2, 0), Rect2(stage_pos - Vector2(9, 5), Vector2(18, 10)))
	for j in s.get("jobs", []):
		if j[5] != 1 or not j[12]: continue
		var jm := world_to_map(c, Vector2(j[3], j[4]), big, 1.2)
		c.draw_style_box(St.card(St.MINT, 3, St.INK, 2, 0), Rect2(jm - Vector2(6, 6), Vector2(12, 12)))
		if big: St.text(c, jm + Vector2(10, 5), "Encargo", 13, Color.WHITE, "title", 600, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, St.INK)
	var pcs:Array = s.get("pc", [])
	for i in pcs.size():
		if pcs[i][0] == 0 or pcs[i][0] == 4: continue
		var pm := world_to_map(c, Vector2(pcs[i][1], pcs[i][2]), big, 1.0)
		map_dot(c, pm, (7.0 if big else 4.5) * kk, Color(Data.PIECES[i].color))
		if big: St.text(c, pm + Vector2(10, 5), Data.PIECES[i].name, 13, Color.WHITE, "title", 600, HORIZONTAL_ALIGNMENT_LEFT, -1, 5, St.INK)
	var br:Array = s.get("br", [])
	for i in range(0, br.size(), 3):
		if br[i] > 0 or br[i + 1] > 0 or br[i + 2] > 0:
			var mid:float = [-PI * 0.5, 0.0, PI * 0.5, PI][i / 3]
			var bcol:Color = (canvas.danger_col if br[i + 1] > 0 or br[i + 2] > 0 else canvas.warn_col) if colorblind else (CORAL if br[i + 1] > 0 or br[i + 2] > 0 else Color("ffb35c"))
			proj_ring(c, big, Map.BASE_CENTER, Map.BASE_BUILD_RADIUS, bcol, 5.0, mid - 0.6, mid + 0.6)
	for pid in s.pl:
		var q:Dictionary = s.pl[pid]
		if q.ping == null: continue
		var pm := world_to_map(c, q.ping, big, 0.2)
		var sig:Dictionary = Data.SIGNALS[clampi(int(q.get("pk", 0)), 0, Data.SIGNALS.size() - 1)]
		var col := CORAL if q.st != 0 else Color(sig.color)
		var pr := 9.0 + 3.0 * sin(Time.get_ticks_msec() * 0.01)
		c.draw_arc(pm, pr, 0, TAU, 20, St.INK, 5.0, true)
		c.draw_arc(pm, pr, 0, TAU, 20, col, 2.5, true)
		if big: St.icon(c, sig.icon if q.st == 0 else "warning", pm + Vector2(0, -22), 22)
		c.draw_colored_polygon(PackedVector2Array([pm + Vector2(0, -4), pm + Vector2(4, 0), pm + Vector2(0, 4), pm + Vector2(-4, 0)]), col)
	for pid in s.pl:
		var q:Dictionary = s.pl[pid]
		var pos := world_to_map(c, q.p, big, 1.2)
		var col := Color(SLOT_COLORS[q.slot % 4])
		var mine:bool = pid == my_id
		map_dot(c, pos, (6.5 if mine else 5.0) * kk, col if q.st == 0 else CORAL)
		if q.st != 0:
			c.draw_line(pos - Vector2(5, 5), pos + Vector2(5, 5), St.INK, 2.5)
			c.draw_line(pos - Vector2(5, -5), pos + Vector2(5, -5), St.INK, 2.5)
		if mine:
			var tip := world_to_map(c, q.p + q.aim * 3.0, big, 1.2)
			c.draw_line(pos, tip, St.INK, 4.0, true)
			c.draw_line(pos, tip, col, 2.0, true)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(St.INK, 0.0), false, 2.0)
