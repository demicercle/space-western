class_name CorpsStellaire3D
extends Node3D

signal poi_selected(info: String)

const ECHELLE_KM := 1.0
const DECALAGE_LABEL_2D := Vector2(0, -18)
const SEUIL_DRAG_PX := 6.0
const TAILLE_POLICE_LABEL_2D := 14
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
var base_corps: Dictionary = {}
var sys_ref: Variant = null
var map: Dictionary = {}
var graine := 0
var rayon3d := 5.0
var mode_rendu := "sphere"
var _max_r := 1.0
var _idx_par_case := {}
var _dirs_sites := {}
var _noise := FastNoiseLite.new()
var _box_parts: Array = []
var labels_2d: Array = []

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
var souris_pos := Vector2(-1, -1)
var poi_survol := -1
var clic_gauche_pos := Vector2(-1, -1)
var clic_en_cours := false
var drag_dist := 0.0
var drag_actif := false
var bouton_gauche_maintenu := false

@onready var ui: CanvasLayer = %UI
@onready var title_label: Label = %TitleLabel
@onready var info_label: RichTextLabel = %InfoLabel
@onready var legend_label: Label = %LegendLabel
@onready var poi_label: Label = %PoiLabel
@onready var seed_label: Label = %SeedLabel
@onready var choix_corps: OptionButton = %ChoixCorps
@onready var rot_check: CheckButton = %RotCheck
@onready var btn_retour: Button = %BtnRetour
@onready var btn_nouvelle_graine: Button = %BtnNouvelleGraine

func _conectar_ui() -> void:
	btn_retour.pressed.connect(_on_retour)
	btn_nouvelle_graine.pressed.connect(_on_nouvelle_graine)
	choix_corps.item_selected.connect(_on_choix_corps)
	rot_check.toggled.connect(func(on: bool) -> void: auto_rotate = on)

func _ready() -> void:
	get_viewport().physics_object_picking = true
	auto_rotate = Nav3D.rotation_auto
	_conectar_ui()
	rot_check.button_pressed = auto_rotate
	if not Nav3D.mode_integre:
		_build_environment()
	_build_camera()
	var sys: Variant = Nav3D.systeme
	if sys == null:
		sys = FixedSystems.exxalia()
	sys_ref = sys
	var b: Dictionary = Nav3D.corps
	if b.is_empty():
		for c in sys.corps:
			if str(c.get("type", "")) == "planète" and str(c.get("nom", "")) == str(sys.nom):
				b = c
				break
		if b.is_empty():
			for c in sys.corps:
				if str(c.get("type", "")) == "planète":
					b = c
					break
		if b.is_empty() and sys.corps.size() > 0:
			b = sys.corps[0]
	base_corps = b
	graine = Nav3D.graine if Nav3D.graine >= 0 else int(hash(str(b.get("nom", "?")) + "|3d"))
	if Nav3D.mode_integre:
		ui.visible = false
		cam.current = false
		set_process_unhandled_input(false)
		_definir_corps(b.duplicate(true), graine)
		return
	for i in sys.corps.size():
		choix_corps.add_item(str(sys.corps[i].get("nom", "?")), i)
		if str(b.get("nom", "")) == str(sys.corps[i].get("nom", "")):
			choix_corps.select(i)
	if choix_corps.selected < 0:
		choix_corps.select(0)
	_definir_corps(b.duplicate(true), graine)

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
	_noise.seed = g
	_noise.frequency = 1.8
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	map = PlanetMap.generer(corps, graine)
	corps["planet_map"] = map
	rayon3d = clampf(PlanetMap.parse_diametre(corps.get("diametre", "10 K")), 0.5, 99.0) * 0.5 * ECHELLE_KM
	var t := str(corps.get("type", "planète"))
	mode_rendu = "csg_boxes" if t == "station" else ("potato" if t == "planétoïde" else "sphere")
	_max_r = 1.0
	_idx_par_case.clear()
	_dirs_sites.clear()
	var s := float(map["taille"])
	for i in map["cells"].size():
		var c: Vector2i = map["cells"][i]
		_idx_par_case[c] = i
		_max_r = maxf(_max_r, PlanetMap.hex_centre(c, s).length())
	_construire_corps()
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

func _rayon_surface(dir: Vector3) -> float:
	var d := dir.normalized()
	if mode_rendu == "csg_boxes":
		var best := 0.0
		for p in _box_parts:
			var t := _ray_box(d, p["c"], p["h"])
			if t > best:
				best = t
		return best if best > 0.0 else rayon3d
	if mode_rendu == "potato":
		return rayon3d * (1.0 + _noise.get_noise_3dv(d * 3.0) * 0.3)
	return rayon3d

static func _ray_box(rd: Vector3, c: Vector3, h: Vector3) -> float:
	var tmin := -1.0e9
	var tmax := 1.0e9
	for i in 3:
		var dd := rd[i]
		var cc := c[i]
		var hh := h[i]
		if absf(dd) < 1e-6:
			if absf(cc) > hh:
				return -1.0
		else:
			var t1 := (cc - hh) / dd
			var t2 := (cc + hh) / dd
			tmin = maxf(tmin, minf(t1, t2))
			tmax = minf(tmax, maxf(t1, t2))
	if tmax < maxf(tmin, 0.0):
		return -1.0
	return tmax

func _mat_site(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.7
	m.roughness = 0.6
	return m

func _construire_corps() -> void:
	for ch in body_pivot.get_children():
		body_pivot.remove_child(ch)
		ch.queue_free()
	mesh_inst = null
	coque_atmo = null
	_box_parts.clear()
	if mode_rendu == "csg_boxes":
		_construire_station()
		return
	_construire_sphere()
	if str(corps.get("type", "planète")) == "planète" and str(corps.get("atmosphere", "")) == "respirable":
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

func _construire_station() -> void:
	var r := rayon3d
	var comb := CSGCombiner3D.new()
	comb.name = "StationCSG"
	comb.operation = CSGCombiner3D.OPERATION_UNION
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.49, 0.53, 0.63)
	mat.metallic = 0.85
	mat.roughness = 0.35
	var defs := [
		{"c": Vector3(0, 0, 0), "s": Vector3(1.6, 0.7, 1.0)},
		{"c": Vector3(1.35, 0, 0), "s": Vector3(1.3, 0.09, 0.55)},
		{"c": Vector3(-1.35, 0, 0), "s": Vector3(1.3, 0.09, 0.55)},
		{"c": Vector3(0, 0.62, 0), "s": Vector3(0.45, 0.85, 0.45)},
		{"c": Vector3(0, -0.45, 0.55), "s": Vector3(0.95, 0.22, 0.22)},
		{"c": Vector3(0.3, 1.1, 0), "s": Vector3(0.16, 0.5, 0.16)},
	]
	for d in defs:
		var box := CSGBox3D.new()
		box.size = d["s"] * r
		box.position = d["c"] * r
		box.material_override = mat
		comb.add_child(box)
		_box_parts.append({"c": d["c"] * r, "h": d["s"] * r * 0.5})
	body_pivot.add_child(comb)

func _construire_sphere() -> void:
	var type := str(corps.get("type", "planète"))
	var sm := SphereMesh.new()
	sm.radius = rayon3d
	sm.height = rayon3d * 2.0
	sm.radial_segments = 128
	sm.rings = 64
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	var envs: Array = map["envs"]
	for i in verts.size():
		var d := verts[i].normalized()
		if mode_rendu == "potato":
			var n := _noise.get_noise_3dv(d * 3.0)
			verts[i] = d * rayon3d * (1.0 + n * 0.3)
			normals[i] = verts[i].normalized()
		var idx := _case_depuis_dir(d)
		if idx >= 0 and idx < envs.size():
			var col: Color = PlanetMap.couleur_case(str(envs[idx]))
			if mode_rendu == "potato":
				var v := 0.8 + 0.4 * _noise.get_noise_3dv(d * 6.0 + Vector3(13.7, 7.1, 3.3))
				col = Color(clampf(col.r * v, 0.0, 1.0), clampf(col.g * v, 0.0, 1.0), clampf(col.b * v, 0.0, 1.0))
			cols[i] = col
		else:
			cols[i] = Color(0.5, 0.5, 0.55)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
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

func _placer_marqueurs() -> void:
	selected_poi = -1
	var sites: Dictionary = map["sites"]
	for idx in sites.keys():
		var t := str(sites[idx])
		var i := int(idx)
		var dir := _dir_case(i)
		_dirs_sites[i] = dir
		var pos := dir * (_rayon_surface(dir) + rayon3d * 0.02)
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
		var area := Area3D.new()
		area.name = "ZonePOI"
		area.set_meta("poi_idx", i)
		area.input_ray_pickable = true
		area.mouse_entered.connect(_on_poi_survol_enter.bind(i))
		area.mouse_exited.connect(_on_poi_survol_exit.bind(i))
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = maxf(g * 1.5, 0.25)
		cs.shape = sh
		area.add_child(cs)
		mk.add_child(area)
		var lb := _ajouter_label_2d("%s %s" % [str(GLYPHES.get(t, "?")), t], mk, Vector3(0, g * 0.9, g * 0.6), Color(1.0, 0.95, 0.6), "poi:%d" % i)
		lb.add_theme_constant_override("outline_size", 4)
		lb.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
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
	var info := "Aucun point d'intérêt sélectionné."
	if idx >= 0 and map["sites"].has(idx):
		var t := str(map["sites"][idx])
		var i := int(idx)
		var env := str(map["envs"][i]) if i < map["envs"].size() else "?"
		info = "Site : %s %s · case %s · environnement : %s" % [str(GLYPHES.get(t, "?")), t, PlanetMap.coord_case(map, i), PlanetMap.libelle_env(env)]
	poi_selected.emit(info)
	if ui.visible:
		poi_label.text = info

func _maj_ui() -> void:
	if not ui.visible:
		return
	title_label.text = "Corps céleste 3D — %s" % str(corps.get("nom", "?"))
	seed_label.text = "Graine : %d · coordonnées %s · %d cases · rayon 3D : %s · rendu : %s" % [graine, str(map.get("coord", "?")), int(map.get("cases", 0)), MAUtils.fmt_num(rayon3d), mode_rendu]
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

func _on_retour() -> void:
	get_tree().change_scene_to_file(Nav3D.scene_retour)

func _on_nouvelle_graine() -> void:
	graine = randi()
	_definir_corps(corps, graine)

func _on_choix_corps(index: int) -> void:
	if sys_ref == null:
		return
	if index >= 0 and index < sys_ref.corps.size():
		base_corps = sys_ref.corps[index]
		_definir_corps(base_corps.duplicate(true), graine)

func _orbit(dx: float, dy: float) -> void:
	yaw += dx
	pitch = clampf(pitch + dy, -1.45, 1.45)
	_apply_camera()

func _zoom(f: float) -> void:
	dist_f = clampf(dist_f * f, 1.35, 12.0)
	_apply_camera()

func _clic_souris(pos: Vector2) -> void:
	var c3d := get_viewport().get_camera_3d()
	if c3d == null:
		c3d = cam
	if c3d == null:
		return
	var from := c3d.project_ray_origin(pos)
	var dir := c3d.project_ray_normal(pos)
	var idx := _rayon_poi(from, dir)
	if idx < 0 and body_pivot != null:
		var p0 := body_pivot.to_local(from)
		var p1 := body_pivot.to_local(from + dir * 100.0)
		idx = _poi_depuis_direction((p1 - p0).normalized())
	selectionner_poi(idx)

func _ajouter_label_2d(texte: String, cible: Node3D, decal: Vector3, col: Color, cle: String) -> Label:
	var lb := Label.new()
	lb.text = texte
	lb.modulate = col
	lb.add_theme_font_size_override("font_size", TAILLE_POLICE_LABEL_2D)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb.visible = false
	cible.add_child(lb)
	labels_2d.append({"label": lb, "cible": cible, "decal": decal, "cle": cle})
	return lb

func _maj_labels_2d(cles: Array) -> void:
	var c3d := get_viewport().get_camera_3d()
	if c3d == null and cam != null:
		c3d = cam
	if c3d == null:
		return
	var restants: Array = []
	for e in labels_2d:
		var lb = e["label"]
		if not is_instance_valid(lb):
			continue
		restants.append(e)
		var cible = e["cible"]
		if not is_instance_valid(cible) or not cible.is_visible_in_tree() or not cles.has(e["cle"]):
			lb.visible = false
			continue
		var monde: Vector3 = cible.to_global(e["decal"])
		if c3d.is_position_behind(monde):
			lb.visible = false
		else:
			lb.visible = true
			lb.position = c3d.unproject_position(monde) + DECALAGE_LABEL_2D

func _on_poi_survol_enter(idx: int) -> void:
	poi_survol = idx

func _on_poi_survol_exit(idx: int) -> void:
	if poi_survol == idx:
		poi_survol = -1

func _rayon_poi(depuis: Vector3, dir: Vector3) -> int:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(depuis, depuis + dir.normalized() * 1000.0)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return -1
	var col = hit.get("collider")
	var n = col
	while n != null and n != self:
		n = n.get_parent()
	if n == self and col.has_meta("poi_idx"):
		return int(col.get_meta("poi_idx"))
	return -1

func _calculer_hover() -> Array:
	var c3d := get_viewport().get_camera_3d()
	if c3d == null:
		c3d = cam
	if c3d == null or body_pivot == null or bouton_gauche_maintenu:
		return []
	if poi_survol >= 0:
		return ["poi:%d" % poi_survol]
	if souris_pos.x < 0.0:
		return []
	var depuis := c3d.project_ray_origin(souris_pos)
	var dir := c3d.project_ray_normal(souris_pos)
	var idx := _rayon_poi(depuis, dir)
	if idx < 0:
		var p0 := body_pivot.to_local(depuis)
		var p1 := body_pivot.to_local(depuis + dir * 100.0)
		idx = _poi_depuis_direction((p1 - p0).normalized())
	if idx >= 0:
		return ["poi:%d" % idx]
	return []

func _process(delta: float) -> void:
	if auto_rotate and body_pivot != null:
		body_pivot.rotation.y += delta * 0.1
	_apply_camera()
	_maj_labels_2d(_calculer_hover())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		souris_pos = mm.position
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT != 0:
			drag_dist += mm.relative.length()
			if drag_dist >= SEUIL_DRAG_PX:
				drag_actif = true
			_orbit(-mm.relative.x * 0.005, -mm.relative.y * 0.005)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		souris_pos = mb.position
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				bouton_gauche_maintenu = true
				clic_en_cours = true
				clic_gauche_pos = mb.position
				drag_dist = 0.0
				drag_actif = false
			else:
				bouton_gauche_maintenu = false
				if clic_en_cours and (mb.position - clic_gauche_pos).length() < SEUIL_DRAG_PX:
					_clic_souris(mb.position)
				clic_en_cours = false
				clic_gauche_pos = Vector2(-1, -1)
				get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			selectionner_poi(-1)
			get_viewport().set_input_as_handled()
		elif mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom(0.88)
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(1.14)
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
