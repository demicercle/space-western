class_name CorpsStellaire3D
extends Node3D

static var corps_a_voir: Dictionary = {}
static var graine_a_voir := -1

const GLYPHES := {
	"Astroport": "▲", "Mégalopole": "■", "Ville": "■", "Village": "□", "Colonie": "▫",
	"Crique": "◇", "Ruines": "✕", "Décharge": "▽", "Champ de bataille": "✖", "Épave": "◔",
}
const COULEUR_SITE := {
	"Astroport": Color(1, 1, 1), "Mégalopole": Color(1, 1, 1), "Ville": Color(0.9, 0.9, 0.9),
	"Village": Color(0.8, 0.8, 0.85), "Colonie": Color(0.7, 0.7, 0.8), "Crique": Color(0.55, 0.8, 1.0),
	"Ruines": Color(1.0, 0.45, 0.4), "Décharge": Color(0.95, 0.75, 0.25),
	"Champ de bataille": Color(1.0, 0.3, 0.3), "Épave": Color(0.75, 0.78, 0.85),
}
const TAILLE_SITE := {
	"Astroport": 0.10, "Mégalopole": 0.11, "Ville": 0.085, "Village": 0.06, "Colonie": 0.045,
	"Crique": 0.05, "Ruines": 0.07, "Décharge": 0.07, "Champ de bataille": 0.07, "Épave": 0.075,
}

var corps: Dictionary = {}
var map: Dictionary = {}
var graine := 0
var rayon3d := 5.0
var _max_r := 1.0
var _idx_par_case := {}
var _dirs_sites := {}

var body_pivot: Node3D
var mesh_inst: MeshInstance3D
var coque_atmo: MeshInstance3D = null
var orbit: Node3D
var cam: Camera3D
var yaw := 0.7
var pitch := 0.45
var dist_f := 2.8
var auto_rotate := true
var selected_poi := -1

var ui: CanvasLayer
var title_label: Label
var info_label: RichTextLabel
var legend_label: Label
var poi_label: Label
var seed_label: Label
var choix_corps: OptionButton
var rot_check: CheckButton

func _ready() -> void:
	_build_environment()
	_build_camera()
	_build_ui()
	var sys := FixedSystems.exxalia()
	var b: Dictionary = corps_a_voir
	if b.is_empty():
		b = sys.corps[1]
	for i in sys.corps.size():
		choix_corps.add_item(str(sys.corps[i].get("nom", "?")), i)
		if str(b.get("nom", "")) == str(sys.corps[i].get("nom", "")):
			choix_corps.select(i)
	if choix_corps.selected < 0:
		choix_corps.select(1)
	graine = graine_a_voir if graine_a_voir >= 0 else int(hash(str(b.get("nom", "?")) + "|3d"))
	_definir_corps(b, graine)

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.016, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.38, 0.48)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Soleil"
	sun.rotation = Vector3(-0.7, -0.9, 0.0)
	sun.light_energy = 1.4
	add_child(sun)

func _build_camera() -> void:
	body_pivot = Node3D.new()
	body_pivot.name = "CorpsPivot"
	add_child(body_pivot)
	orbit = Node3D.new()
	orbit.name = "Orbit"
	add_child(orbit)
	cam = Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 55.0
	cam.near = 0.05
	cam.far = 5000.0
	cam.current = true
	orbit.add_child(cam)
	_apply_camera()

func _apply_camera() -> void:
	if orbit == null or cam == null:
		return
	orbit.rotation = Vector3(pitch, yaw, 0.0)
	cam.position = Vector3(0, 0, dist_f * rayon3d)

func _definir_corps(b: Dictionary, g: int) -> void:
	corps = b
	graine = g
	map = PlanetMap.generer(corps, graine)
	corps["planet_map"] = map
	rayon3d = clampf(PlanetMap.parse_diametre(corps.get("diametre", "10 K")), 0.5, 99.0) * 0.5
	_max_r = 1.0
	_idx_par_case.clear()
	_dirs_sites.clear()
	var s := float(map["taille"])
	for i in map["cells"].size():
		var c: Vector2i = map["cells"][i]
		_idx_par_case[c] = i
		_max_r = maxf(_max_r, PlanetMap.hex_centre(c, s).length())
	_construire_sphere()
	_placer_marqueurs()
	_apply_camera()
	_maj_ui()

func _dir_case(i: int) -> Vector3:
	var s := float(map["taille"])
	var p := PlanetMap.hex_centre(map["cells"][i], s)
	var phi := clampf(p.length() / _max_r, 0.0, 1.0) * PI
	var theta := atan2(p.y, p.x)
	return Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))

func _case_depuis_dir(dir: Vector3) -> int:
	var d := dir.normalized()
	var phi := acos(clampf(d.y, -1.0, 1.0))
	var theta := atan2(d.z, d.x)
	var r := phi / PI * _max_r
	var p := Vector2(cos(theta), sin(theta)) * r
	var s := float(map["taille"])
	var rf := p.y / (1.5 * s)
	var qf := p.x / (sqrt(3.0) * s) - rf / 2.0
	var c := _arrondir_hex(qf, rf)
	if _idx_par_case.has(c):
		return _idx_par_case[c]
	var best := -1
	var bestd := 1.0e9
	for i in map["cells"].size():
		var dc := (PlanetMap.hex_centre(map["cells"][i], s) - p).length()
		if dc < bestd:
			bestd = dc
			best = i
	return best

static func _arrondir_hex(qf: float, rf: float) -> Vector2i:
	var sf := -qf - rf
	var q := int(round(qf))
	var r := int(round(rf))
	var s := int(round(sf))
	var dq := absf(q - qf)
	var dr := absf(r - rf)
	var ds := absf(s - sf)
	if dq > dr and dq > ds:
		q = -r - s
	elif dr > ds:
		r = -q - s
	return Vector2i(q, r)

func _mat_site(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.7
	m.roughness = 0.6
	return m

func _construire_sphere() -> void:
	for ch in body_pivot.get_children():
		body_pivot.remove_child(ch)
		ch.queue_free()
	mesh_inst = null
	coque_atmo = null
	var type := str(corps.get("type", "planète"))
	var sm := SphereMesh.new()
	sm.radius = rayon3d
	sm.height = rayon3d * 2.0
	sm.radial_segments = 128
	sm.rings = 64
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	var envs: Array = map["envs"]
	for i in verts.size():
		var idx := _case_depuis_dir(verts[i].normalized())
		if idx >= 0 and idx < envs.size():
			cols[i] = PlanetMap.couleur_case(str(envs[idx]))
		else:
			cols[i] = Color(0.5, 0.5, 0.55)
	arr[Mesh.ARRAY_COLOR] = cols
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh_inst = MeshInstance3D.new()
	mesh_inst.name = "Corps"
	mesh_inst.mesh = am
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	if type == "station":
		mat.metallic = 0.7
		mat.roughness = 0.35
	if type == "étoile":
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.8, 0.4)
		mat.emission_energy_multiplier = 2.0
		mat.albedo_color = Color(1.0, 0.85, 0.5)
	mesh_inst.material_override = mat
	body_pivot.add_child(mesh_inst)
	if type == "planète" and str(corps.get("atmosphere", "")) == "respirable":
		var sm2 := SphereMesh.new()
		sm2.radius = rayon3d * 1.035
		sm2.height = rayon3d * 2.07
		sm2.radial_segments = 64
		sm2.rings = 32
		coque_atmo = MeshInstance3D.new()
		coque_atmo.name = "Atmosphere"
		coque_atmo.mesh = sm2
		var m2 := StandardMaterial3D.new()
		m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m2.albedo_color = Color(0.45, 0.65, 1.0, 0.13)
		m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m2.cull_mode = BaseMaterial3D.CULL_DISABLED
		coque_atmo.material_override = m2
		body_pivot.add_child(coque_atmo)

func _placer_marqueurs() -> void:
	selected_poi = -1
	var sites: Dictionary = map["sites"]
	for idx in sites.keys():
		var t := str(sites[idx])
		var i := int(idx)
		var dir := _dir_case(i)
		_dirs_sites[i] = dir
		var pos := dir * rayon3d * 1.012
		var up := Vector3(1, 0, 0) if absf(dir.y) > 0.99 else Vector3(0, 1, 0)
		var mk := Node3D.new()
		mk.name = "POI_" + t
		mk.transform = Transform3D(Basis.looking_at(-dir, up), pos)
		var g := float(TAILLE_SITE.get(t, 0.07)) * rayon3d
		var col: Color = COULEUR_SITE.get(t, Color(1, 1, 1))
		var mi := MeshInstance3D.new()
		match t:
			"Astroport":
				var cy := CylinderMesh.new()
				cy.top_radius = 0.0
				cy.bottom_radius = g
				cy.height = g * 1.7
				cy.radial_segments = 3
				mi.mesh = cy
			"Crique":
				var sp := SphereMesh.new()
				sp.radius = g * 0.55
				sp.height = g * 1.1
				mi.mesh = sp
			"Ruines", "Champ de bataille":
				var b1 := BoxMesh.new()
				b1.size = Vector3(g * 1.5, g * 0.3, g * 0.3)
				mi.mesh = b1
				var mi2 := MeshInstance3D.new()
				var b2 := BoxMesh.new()
				b2.size = Vector3(g * 0.3, g * 1.5, g * 0.3)
				mi2.mesh = b2
				mi2.material_override = _mat_site(col)
				mk.add_child(mi2)
			_:
				var b := BoxMesh.new()
				b.size = Vector3(g, g, g * 0.35)
				mi.mesh = b
		mi.material_override = _mat_site(col)
		mk.add_child(mi)
		var lb := Label3D.new()
		lb.text = "%s %s" % [str(GLYPHES.get(t, "?")), t]
		lb.position = Vector3(0, g * 0.9, g * 0.6)
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.pixel_size = 0.004
		lb.font_size = 64
		lb.modulate = Color(1.0, 0.95, 0.6)
		lb.outline_size = 10
		lb.outline_modulate = Color(0, 0, 0, 0.85)
		mk.add_child(lb)
		body_pivot.add_child(mk)

func _poi_depuis_direction(dir: Vector3) -> int:
	var d := dir.normalized()
	var best := -1
	var bestdot := 0.985
	for idx in _dirs_sites.keys():
		var dot := d.dot(_dirs_sites[idx])
		if dot > bestdot:
			bestdot = dot
			best = int(idx)
	return best

func selectionner_poi(idx: int) -> void:
	selected_poi = idx
	if idx < 0 or not map["sites"].has(idx):
		poi_label.text = "Aucun point d'intérêt sélectionné."
		return
	var t := str(map["sites"][idx])
	var i := int(idx)
	var env := str(map["envs"][i]) if i < map["envs"].size() else "?"
	poi_label.text = "Site : %s %s · case %s · environnement : %s" % [str(GLYPHES.get(t, "?")), t, PlanetMap.coord_case(map, i), PlanetMap.libelle_env(env)]

func _maj_ui() -> void:
	if ui == null:
		return
	title_label.text = "Corps céleste 3D — %s" % str(corps.get("nom", "?"))
	seed_label.text = "Graine : %d · coordonnées %s · %d cases · rayon 3D : %s" % [graine, str(map.get("coord", "?")), int(map.get("cases", 0)), MAUtils.fmt_num(rayon3d)]
	var cles := ["type", "classe", "diametre", "atmosphere", "environnement", "temperature", "gravite", "eau", "habitee", "population", "niveau_techno", "gouvernement", "commerce", "cours", "astroport", "securite", "systeme_orbital", "couleur", "description"]
	var lignes: Array = []
	for k in cles:
		if corps.has(k):
			lignes.append("[b]%s[/b] : %s" % [k, str(corps[k])])
	info_label.text = String.chr(10).join(lignes)
	var counts := {}
	for v in map["sites"].values():
		var t := str(v)
		counts[t] = int(counts.get(t, 0)) + 1
	var keys: Array = counts.keys()
	keys.sort()
	var parts: Array = []
	for k in keys:
		parts.append("%s %s ×%d" % [str(GLYPHES.get(k, "?")), str(k), int(counts[k])])
	legend_label.text = "Points d'intérêt : " + (", ".join(parts) if not parts.is_empty() else "aucun")
	poi_label.text = "Cliquez sur un marqueur pour afficher ses caractéristiques."

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(12, 12)
	ui.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	panel.add_child(vb)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 18)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	vb.add_child(title_label)
	info_label = RichTextLabel.new()
	info_label.bbcode_enabled = true
	info_label.fit_content = true
	info_label.custom_minimum_size = Vector2(440, 0)
	info_label.add_theme_font_size_override("normal_font_size", 13)
	vb.add_child(info_label)
	legend_label = Label.new()
	legend_label.add_theme_font_size_override("font_size", 12)
	legend_label.add_theme_color_override("font_color", Color(0.75, 0.9, 0.75))
	legend_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend_label.custom_minimum_size = Vector2(440, 0)
	vb.add_child(legend_label)
	poi_label = Label.new()
	poi_label.add_theme_font_size_override("font_size", 13)
	poi_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	poi_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	poi_label.custom_minimum_size = Vector2(440, 0)
	vb.add_child(poi_label)
	seed_label = Label.new()
	seed_label.add_theme_font_size_override("font_size", 12)
	seed_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	vb.add_child(seed_label)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hb.position = Vector2(12, -48)
	ui.add_child(hb)
	var retour := Button.new()
	retour.text = "« Retour au jeu"
	retour.pressed.connect(_on_retour)
	hb.add_child(retour)
	choix_corps = OptionButton.new()
	choix_corps.item_selected.connect(_on_choix_corps)
	hb.add_child(choix_corps)
	var ng := Button.new()
	ng.text = "Nouvelle graine"
	ng.pressed.connect(_on_nouvelle_graine)
	hb.add_child(ng)
	rot_check = CheckButton.new()
	rot_check.text = "Rotation auto"
	rot_check.button_pressed = true
	rot_check.toggled.connect(func(on: bool) -> void: auto_rotate = on)
	hb.add_child(rot_check)
	var hint := Label.new()
	hint.text = "Clic gauche glissé : orbiter · Molette : zoom · Clic sur un marqueur : infos · R : rotation auto · Échap : retour"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	hb.add_child(hint)

func _on_retour() -> void:
	get_tree().change_scene_to_file("res://main.tscn")

func _on_nouvelle_graine() -> void:
	_definir_corps(corps, randi())

func _on_choix_corps(index: int) -> void:
	var sys := FixedSystems.exxalia()
	if index >= 0 and index < sys.corps.size():
		_definir_corps(sys.corps[index], graine)

func _orbit(dx: float, dy: float) -> void:
	yaw += dx
	pitch = clampf(pitch + dy, -1.45, 1.45)
	_apply_camera()

func _zoom(f: float) -> void:
	dist_f = clampf(dist_f * f, 1.35, 12.0)
	_apply_camera()

func _clic_souris(pos: Vector2) -> void:
	if cam == null:
		return
	var from := cam.project_ray_origin(pos)
	var to := from + cam.project_ray_normal(pos) * (dist_f * rayon3d * 4.0)
	selectionner_poi(_poi_depuis_direction((to - from).normalized()))

func _process(delta: float) -> void:
	if auto_rotate and body_pivot != null:
		body_pivot.rotation.y += delta * 0.1
	_apply_camera()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT != 0:
			_orbit(-mm.relative.x * 0.005, -mm.relative.y * 0.005)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom(0.88)
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(1.14)
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				_clic_souris(mb.position)
				get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_ESCAPE:
			_on_retour()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_R:
			auto_rotate = not auto_rotate
			rot_check.button_pressed = auto_rotate
			get_viewport().set_input_as_handled()
