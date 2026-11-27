class_name SystemeStellaire3D
extends Node3D

const ECHELLE_US := 2.0
const RAYON_ETOILE := 2.2
const RAYON_MAX_CORPS_AFFICHE := 8.0
const COULEUR_ETOILE := {
	"naine jaune": Color(1.0, 0.85, 0.4),
	"naine rouge": Color(1.0, 0.45, 0.3),
	"géante rouge": Color(1.0, 0.35, 0.25),
	"étoile binaire": Color(0.9, 0.95, 1.0),
	"étoile variable": Color(1.0, 0.7, 0.9),
}
const RAYON_CORPS := {"géante gazeuse": 3.0, "station": 1.6, "planétoïde": 1.0}

var sys: Variant = null
var mode := "systeme"
var corps_selectionne: Dictionary = {}
var corps3d: CorpsStellaire3D = null
var rayon_affiche := 1.0
var cible := Vector3.ZERO
var rayon_systeme := 96.0
var marker_nodes: Array = []
var torus_selection: MeshInstance3D = null
var anneaux: Array = []
var vaisseau_node: Node3D = null
var system_root: Node3D
var orbit: Node3D
var cam: Camera3D
var yaw := 0.9
var pitch := 0.55
var dist_sys := 1.6
var dist_corps := 3.0
var auto_rotate := true

var ui: CanvasLayer
var title_label: Label
var info_label: RichTextLabel
var mode_label: Label
var poi_label: Label
var seed_label: Label
var choix_corps: OptionButton

func _ready() -> void:
	_build_environment()
	_build_camera()
	_build_ui()
	var s: Variant = Nav3D.systeme
	if s == null:
		s = FixedSystems.exxalia()
	_definir_systeme(s)
	if not Nav3D.corps.is_empty():
		var idx := -1
		for i in sys.corps.size():
			if str(sys.corps[i].get("nom", "")) == str(Nav3D.corps.get("nom", "")):
				idx = i
		if idx >= 0:
			selectionner_corps(idx)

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
	system_root = Node3D.new()
	system_root.name = "SystemRoot"
	add_child(system_root)
	orbit = Node3D.new()
	orbit.name = "Orbit"
	add_child(orbit)
	cam = Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 55.0
	cam.near = 0.1
	cam.far = 5000.0
	cam.current = true
	orbit.add_child(cam)
	_apply_camera()

func _apply_camera() -> void:
	if orbit == null or cam == null:
		return
	orbit.position = cible
	orbit.rotation = Vector3(pitch, yaw, 0.0)
	var base := rayon_systeme if mode == "systeme" else rayon_affiche
	var df := dist_sys if mode == "systeme" else dist_corps
	cam.position = Vector3(0, 0, df * base)

func _definir_systeme(s: Variant) -> void:
	sys = s
	for ch in system_root.get_children():
		system_root.remove_child(ch)
		ch.queue_free()
	marker_nodes.clear()
	vaisseau_node = null
	if corps3d != null:
		remove_child(corps3d)
		corps3d.queue_free()
		corps3d = null
	mode = "systeme"
	corps_selectionne = {}
	rayon_systeme = maxf(10.0, float(sys.limite) * ECHELLE_US)
	_construire_etoile()
	_construire_anneaux()
	_construire_corps()
	_construire_vaisseau()
	_remplir_choix_corps()
	cible = Vector3.ZERO
	dist_sys = 1.6
	_apply_camera()
	_maj_ui()

func _construire_etoile() -> void:
	var col: Color = COULEUR_ETOILE.get(str(sys.etoile), Color(1.0, 0.85, 0.4))
	var sm := SphereMesh.new()
	sm.radius = RAYON_ETOILE
	sm.height = RAYON_ETOILE * 2.0
	sm.radial_segments = 48
	sm.rings = 24
	var mi := MeshInstance3D.new()
	mi.name = "Etoile"
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.5
	mi.material_override = mat
	system_root.add_child(mi)
	var halo := SphereMesh.new()
	halo.radius = RAYON_ETOILE * 1.5
	halo.height = RAYON_ETOILE * 3.0
	var mi2 := MeshInstance3D.new()
	mi2.name = "Halo"
	mi2.mesh = halo
	var m2 := StandardMaterial3D.new()
	m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m2.albedo_color = Color(col.r, col.g, col.b, 0.18)
	m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m2.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi2.material_override = m2
	system_root.add_child(mi2)
	var lb := Label3D.new()
	lb.text = "%s (%s, %s)" % [str(sys.nom), str(sys.etoile), str(sys.diam_etoile)]
	lb.position = Vector3(0, RAYON_ETOILE * 1.8, 0)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.pixel_size = 0.01
	lb.font_size = 64
	lb.modulate = Color(1, 0.95, 0.8)
	system_root.add_child(lb)

func _anneau(r: float, col: Color, segments: int) -> MeshInstance3D:
	var pts := PackedVector3Array()
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		pts.append(Vector3(cos(a0) * r, 0.0, sin(a0) * r))
		pts.append(Vector3(cos(a1) * r, 0.0, sin(a1) * r))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	return mi

func _construire_anneaux() -> void:
	anneaux.clear()
	for c in sys.corps:
		var a1 := _anneau(float(c["orbite"]) * ECHELLE_US, Color(1, 1, 1, 0.12), 96)
		system_root.add_child(a1)
		anneaux.append(a1)
	if sys.ceinture != null:
		var a2 := _anneau(float(sys.ceinture["orbite"]) * ECHELLE_US, Color(0.8, 0.75, 0.6, 0.5), 128)
		system_root.add_child(a2)
		anneaux.append(a2)

func _rayon_corps_2d(c: Dictionary) -> float:
	return RAYON_CORPS.get(str(c.get("type", "planète")), 1.3)

func _pos_corps(c: Dictionary) -> Vector3:
	var a: float = sys.angle_corps(c)
	var r := float(c["orbite"]) * ECHELLE_US
	return Vector3(cos(a) * r, 0.0, sin(a) * r)

func _couleur_corps(c: Dictionary) -> Color:
	return MAUtils.hex_color(SystemTables.COULEURS.get(str(c.get("couleur", "")), "#a8d8ea"))

func _construire_corps() -> void:
	for c in sys.corps:
		var br := _rayon_corps_2d(c)
		var node := Node3D.new()
		node.name = "Corps_" + str(c.get("nom", "?"))
		node.position = _pos_corps(c)
		var mi := MeshInstance3D.new()
		if str(c.get("type", "")) == "station":
			var b := BoxMesh.new()
			b.size = Vector3(br, br, br) * 1.6
			mi.mesh = b
		else:
			var sp := SphereMesh.new()
			sp.radius = br
			sp.height = br * 2.0
			sp.radial_segments = 24
			sp.rings = 12
			mi.mesh = sp
		var mat := StandardMaterial3D.new()
		var col := _couleur_corps(c)
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.25
		mat.roughness = 0.8
		mi.material_override = mat
		node.add_child(mi)
		var lb := Label3D.new()
		lb.text = "%s (orbite %s US)" % [str(c.get("nom", "?")), MAUtils.fmt_num(float(c["orbite"]))]
		lb.position = Vector3(0, br + 0.8, 0)
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.pixel_size = 0.008
		lb.font_size = 64
		lb.modulate = Color(0.9, 0.92, 0.98, 0.95)
		node.add_child(lb)
		system_root.add_child(node)
		marker_nodes.append(node)
	torus_selection = MeshInstance3D.new()
	torus_selection.name = "Selection"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.0
	tm.outer_radius = 1.15
	tm.rings = 48
	tm.ring_segments = 12
	torus_selection.mesh = tm
	var msel := StandardMaterial3D.new()
	msel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	msel.albedo_color = Color(1.0, 0.85, 0.3)
	msel.emission_enabled = true
	msel.emission = Color(1.0, 0.85, 0.3)
	msel.emission_energy_multiplier = 1.5
	torus_selection.material_override = msel
	torus_selection.visible = false
	system_root.add_child(torus_selection)

func _construire_vaisseau() -> void:
	if vaisseau_node != null:
		system_root.remove_child(vaisseau_node)
		vaisseau_node.queue_free()
		vaisseau_node = null
	if Nav3D.vaisseau_orbite < 0.0:
		return
	vaisseau_node = Node3D.new()
	vaisseau_node.name = "Vaisseau"
	var r := Nav3D.vaisseau_orbite * ECHELLE_US
	vaisseau_node.position = Vector3(cos(Nav3D.vaisseau_angle) * r, 0.0, sin(Nav3D.vaisseau_angle) * r)
	var col := Color(1.0, 0.25, 0.2)
	for rot in [0.0, PI / 2.0]:
		var b := BoxMesh.new()
		b.size = Vector3(1.4, 0.12, 0.12)
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.rotation.z = rot
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.2
		mi.material_override = mat
		vaisseau_node.add_child(mi)
	var lb := Label3D.new()
	lb.text = "Vaisseau (%s US)" % MAUtils.fmt_num(Nav3D.vaisseau_orbite)
	lb.position = Vector3(0, 1.2, 0)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.pixel_size = 0.008
	lb.font_size = 64
	lb.modulate = Color(1.0, 0.45, 0.4)
	vaisseau_node.add_child(lb)
	system_root.add_child(vaisseau_node)
	if Nav3D.vaisseau_body != null and sys.corps.has(Nav3D.vaisseau_body):
		var idx: int = sys.corps.find(Nav3D.vaisseau_body)
		if idx >= 0 and idx < marker_nodes.size():
			var t := MeshInstance3D.new()
			var tm := TorusMesh.new()
			var br := _rayon_corps_2d(sys.corps[idx])
			tm.inner_radius = br + 0.5
			tm.outer_radius = br + 0.65
			t.mesh = tm
			var mm := StandardMaterial3D.new()
			mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mm.albedo_color = Color(1, 1, 1, 0.8)
			t.material_override = mm
			marker_nodes[idx].add_child(t)

func _graine_corps(c: Dictionary) -> int:
	return int(hash("%s|%s|%s" % [str(sys.nom), str(sys.quad_x), str(c.get("nom", "?"))]))

func selectionner_corps(idx: int) -> void:
	if idx < 0 or idx >= sys.corps.size():
		return
	corps_selectionne = sys.corps[idx]
	if corps3d != null:
		remove_child(corps3d)
		corps3d.queue_free()
		corps3d = null
	Nav3D.mode_integre = true
	Nav3D.corps = corps_selectionne
	Nav3D.graine = _graine_corps(corps_selectionne)
	corps3d = load("res://corps_stellaire_3d.tscn").instantiate()
	corps3d.poi_selected.connect(_on_poi_selected)
	add_child(corps3d)
	corps3d.position = _pos_corps(corps_selectionne)
	var sc := minf(1.0, RAYON_MAX_CORPS_AFFICHE / maxf(1.0, corps3d.rayon3d))
	corps3d.scale = Vector3(sc, sc, sc)
	rayon_affiche = corps3d.rayon3d * sc
	mode = "corps"
	cible = corps3d.position
	dist_corps = 3.0
	if torus_selection != null:
		torus_selection.visible = true
		torus_selection.position = _pos_corps(corps_selectionne)
		var br := _rayon_corps_2d(corps_selectionne)
		torus_selection.scale = Vector3.ONE * ((br + 0.7) / 1.075)
	if choix_corps.item_count > idx + 1:
		choix_corps.select(idx + 1)
	_apply_camera()
	_maj_ui()

func vue_systeme() -> void:
	mode = "systeme"
	corps_selectionne = {}
	if corps3d != null:
		corps3d.visible = false
	if torus_selection != null:
		torus_selection.visible = false
	if choix_corps.item_count > 0:
		choix_corps.select(0)
	cible = Vector3.ZERO
	_apply_camera()
	_maj_ui()

func _corps_le_plus_proche(dir: Vector3, depuis: Vector3) -> int:
	var best := -1
	var bestdot := 0.985
	var d0 := dir.normalized()
	for i in sys.corps.size():
		var d := (_pos_corps(sys.corps[i]) - depuis).normalized()
		var dot := d0.dot(d)
		if dot > bestdot:
			bestdot = dot
			best = i
	return best

static func _distance_ray_point(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.dot(ab)), 0.0, 1.0)
	return (a + ab * t - p).length()

func _poi_depuis_ray(dir: Vector3) -> int:
	if corps3d == null or corps3d.body_pivot == null:
		return -1
	var bp := corps3d.body_pivot
	var p0 := bp.to_local(cible)
	var p1 := bp.to_local(cible + dir * 100.0)
	return corps3d._poi_depuis_direction((p1 - p0).normalized())

func _on_poi_selected(info: String) -> void:
	poi_label.text = info

func _clic_souris(pos: Vector2) -> void:
	if cam == null:
		return
	var from := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	if mode == "systeme":
		var idx := _corps_le_plus_proche(dir, from)
		if idx >= 0:
			selectionner_corps(idx)
	else:
		var d := _distance_ray_point(from, from + dir * 2000.0, cible)
		if d < rayon_affiche * 1.15:
			if corps3d != null:
				corps3d.selectionner_poi(_poi_depuis_ray(dir))
		else:
			vue_systeme()

func _remplir_choix_corps() -> void:
	choix_corps.clear()
	choix_corps.add_item("— système complet —", 0)
	for i in sys.corps.size():
		choix_corps.add_item("%s (%s)" % [str(sys.corps[i].get("nom", "?")), str(sys.corps[i].get("type", "?"))], i + 1)
	choix_corps.select(0)

func _on_choix_corps(index: int) -> void:
	if index <= 0:
		vue_systeme()
	else:
		selectionner_corps(index - 1)

func _on_nouveau_systeme() -> void:
	seed(randi())
	var s := StarSystem.generate(GalaxyData.letter_symbol(1 + randi() % 26), randi() % 40, {})
	Nav3D.systeme = s
	Nav3D.corps = {}
	Nav3D.vaisseau_orbite = -1.0
	_definir_systeme(s)

func _on_retour() -> void:
	get_tree().change_scene_to_file(Nav3D.scene_retour)

func _orbit(dx: float, dy: float) -> void:
	yaw += dx
	pitch = clampf(pitch + dy, -1.45, 1.45)
	_apply_camera()

func _zoom(f: float) -> void:
	if mode == "systeme":
		dist_sys = clampf(dist_sys * f, 0.9, 4.0)
	else:
		dist_corps = clampf(dist_corps * f, 1.35, 12.0)
	_apply_camera()

func _maj_ui() -> void:
	if ui == null:
		return
	title_label.text = "Système stellaire 3D — %s (%s %d)" % [str(sys.nom), str(sys.quad_x), int(sys.quad_y)]
	seed_label.text = "Quadrant %s %d · limite de saut %s US · %d corps · %s" % [str(sys.quad_x), int(sys.quad_y), MAUtils.fmt_num(float(sys.limite)), sys.corps.size(), ("vaisseau à %s US" % MAUtils.fmt_num(Nav3D.vaisseau_orbite)) if Nav3D.vaisseau_orbite >= 0.0 else "vaisseau hors système"]
	if mode == "corps" and not corps_selectionne.is_empty():
		mode_label.text = "Niveau de zoom : CORPS SÉLECTIONNÉ — %s (%s, %s) · %d sites" % [str(corps_selectionne.get("nom", "?")), str(corps_selectionne.get("type", "?")), str(corps_selectionne.get("diametre", "?")), int(corps3d.map["sites"].size()) if corps3d != null else 0]
		var cles := ["type", "classe", "diametre", "atmosphere", "environnement", "temperature", "gravite", "eau", "habitee", "population", "niveau_techno", "gouvernement", "commerce", "cours", "astroport", "securite", "systeme_orbital", "couleur", "description"]
		var lignes: Array = []
		for k in cles:
			if corps_selectionne.has(k):
				lignes.append("[b]%s[/b] : %s" % [k, str(corps_selectionne[k])])
		info_label.text = String.chr(10).join(lignes)
	else:
		mode_label.text = "Niveau de zoom : SYSTÈME COMPLET — cliquez sur un corps pour zoomer dessus"
		var cles2 := ["etoile", "diam_etoile", "limite", "nation", "route", "gouvernement", "patrouille", "trafic", "act_solaire"]
		var lignes2: Array = []
		for k in cles2:
			var v: Variant = sys.get(k)
			if v != null and str(v) != "":
				lignes2.append("[b]%s[/b] : %s" % [k, str(v)])
		info_label.text = String.chr(10).join(lignes2)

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
	mode_label = Label.new()
	mode_label.add_theme_font_size_override("font_size", 14)
	mode_label.add_theme_color_override("font_color", Color(0.6, 0.95, 0.7))
	mode_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_label.custom_minimum_size = Vector2(460, 0)
	vb.add_child(mode_label)
	info_label = RichTextLabel.new()
	info_label.bbcode_enabled = true
	info_label.fit_content = true
	info_label.custom_minimum_size = Vector2(460, 0)
	info_label.add_theme_font_size_override("normal_font_size", 13)
	vb.add_child(info_label)
	poi_label = Label.new()
	poi_label.add_theme_font_size_override("font_size", 13)
	poi_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	poi_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	poi_label.custom_minimum_size = Vector2(460, 0)
	vb.add_child(poi_label)
	seed_label = Label.new()
	seed_label.add_theme_font_size_override("font_size", 12)
	seed_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	seed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	seed_label.custom_minimum_size = Vector2(460, 0)
	vb.add_child(seed_label)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hb.position = Vector2(12, -48)
	ui.add_child(hb)
	var retour := Button.new()
	retour.text = "« Retour"
	retour.pressed.connect(_on_retour)
	hb.add_child(retour)
	choix_corps = OptionButton.new()
	choix_corps.item_selected.connect(_on_choix_corps)
	hb.add_child(choix_corps)
	var ns := Button.new()
	ns.text = "Système aléatoire"
	ns.pressed.connect(_on_nouveau_systeme)
	hb.add_child(ns)
	var rot := CheckButton.new()
	rot.text = "Rotation auto"
	rot.button_pressed = true
	rot.toggled.connect(func(on: bool) -> void: auto_rotate = on)
	hb.add_child(rot)
	var hint := Label.new()
	hint.text = "Niveau 1 (système) : clic sur un corps = zoom niveau 2 · Clic gauche glissé : orbite · Molette : zoom · Clic sur un marqueur : infos · Échap : niveau 1 puis retour · R : rotation auto"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	hb.add_child(hint)

func _process(delta: float) -> void:
	if auto_rotate and system_root != null:
		system_root.rotation.y += delta * 0.05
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
			if mode == "corps":
				vue_systeme()
			else:
				_on_retour()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_R:
			auto_rotate = not auto_rotate
			get_viewport().set_input_as_handled()
