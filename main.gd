class_name Main
extends Control

const POSTS := ["Pilote", "Vigie", "Ingénieur", "Canonnier", "Fusilier", "Cartographe / Historien"]
const TAB_EXPLORER := 2
const TAB_EQUIPAGE := 3
const TAB_VAISSEAU := 4

const SHIP_NAMES := ["La Guigne", "Black Pearl", "Vengeance", "L'Étoile Filante", "La Sirène", "Jolly Roger", "Faucon Noir", "La Glorieuse", "Mauvaise Fortune", "L'Épervier", "La Comète Noire", "Santa Maria"]

@onready var top_bar: HBoxContainer = %TopBar
@onready var tabs: TabContainer = %Tabs
@onready var pause_button: Button = %PauseButton
@onready var journal_scroll: ScrollContainer = %JournalScroll

var ship: Ship
var characters: Array = []
var char_tokens := {}
var captain: Character = null
var credits := 0
var current_pos := GalaxyData.EXXALIA
var destination := Vector2i(-1, -1)
var distance := 0
var current_system: StarSystem
var systems_cache := {}
var ship_body: Variant = null
var ship_orbite_us := 0.0
var ship_angle := 0.0
var game_seed := 0
var jours_ecoules := 0
var heure_jour := 0
var articles_trouves := {}
var corps_recherche: Variant = null

const SCAN_EXTRA := ["classe", "diametre", "atmosphere", "environnement", "eau", "gravite", "systeme_orbital", "commerce", "securite", "sources d'énergie", "satellites artificiels ou trafic aérien", "dégagements d'énergie typiques de combats spatiaux en orbite"]

static var _re_int := RegEx.create_from_string("[0-9]+")

const EFFACER_ARTICLES_QUAND_RECHERCHE := true

func _securite_planete() -> int:
	if ship_body == null:
		return 0
	var m := _re_int.search(str(ship_body.get("securite", "")))
	if m == null:
		return 0
	return int(m.get_string())

var galaxy_map: GalaxyMap
var commerce_window: Window
var recruit_window: Window
var commerce_loc_button: Button
var recruit_loc_button: Button
var hub_gal: SystemeStellaire3D
var hub_sys: SystemeStellaire3D
var hub_loc: SystemeStellaire3D
var hubs_3d: Array = []
var annuler_button: Button
var sys_button: Button
var side_gal: PanelContainer
var system_map: SystemMap
var crew_panel: CrewPanel
var ship_panel: ShipPanel
var shop_panel: ShopPanel
var recruit_panel: RecruitPanel
var explore_panel: ExplorePanel
var posts_container: VBoxContainer
var calendar_label: Label
var jours_label: Label
var ship_name_label: Label
var pos_label: Label
var credits_label: Label
var captain_label: Label
var info_label: Label
var warn_label: Label
var travel_info_label: Label
var msg_label: Label
var plein_button: Button
var calc_button: Button
var journal: RichTextLabel
var context_menu: PopupMenu
var confirm_dialog: AcceptDialog
var voyage_dialog: AcceptDialog
var pending_voyage: Callable
var sell_dialog: AcceptDialog
var sell_slider: HSlider
var sell_edit: LineEdit
var sell_price_label: Label
var pending_sell := ""
var buy_dialog: AcceptDialog
var buy_slider: HSlider
var buy_edit: LineEdit
var buy_price_label: Label
var pending_buy: Variant = null
var sell_buy_popup: SellBuyPopup
var sellbuy_mode := ""
var pending_virer: Character = null
var panel_style: StyleBoxFlat
var ship_health_label: Label
var ship_health_bar: ProgressBar
var radix_label: Label
var rations_label: Label
var itineraire_label: Label
var pause_menu: PopupMenu

static func post_name_static(i: int) -> String:
	if i < POSTS.size():
		return POSTS[i]
	return "Passager %d" % (i - POSTS.size() + 1)

func _ready() -> void:
	randomize()
	_setup_theme()
	_build_top_bar()
	_build_tabs()
	_build_journal()
	_build_context_menu()
	_build_pause_menu()
	pause_button.pressed.connect(_toggle_pause_menu)
	_start_game()

func _setup_theme() -> void:
	add_theme_color_override("font_color", Color(0.86, 0.89, 0.96))
	add_theme_font_size_override("font_size", 14)
	panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.09, 0.11, 0.18, 0.92)
	panel_style.border_color = Color(0.35, 0.45, 0.65)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(6)
	panel_style.set_content_margin_all(8)
	%JournalPanel.add_theme_stylebox_override("panel", panel_style)
	var hsplit := get_node("HSplit") as SplitContainer
	hsplit.dragger_visibility = SplitContainer.DRAGGER_HIDDEN

func apply_panel_style(p: PanelContainer) -> void:
	if p is PostSlot:
		p.set_normal_style(panel_style)
	else:
		p.add_theme_stylebox_override("panel", panel_style)

func _add_top_label(l: Control, i: int) -> void:
	top_bar.add_child(l)
	top_bar.move_child(l, i)

func _build_top_bar() -> void:
	calendar_label = Label.new()
	calendar_label.add_theme_font_size_override("font_size", 13)
	calendar_label.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	_add_top_label(calendar_label, 0)
	jours_label = Label.new()
	jours_label.add_theme_font_size_override("font_size", 12)
	jours_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	_add_top_label(jours_label, 1)
	ship_name_label = Label.new()
	ship_name_label.add_theme_font_size_override("font_size", 16)
	ship_name_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	ship_name_label.mouse_filter = Control.MOUSE_FILTER_STOP
	ship_name_label.tooltip_text = "Ouvrir l'onglet Vaisseau"
	ship_name_label.gui_input.connect(_on_ship_name_gui_input)
	_add_top_label(ship_name_label, 2)
	pos_label = Label.new()
	pos_label.add_theme_font_size_override("font_size", 12)
	pos_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	_add_top_label(pos_label, 3)
	credits_label = Label.new()
	credits_label.add_theme_font_size_override("font_size", 14)
	credits_label.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
	_add_top_label(credits_label, 4)
	captain_label = Label.new()
	captain_label.add_theme_font_size_override("font_size", 12)
	captain_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_add_top_label(captain_label, 5)

func _on_ship_name_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tabs.current_tab = TAB_VAISSEAU

func _appliquer_visibilite_3d() -> void:
	var modes := ["galactique", "systeme", "corps"]
	for i in range(hubs_3d.size()):
		var h: SystemeStellaire3D = hubs_3d[i]
		if h == null or h.gal_root == null:
			continue
		if i < 3 and i == tabs.current_tab:
			h.appliquer_visibilite(modes[i])
		else:
			h.appliquer_visibilite("")

func _on_tab_changed(t: int) -> void:
	_appliquer_visibilite_3d()
	if t == 1 and system_map.is_current_system and ship_body != null:
		system_map.select_body(ship_body)
	if t == TAB_EXPLORER:
		explore_panel.set_body(ship_body if peut_explorer() else null, _map_seed())

func _build_tabs() -> void:
	tabs.tab_changed.connect(_on_tab_changed)
	tabs.set_tab_title(0, "Carte galactique")
	tabs.set_tab_title(1, "Carte de système")
	tabs.set_tab_title(2, "Carte locale")
	tabs.set_tab_title(3, "Équipage")
	tabs.set_tab_title(4, "Vaisseau")

	var tab_g: Control = tabs.get_child(0)
	galaxy_map = GalaxyMap.new()
	galaxy_map.visible = false
	galaxy_map.cell_clicked.connect(_on_cell_clicked)
	galaxy_map.cell_right_clicked.connect(_on_cell_right_clicked)
	galaxy_map.cell_double_clicked.connect(_on_cell_double_clicked)
	tab_g.add_child(galaxy_map)
	hub_gal = _creer_hub_3d(tab_g, "galactique")
	hub_gal.case_selectionnee.connect(_on_case_selectionnee)
	side_gal = PanelContainer.new()
	side_gal.custom_minimum_size = Vector2(380, 0)
	side_gal.anchor_left = 1.0
	side_gal.anchor_right = 1.0
	side_gal.anchor_top = 0.0
	side_gal.anchor_bottom = 1.0
	side_gal.offset_left = -388.0
	side_gal.offset_top = 8.0
	side_gal.offset_right = -8.0
	side_gal.offset_bottom = -8.0
	tab_g.add_child(side_gal)
	apply_panel_style(side_gal)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	side_gal.add_child(side)
	info_label = Label.new()
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.add_theme_font_size_override("font_size", 12)
	side.add_child(info_label)
	warn_label = Label.new()
	warn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn_label.add_theme_font_size_override("font_size", 12)
	warn_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
	side.add_child(warn_label)
	travel_info_label = Label.new()
	travel_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	travel_info_label.add_theme_font_size_override("font_size", 13)
	travel_info_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	side.add_child(travel_info_label)
	itineraire_label = Label.new()
	itineraire_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	itineraire_label.add_theme_font_size_override("font_size", 12)
	itineraire_label.add_theme_color_override("font_color", Color(0.65, 0.9, 0.75))
	side.add_child(itineraire_label)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	side.add_child(btns)
	plein_button = Button.new()
	plein_button.text = "Faire le plein"
	plein_button.pressed.connect(_on_faire_le_plein)
	btns.add_child(plein_button)
	calc_button = Button.new()
	calc_button.text = "Voyager"
	calc_button.disabled = true
	calc_button.pressed.connect(_on_calc_voyage)
	btns.add_child(calc_button)
	annuler_button = Button.new()
	annuler_button.text = "Annuler l'itinéraire"
	annuler_button.pressed.connect(_on_annuler_itineraire)
	btns.add_child(annuler_button)
	sys_button = Button.new()
	sys_button.text = "Carte du système"
	sys_button.pressed.connect(func() -> void: tabs.current_tab = 1)
	btns.add_child(sys_button)
	msg_label = Label.new()
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_label.add_theme_font_size_override("font_size", 11)
	msg_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	side.add_child(msg_label)

	var tab_s: Control = tabs.get_child(1)
	var hb1 := HBoxContainer.new()
	hb1.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb1.add_theme_constant_override("separation", 10)
	tab_s.add_child(hb1)
	system_map = SystemMap.new()
	system_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb1.add_child(system_map)
	system_map.travel_requested.connect(_on_voyage_inter)
	system_map.scan_requested.connect(_on_scanner)
	system_map.explore_requested.connect(_on_explore_pressed)
	system_map.commerce_requested.connect(_on_commerce_pressed)
	system_map.visible = false
	system_map.canvas.visible = false
	system_map.right_bot.visible = false
	hub_sys = _creer_hub_3d(hb1, "systeme")
	hub_sys.corps_clique.connect(_on_corps_clique_3d)
	var side1 := VBoxContainer.new()
	side1.custom_minimum_size = Vector2(380, 0)
	side1.add_theme_constant_override("separation", 6)
	hb1.add_child(side1)
	system_map.sys_scroll.reparent(side1, false)
	system_map.right_top.reparent(side1, false)

	var tab_c: Control = tabs.get_child(3)
	var hb3 := HBoxContainer.new()
	hb3.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb3.add_theme_constant_override("separation", 10)
	tab_c.add_child(hb3)
	crew_panel = CrewPanel.new()
	crew_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	crew_panel.size_flags_vertical = SIZE_EXPAND_FILL
	hb3.add_child(crew_panel)
	var posts_panel := PanelContainer.new()
	posts_panel.custom_minimum_size = Vector2(320, 0)
	posts_panel.size_flags_vertical = SIZE_EXPAND_FILL
	hb3.add_child(posts_panel)
	apply_panel_style(posts_panel)
	var pb := VBoxContainer.new()
	pb.add_theme_constant_override("separation", 6)
	posts_panel.add_child(pb)
	var pl := Label.new()
	pl.text = "Postes à bord :"
	pl.add_theme_font_size_override("font_size", 12)
	pl.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pb.add_child(pl)
	posts_container = VBoxContainer.new()
	posts_container.add_theme_constant_override("separation", 6)
	pb.add_child(posts_container)

	var tab_v: Control = tabs.get_child(4)
	var hb4 := HBoxContainer.new()
	hb4.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb4.add_theme_constant_override("separation", 10)
	tab_v.add_child(hb4)
	ship_panel = ShipPanel.new()
	ship_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	ship_panel.size_flags_vertical = SIZE_EXPAND_FILL
	hb4.add_child(ship_panel)
	var etat_panel := PanelContainer.new()
	etat_panel.custom_minimum_size = Vector2(320, 0)
	etat_panel.size_flags_vertical = SIZE_EXPAND_FILL
	hb4.add_child(etat_panel)
	apply_panel_style(etat_panel)
	var evb := VBoxContainer.new()
	evb.add_theme_constant_override("separation", 4)
	etat_panel.add_child(evb)
	var et := Label.new()
	et.text = "État du vaisseau"
	et.add_theme_font_size_override("font_size", 15)
	et.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	evb.add_child(et)
	ship_health_label = Label.new()
	ship_health_label.add_theme_font_size_override("font_size", 12)
	evb.add_child(ship_health_label)
	ship_health_bar = ProgressBar.new()
	ship_health_bar.min_value = 0
	ship_health_bar.max_value = 1
	ship_health_bar.value = 1
	ship_health_bar.show_percentage = false
	ship_health_bar.custom_minimum_size = Vector2(0, 10)
	evb.add_child(ship_health_bar)
	radix_label = Label.new()
	radix_label.add_theme_font_size_override("font_size", 12)
	radix_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	evb.add_child(radix_label)
	rations_label = Label.new()
	rations_label.add_theme_font_size_override("font_size", 12)
	rations_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	evb.add_child(rations_label)

	commerce_window = Window.new()
	commerce_window.title = "Commerce"
	commerce_window.transient = true
	commerce_window.size = Vector2i(960, 620)
	add_child(commerce_window)
	shop_panel = ShopPanel.new()
	shop_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	commerce_window.add_child(shop_panel)
	shop_panel.buy_requested.connect(_on_buy)
	shop_panel.search_requested.connect(_on_rechercher)
	shop_panel.sell_requested.connect(_on_sell)
	commerce_window.close_requested.connect(_on_commerce_window_closed)
	commerce_window.hide()

	recruit_window = Window.new()
	recruit_window.title = "Recruter"
	recruit_window.transient = true
	recruit_window.size = Vector2i(640, 560)
	add_child(recruit_window)
	recruit_panel = RecruitPanel.new()
	recruit_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	recruit_window.add_child(recruit_panel)
	recruit_panel.recruit_found.connect(_on_recruit_found)
	recruit_panel.recruit_hired.connect(_on_recruit_hired)
	recruit_window.close_requested.connect(_on_recruit_window_closed)
	recruit_window.hide()

	var tab_e: Control = tabs.get_child(2)
	var hb2 := HBoxContainer.new()
	hb2.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb2.add_theme_constant_override("separation", 10)
	tab_e.add_child(hb2)
	explore_panel = ExplorePanel.new()
	explore_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb2.add_child(explore_panel)
	explore_panel.fouiller_requested.connect(_on_fouiller)
	explore_panel.visible = false
	explore_panel.canvas.visible = false
	hub_loc = _creer_hub_3d(hb2, "corps")
	hub_loc.poi_clique.connect(_on_poi_clique_3d)
	var side2 := VBoxContainer.new()
	side2.custom_minimum_size = Vector2(380, 0)
	side2.add_theme_constant_override("separation", 6)
	hb2.add_child(side2)
	var btns3 := HBoxContainer.new()
	btns3.add_theme_constant_override("separation", 8)
	side2.add_child(btns3)
	commerce_loc_button = Button.new()
	commerce_loc_button.text = "Commerce"
	commerce_loc_button.tooltip_text = "Ouvrir la fenêtre de commerce (si le corps permet de commercer)"
	commerce_loc_button.pressed.connect(_on_commerce_loc)
	btns3.add_child(commerce_loc_button)
	recruit_loc_button = Button.new()
	recruit_loc_button.text = "Recruter"
	recruit_loc_button.tooltip_text = "Ouvrir la fenêtre de recrutement (si le corps permet de recruter)"
	recruit_loc_button.pressed.connect(_on_recruter_loc)
	btns3.add_child(recruit_loc_button)
	explore_panel.title_label.reparent(side2, false)
	explore_panel.msg_label.reparent(side2, false)
	explore_panel.side_panel.reparent(side2, false)

func _build_journal() -> void:
	journal = RichTextLabel.new()
	journal.bbcode_enabled = true
	journal.size_flags_horizontal = SIZE_EXPAND_FILL
	journal.size_flags_vertical = SIZE_EXPAND_FILL
	journal.scroll_active = true
	journal_scroll.add_child(journal)

func _creer_hub_3d(parent: Control, p_mode: String) -> SystemeStellaire3D:
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.size_flags_horizontal = SIZE_EXPAND_FILL
	svc.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(svc)
	var sv := SubViewport.new()
	sv.handle_input_locally = true
	sv.size = Vector2(800, 600)
	svc.add_child(sv)
	svc.resized.connect(func() -> void: sv.size = svc.size)
	Nav3D.mode_integre = true
	Nav3D.mode_fixe = p_mode
	Nav3D.seed_globale = game_seed
	Nav3D.pos = current_pos
	var hub: SystemeStellaire3D = load("res://systeme_stellaire_3d.tscn").instantiate()
	sv.add_child(hub)
	Nav3D.mode_integre = false
	Nav3D.mode_fixe = ""
	hubs_3d.append(hub)
	return hub

func _append_journal(t: String) -> void:
	if journal.text == "":
		journal.text = t
	else:
		journal.text += "\n" + t

func _on_case_selectionnee(cell: Vector2i) -> void:
	if cell.x <= 0 or cell == current_pos:
		destination = Vector2i(-1, -1)
		distance = 0
	else:
		destination = cell
		distance = GalaxyData.distance_pc(current_pos, destination)
	galaxy_map.destination = destination
	galaxy_map.queue_redraw()
	msg_label.text = ""
	_update_info_label()
	_update_buttons()
	_update_system_tab()

func _on_annuler_itineraire() -> void:
	destination = Vector2i(-1, -1)
	distance = 0
	galaxy_map.destination = destination
	galaxy_map.queue_redraw()
	msg_label.text = ""
	_update_info_label()
	_update_buttons()
	_update_system_tab()

func _on_corps_clique_3d(body: Dictionary) -> void:
	system_map.select_body(body)

func _on_poi_clique_3d(info: String) -> void:
	explore_panel.info_label.text = info

func _build_context_menu() -> void:
	context_menu = PopupMenu.new()
	add_child(context_menu)
	context_menu.id_pressed.connect(_on_context_id)
	confirm_dialog = AcceptDialog.new()
	add_child(confirm_dialog)
	confirm_dialog.get_ok_button().text = "Oui"
	if "cancel_button_text" in confirm_dialog:
		confirm_dialog.cancel_button_text = "Non"
	confirm_dialog.confirmed.connect(_on_virer_confirmed)
	voyage_dialog = AcceptDialog.new()
	add_child(voyage_dialog)
	voyage_dialog.get_ok_button().text = "Oui"
	voyage_dialog.add_cancel_button("Non")
	voyage_dialog.confirmed.connect(_on_voyage_dialog_confirmed)
	sell_dialog = AcceptDialog.new()
	add_child(sell_dialog)
	sell_dialog.title = "Vendre"
	sell_dialog.get_ok_button().text = "OK"
	sell_dialog.add_cancel_button("Annuler")
	sell_dialog.unresizable = true
	sell_dialog.min_size = Vector2i(256, 256)
	sell_dialog.size = Vector2i(256, 256)
	var sell_hb := HBoxContainer.new()
	sell_hb.add_theme_constant_override("separation", 8)
	sell_dialog.add_child(sell_hb)
	sell_slider = HSlider.new()
	sell_slider.min_value = 1.0
	sell_slider.max_value = 999999.0
	sell_slider.step = 1.0
	sell_slider.custom_minimum_size = Vector2(160, 0)
	sell_slider.size_flags_horizontal = SIZE_EXPAND_FILL
	sell_hb.add_child(sell_slider)
	sell_edit = LineEdit.new()
	sell_edit.custom_minimum_size = Vector2(80, 0)
	sell_edit.placeholder_text = "quantité"
	sell_hb.add_child(sell_edit)
	sell_price_label = Label.new()
	sell_price_label.add_theme_font_size_override("font_size", 13)
	sell_price_label.add_theme_color_override("font_color", Color(0.55, 0.95, 0.7))
	sell_dialog.add_child(sell_price_label)
	sell_slider.value_changed.connect(_on_sell_slider_changed)
	sell_edit.text_changed.connect(_on_sell_edit_changed)
	sell_dialog.confirmed.connect(_on_sell_dialog_confirmed)
	sell_dialog.canceled.connect(func() -> void: pending_sell = "")
	buy_dialog = AcceptDialog.new()
	add_child(buy_dialog)
	buy_dialog.title = "Acheter"
	buy_dialog.get_ok_button().text = "OK"
	buy_dialog.add_cancel_button("Annuler")
	buy_dialog.unresizable = true
	buy_dialog.min_size = Vector2i(256, 256)
	buy_dialog.size = Vector2i(256, 256)
	var buy_hb := HBoxContainer.new()
	buy_hb.add_theme_constant_override("separation", 8)
	buy_dialog.add_child(buy_hb)
	buy_slider = HSlider.new()
	buy_slider.min_value = 1.0
	buy_slider.max_value = 999999.0
	buy_slider.step = 1.0
	buy_slider.custom_minimum_size = Vector2(160, 0)
	buy_slider.size_flags_horizontal = SIZE_EXPAND_FILL
	buy_hb.add_child(buy_slider)
	buy_edit = LineEdit.new()
	buy_edit.custom_minimum_size = Vector2(80, 0)
	buy_edit.placeholder_text = "quantité"
	buy_hb.add_child(buy_edit)
	buy_price_label = Label.new()
	buy_price_label.add_theme_font_size_override("font_size", 13)
	buy_price_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	buy_dialog.add_child(buy_price_label)
	buy_slider.value_changed.connect(_on_buy_slider_changed)
	buy_edit.text_changed.connect(_on_buy_edit_changed)
	buy_dialog.confirmed.connect(_on_buy_dialog_confirmed)
	buy_dialog.canceled.connect(func() -> void: pending_buy = null)
	sell_buy_popup = SellBuyPopup.new()
	add_child(sell_buy_popup)
	sell_buy_popup.confirmed_quantity.connect(_on_sellbuy_confirmed)

func _ask_voyage_confirm(text: String, action: Callable) -> void:
	pending_voyage = action
	voyage_dialog.dialog_text = text
	voyage_dialog.popup_centered()

func _info_popup(text: String) -> void:
	pending_voyage = Callable()
	voyage_dialog.dialog_text = text
	voyage_dialog.popup_centered()

func _on_voyage_dialog_confirmed() -> void:
	var a := pending_voyage
	pending_voyage = Callable()
	if a.is_valid():
		a.call()

func _build_pause_menu() -> void:
	pause_menu = PopupMenu.new()
	add_child(pause_menu)
	pause_menu.add_item("Quitter le jeu", 0)
	pause_menu.add_item("Relancer le jeu depuis le début", 1)
	pause_menu.add_check_item("Plein écran", 2)
	pause_menu.add_separator()
	pause_menu.add_item("Cheat : +1 000 €", 3)
	pause_menu.add_item("Cheat : +1 000 Radix", 4)
	pause_menu.add_item("Cheat : quick recruit (Pilote+Vigie+Ingénieur+Canonnier)", 5)
	pause_menu.add_item("Cheat : +100 kg de nourriture", 6)
	pause_menu.add_item("Cheat : soin de groupe (tout l'équipage indemne)", 7)
	pause_menu.add_separator()
	pause_menu.add_item("Voir le corps céleste en 3D (scène à part)", 8)
	pause_menu.add_item("Exploration 3D : galactique / système / local (scène à part)", 9)
	pause_menu.id_pressed.connect(_on_pause_id)

func _toggle_pause_menu() -> void:
	if pause_menu.visible:
		pause_menu.hide()
	else:
		pause_menu.set_item_checked(2, DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
		pause_menu.popup_centered()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var k := event as InputEventKey
	if k.keycode == KEY_F1:
		_toggle_pause_menu()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_TAB:
		var n := tabs.get_tab_count()
		for i in range(1, n + 1):
			var j := (tabs.current_tab + i) % n
			if not tabs.is_tab_disabled(j):
				tabs.current_tab = j
				break
		get_viewport().set_input_as_handled()
	elif k.keycode >= KEY_1 and k.keycode <= KEY_9:
		var t: int = k.keycode - KEY_1
		if t < tabs.get_tab_count() and not tabs.is_tab_disabled(t):
			tabs.current_tab = t
		get_viewport().set_input_as_handled()

func _on_pause_id(id: int) -> void:
	match id:
		0:
			get_tree().quit()
		1:
			if get_tree().current_scene != null:
				get_tree().reload_current_scene()
			else:
				get_tree().change_scene_to_file("res://main.tscn")
		2:
			if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		3:
			credits += 1000
			msg_label.text = "Cheat : +1 000 € (crédits : %s €)." % MAUtils.fmt_int(credits)
			refresh_all()
		4:
			ship.radix_pc = mini(ship.autonomie_pc, ship.radix_pc + 1000)
			msg_label.text = "Cheat : +1 000 Radix (réserve : %s / %s PC)." % [MAUtils.fmt_int(ship.radix_pc), MAUtils.fmt_int(ship.autonomie_pc)]
			refresh_all()
		5:
			_cheat_quick_recruit()
		6:
			ship.cargaison["Nourriture (1 UC)"] = float(ship.cargaison.get("Nourriture (1 UC)", 0)) + 0.1
			msg_label.text = "Cheat : +100 kg de nourriture (total : %s kg)." % MAUtils.fmt_num(float(ship.cargaison["Nourriture (1 UC)"]) * 1000.0)
			refresh_all()
		7:
			for c in characters:
				c.pv = c.pv_max
			msg_label.text = "Cheat : soin de groupe — tout l'équipage est indemne."
			refresh_all()
		8:
			Nav3D.corps = ship_body if ship_body != null else {}
			Nav3D.graine = _map_seed()
			Nav3D.systeme = current_system
			Nav3D.scene_retour = "res://main.tscn"
			get_tree().change_scene_to_file("res://corps_stellaire_3d.tscn")
		9:
			Nav3D.seed_globale = game_seed
			Nav3D.pos = current_pos
			Nav3D.systeme = null
			Nav3D.corps = {}
			Nav3D.scene_retour = "res://main.tscn"
			get_tree().change_scene_to_file("res://systeme_stellaire_3d.tscn")

func _cheat_quick_recruit() -> void:
	if characters.size() > 0:
		msg_label.text = "Quick recruit : l'équipage n'est pas vide."
		refresh_all()
		return
	var pi := Character.generate("Héros", "Premier rôle", "Pilote")
	pi.post_index = 0
	var vi: Character = null
	for i in range(200):
		var t := Character.generate("Héros", "Premier rôle")
		if t.get_comp("Senseurs") >= 2:
			vi = t
			break
	if vi == null:
		vi = Character.generate("Héros", "Premier rôle", "Pilote")
	vi.post_index = 1
	var ing := Character.generate("Héros", "Premier rôle", "Ingénieur / machiniste")
	ing.post_index = 2
	var ca := Character.generate("Héros", "Premier rôle", "Canonnier")
	ca.post_index = 3
	var total := 0
	for c in [pi, vi, ing, ca]:
		characters.append(c)
		make_token(c)
		total += c.prix_recrutement
	credits = maxi(0, credits - total)
	if captain == null:
		captain = characters[0]
	msg_label.text = "Quick recruit : %s (Pilote), %s (Vigie), %s (Ingénieur), %s (Canonnier) recrutés et postés — payé %s €." % [pi.nom, vi.nom, ing.nom, ca.nom, MAUtils.fmt_int(total)]
	refresh_all()

func _appliquer_sante_voyage(res: Dictionary) -> void:
	var T: Dictionary = res["resume"]
	var cons_pj: int = int(T["rations"])
	var dispo_kg := nourriture_kg()
	var dispo_pj := int(round(dispo_kg / 0.3))
	var famine_j := maxi(0, cons_pj - dispo_pj)
	var use_pj := mini(dispo_pj, cons_pj)
	var repas: int = int(ship.cargaison.get("Repas", 0))
	var use_repas := mini(repas, use_pj)
	if use_repas > 0:
		T["repas_utilises"] = use_repas
		var reste_repas := repas - use_repas
		if reste_repas <= 0:
			ship.cargaison.erase("Repas")
		else:
			ship.cargaison["Repas"] = reste_repas
	var reste_pj := use_pj - use_repas
	var nour_kg := float(ship.cargaison.get("Nourriture (1 UC)", 0)) * 1000.0
	var kg_used := minf(nour_kg, reste_pj * 0.3)
	var reste_kg := nour_kg - kg_used
	if reste_kg <= 0.0001:
		ship.cargaison.erase("Nourriture (1 UC)")
	else:
		ship.cargaison["Nourriture (1 UC)"] = reste_kg / 1000.0
	T["famine_jours"] = famine_j
	var sante: Array = []
	if famine_j > 0:
		for c in characters:
			var av: int = c.pv
			c.pv = maxi(0, c.pv - 3 * famine_j)
			if c.pv != av:
				sante.append({"nom": c.nom, "avant": av, "apres": c.pv})
	T["sante_famine"] = sante
	var jours: int = int(res["jours_count"])
	var diff := 3 if characters.size() < nb_posts() else 2
	var soins: Array = []
	for c in characters:
		if c.post_index >= 0 or c.pv >= c.pv_max:
			continue
		var av: int = c.pv
		for j in range(jours):
			if c.pv >= c.pv_max:
				break
			var r := Dice.test(c.dice_test("Athlétisme"), diff)
			if r["ok"]:
				c.pv = mini(c.pv_max, c.pv + 1 + int(r["extra"]))
		if c.pv != av:
			soins.append({"nom": c.nom, "avant": av, "apres": c.pv})
	T["sante_soins"] = soins

func refresh_ship_health() -> void:
	if ship == null:
		return
	var col := Color(0.55, 0.9, 0.55)
	match ship.etat:
		"L":
			col = Color(0.9, 0.9, 0.4)
		"G":
			col = Color(1.0, 0.65, 0.3)
		"D":
			col = Color(1.0, 0.3, 0.3)
	ship_health_label.text = "Coque : %d/%d PV · %s%s" % [ship.structure_pv, ship.coque_pv, Ship.etat_txt(ship.etat), " — DÉTRUIT" if ship.detruit else ""]
	ship_health_label.add_theme_color_override("font_color", col)
	ship_health_bar.max_value = maxf(1.0, float(ship.coque_pv))
	ship_health_bar.value = clampf(float(ship.structure_pv), 0.0, ship_health_bar.max_value)

func nourriture_kg() -> float:
	return float(ship.cargaison.get("Nourriture (1 UC)", 0)) * 1000.0 + int(ship.cargaison.get("Repas", 0)) * 0.3

func rations_necessaires() -> float:
	if destination.x < 0 or ship == null:
		return float(characters.size()) * 0.3
	var jours := float(distance) / float(maxi(1, ship.vitesse_hyper_pc_j))
	var j_r := int(ceil(jours))
	if absf(jours - roundf(jours)) < 0.001:
		j_r = int(round(jours))
	return float(j_r * characters.size()) * 0.3

func rations_dispo() -> float:
	return nourriture_kg()

func _itineraire_txt() -> String:
	if destination.x < 0 or ship == null:
		return "Aucun itinéraire tracé."
	var jours := float(distance) / float(maxi(1, ship.vitesse_hyper_pc_j))
	var j := int(jours)
	var h := int(round((jours - j) * 24.0))
	if h >= 24:
		j += 1
		h -= 24
	var duree := "%d j" % j
	if h > 0:
		duree += " %d h" % h
	if j == 0 and h == 0:
		duree = "moins d'une heure"
	var rations := rations_necessaires()
	var en_soute := rations_dispo()
	return "Itinéraire : %s PC · durée estimée : %s · nourriture nécessaire : %s kg (en soute : %s kg)" % [MAUtils.fmt_int(distance), duree, MAUtils.fmt_num(rations), MAUtils.fmt_num(en_soute)]

func avancer_jours(n: int) -> void:
	jours_ecoules += maxi(0, n)

func avancer_heure(h: int) -> void:
	heure_jour += maxi(0, h)
	while heure_jour >= 25:
		heure_jour -= 25
		jours_ecoules += 1

func _start_game() -> void:
	game_seed = randi()
	ship = Ship.galactic_basic(MAUtils.pick(SHIP_NAMES))
	credits = 8000
	characters = []
	captain = null
	jours_ecoules = 0
	heure_jour = 0
	articles_trouves.clear()
	corps_recherche = null
	current_system = get_system(current_pos)
	ship_body = null
	ship_orbite_us = float(current_system.limite)
	ship_angle = 0.0
	for c in current_system.corps:
		if c["type"] == "planète" and str(c.get("nom", "")) == current_system.nom:
			ship_body = c
			break
	if ship_body == null:
		for c in current_system.corps:
			if c["type"] == "planète":
				ship_body = c
				break
	if ship_body != null:
		ship_orbite_us = float(ship_body["orbite"])
		ship_angle = current_system.angle_corps(ship_body)
	if ship_body != null and current_pos == GalaxyData.EXXALIA:
		var infos_ex := SCAN_EXTRA.duplicate()
		infos_ex.append("astroport")
		ship_body["scan"] = {"ok": true, "astroport": true, "infos": infos_ex}
	refresh_all()
	if ship_body != null:
		system_map.select_body(ship_body)
	tabs.current_tab = TAB_EXPLORER

func get_system(cell: Vector2i) -> StarSystem:
	var key := "%d,%d" % [cell.x, cell.y]
	if systems_cache.has(key):
		return systems_cache[key]
	seed(int(hash("%d|%d|%d" % [game_seed, cell.x, cell.y])))
	var s: StarSystem
	var named: Variant = GalaxyData.named_at(cell.x, cell.y)
	if cell == GalaxyData.EXXALIA:
		s = FixedSystems.exxalia()
	elif named != null and named["type"] == "relais":
		s = StarSystem.generate(GalaxyData.letter_symbol(cell.x), cell.y, {"nom": named["nom"]})
		StarSystem.assurer_station(s, named["nom"])
		s.est_relais = true
	else:
		var opts := {}
		if named != null:
			opts["nom"] = named["nom"]
		s = StarSystem.generate(GalaxyData.letter_symbol(cell.x), cell.y, opts)
	systems_cache[key] = s
	return s

func docked() -> bool:
	if current_system == null or ship_body == null:
		return false
	return ship_body["type"] == "planète" or ship_body["type"] == "station"

func soute_used() -> float:
	var u := 0.0
	for k in ship.cargaison.keys():
		u += ShopTables.place_de(k) * float(ship.cargaison[k])
	return u

func cours_actuel() -> Dictionary:
	if ship_body != null and ship_body.has("cours"):
		return StarSystem.parse_cours(str(ship_body["cours"]))
	if current_system != null:
		return current_system.cours_dict()
	return {"A": 0.0, "B": 0.0, "C": 0.0}

func cours_txt() -> String:
	var c := cours_actuel()
	return "A ×%s · B ×%s · C ×%s" % [MAUtils.fmt_num(c["A"]), MAUtils.fmt_num(c["B"]), MAUtils.fmt_num(c["C"])]

func radix_unit_price() -> float:
	return ship.tonnage * (1.5 if current_system != null and current_system.est_relais else 0.75)

func _buy_q_max(it: Variant) -> float:
	var prix_u := float(ShopTables.prix_achat(it, cours_actuel()))
	if prix_u <= 0.0:
		return 0.0
	var q_credits := float(credits) / prix_u
	var q_soute := (float(ship.soute) - soute_used()) / ShopTables.place_de(str(it["nom"]))
	return minf(q_credits, maxf(0.0, q_soute))

func _buy_q(it: Variant, v: float) -> float:
	var q_max := _buy_q_max(it)
	if ShopTables.est_marchandise(str(it["nom"])):
		var kg_max := q_max * ShopTables.place_de(str(it["nom"])) * 1000.0
		return minf(v, kg_max) / (ShopTables.place_de(str(it["nom"])) * 1000.0)
	return floor(minf(v, q_max))

func _update_buy_price() -> void:
	var it: Variant = pending_buy
	if it == null:
		buy_price_label.text = ""
		return
	var prix_u := float(ShopTables.prix_achat(it, cours_actuel()))
	var v := buy_slider.value
	var cost := int(round(prix_u * _buy_q(it, v)))
	var nom: String = str(it["nom"])
	var prix_txt := "%s €/u" % MAUtils.fmt_num(prix_u)
	if ShopTables.est_marchandise(nom):
		prix_txt = "%s €/kg" % MAUtils.fmt_num(prix_u / (ShopTables.place_de(nom) * 1000.0))
	buy_price_label.text = "prix d'achat: %s ; total : %s €" % [prix_txt, MAUtils.fmt_int(cost)]

func _on_buy(it: Dictionary) -> void:
	if not peut_commercer():
		shop_panel.set_message("Commerce indisponible ici : %s." % raison_commerce())
		return
	var prix_u: int = ShopTables.prix_achat(it, cours_actuel())
	if prix_u < 0:
		shop_panel.set_message("Achat impossible ici : cours ×0 pour la catégorie %s (%s)." % [str(it.get("dispo", "?")), str(it["nom"])])
		return
	if ShopTables.est_marchandise(str(it["nom"])):
		var nom0: String = str(it["nom"])
		var q_max0 := _buy_q_max(it)
		var kg_max0 := q_max0 * ShopTables.place_de(nom0) * 1000.0
		var prix_kg0 := float(prix_u) / (ShopTables.place_de(nom0) * 1000.0)
		pending_buy = it
		sellbuy_mode = "achat"
		sell_buy_popup.open_popup("achat", nom0, "kg", prix_kg0, kg_max0, "Prix : %s €/UC (1 UC = 1 000 kg). Max abordable : %s kg." % [MAUtils.fmt_int(prix_u), MAUtils.fmt_int(kg_max0)])
		return
	pending_buy = it
	var nom: String = str(it["nom"])
	var q_max := _buy_q_max(it)
	var v_max := 1.0
	if ShopTables.est_marchandise(nom):
		var kg_max := q_max * ShopTables.place_de(nom) * 1000.0
		buy_dialog.dialog_text = "Indiquer la quantité à acheter : %s — en kg (1 UC = 1 000 kg). Prix : %s €/UC. Max abordable : %s kg." % [ShopTables.nom_affiche(nom), MAUtils.fmt_int(prix_u), MAUtils.fmt_int(kg_max)]
		v_max = minf(kg_max, 999999.0)
	else:
		var u_max := int(floor(q_max))
		buy_dialog.dialog_text = "Indiquer la quantité à acheter : %s — en unités (1 unité pèse %s). Prix : %s €/u. Max abordable : %d unité(s)." % [ShopTables.nom_affiche(nom), ShopTables.tonnage_txt(1.0, ShopTables.place_de(nom)), MAUtils.fmt_int(prix_u), u_max]
		v_max = minf(float(u_max), 999999.0)
	buy_slider.min_value = 1.0
	buy_slider.max_value = maxf(1.0, v_max)
	buy_slider.step = 1.0
	buy_slider.value = 1.0
	buy_edit.text = "1"
	buy_dialog.popup_centered()
	_update_buy_price()

func _on_buy_dialog_confirmed() -> void:
	var it: Variant = pending_buy
	pending_buy = null
	if it == null:
		return
	_do_buy(it, buy_slider.value)

func _do_buy(it: Variant, v: float) -> void:
	var nom: String = str(it["nom"])
	if not peut_commercer():
		shop_panel.set_message("Commerce indisponible ici : %s." % raison_commerce())
		return
	var prix_u: int = ShopTables.prix_achat(it, cours_actuel())
	if prix_u < 0:
		shop_panel.set_message("Achat impossible ici : cours ×0 pour la catégorie %s (%s)." % [str(it.get("dispo", "?")), nom])
		return
	if v <= 0.0:
		shop_panel.set_message("Rien acheté (quantité nulle).")
		return
	var q := _buy_q(it, v)
	var cost := int(round(prix_u * q))
	if q <= 0.0001 or cost <= 0:
		shop_panel.set_message("Rien acheté (crédits ou soute insuffisants pour cette quantité).")
		return
	if cost > credits:
		shop_panel.set_message("Crédits insuffisants pour %s (%s €)." % [ShopTables.nom_affiche(nom), MAUtils.fmt_int(cost)])
		return
	if soute_used() + ShopTables.place_de(nom) * q > ship.soute + 0.0001:
		shop_panel.set_message("Plus de place en soute pour %s." % nom)
		return
	credits -= cost
	ship.cargaison[nom] = float(ship.cargaison.get(nom, 0)) + q
	var qtxt := "×%s" % MAUtils.fmt_num(q)
	if ShopTables.est_marchandise(nom):
		qtxt = "%s kg" % MAUtils.fmt_int(q * ShopTables.place_de(nom) * 1000.0)
	shop_panel.set_message("Acheté : %s %s pour %s € (%s en soute)." % [ShopTables.nom_affiche(nom), qtxt, MAUtils.fmt_int(cost), ShopTables.quantite_soute_txt(nom, float(ship.cargaison[nom]))])
	refresh_all()

func _on_sell(nom: String) -> void:
	if not peut_commercer():
		ship_panel.set_message("Vente indisponible ici : %s." % raison_commerce())
		return
	if not ship.cargaison.has(nom) or float(ship.cargaison[nom]) <= 0.0001:
		return
	var prix := ship_panel.prix_vente_unit(nom)
	if prix <= 0:
		ship_panel.set_message("%s est invendable ici (cours ×0 pour sa catégorie)." % nom)
		return
	if ShopTables.est_marchandise(nom):
		var q0: float = float(ship.cargaison[nom])
		var kg_max := q0 * ShopTables.place_de(nom) * 1000.0
		var prix_kg := float(prix) / (ShopTables.place_de(nom) * 1000.0)
		pending_sell = nom
		sellbuy_mode = "vente"
		sell_buy_popup.open_popup("vente", nom, "kg", prix_kg, kg_max, "En soute : %s kg · prix de vente : %s €/UC." % [MAUtils.fmt_int(kg_max), MAUtils.fmt_int(prix)])
		return
	pending_sell = nom
	var q: float = float(ship.cargaison[nom])
	var v_max := 1.0
	if ShopTables.est_marchandise(nom):
		var kg_max := q * ShopTables.place_de(nom) * 1000.0
		sell_dialog.dialog_text = "Indiquer la quantité à vendre : %s — en kg. En soute : %s kg · prix de vente : %s €/UC." % [ShopTables.nom_affiche(nom), MAUtils.fmt_int(kg_max), MAUtils.fmt_int(prix)]
		v_max = minf(kg_max, 999999.0)
	else:
		sell_dialog.dialog_text = "Indiquer la quantité à vendre : %s — en unités. En soute : %s · prix de vente : %s €/u." % [ShopTables.nom_affiche(nom), MAUtils.fmt_num(q), MAUtils.fmt_int(prix)]
		v_max = minf(q, 999999.0)
	sell_slider.min_value = 1.0
	sell_slider.max_value = maxf(1.0, v_max)
	sell_slider.step = 1.0
	sell_slider.value = 1.0
	sell_edit.text = "1"
	sell_dialog.popup_centered()
	_update_sell_price()

func _sell_q_sold(nom: String, v: float) -> float:
	if not ship.cargaison.has(nom):
		return 0.0
	var q: float = float(ship.cargaison[nom])
	if ShopTables.est_marchandise(nom):
		var kg_max := q * ShopTables.place_de(nom) * 1000.0
		return minf(v, kg_max) / (ShopTables.place_de(nom) * 1000.0)
	return floor(minf(v, q))

func _filtre_digits(edit: LineEdit, t: String) -> void:
	var clean := ""
	for ch in t:
		if ch >= "0" and ch <= "9":
			clean += ch
	if clean.length() > 6:
		clean = clean.substr(0, 6)
	if clean != t:
		edit.text = clean
		edit.caret_column = clean.length()

func _on_sell_slider_changed(v: float) -> void:
	var t := str(int(v))
	if sell_edit.text != t:
		sell_edit.text = t
	_update_sell_price()

func _on_sell_edit_changed(t: String) -> void:
	_filtre_digits(sell_edit, t)
	var v := sell_edit.text.to_float()
	if v < sell_slider.min_value:
		v = sell_slider.min_value
	if v > sell_slider.max_value:
		v = sell_slider.max_value
	if sell_slider.value != v:
		sell_slider.value = v
	_update_sell_price()

func _on_buy_slider_changed(v: float) -> void:
	var t := str(int(v))
	if buy_edit.text != t:
		buy_edit.text = t
	_update_buy_price()

func _on_buy_edit_changed(t: String) -> void:
	_filtre_digits(buy_edit, t)
	var v := buy_edit.text.to_float()
	if v < buy_slider.min_value:
		v = buy_slider.min_value
	if v > buy_slider.max_value:
		v = buy_slider.max_value
	if buy_slider.value != v:
		buy_slider.value = v
	_update_buy_price()

func _update_sell_price() -> void:
	var nom := pending_sell
	if nom == "" or not ship.cargaison.has(nom):
		sell_price_label.text = ""
		return
	var prix := ship_panel.prix_vente_unit(nom)
	var v := sell_slider.value
	var gain := int(round(prix * _sell_q_sold(nom, v)))
	var prix_txt := "%s €/u" % MAUtils.fmt_num(float(prix))
	if ShopTables.est_marchandise(nom):
		prix_txt = "%s €/kg" % MAUtils.fmt_num(float(prix) / (ShopTables.place_de(nom) * 1000.0))
	sell_price_label.text = "prix de vente : %s ; total : %s €" % [prix_txt, MAUtils.fmt_int(gain)]

func _on_sell_dialog_confirmed() -> void:
	var nom := pending_sell
	pending_sell = ""
	if nom == "":
		return
	_do_sell(nom, sell_slider.value)

func _do_sell(nom: String, v: float) -> void:
	if not ship.cargaison.has(nom):
		return
	var q: float = float(ship.cargaison[nom])
	var prix := ship_panel.prix_vente_unit(nom)
	if prix <= 0:
		ship_panel.set_message("%s est invendable ici (cours ×0 pour sa catégorie)." % nom)
		return
	if v <= 0.0:
		ship_panel.set_message("Rien vendu (quantité nulle).")
		return
	var q_sold := _sell_q_sold(nom, v)
	var qtxt := ""
	if ShopTables.est_marchandise(nom):
		qtxt = "%s kg" % MAUtils.fmt_int(q_sold * ShopTables.place_de(nom) * 1000.0)
	else:
		qtxt = "×%d" % int(q_sold)
	if q_sold <= 0.0001:
		ship_panel.set_message("Rien vendu.")
		return
	var gain := int(round(prix * q_sold))
	credits += gain
	ship.cargaison[nom] = q - q_sold
	if float(ship.cargaison[nom]) <= 0.0001:
		ship.cargaison.erase(nom)
	ship_panel.set_message("Vendu : %s %s pour %s €." % [ShopTables.nom_affiche(nom), qtxt, MAUtils.fmt_int(gain)])
	refresh_all()

func _on_sellbuy_confirmed(q: float) -> void:
	var m := sellbuy_mode
	sellbuy_mode = ""
	if m == "vente" and pending_sell != "":
		var nom := pending_sell
		pending_sell = ""
		_do_sell(nom, q)
	elif m == "achat" and pending_buy != null:
		var it: Variant = pending_buy
		pending_buy = null
		_do_buy(it, q)

func a_astroport() -> bool:
	if ship_body == null:
		return false
	if ship_body["type"] == "station":
		return true
	if ship_body["type"] == "géante gazeuse":
		return false
	var ap: String = str(ship_body.get("astroport", ""))
	return ap != "" and not ap.begins_with("aucun")

func station_orbitale_habitee() -> bool:
	if current_system == null:
		return false
	for c in current_system.corps:
		if str(c.get("type", "")) == "station" and bool(c.get("habitee", false)):
			return true
	if ship_body != null and str(ship_body.get("systeme_orbital", "")).contains("station orbitale"):
		return true
	return false

func raison_commerce() -> String:
	if current_system == null or ship_body == null:
		return "le vaisseau n'est pas en orbite autour d'un corps céleste"
	var sc: Variant = ship_body.get("scan", null)
	if sc == null or not bool(sc.get("ok", false)):
		return "le corps n'a pas été scanné (bouton « Scanner (1 h) » dans la carte de système)"
	var t: String = str(ship_body.get("type", ""))
	var amarrable := t == "planète" or t == "station"
	var ok_astro := false
	if amarrable:
		ok_astro = a_astroport()
	else:
		ok_astro = station_orbitale_habitee()
	if not amarrable and not ok_astro:
		return "on ne peut pas s'amarrer sur un corps de type « %s » et aucune station orbitale habitée dans le système" % t
	if amarrable and not ok_astro:
		return "ce corps ne possède ni astroport (même rudimentaire) ni station orbitale"
	var c := cours_actuel()
	if float(c["A"]) <= 0.0 and float(c["B"]) <= 0.0 and float(c["C"]) <= 0.0:
		return "aucun cours des marchandises n'est indiqué sur ce corps (A/B/C à ×0)"
	return ""

func peut_commercer() -> bool:
	return raison_commerce() == ""

func peut_recruter() -> bool:
	if not docked() or not a_astroport():
		return false
	return ship_body["type"] == "station" or bool(ship_body.get("habitee", false))

func peut_explorer() -> bool:
	if current_system == null or ship_body == null:
		return false
	var sc: Variant = ship_body.get("scan", null)
	return sc != null and bool(sc.get("ok", false))

func _map_seed() -> int:
	if ship_body == null:
		return 0
	return int(hash("%d|%d|%d|%s" % [game_seed, current_pos.x, current_pos.y, str(ship_body.get("nom", "?"))]))

func _scan_roller() -> Character:
	for c in characters:
		if c.post_index == 1:
			return c
	var best: Character = null
	var best_v := -1
	for c in characters:
		var v: int = c.dice_test("Senseurs")
		if v > best_v:
			best_v = v
			best = c
	return best

func _on_scanner() -> void:
	if ship_body == null or current_system == null:
		return
	var sb: Dictionary = ship_body
	var sc0: Variant = sb.get("scan", null)
	var had_ok: bool = sc0 != null and bool(sc0.get("ok", false))
	var roller: Character = _scan_roller()
	if roller == null:
		system_map.set_message("Scan impossible : aucun personnage avec Senseurs à bord.")
		return
	avancer_heure(1)
	var m := _sante_mod(roller)
	var r := Dice.test(roller.dice_test("Senseurs") + int(m[0]), 2, str(m[1]))
	var bb := "[b][color=gold]Scan de %s[/color][/b] (%s, %d h) — Senseurs de %s : %s (diff 2) — total : %d succès\n" % [str(sb.get("nom", "?")), MAUtils.galdate(jours_ecoules), heure_jour, roller.nom, Dice.fmt_jet(r), int(r["succ"])]
	var astro := false
	if r["ok"]:
		astro = sb["type"] == "station"
		if not astro:
			var ap: String = str(sb.get("astroport", ""))
			astro = ap != "" and not ap.begins_with("aucun")
		var infos: Array = SCAN_EXTRA.duplicate()
		infos.append("astroport")
		sb["scan"] = {"ok": true, "astroport": astro, "infos": infos}
		bb += "[color=7bed9f]Scan réussi[/color] — toutes les informations du corps sont révélées (astroport %s et sa fréquence radio).\n" % ("détecté" if astro else "NON détecté sur ce corps")
		bb += "Infos révélées au total (%d) : %s\n" % [infos.size(), ", ".join(infos)]
	else:
		if not had_ok:
			sb["scan"] = {"ok": false, "astroport": false, "infos": []}
			bb += "[color=ff5544]Scan échoué[/color] — 1 h écoulée, rescan possible.\n"
		else:
			bb += "[color=ff5544]Scan échoué[/color] — 1 h écoulée (infos précédentes conservées).\n"
	_append_journal(bb)
	if r["ok"] and astro:
		system_map.set_message("Scan OK : astroport détecté sur %s — commerce et recrutement disponibles." % str(sb.get("nom", "?")))
	elif r["ok"]:
		system_map.set_message("Scan OK : aucun astroport sur %s — commerce/recrutement indisponibles ici." % str(sb.get("nom", "?")))
	else:
		system_map.set_message("Scan échoué sur %s (1 h écoulée) — rescan possible." % str(sb.get("nom", "?")))
	refresh_all()
func _on_rechercher() -> void:
	if not peut_commercer():
		shop_panel.set_message("Recherche impossible : %s." % raison_commerce())
		return
	if current_system != null and current_system.est_relais:
		shop_panel.set_message("Comptoir OCG de la station-relais : tarifs fixes, pas besoin de chercher.")
		return
	if captain == null:
		shop_panel.set_message("Pas de capitaine désigné pour mener la recherche.")
		return
	if EFFACER_ARTICLES_QUAND_RECHERCHE:
		articles_trouves.clear()
	var sb: Dictionary = ship_body
	var cours := cours_actuel()
	var com: String = str(sb.get("commerce", "")).to_lower()
	var est_carrefour := com.contains("carrefour")
	var est_pauvre := com.contains("pauvre")
	var est_primitive := com.contains("primitive")
	var liste: Array = ShopTables.MARCHANDISES
	var tests := 0
	var nouveaux := 0
	var log := ""
	for it in liste:
		var nom: String = str(it["nom"])
		var dispo: String = str(it.get("dispo", "C"))
		var c: float = float(cours.get(dispo, 1.0))
		if c <= 0.0:
			continue
		if articles_trouves.has(nom):
			continue
		var base_prix: int = ShopTables.prix_achat(it, cours)
		var illegal := ShopTables.est_illegal(it)
		var comp_key := "Illégalités" if illegal else "Commerce"
		if dispo == "C" and base_prix <= 10:
			articles_trouves[nom] = true
			nouveaux += 1
			log += "  [color=7bed9f]Trouvé : %s[/color] — dispo C et prix ≤ 10 € : trouvé automatiquement : [b]%s €[/b]\n" % [nom, MAUtils.fmt_int(base_prix)]
			continue
		tests += 1
		var diff: int = int(round(c * 2.0))
		var nd: int = captain.dice_test(comp_key)
		var mods := ""
		var mode := "normal"
		if est_primitive:
			mode = "TD"
			mods += " (TD : planète primitive)"
		if est_carrefour:
			nd += 1
			mods += " +1d (carrefour)"
		if dispo == "C":
			mode = "TF"
			mods += " (TF, dispo C)"
		if dispo == "A":
			diff += 1
			mods += " D+1 (dispo A)"
		var cat: String = str(it.get("cat", ""))
		if (cat == "Militaire" or cat == "Technologie spatiale") and base_prix > 100:
			diff += 1
			mods += " D+1 (%s, prix > 100 €)" % cat.to_lower()
		if est_pauvre:
			diff += 1
			mods += " D+1 (planète pauvre)"
		var r := Dice.test(nd, diff, mode)
		if illegal:
			var secu := _securite_planete()
			if secu > 0:
				var rs := Dice.test(secu, 1)
				if int(rs["succ"]) > int(r["succ"]):
					log += "  [color=ff5544]Recherche repérée par la sécurité[/color] — patrouille (%d dés : %s = %d succès) bat le test d'Illégalités de %s (%s = %d succès) : %s non trouvé\n" % [secu, Dice.fmt_jet(rs), int(rs["succ"]), nom, Dice.fmt_jet(r), int(r["succ"]), nom]
					continue
		if not r["ok"]:
			continue
		articles_trouves[nom] = true
		nouveaux += 1
		var tag := " [color=ff9966](illégal)[/color]" if illegal else ""
		log += "  [color=7bed9f]Trouvé : %s[/color]%s — %s %s (diff %d%s) : OK : [b]%s €[/b] (base × cours)\n" % [nom, tag, comp_key, Dice.fmt_jet(r), diff, mods, MAUtils.fmt_int(base_prix)]
	corps_recherche = ship_body
	avancer_jours(1)
	refresh_all()
	var msg_rech := "Recherche d'articles à %s (%s) : %d test(s), +1 jour (durée « Faire ses courses », MdJ p271) — calendrier %s (année %d, %d jour(s) écoulé(s)) — %d nouvel article(s), %d au total." % [str(sb.get("nom", "?")), str(sb.get("commerce", "?")), tests, MAUtils.galdate(jours_ecoules), MAUtils.annee_galactique(jours_ecoules), jours_ecoules, nouveaux, articles_trouves.size()]
	if EFFACER_ARTICLES_QUAND_RECHERCHE:
		msg_rech += " (recherche précédente effacée)"
	shop_panel.set_message(msg_rech)
	if log != "":
		journal.text += "\n[b][color=gold]Recherche d'articles — %s, %s (année %d)[/color][/b]\n" % [MAUtils.galdate(jours_ecoules), str(sb.get("nom", "?")), MAUtils.annee_galactique(jours_ecoules)] + log

func nb_posts() -> int:
	return mini(POSTS.size(), ship.equipage_postes)

func make_token(c: Character) -> CharacterToken:
	var t := CharacterToken.new()
	t.setup(c)
	t.left_clicked.connect(_on_token_left_clicked)
	t.right_clicked.connect(_on_token_right_clicked)
	char_tokens[c] = t
	return t

func rebuild_posts() -> void:
	for ch in posts_container.get_children():
		posts_container.remove_child(ch)
		ch.queue_free()
	for i in range(nb_posts()):
		var slot := PostSlot.new()
		slot.post_name = post_name_static(i)
		slot.post_index = i
		slot.token_dropped.connect(_on_token_dropped)
		posts_container.add_child(slot)
		apply_panel_style(slot)
		var lst: Array = []
		for c in characters:
			if c.post_index == i:
				lst.append(char_tokens[c])
		slot.set_tokens(lst)
	var hamac := PostSlot.new()
	hamac.is_hamac = true
	hamac.post_name = "Hamac (sans poste)"
	hamac.post_index = -1
	hamac.hamac_max = ship.passagers_max
	hamac.token_dropped.connect(_on_token_dropped)
	posts_container.add_child(hamac)
	apply_panel_style(hamac)
	var hlist: Array = []
	for c in characters:
		if c.post_index == -1:
			hlist.append(char_tokens[c])
	hamac.set_tokens(hlist)

func _on_token_dropped(slot: PostSlot, token: CharacterToken) -> void:
	var ch: Character = token.character
	var new_idx := slot.post_index
	if ch.post_index == new_idx:
		return
	var old_idx := ch.post_index
	if new_idx >= 0:
		for c in characters:
			if c != ch and c.post_index == new_idx:
				c.post_index = old_idx
	ch.post_index = new_idx
	rebuild_posts()
	crew_panel.set_characters(characters, captain)

func _on_token_left_clicked(token: CharacterToken) -> void:
	tabs.current_tab = 3
	crew_panel.select_character(token.character)

func _on_token_right_clicked(token: CharacterToken, global_pos: Vector2) -> void:
	pending_virer = token.character
	context_menu.clear()
	context_menu.add_check_item("Élire capitaine", 0)
	context_menu.set_item_checked(0, captain == token.character)
	context_menu.add_item("Virer de l'équipage", 1)
	context_menu.popup(Rect2i(Vector2i(global_pos), Vector2i(220, 0)))

func _on_context_id(id: int) -> void:
	if pending_virer == null:
		return
	if id == 0:
		captain = pending_virer
		refresh_all()
	elif id == 1:
		confirm_dialog.dialog_text = "Virer %s de l'équipage ?" % pending_virer.nom
		confirm_dialog.popup_centered()

func _on_virer_confirmed() -> void:
	if pending_virer == null:
		return
	var ch: Character = pending_virer
	pending_virer = null
	characters.erase(ch)
	if char_tokens.has(ch):
		char_tokens[ch].queue_free()
		char_tokens.erase(ch)
	if captain == ch:
		captain = characters[0] if characters.size() > 0 else null
	if crew_panel.selected == ch:
		crew_panel.selected = characters[0] if characters.size() > 0 else null
	refresh_all()

func _on_cell_clicked(col: int, row: int) -> void:
	var cell := Vector2i(col, row)
	galaxy_map.selected_cell = cell
	if cell == current_pos:
		destination = Vector2i(-1, -1)
		distance = 0
	else:
		destination = cell
		distance = GalaxyData.distance_pc(current_pos, destination)
	galaxy_map.destination = destination
	galaxy_map.queue_redraw()
	msg_label.text = ""
	_update_info_label()
	_update_buttons()
	_update_system_tab()

func _on_cell_right_clicked(col: int, row: int) -> void:
	var cell := Vector2i(col, row)
	galaxy_map.selected_cell = cell
	destination = Vector2i(-1, -1)
	distance = 0
	galaxy_map.destination = destination
	galaxy_map.queue_redraw()
	msg_label.text = ""
	_update_info_label()
	_update_buttons()
	_update_system_tab()

func _on_cell_double_clicked(col: int, row: int) -> void:
	_on_cell_clicked(col, row)
	tabs.current_tab = 1

func _update_system_tab() -> void:
	system_map.set_system(current_system)
	system_map.is_current_system = true
	system_map.set_ship_pos(ship_orbite_us, ship_angle, ship_body)

func _sante_mod(c: Character) -> Array:
	var idx := c.sante_index()
	if idx == 1:
		return [1, ""]
	if idx == 2:
		return [0, "TD"]
	if idx == 3:
		return [0, "dead"]
	return [0, ""]

func _blocage_sante() -> String:
	for c in characters:
		if c.post_index >= 0 and (post_name_static(c.post_index) == "Pilote" or post_name_static(c.post_index) == "Vigie") and c.sante_index() >= 3:
			return "\n/!\\ %s est « Mort? » : voyage impossible tant qu'il n'est pas remplacé." % c.nom
	return ""

func can_travel() -> bool:
	var has_pilot := false
	var has_vigie := false
	for c in characters:
		if c.post_index < 0:
			continue
		match post_name_static(c.post_index):
			"Pilote":
				if c.sante_index() >= 3:
					return false
				has_pilot = true
			"Vigie":
				if c.sante_index() >= 3:
					return false
				has_vigie = true
	return has_pilot and has_vigie

func salaire_jour() -> int:
	var s := 0
	for c in characters:
		s += c.prix_journalier
	return s

func _update_info_label() -> void:
	var pos_txt := "Position : %s (%s)" % [GalaxyData.coord_label(current_pos.x, current_pos.y), GalaxyData.coord_text(current_pos.x, current_pos.y)]
	if destination.x < 0:
		info_label.text = pos_txt + "\nCliquez sur une case de la carte galactique 3D pour choisir une destination · bouton « Carte du système » pour ouvrir le système · « Annuler l'itinéraire » pour annuler."
		itineraire_label.text = _itineraire_txt()
		warn_label.text = ""
		return
	var dest_sys := get_system(destination)
	var named: Variant = GalaxyData.named_at(destination.x, destination.y)
	var dest_name: String = named["nom"] if named != null else "case inconnue"
	if not can_travel():
		warn_label.text = "/!\\ Voyager exige un Pilote ET une Vigie à leur poste." + _blocage_sante()
	else:
		warn_label.text = ""
	info_label.text = "%s\nDestination : %s — %s (%s)\nDistance : %s PC (1 case = 1 000 PC) · Vitesse : %d PC/j · Route : %s" % [
		pos_txt,
		dest_name, GalaxyData.coord_label(destination.x, destination.y), GalaxyData.coord_text(destination.x, destination.y),
		MAUtils.fmt_int(distance), ship.vitesse_hyper_pc_j, dest_sys.route,
	]
	itineraire_label.text = _itineraire_txt()

func _update_buttons() -> void:
	var dk := docked()
	plein_button.disabled = not dk or ship.radix_pc >= ship.autonomie_pc
	calc_button.disabled = destination.x < 0 or not can_travel()
	recruit_panel.set_enabled_state(peut_recruter(), credits, characters.size(), ship.passagers_max)
	var raison := raison_commerce()
	if raison != "":
		shop_panel.set_message("Commerce impossible : %s." % raison)
	var pe := peut_explorer()
	tabs.set_tab_disabled(TAB_EXPLORER, not pe)
	system_map.commerce_button.disabled = not peut_commercer()
	commerce_loc_button.visible = peut_commercer()
	recruit_loc_button.visible = peut_recruter()
	if tabs.current_tab == TAB_EXPLORER:
		explore_panel.set_body(ship_body if pe else null, _map_seed())

func _on_explore_pressed() -> void:
	if peut_explorer():
		tabs.current_tab = TAB_EXPLORER

func _on_fouiller() -> void:
	if not peut_explorer() or explore_panel.selected < 0:
		return
	var map: Dictionary = ship_body.get("planet_map", {})
	var sites: Dictionary = map.get("sites", {})
	var idx: int = explore_panel.selected
	if not sites.has(idx):
		return
	var site: String = str(sites[idx])
	if not PlanetMap.SITES_RECUP.has(site):
		explore_panel.msg_label.text = "Pas de site de récupération sur cette case."
		return
	var fouille: Dictionary = map.get("fouille", {})
	if fouille.has(idx):
		explore_panel.msg_label.text = "Ce site a déjà été fouillé."
		return
	var roller: Character = null
	var best_v := -1
	for c in characters:
		var v: int = c.dice_test("Recherche")
		if v > best_v:
			best_v = v
			roller = c
	if roller == null:
		explore_panel.msg_label.text = "Fouiller impossible : aucun personnage avec Recherche à bord."
		return
	avancer_jours(1)
	var recap: Array = []
	var bb := "[b][color=gold]Fouiller[/color][/b] — site « %s », case %d (%s, %d h, 1 jour) — Recherche de %s\n" % [site, idx + 1, MAUtils.galdate(jours_ecoules), heure_jour, roller.nom]
	for article in PlanetMap.ARTICLES_FOUILLE:
		var drow: Dictionary = PlanetMap.FOUILLE_TABLE.get(article, {})
		if not drow.has(site):
			continue
		var cell: Array = drow[site]
		var diff: int = int(cell[0])
		var montant: int = int(cell[1])
		var unite: String = str(cell[2])
		var m := _sante_mod(roller)
		var r := Dice.test(roller.dice_test("Recherche") + int(m[0]), diff, str(m[1]))
		bb += "  %s : %s (diff %d) = %d succès%s\n" % [article, Dice.fmt_jet(r), diff, int(r["succ"]), "" if r["ok"] else " — raté"]
		if not r["ok"]:
			continue
		var extra: int = int(r["extra"])
		if extra <= 0:
			bb += "    pas de succès excédentaire — rien pour cet article\n"
			continue
		var total: int = montant * extra
		if unite == "PC":
			ship.radix_pc = mini(ship.autonomie_pc, ship.radix_pc + total)
			recap.append("Carburant (Radix) +%d PC (réserve %s / %s PC)" % [total, MAUtils.fmt_int(ship.radix_pc), MAUtils.fmt_int(ship.autonomie_pc)])
			bb += "    +%d PC de Radix, automatiquement ajoutés à la réserve (%s / %s PC)\n" % [total, MAUtils.fmt_int(ship.radix_pc), MAUtils.fmt_int(ship.autonomie_pc)]
		else:
			var nom := ""
			var q := 0.0
			if article == "Pièces détachées (100 kg)":
				nom = "Pièces détachées (1 kg)"
				q = float(total)
			else:
				nom = article + " (1 UC)"
				q = total / 1000.0
			var place := ShopTables.place_de(nom) * q
			if soute_used() + place <= ship.soute + 0.0001:
				ship.cargaison[nom] = float(ship.cargaison.get(nom, 0)) + q
				recap.append("%s : %d kg (soute : %s ×%s)" % [article, total, nom, MAUtils.fmt_num(q)])
				bb += "    %d kg -> soute : %s ×%s\n" % [total, nom, MAUtils.fmt_num(q)]
			else:
				recap.append("%s : %d kg PERDU (soute pleine)" % [article, total])
				bb += "    %d kg PERDUS (soute pleine)\n" % total
	fouille[idx] = ", ".join(recap) if not recap.is_empty() else "rien"
	map["fouille"] = fouille
	map["fouille_result"] = "Fouillé : « %s » (case %d) — %s" % [site, idx + 1, str(fouille[idx])]
	bb += "[color=7bed9f]Récapitulatif[/color] : %s\n" % str(fouille[idx])
	journal.text += bb
	explore_panel.msg_label.text = "Fouillé (%s) — %s" % [site, str(fouille[idx])]
	explore_panel.set_fouille_result(str(map["fouille_result"]))
	explore_panel.select_cell(idx)
	refresh_all()



func _on_commerce_pressed() -> void:
	_on_commerce_loc()

func _on_commerce_loc() -> void:
	if peut_commercer():
		commerce_window.popup_centered()

func _on_recruter_loc() -> void:
	if peut_recruter():
		recruit_window.popup_centered()

func _on_commerce_window_closed() -> void:
	commerce_window.hide()

func _on_recruit_window_closed() -> void:
	recruit_window.hide()

func _post_skills() -> Dictionary:
	var sk := {"pi": 0, "na": 0, "se": 0, "ss": 0, "ing": 0, "cae": 0, "carto": 0, "dpi": 0, "mpi": "", "dna": 0, "mna": "", "dse": 0, "mse": "", "dss": 0, "mss": "", "ding": 0, "ming": "", "dae": 0, "mae": "", "dca": 0, "mca": ""}
	for c in characters:
		if c.post_index < 0:
			continue
		var m := _sante_mod(c)
		match post_name_static(c.post_index):
			"Pilote":
				sk["pi"] = c.dice_test("Pilotage")
				sk["na"] = c.dice_test("Navigation")
				sk["dpi"] = m[0]
				sk["mpi"] = m[1]
				sk["dna"] = m[0]
				sk["mna"] = m[1]
			"Vigie":
				sk["se"] = c.dice_test("Senseurs")
				sk["ss"] = c.dice_test("Sciences stellaires")
				sk["dse"] = m[0]
				sk["mse"] = m[1]
				sk["dss"] = m[0]
				sk["mss"] = m[1]
			"Ingénieur":
				sk["ing"] = c.dice_test("Ingénierie")
				sk["ding"] = m[0]
				sk["ming"] = m[1]
			"Canonnier":
				sk["cae"] = c.dice_test("Armes embarquées")
				sk["dae"] = m[0]
				sk["mae"] = m[1]
			"Cartographe / Historien":
				sk["carto"] = c.dice_test("Cartographie")
				if sk["carto"] == 0:
					sk["carto"] = maxi(c.dice_test("Navigation"), c.dice_test("Histoire"))
				sk["dca"] = m[0]
				sk["mca"] = m[1]
	return sk

func _on_faire_le_plein() -> void:
	if not docked():
		msg_label.text = "Faire le plein impossible : le vaisseau n'est pas sur une planète ou une station-relais."
		return
	var missing := ship.autonomie_pc - ship.radix_pc
	if missing <= 0:
		msg_label.text = "La réserve de Radix est déjà pleine."
		return
	var unit_price: float = radix_unit_price()
	var blocks := int(ceil(missing / 1000.0))
	var cost := int(round(blocks * unit_price))
	if credits >= cost:
		ship.radix_pc = ship.autonomie_pc
		credits -= cost
		msg_label.text = "Plein effectué : +%s PC pour %s €." % [MAUtils.fmt_int(missing), MAUtils.fmt_int(cost)]
	else:
		var afford := int(credits / unit_price)
		if afford <= 0:
			msg_label.text = "Crédits insuffisants pour acheter du Radix (%s €/1 000 PC)." % MAUtils.fmt_num(unit_price)
			return
		var add := afford * 1000
		ship.radix_pc += add
		credits -= int(round(afford * unit_price))
		msg_label.text = "Plein partiel : +%s PC pour %s €." % [MAUtils.fmt_int(add), MAUtils.fmt_int(afford * unit_price)]
	refresh_all()

func _appliquer_consos(res: Dictionary) -> void:
	if res["suivi_reserve"]:
		ship.radix_pc = int(round(res["reserve"]))
	_appliquer_sante_voyage(res)
	var pieces_used: int = res["resume"].get("pieces_used", 0)
	if pieces_used > 0:
		var dispo: int = int(ship.cargaison.get("Pièces détachées (1 kg)", 0))
		ship.cargaison["Pièces détachées (1 kg)"] = maxi(0, dispo - pieces_used)
		if int(ship.cargaison["Pièces détachées (1 kg)"]) == 0:
			ship.cargaison.erase("Pièces détachées (1 kg)")
	for deg in res["resume"]["degats"]:
		if str(deg).contains("PC"):
			continue
		ship.subir_degats(str(deg))

func _resume_inter(res: Dictionary, nom_dep: String, di: Dictionary) -> String:
	var T: Dictionary = res["resume"]
	var bb := "[b]Départ de %s vers la limite de saut[/b] : %s US (tableau des distances : 1d6 = %d%s) · %d jour(s) en subluminal.\n" % [nom_dep, MAUtils.fmt_num(di["dist"]), int(di["de"]), ", autre côté du soleil" if di["autre_cote"] else "", int(res["jours_count"])]
	bb += "Périls interplanétaires : %d (%d évités, %d subis) · Pannes : %d (%d réparées) · Relevés : %d\n" % [T["perils"].size(), T["evites"], T["subis"], T["pannes"], T["reparees"], T["releves"]]
	if T["degats"].size() > 0:
		bb += "Dégâts subis : " + " ; ".join(T["degats"]) + "\n"
	bb += "Radix consommé : %s PC · Nourriture consommée : %s kg\n" % [MAUtils.fmt_num(T["radix_pc"]), MAUtils.fmt_num(int(T["rations"]) * 0.3)]
	if res["a_sec"]:
		bb += "[color=ff5544]Panne sèche pendant le trajet vers la limite de saut.[/color]\n"
	return bb

func _on_calc_voyage() -> void:
	if destination.x < 0 or not can_travel():
		return
	_check_voyage_gal()

func _check_voyage_gal() -> void:
	if ship.radix_pc <= 0:
		_info_popup("Voyage impossible : pas de Radix en réserve (0 / %s PC)." % MAUtils.fmt_int(ship.autonomie_pc))
		return
	var besoin_r: float = rations_necessaires()
	if rations_dispo() < besoin_r:
		_ask_voyage_confirm("Nourriture insuffisante (%s kg en soute pour %s kg nécessaires) — êtes-vous sûr de vouloir faire cela ?" % [MAUtils.fmt_num(rations_dispo()), MAUtils.fmt_num(besoin_r)], _check_radix_gal)
		return
	_check_radix_gal()

func _check_radix_gal() -> void:
	if ship.radix_pc < distance:
		_ask_voyage_confirm("Réserve de Radix insuffisante (%s PC en réserve pour %s PC de trajet) — êtes-vous sûr de vouloir faire cela ?" % [MAUtils.fmt_int(ship.radix_pc), MAUtils.fmt_int(distance)], _do_calc_voyage)
		return
	_do_calc_voyage()

func _do_calc_voyage() -> void:
	calc_button.disabled = true
	var sk := _post_skills()
	var dest_sys := get_system(destination)
	var route_key := "g" if dest_sys.route == "Route galactique" else ("c" if dest_sys.route == "Route commerciale" else "x")
	var prelude := ""
	var jours_total := 0
	if ship_body != null and current_system != null:
		var body_dep: Dictionary = ship_body
		var di := StarSystem.distance_inter(ship_orbite_us, float(current_system.limite))
		var rk0 := "g" if current_system.route == "Route galactique" else ("c" if current_system.route == "Route commerciale" else "x")
		var cfg0 := {
			"mode": "inter",
			"distance": di["dist"],
			"vitesse": ship.vitesse_croisiere_us_j,
			"route_key": rk0,
			"dep_orbite": ship_orbite_us,
			"arr_orbite": float(current_system.limite),
			"arr_nom": "limite de saut",
			"p1pi": sk["pi"], "p1na": sk["na"], "p2pi": sk["pi"], "p2na": sk["na"],
			"v1se": sk["se"], "v1ss": sk["ss"], "v2se": sk["se"], "v2ss": sk["ss"],
			"cae": sk["cae"], "ing": sk["ing"], "carto": sk["carto"],
			"dpi": sk["dpi"], "mpi": sk["mpi"], "dna": sk["dna"], "mna": sk["mna"],
			"dse": sk["dse"], "mse": sk["mse"], "dss": sk["dss"], "mss": sk["mss"],
			"dae": sk["dae"], "mae": sk["mae"], "ding": sk["ding"], "ming": sk["ming"],
			"dca": sk["dca"], "mca": sk["mca"],
			"equip": characters.size(),
			"passagers": 0,
			"tonnage": ship.tonnage,
			"radix_reserve": ship.radix_pc,
			"myst": false,
			"pieces": int(ship.cargaison.get("Pièces détachées (1 kg)", 0)),
		}
		var res0 := TravelSim.simulate(cfg0)
		_appliquer_consos(res0)
		jours_total += int(res0["jours_count"])
		prelude = _resume_inter(res0, str(body_dep.get("nom", "?")), di)
		ship_body = null
		ship_orbite_us = float(current_system.limite)
	var cfg := {
		"mode": "hyper",
		"dep": current_pos,
		"arr": destination,
		"distance": distance,
		"vitesse": ship.vitesse_hyper_pc_j,
		"route_key": route_key,
		"p1pi": sk["pi"], "p1na": sk["na"], "p2pi": sk["pi"], "p2na": sk["na"],
		"v1se": sk["se"], "v1ss": sk["ss"], "v2se": sk["se"], "v2ss": sk["ss"],
		"cae": sk["cae"], "ing": sk["ing"], "carto": sk["carto"],
		"dpi": sk["dpi"], "mpi": sk["mpi"], "dna": sk["dna"], "mna": sk["mna"],
		"dse": sk["dse"], "mse": sk["mse"], "dss": sk["dss"], "mss": sk["mss"],
		"dae": sk["dae"], "mae": sk["mae"], "ding": sk["ding"], "ming": sk["ming"],
		"dca": sk["dca"], "mca": sk["mca"],
		"equip": characters.size(),
		"passagers": 0,
		"tonnage": ship.tonnage,
		"radix_reserve": ship.radix_pc,
		"myst": dest_sys.route == "Mystérieux",
		"pieces": int(ship.cargaison.get("Pièces détachées (1 kg)", 0)),
	}
	var res := TravelSim.simulate(cfg)
	_appliquer_consos(res)
	jours_total += int(res["jours_count"])
	avancer_jours(jours_total)
	articles_trouves.clear()
	corps_recherche = null
	var sal: int = salaire_jour() * jours_total
	credits = maxi(0, credits - sal)
	_render_journal(res, dest_sys, sal, prelude)
	if res["arrivee"]:
		var old := current_pos
		var pd := galaxy_map.cell_center(old.x, old.y)
		var pa := galaxy_map.cell_center(destination.x, destination.y)
		ship_angle = atan2(pa.y - pd.y, pa.x - pd.x)
		current_pos = destination
		current_system = dest_sys
		ship_body = null
		ship_orbite_us = float(dest_sys.limite)
		if not galaxy_map.explored.has(destination):
			galaxy_map.explored.append(destination)
		msg_label.text = "Arrivé à %s (%s)." % [dest_sys.nom, GalaxyData.coord_label(destination.x, destination.y)]
	elif res["a_sec"] and res["case_finale"] != null:
		var old := current_pos
		var cf: Vector2i = res["case_finale"]
		var pd := galaxy_map.cell_center(old.x, old.y)
		var pa := galaxy_map.cell_center(cf.x, cf.y)
		ship_angle = atan2(pa.y - pd.y, pa.x - pd.x)
		current_pos = cf
		current_system = get_system(current_pos)
		ship_body = null
		ship_orbite_us = float(current_system.limite)
		msg_label.text = "Panne sèche — position relevée : %s." % GalaxyData.coord_label(current_pos.x, current_pos.y)
	for c in res["resume"]["cases_relees"]:
		if not galaxy_map.explored.has(c):
			galaxy_map.explored.append(c)
	destination = Vector2i(-1, -1)
	galaxy_map.destination = destination
	refresh_all()

func _on_voyage_inter(body: Dictionary) -> void:
	if body == null or current_system == null:
		return
	if system_map.sys != current_system:
		var col := GalaxyData.col_of(system_map.sys.quad_x)
		var row := int(system_map.sys.quad_y)
		if col > 0:
			var cell := Vector2i(col, row)
			galaxy_map.selected_cell = cell
			destination = cell
			distance = GalaxyData.distance_pc(current_pos, destination)
			galaxy_map.destination = destination
			galaxy_map.queue_redraw()
			tabs.current_tab = 0
			msg_label.text = "Itinéraire calculé vers %s (%s) — cliquez sur « Voyager »." % [system_map.sys.nom, GalaxyData.coord_label(col, row)]
			system_map.set_message("Système %s : itinéraire tracé sur la carte galactique." % system_map.sys.nom)
			_update_info_label()
			_update_buttons()
			_update_system_tab()
		return
	if not can_travel():
		system_map.set_message("Voyage interplanétaire impossible : il faut un Pilote ET une Vigie à leur poste.")
		return
	var dep_o := ship_orbite_us
	var arr_o := float(body["orbite"])
	var di: Variant = system_map.selected_dist
	if di == null or system_map.selected_body != body:
		di = StarSystem.distance_inter(dep_o, arr_o)
	var dist: float = di["dist"]
	if dist < 0.0001:
		system_map.set_message("Le vaisseau est déjà à la hauteur de %s." % str(body.get("nom", "?")))
		return
	_check_voyage_inter(body, dist)

func _check_voyage_inter(body: Dictionary, dist: float) -> void:
	if ship.radix_pc <= 0:
		_info_popup("Voyage impossible : pas de Radix en réserve (0 PC).")
		return
	var jours_est := dist / float(maxi(1, ship.vitesse_croisiere_us_j))
	var besoin_r := int(ceil(jours_est)) * characters.size() * 0.3
	if rations_dispo() < besoin_r:
		_ask_voyage_confirm("Nourriture insuffisante (%s kg en soute pour %s kg nécessaires) — êtes-vous sûr de vouloir faire cela ?" % [MAUtils.fmt_num(rations_dispo()), MAUtils.fmt_num(besoin_r)], func() -> void: _do_voyage_inter(body, dist))
		return
	_do_voyage_inter(body, dist)

func _do_voyage_inter(body: Dictionary, dist: float) -> void:
	var dep_o := ship_orbite_us
	var arr_o := float(body["orbite"])
	var sk := _post_skills()
	var route_key := "g" if current_system.route == "Route galactique" else ("c" if current_system.route == "Route commerciale" else "x")
	var cfg := {
		"mode": "inter",
		"distance": dist,
		"vitesse": ship.vitesse_croisiere_us_j,
		"route_key": route_key,
		"dep_orbite": dep_o,
		"arr_orbite": arr_o,
		"arr_nom": str(body.get("nom", "?")),
		"p1pi": sk["pi"], "p1na": sk["na"], "p2pi": sk["pi"], "p2na": sk["na"],
		"v1se": sk["se"], "v1ss": sk["ss"], "v2se": sk["se"], "v2ss": sk["ss"],
		"cae": sk["cae"], "ing": sk["ing"], "carto": sk["carto"],
		"dpi": sk["dpi"], "mpi": sk["mpi"], "dna": sk["dna"], "mna": sk["mna"],
		"dse": sk["dse"], "mse": sk["mse"], "dss": sk["dss"], "mss": sk["mss"],
		"dae": sk["dae"], "mae": sk["mae"], "ding": sk["ding"], "ming": sk["ming"],
		"dca": sk["dca"], "mca": sk["mca"],
		"equip": characters.size(),
		"passagers": 0,
		"tonnage": ship.tonnage,
		"radix_reserve": ship.radix_pc,
		"myst": false,
		"pieces": int(ship.cargaison.get("Pièces détachées (1 kg)", 0)),
	}
	var res := TravelSim.simulate(cfg)
	_appliquer_consos(res)
	avancer_jours(int(res["jours_count"]))
	articles_trouves.clear()
	corps_recherche = null
	var sal: int = salaire_jour() * int(res["jours_count"])
	credits = maxi(0, credits - sal)
	if res["arrivee"]:
		ship_body = body
		ship_orbite_us = arr_o
		ship_angle = current_system.angle_corps(body)
		if tabs.current_tab == 1:
			system_map.select_body(body)
		system_map.set_message("Arrivé à %s (orbite %d US)." % [str(body.get("nom", "?")), int(arr_o)])
	elif res["a_sec"]:
		var parc := dist - float(res["restant"])
		var signe := 1.0 if arr_o >= dep_o else -1.0
		ship_orbite_us = dep_o + signe * parc
		ship_body = null
		res["orbite_finale"] = ship_orbite_us
		system_map.set_message("Panne sèche à l'orbite %s US (reste %s US)." % [MAUtils.fmt_num(ship_orbite_us), MAUtils.fmt_num(float(res["restant"]))])
	else:
		system_map.set_message("Voyage interrompu (reste %s US)." % MAUtils.fmt_num(float(res["restant"])))
	_render_journal(res, current_system, sal)
	refresh_all()

func _render_journal(res: Dictionary, dest_sys: StarSystem, sal_total: int, prelude := "") -> void:
	var geo: bool = res["cfg"].get("dep", null) != null
	var hyper: bool = res["cfg"].get("mode", "hyper") == "hyper"
	var unite := "PC" if hyper else "US"
	var bb := ""
	if geo:
		var dep: Vector2i = res["cfg"]["dep"]
		var arr: Vector2i = res["cfg"]["arr"]
		bb = "[b][color=gold]Voyage : %s → %s[/color][/b]\n" % [GalaxyData.coord_label(dep.x, dep.y), GalaxyData.coord_label(arr.x, arr.y)]
	else:
		bb = "[b][color=gold]Voyage interplanétaire : orbite %s US → %s (orbite %s US)[/color][/b]\n" % [MAUtils.fmt_num(float(res["cfg"].get("dep_orbite", 0.0))), str(res["cfg"].get("arr_nom", "?")), MAUtils.fmt_num(float(res["cfg"].get("arr_orbite", 0.0)))]
	bb += "Distance : %s %s · Vitesse : %d %s/j · Route : %s (péril %s/jour)\n" % [MAUtils.fmt_num(float(res["cfg"]["distance"])), unite, int(res["cfg"]["vitesse"]), unite, dest_sys.route, {"g": "1/8", "c": "1/4"}.get(res["cfg"]["route_key"], "1/2")]
	if hyper and res["saut"] != null:
		var s = res["saut"]
		bb += "Calcul du saut : Pilote %d, Navigation +%d (%s) : %d tentative(s) = %s, %d succès excédentaire(s) retranché(s) du premier jet de péril.\n" % [s["pilote"], s["na"], "TD" if s["mode"] == "TD" else "normal", s["essais"], TravelSim.heure_txt(s["heures"]), s["exc"]]
	elif hyper:
		bb += "Calcul du saut : aucun Pilote avec Navigation à bord — saut non simulé.\n"
	if prelude != "":
		bb += "[color=cyan]" + prelude + "[/color]\n"
	for j in res["jours"]:
		bb += "\n[b]Jour %d[/b] (quart %d) :\n" % [j["num"], j["actif"]]
		for l in j["lignes"]:
			bb += "  " + str(l) + "\n"
		if j.get("arrivee", false):
			bb += "  [color=7bed9f][b]ARRIVÉE à destination[/b][/color]\n"
	var T: Dictionary = res["resume"]
	bb += "\n[b]Résumé du voyage[/b]\n"
	if res["arrivee"]:
		bb += "[color=7bed9f]Arrivé en %d jour(s) (%s de vol le dernier jour).[/color]\n" % [res["jours_count"], TravelSim.heure_txt(res["heures_fin"])]
	elif res["a_sec"]:
		if geo and res["case_finale"] != null:
			bb += "[color=ff5544]Panne sèche le jour %d[/color] — position relevée : %s.\n" % [res["jour_sec"], GalaxyData.coord_label(res["case_finale"].x, res["case_finale"].y)]
		else:
			bb += "[color=ff5544]Panne sèche le jour %d[/color] — arrêt à l'orbite %s US.\n" % [res["jour_sec"], MAUtils.fmt_num(float(res.get("orbite_finale", 0.0)))]
	else:
		bb += "Voyage interrompu après %d jour(s), reste %s %s.\n" % [res["jours_count"], MAUtils.fmt_num(res["restant"]), unite]
	bb += "Périls : %d (%d évités, %d subis) · Pannes : %d (%d réparées) · Retards : %d · Relevés : %d\n" % [T["perils"].size(), T["evites"], T["subis"], T["pannes"], T["reparees"], T["retards"], T["releves"]]
	if T["degats"].size() > 0:
		bb += "Dégâts subis : " + " ; ".join(T["degats"]) + "\n"
	if T["majeurs"].size() > 0:
		bb += "Événements majeurs : " + " ; ".join(T["majeurs"]) + "\n"
	bb += "Radix consommé : %s PC (réserve restante : %s / %s PC) · Nourriture consommée : %s kg (reste %s kg)\n" % [MAUtils.fmt_num(T["radix_pc"]), MAUtils.fmt_int(ship.radix_pc), MAUtils.fmt_int(ship.autonomie_pc), MAUtils.fmt_num(int(T["rations"]) * 0.3), MAUtils.fmt_num(nourriture_kg())]
	if int(T.get("repas_utilises", 0)) > 0:
		bb += "Repas consommés en priorité comme nourriture : %d (reste %s).\n" % [int(T["repas_utilises"]), MAUtils.fmt_int(int(ship.cargaison.get("Repas", 0)))]
	if int(T["rations"]) > 0 and nourriture_kg() <= 0.001:
		bb += "[color=ff5544]Famine à bord : la nourriture est épuisée ![/color]\n"
	if int(T.get("famine_jours", 0)) > 0:
		bb += "[color=ff5544]Privation : %d jour(s) sans manger — 3L par personne et par jour (ignore la protection).[/color]\n" % int(T["famine_jours"])
		for s in T.get("sante_famine", []):
			bb += "  %s : %d → %d PV\n" % [s["nom"], s["avant"], s["apres"]]
	var soins: Array = T.get("sante_soins", [])
	if soins.size() > 0:
		bb += "[color=7bed9f]Guérison naturelle (personnages sans poste, test d'Athlétisme) :[/color]\n"
		for s in soins:
			bb += "  %s : %d → %d PV\n" % [s["nom"], s["avant"], s["apres"]]
	bb += "Salaires de l'équipage : %d €/jour × %d jour(s) = %s € — crédits restants : %s €\n" % [salaire_jour(), res["jours_count"], MAUtils.fmt_int(sal_total), MAUtils.fmt_int(credits)]
	if int(T.get("pieces_used", 0)) > 0:
		bb += "Pièces détachées consommées (réparations) : %d — reste en soute : %s\n" % [int(T["pieces_used"]), MAUtils.fmt_int(int(ship.cargaison.get("Pièces détachées (1 kg)", 0)))]
	bb += "Bonus de pilotage gagnés : +%s PC\n" % MAUtils.fmt_num(T["bonus"])
	journal.text = bb

func _on_recruit_found(c: Character) -> void:
	avancer_heure(1)
	recruit_panel.show_recrue(c)
	refresh_all()
	recruit_panel.set_message("Recrue trouvée (1 h) — calendrier : %s, %d h · %d jour(s) écoulé(s)." % [MAUtils.galdate(jours_ecoules), heure_jour, jours_ecoules])

func _on_recruit_hired(c: Character) -> void:
	if not peut_recruter():
		recruit_panel.set_message("Recrutement impossible ici : il faut un astroport (même rudimentaire) sur le corps — planète habitée ou station.")
		return
	if characters.size() >= ship.passagers_max:
		recruit_panel.set_message("Le vaisseau est plein (%d/%d)." % [characters.size(), ship.passagers_max])
		return
	if credits < c.prix_recrutement:
		recruit_panel.set_message("Crédits insuffisants (%s € requis)." % MAUtils.fmt_int(c.prix_recrutement))
		return
	credits -= c.prix_recrutement
	c.post_index = -1
	characters.append(c)
	make_token(c)
	if captain == null:
		captain = c
	recruit_panel.clear_recrue()
	recruit_panel.set_message("%s rejoint l'équipage pour %s € (salaire %d €/jour). Premier personnage = capitaine." % [c.nom, MAUtils.fmt_int(c.prix_recrutement), c.prix_journalier])
	refresh_all()

func refresh_all() -> void:
	calendar_label.text = "Calendrier galactique : %s · %d h · année %s" % [MAUtils.galdate(jours_ecoules), heure_jour, MAUtils.fmt_int(MAUtils.annee_galactique(jours_ecoules))]
	jours_label.text = "Jours écoulés depuis le premier jour : %d" % jours_ecoules
	ship_name_label.text = "%s (%s)" % [ship.nom, ship.modele]
	pos_label.text = "Position : %s (%s)" % [GalaxyData.coord_label(current_pos.x, current_pos.y), GalaxyData.coord_text(current_pos.x, current_pos.y)]
	refresh_ship_health()
	radix_label.text = "Radix : %s / %s PC" % [MAUtils.fmt_int(ship.radix_pc), MAUtils.fmt_int(ship.autonomie_pc)]
	var rd: float = rations_dispo()
	var besoin: float = rations_necessaires()
	rations_label.text = "Nourriture en soute : %s kg (besoin : %s kg · 300 g/pers/jour)" % [MAUtils.fmt_num(rd), MAUtils.fmt_num(besoin)]
	if rd <= 0:
		rations_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))
	elif rd < besoin:
		rations_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.3))
	else:
		rations_label.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	credits_label.text = "Crédits : %s €" % MAUtils.fmt_int(credits)
	captain_label.text = "Capitaine : %s" % (captain.nom if captain != null else "—")
	for c in characters:
		if char_tokens.has(c):
			char_tokens[c].is_captain = c == captain
			char_tokens[c].refresh_name()
			char_tokens[c].refresh_health()
	rebuild_posts()
	crew_panel.set_characters(characters, captain)
	ship_panel.set_ship(ship)
	_update_system_tab()
	galaxy_map.current_pos = current_pos
	galaxy_map.queue_redraw()
	for h in hubs_3d:
		h.sync_externe(current_pos, game_seed, ship_body, _map_seed())
	_appliquer_visibilite_3d()
	travel_info_label.text = "Radix : %s / %s PC · Vitesse : %d PC/j" % [MAUtils.fmt_int(ship.radix_pc), MAUtils.fmt_int(ship.autonomie_pc), ship.vitesse_hyper_pc_j]
	var dk := docked()
	var pc := peut_commercer()
	if corps_recherche != null and corps_recherche != ship_body:
		articles_trouves.clear()
		corps_recherche = null
	var est_rel: bool = current_system != null and current_system.est_relais
	var items: Array
	var titre: String
	var sys_nom: String = current_system.nom if current_system != null else "?"
	if est_rel and pc:
		items = ShopTables.MARCHANDISES
		titre = "Commerce — station-relais %s (comptoir OCG : marchandises, tarifs fixes, GdM p125)" % sys_nom
	elif pc:
		items = []
		for nom in articles_trouves.keys():
			var it: Variant = ShopTables.find_catalogue(nom)
			if it == null:
				it = ShopTables.find_marchandise(nom)
			if it != null:
				items.append(it)
		titre = "Commerce — planète %s (marchandises MdJ p233 ; %d marchandise(s) trouvée(s))" % [sys_nom, articles_trouves.size()]
	else:
		items = []
		titre = "Commerce — %s (pas d'astroport sur ce corps)" % sys_nom
	_update_info_label()
	_update_buttons()
	shop_panel.set_catalog(items, titre, credits, soute_used(), ship.soute, pc, cours_txt(), cours_actuel(), est_rel, ship.cargaison)
	ship_panel.set_context(cours_actuel(), pc, radix_unit_price())
