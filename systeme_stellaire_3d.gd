class_name SystemeStellaire3D
extends Node3D

signal case_selectionnee(cell: Vector2i)
signal corps_clique(body: Dictionary)
signal poi_clique(info: String)

const ECHELLE_US := 1.0
const ECHELLE_ORBITE_US := 2.0
const RAYON_ETOILE := 2.2
const MARGE_ORBITE_MIN_US := 1.0
const DECALAGE_LABEL_2D := Vector2(0, -18)
const SEUIL_DRAG_PX := 6.0
const TAILLE_POLICE_LABEL_2D := 14
const RAYON_MAX_CORPS_AFFICHE := 8.0
const TAILLE_CELL := 1.5
const N_CARTE := 40
const RAYON_GAL := 30.0
const COULEUR_ETOILE := {
	"naine jaune": Color(1.0, 0.85, 0.4),
	"naine rouge": Color(1.0, 0.45, 0.3),
	"géante rouge": Color(1.0, 0.35, 0.25),
	"étoile binaire": Color(0.9, 0.95, 1.0),
	"étoile variable": Color(1.0, 0.7, 0.9),
}
const RAYON_CORPS := {"géante gazeuse": 3.0, "station": 1.6, "planétoïde": 1.0}

var sys: Variant = null
var seed_globale := 0
var pos := Vector2i(5, 21)
var corps_courant: Dictionary = {}
var mode := "galactique"
var corps_selectionne: Dictionary = {}
var corps3d: CorpsStellaire3D = null
var rayon_affiche := 1.0
var cible := Vector3.ZERO
var rayon_systeme := 96.0
var marker_nodes: Array = []
var anneaux: Array = []
var torus_selection: MeshInstance3D = null
var vaisseau_node: Node3D = null
var gal_root: Node3D
var gal_vaisseau: Node3D = null
var gal_vaisseau_label: Label = null
var gal_vaisseau_label_e: Dictionary = {}
var souris_pos := Vector2(-1, -1)
var clic_gauche_pos := Vector2(-1, -1)
var clic_en_cours := false
var drag_dist := 0.0
var drag_actif := false
var bouton_gauche_maintenu := false
var gal_sel: MeshInstance3D = null
var gal_dest: MeshInstance3D = null
var case_sel := Vector2i(-1, -1)
var gal_cells: MeshInstance3D = null
var system_root: Node3D
var orbit: Node3D
var cam: Camera3D
var yaw := 0.9
var pitch := 0.55
var dist_gal := 1.8
var dist_sys := 1.1
var dist_corps := 3.0
var auto_rotate := true
var integre := false
var mode_fixe := ""
var graine_externe := -1
var corps_externe: Variant = null
var corps_externe_nom := ""
var _sync_key := ""
var labels_2d: Array = []

@onready var ui: CanvasLayer = %UI
@onready var title_label: Label = %TitleLabel
@onready var info_label: RichTextLabel = %InfoLabel
@onready var mode_label: Label = %ModeLabel
@onready var poi_label: Label = %PoiLabel
@onready var seed_label: Label = %SeedLabel
@onready var choix_corps: OptionButton = %ChoixCorps
@onready var seed_edit: LineEdit = %SeedEdit
@onready var hb_bar: HBoxContainer = %HbBar
@onready var hover_label: Label = %HoverLabel
@onready var btn_seed_alea: Button = %BtnSeedAlea
@onready var btn_regenerer: Button = %BtnRegen
@onready var btn_vue_gal: Button = %BtnVueGal
@onready var btn_vue_sys: Button = %BtnVueSys
@onready var btn_vue_loc: Button = %BtnVueLoc
@onready var btn_retour: Button = %BtnRetour
@onready var rot_check: CheckButton = %RotCheck

func _ui_on() -> bool:
	return ui != null and ui.visible

func _conectar_ui() -> void:
	btn_retour.pressed.connect(_on_retour)
	btn_vue_gal.pressed.connect(func() -> void: _on_vue("galactique"))
	btn_vue_sys.pressed.connect(func() -> void: _on_vue("systeme"))
	btn_vue_loc.pressed.connect(func() -> void: _on_vue("corps"))
	btn_seed_alea.pressed.connect(_on_seed_aleatoire)
	btn_regenerer.pressed.connect(_on_regenerer)
	seed_edit.text_submitted.connect(_on_seed_texte)
	choix_corps.item_selected.connect(_on_choix_corps)
	rot_check.toggled.connect(func(on: bool) -> void: auto_rotate = on)

func _ready() -> void:
	integre = Nav3D.mode_integre
	mode_fixe = Nav3D.mode_fixe if integre else ""
	auto_rotate = Nav3D.rotation_auto
	_conectar_ui()
	rot_check.button_pressed = auto_rotate
	if integre:
		ui.visible = false
	_build_environment()
	_build_camera()
	seed_globale = Nav3D.seed_globale
	pos = Nav3D.pos
	seed_edit.text = str(seed_globale)
	_construire_galaxie()
	_regenerer()
	if integre and mode_fixe != "":
		_on_vue(mode_fixe)
	else:
		_on_vue("galactique")

func sync_externe(p_pos: Vector2i, p_seed: int, p_corps: Variant, p_graine: int) -> void:
	var p_nom := ""
	if p_corps != null and p_corps is Dictionary:
		p_nom = str(p_corps.get("nom", ""))
	var key := "%d|%d|%d|%s|%d" % [p_pos.x, p_pos.y, p_seed, p_nom, p_graine]
	if key == _sync_key and sys != null:
		return
	_sync_key = key
	graine_externe = p_graine
	corps_externe = p_corps
	corps_externe_nom = p_nom
	seed_globale = p_seed
	pos = p_pos
	seed_edit.text = str(seed_globale)
	_regenerer()
	if corps_externe != null and mode == "corps":
		var idx := _idx_corps(corps_externe)
		if idx >= 0:
			selectionner_corps(idx)
	_maj_pos_gal()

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
	var base := RAYON_GAL
	var df := dist_gal
	if mode == "systeme":
		base = rayon_systeme
		df = dist_sys
	elif mode == "corps":
		base = rayon_affiche
		df = dist_corps
	cam.position = Vector3(0, 0, df * base)

func _generer_systeme(p: Vector2i) -> StarSystem:
	seed(int(hash("%d|%d|%d" % [seed_globale, p.x, p.y])))
	var named: Variant = GalaxyData.named_at(p.x, p.y)
	var s: StarSystem
	if p == GalaxyData.EXXALIA:
		s = FixedSystems.exxalia()
	elif named != null and named["type"] == "relais":
		s = StarSystem.generate(GalaxyData.letter_symbol(p.x), p.y, {"nom": named["nom"]})
		StarSystem.assurer_station(s, named["nom"])
		s.est_relais = true
	else:
		var opts := {}
		if named != null:
			opts["nom"] = named["nom"]
		s = StarSystem.generate(GalaxyData.letter_symbol(p.x), p.y, opts)
	return s

func _regenerer() -> void:
	Nav3D.seed_globale = seed_globale
	Nav3D.pos = pos
	sys = _generer_systeme(pos)
	var cb: Variant = null
	if corps_externe != null and corps_externe is Dictionary and not corps_externe.is_empty():
		for c in sys.corps:
			if str(c.get("nom", "")) == str(corps_externe.get("nom", "")):
				cb = c
				break
	if cb == null:
		for c in sys.corps:
			if str(c.get("type", "")) == "planète" and str(c.get("nom", "")) == str(sys.nom):
				cb = c
				break
	if cb == null:
		for c in sys.corps:
			if str(c.get("type", "")) == "planète":
				cb = c
				break
	if cb == null and sys.corps.size() > 0:
		cb = sys.corps[0]
	corps_courant = cb if cb != null else {}
	Nav3D.corps = corps_courant
	Nav3D.vaisseau_body = cb
	if cb != null:
		Nav3D.vaisseau_orbite = float(cb["orbite"])
		Nav3D.vaisseau_angle = sys.angle_corps(cb)
	_definir_systeme(sys)
	_maj_pos_gal()
	_maj_ui()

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
	corps_selectionne = {}
	rayon_systeme = maxf(10.0, float(sys.limite) * ECHELLE_US)
	_construire_etoile()
	_construire_anneaux()
	_construire_corps()
	_construire_vaisseau()
	_remplir_choix_corps()
	if mode != "galactique":
		cible = Vector3.ZERO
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
	_ajouter_label_2d("%s (%s, %s)" % [str(sys.nom), str(sys.etoile), str(sys.diam_etoile)], system_root, Vector3(0, RAYON_ETOILE * 1.8, 0), Color(1, 0.95, 0.8), "etoile")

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
		var a1 := _anneau(_rayon_orbite(c), Color(1, 1, 1, 0.12), 96)
		system_root.add_child(a1)
		anneaux.append(a1)
	if sys.ceinture != null:
		var a2 := _anneau(float(sys.ceinture["orbite"]) * ECHELLE_ORBITE_US, Color(0.8, 0.75, 0.6, 0.5), 128)
		system_root.add_child(a2)
		anneaux.append(a2)

func _rayon_corps_2d(c: Dictionary) -> float:
	return RAYON_CORPS.get(str(c.get("type", "planète")), 1.3)

func _rayon_orbite(c: Dictionary) -> float:
	return maxf(float(c["orbite"]) * ECHELLE_ORBITE_US, RAYON_ETOILE + MARGE_ORBITE_MIN_US * ECHELLE_ORBITE_US)

func _pos_corps(c: Dictionary) -> Vector3:
	var a: float = sys.angle_corps(c)
	var r := _rayon_orbite(c)
	return Vector3(cos(a) * r, 0.0, sin(a) * r)

func _pos_corps_monde(c: Dictionary) -> Vector3:
	if system_root == null:
		return _pos_corps(c)
	return system_root.to_global(_pos_corps(c))

func _couleur_corps(c: Dictionary) -> Color:
	return MAUtils.hex_color(SystemTables.COULEURS.get(str(c.get("couleur", "")), "#a8d8ea"))

func _construire_corps() -> void:
	for ci in sys.corps.size():
		var c: Dictionary = sys.corps[ci]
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
		_ajouter_label_2d("%s (orbite %s US)" % [str(c.get("nom", "?")), MAUtils.fmt_num(float(c["orbite"]))], node, Vector3(0, br + 0.8, 0), Color(0.9, 0.92, 0.98, 0.95), "corps:%d" % ci)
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
	var r := maxf(Nav3D.vaisseau_orbite * ECHELLE_ORBITE_US, RAYON_ETOILE + MARGE_ORBITE_MIN_US * ECHELLE_ORBITE_US)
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
	_ajouter_label_2d("^", vaisseau_node, Vector3(0, 1.5, 0), Color(1.0, 0.45, 0.4), "vaisseau_pos", true)
	_ajouter_label_2d("Vaisseau (%s US)" % MAUtils.fmt_num(Nav3D.vaisseau_orbite), vaisseau_node, Vector3(0, 2.2, 0), Color(1.0, 0.45, 0.4), "vaisseau")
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
	return int(hash("%d|%s|%s|%s" % [seed_globale, str(sys.nom), str(sys.quad_x), str(c.get("nom", "?"))]))

func _idx_corps(c: Dictionary) -> int:
	for i in sys.corps.size():
		if str(sys.corps[i].get("nom", "")) == str(c.get("nom", "")):
			return i
	return -1

func selectionner_corps(idx: int) -> void:
	if idx < 0 or idx >= sys.corps.size():
		return
	corps_selectionne = sys.corps[idx]
	corps_courant = corps_selectionne
	if corps3d != null:
		remove_child(corps3d)
		corps3d.queue_free()
		corps3d = null
	Nav3D.mode_integre = true
	Nav3D.corps = corps_selectionne
	var g := _graine_corps(corps_selectionne)
	if graine_externe >= 0 and str(corps_selectionne.get("nom", "?")) == corps_externe_nom:
		g = graine_externe
	Nav3D.graine = g
	corps3d = load("res://corps_stellaire_3d.tscn").instantiate()
	corps3d.poi_selected.connect(_on_poi_selected)
	add_child(corps3d)
	corps3d.position = _pos_corps(corps_selectionne)
	var sc := minf(1.0, RAYON_MAX_CORPS_AFFICHE / maxf(1.0, corps3d.rayon3d))
	corps3d.scale = Vector3(sc, sc, sc)
	rayon_affiche = corps3d.rayon3d * sc
	mode = "corps"
	appliquer_visibilite("corps")
	cible = corps3d.position
	dist_corps = 3.0
	if torus_selection != null:
		torus_selection.visible = true
		torus_selection.position = _pos_corps(corps_selectionne)
		var br := _rayon_corps_2d(corps_selectionne)
		torus_selection.scale = Vector3.ONE * ((br + 0.7) / 1.075)
	if _ui_on() and choix_corps.item_count > idx + 1:
		choix_corps.select(idx + 1)
	_apply_camera()
	_maj_ui()
	_maj_boutons_vue()

func _appliquer_selection() -> void:
	if integre:
		return
	if case_sel.x <= 0:
		return
	pos = case_sel
	case_sel = Vector2i(-1, -1)
	_regenerer()
	_on_vue("systeme")
func _maj_boutons_vue() -> void:
	if not _ui_on():
		return
	btn_vue_gal.button_pressed = (mode == "galactique")
	btn_vue_sys.button_pressed = (mode == "systeme")
	btn_vue_loc.button_pressed = (mode == "corps")
func appliquer_visibilite(v: String) -> void:
	if gal_root == null or system_root == null:
		return
	if v == "":
		gal_root.visible = false
		system_root.visible = false
		if corps3d != null:
			corps3d.visible = false
		return
	if integre and mode_fixe != "":
		v = mode_fixe
	gal_root.visible = (v == "galactique")
	if integre:
		system_root.visible = (v == "systeme")
	else:
		system_root.visible = (v != "galactique")
	if corps3d != null:
		corps3d.visible = (v == "corps")

func _on_vue(v: String) -> void:
	if integre and mode_fixe != "":
		v = mode_fixe
	if v == "systeme" and not integre and case_sel.x > 0 and case_sel != pos:
		pos = case_sel
		case_sel = Vector2i(-1, -1)
		_regenerer()
	if v == "corps" and not corps_courant.is_empty():
		var idx := _idx_corps(corps_courant)
		if idx >= 0 and (corps3d == null or corps_selectionne != corps_courant):
			selectionner_corps(idx)
		else:
			appliquer_visibilite(v)
		return
	mode = v
	appliquer_visibilite(v)
	if torus_selection != null:
		torus_selection.visible = (v == "corps" and not corps_selectionne.is_empty())
	if v == "corps" and corps3d != null:
		cible = corps3d.position
		dist_corps = 3.0
	else:
		cible = Vector3.ZERO
		if v == "galactique":
			dist_gal = 1.8
		else:
			dist_sys = 1.1
	_apply_camera()
	_maj_ui()
	_maj_boutons_vue()

func vue_systeme() -> void:
	_on_vue("systeme")

func _cell_pos(col: int, row: int) -> Vector3:
	return Vector3((col - 20.5) * TAILLE_CELL, 0.0, (row - 19.5) * TAILLE_CELL)

func _construire_galaxie() -> void:
	gal_root = Node3D.new()
	gal_root.name = "GalRoot"
	add_child(gal_root)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()
	var named_map := {}
	for s in GalaxyData.NAMED_SYSTEMS:
		named_map[Vector2i(int(s["col"]), int(s["row"]))] = s
	for col in range(1, N_CARTE + 1):
		for row in range(0, N_CARTE):
			var p := _cell_pos(col, row)
			var h := TAILLE_CELL * 0.42
			var base := verts.size()
			verts.append(p + Vector3(-h, 0.0, -h))
			verts.append(p + Vector3(h, 0.0, -h))
			verts.append(p + Vector3(h, 0.0, h))
			verts.append(p + Vector3(-h, 0.0, h))
			idxs.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
			var c: Color = Color(0.10, 0.13, 0.20)
			var key := Vector2i(col, row)
			if named_map.has(key):
				var ns: Dictionary = named_map[key]
				c = Color(1.0, 0.85, 0.3) if str(ns["type"]) == "système" else Color(0.9, 0.4, 0.4)
			cols.append(c)
			cols.append(c)
			cols.append(c)
			cols.append(c)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idxs
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	gal_cells = MeshInstance3D.new()
	gal_cells.name = "Cellules"
	gal_cells.mesh = am
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gal_cells.material_override = mat
	gal_root.add_child(gal_cells)
	var pts := PackedVector3Array()
	var bord := (N_CARTE / 2.0 + 0.5) * TAILLE_CELL
	for i in range(N_CARTE + 1):
		var a := -bord + i * TAILLE_CELL
		pts.append(Vector3(a, 0.0, -bord))
		pts.append(Vector3(a, 0.0, bord))
		pts.append(Vector3(-bord, 0.0, a))
		pts.append(Vector3(bord, 0.0, a))
	var arr2 := []
	arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = pts
	var am2 := ArrayMesh.new()
	am2.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arr2)
	var gm := MeshInstance3D.new()
	gm.name = "Grille"
	gm.mesh = am2
	var gm_mat := StandardMaterial3D.new()
	gm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm_mat.albedo_color = Color(1, 1, 1, 0.10)
	gm.material_override = gm_mat
	gal_root.add_child(gm)
	for s in GalaxyData.NAMED_SYSTEMS:
		_ajouter_label_2d(str(s["nom"]), gal_root, _cell_pos(int(s["col"]), int(s["row"])) + Vector3(0, 0.8, 0), Color(1, 0.92, 0.65, 0.95), "galcell:%d:%d" % [int(s["col"]), int(s["row"])])
	for col in range(1, N_CARTE + 1):
		_ajouter_label_2d(GalaxyData.letter_symbol(col), gal_root, _cell_pos(col, 0) + Vector3(0, 0.8, -TAILLE_CELL * 1.2), Color(0.75, 0.8, 0.9, 0.9), "col:%d" % col)
	for row in range(0, N_CARTE):
		_ajouter_label_2d(str(row), gal_root, _cell_pos(1, row) + Vector3(-TAILLE_CELL * 1.2, 0.8, 0), Color(0.75, 0.8, 0.9, 0.9), "row:%d" % row)
	gal_vaisseau = Node3D.new()
	gal_vaisseau.name = "VaisseauGal"
	var vcol := Color(1.0, 0.25, 0.2)
	for rot in [0.0, PI / 2.0]:
		var b := BoxMesh.new()
		b.size = Vector3(TAILLE_CELL * 0.9, 0.08, 0.08)
		var mi := MeshInstance3D.new()
		mi.mesh = b
		mi.rotation.z = rot
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = vcol
		mi.material_override = m
		gal_vaisseau.add_child(mi)
	_ajouter_label_2d("^", gal_vaisseau, Vector3(0, 1.5, 0), Color(1.0, 0.5, 0.45), "vaisseau_gal", true)
	gal_vaisseau_label = _ajouter_label_2d("", gal_vaisseau, Vector3(0, 2.1, 0), Color(1.0, 0.5, 0.45), "")
	gal_vaisseau_label_e = labels_2d[labels_2d.size() - 1]
	gal_vaisseau_label_e["cle"] = "galcell:%d:%d" % [pos.x, pos.y]
	gal_root.add_child(gal_vaisseau)
	gal_sel = MeshInstance3D.new()
	gal_sel.name = "CaseActuelle"
	var qm := BoxMesh.new()
	qm.size = Vector3(TAILLE_CELL * 0.95, 0.05, TAILLE_CELL * 0.95)
	gal_sel.mesh = qm
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.albedo_color = Color(1.0, 0.85, 0.3, 0.35)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gal_sel.material_override = qmat
	gal_root.add_child(gal_sel)
	gal_dest = MeshInstance3D.new()
	gal_dest.name = "CaseSelectionnee"
	var qm2 := BoxMesh.new()
	qm2.size = Vector3(TAILLE_CELL * 0.9, 0.05, TAILLE_CELL * 0.9)
	gal_dest.mesh = qm2
	var qmat2 := StandardMaterial3D.new()
	qmat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat2.albedo_color = Color(0.5, 1.0, 0.6, 0.4)
	qmat2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gal_dest.material_override = qmat2
	gal_dest.visible = false
	gal_root.add_child(gal_dest)
	_maj_pos_gal()

func _maj_pos_gal() -> void:
	if gal_root == null:
		return
	var p := _cell_pos(pos.x, pos.y)
	if gal_vaisseau != null:
		gal_vaisseau.position = p
	if gal_vaisseau_label != null:
		gal_vaisseau_label.text = GalaxyData.coord_label(pos.x, pos.y)
		if not gal_vaisseau_label_e.is_empty():
			gal_vaisseau_label_e["cle"] = "galcell:%d:%d" % [pos.x, pos.y]
	if gal_sel != null:
		gal_sel.position = p + Vector3(0, 0.06, 0)
	if gal_dest != null:
		gal_dest.visible = case_sel.x > 0
		if gal_dest.visible:
			gal_dest.position = _cell_pos(case_sel.x, case_sel.y) + Vector3(0, 0.12, 0)

func _clic_gal(from: Vector3, dir: Vector3) -> void:
	if absf(dir.y) < 0.0001:
		return
	var t := -from.y / dir.y
	if t <= 0.0:
		return
	var p := from + dir * t
	var col := int(round(p.x / TAILLE_CELL + 20.5))
	var row := int(round(p.z / TAILLE_CELL + 19.5))
	if col < 1 or col > N_CARTE or row < 0 or row >= N_CARTE:
		return
	var cell := Vector2i(col, row)
	if integre:
		if case_sel == cell:
			case_sel = Vector2i(-1, -1)
		else:
			case_sel = cell
		case_selectionnee.emit(case_sel)
		_maj_pos_gal()
		_maj_ui()
		return
	if case_sel == cell:
		_appliquer_selection()
		return
	case_sel = cell
	_maj_pos_gal()
	_maj_ui()

func _corps_le_plus_proche(dir: Vector3, depuis: Vector3) -> int:
	if sys == null:
		return -1
	var best := -1
	var best_t := 1.0e9
	var d0 := dir.normalized()
	for i in sys.corps.size():
		var centre := _pos_corps_monde(sys.corps[i])
		var r := maxf(0.7, _rayon_corps_2d(sys.corps[i]) * 1.25)
		var oc := depuis - centre
		var b := oc.dot(d0)
		var disc := b * b - (oc.dot(oc) - r * r)
		if disc <= 0.0:
			continue
		var t := -b - sqrt(disc)
		if t < 0.0:
			t = 0.0
		if t < best_t:
			best_t = t
			best = i
	return best

static func _distance_ray_point(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.dot(ab)), 0.0, 1.0)
	return (a + ab * t - p).length()

func _poi_depuis_ray(depuis: Vector3, dir: Vector3) -> int:
	if corps3d == null or not is_instance_valid(corps3d):
		return -1
	return corps3d._rayon_poi(depuis, dir)

func _on_poi_selected(info: String) -> void:
	if _ui_on():
		poi_label.text = info
	poi_clique.emit(info)

func _maj_hover(pos2: Vector2) -> void:
	if not _ui_on() or cam == null:
		return
	if mode != "systeme":
		hover_label.visible = false
		return
	var from := cam.project_ray_origin(pos2)
	var dir := cam.project_ray_normal(pos2)
	var idx := _corps_le_plus_proche(dir, from)
	if idx >= 0:
		var c: Dictionary = sys.corps[idx]
		hover_label.text = "%s (%s, orbite %s US)" % [str(c.get("nom", "?")), str(c.get("type", "?")), MAUtils.fmt_num(float(c["orbite"]))]
		hover_label.position = pos2 + Vector2(16, 20)
		hover_label.visible = true
	else:
		hover_label.visible = false
func _clic_souris(pos2: Vector2) -> void:
	if cam == null:
		return
	var from := cam.project_ray_origin(pos2)
	var dir := cam.project_ray_normal(pos2)
	if mode == "galactique":
		_clic_gal(from, dir)
	elif mode == "systeme":
		var idx := _corps_le_plus_proche(dir, from)
		if idx >= 0:
			if integre and mode_fixe == "systeme":
				_selectionner_corps_2d(idx)
			else:
				selectionner_corps(idx)
	else:
		var d := _distance_ray_point(from, from + dir * 2000.0, cible)
		if d < rayon_affiche * 1.15:
			if corps3d != null and is_instance_valid(corps3d):
				corps3d.selectionner_poi(_poi_depuis_ray(from, dir))
		elif not (integre and mode_fixe == "corps"):
			_on_vue("systeme")

func _selectionner_corps_2d(idx: int) -> void:
	if idx < 0 or idx >= sys.corps.size():
		return
	corps_selectionne = sys.corps[idx]
	if torus_selection != null:
		torus_selection.visible = true
		torus_selection.position = _pos_corps(corps_selectionne)
		var br := _rayon_corps_2d(corps_selectionne)
		torus_selection.scale = Vector3.ONE * ((br + 0.7) / 1.075)
	corps_clique.emit(corps_selectionne)
	_maj_ui()

func _remplir_choix_corps() -> void:
	if not _ui_on():
		return
	choix_corps.clear()
	choix_corps.add_item("— système complet —", 0)
	for i in sys.corps.size():
		choix_corps.add_item("%s (%s)" % [str(sys.corps[i].get("nom", "?")), str(sys.corps[i].get("type", "?"))], i + 1)
	choix_corps.select(0)

func _on_choix_corps(index: int) -> void:
	if index <= 0:
		_on_vue("systeme")
	else:
		selectionner_corps(index - 1)

func _on_seed_texte(t: String) -> void:
	var v := t.to_int()
	if v == 0 and t != "0":
		v = int(hash(t))
	seed_globale = v
	seed_edit.text = str(seed_globale)
	_regenerer()

func _on_seed_aleatoire() -> void:
	seed_globale = randi()
	seed_edit.text = str(seed_globale)
	_regenerer()

func _on_regenerer() -> void:
	_regenerer()

func _on_retour() -> void:
	get_tree().change_scene_to_file(Nav3D.scene_retour)

func _orbit(dx: float, dy: float) -> void:
	yaw += dx
	pitch = clampf(pitch + dy, -1.45, 1.45)
	_apply_camera()

func _zoom(f: float) -> void:
	if mode == "galactique":
		dist_gal = clampf(dist_gal * f, 1.0, 5.0)
	elif mode == "systeme":
		dist_sys = clampf(dist_sys * f, 0.35, 4.0)
	else:
		dist_corps = clampf(dist_corps * f, 1.35, 12.0)
	_apply_camera()

func _maj_ui() -> void:
	if not _ui_on():
		return
	title_label.text = "Exploration 3D — seed %d · vaisseau en %s" % [seed_globale, GalaxyData.coord_label(pos.x, pos.y)]
	seed_label.text = "Seed globale : %d (modifiable) · coordonnées actuelles du vaisseau : %s · système : %s (%s %d) · %d corps" % [seed_globale, GalaxyData.coord_label(pos.x, pos.y), str(sys.nom), str(sys.quad_x), int(sys.quad_y), sys.corps.size()]
	if mode == "galactique":
		mode_label.text = "Vue : CARTE GALACTIQUE (40×40) — cliquez sur une case pour la sélectionner (highlight vert), recliquez ou bouton « Carte de système » pour vous y rendre"
		var sel_txt := "aucune" if case_sel.x <= 0 else GalaxyData.coord_label(case_sel.x, case_sel.y) + " (reclic ou bouton « Carte de système » pour s'y rendre)"
		info_label.text = "Case vaisseau %s · système : %s (%s) · %d corps · vaisseau sur %s · case sélectionnée : %s" % [GalaxyData.coord_label(pos.x, pos.y), str(sys.nom), str(sys.etoile), sys.corps.size(), str(corps_courant.get("nom", "?")), sel_txt]
	elif mode == "systeme":
		mode_label.text = "Vue : CARTE DE SYSTÈME — cliquez sur un corps pour la carte locale"
		var cles2 := ["etoile", "diam_etoile", "limite", "nation", "route", "gouvernement", "patrouille", "trafic", "act_solaire"]
		var lignes2: Array = []
		for k in cles2:
			var v: Variant = sys.get(k)
			if v != null and str(v) != "":
				lignes2.append("[b]%s[/b] : %s" % [k, str(v)])
		info_label.text = String.chr(10).join(lignes2)
	else:
		mode_label.text = "Vue : CARTE LOCALE — corps %s (%s, %s) · %d sites" % [str(corps_selectionne.get("nom", "?")), str(corps_selectionne.get("type", "?")), str(corps_selectionne.get("diametre", "?")), int(corps3d.map["sites"].size()) if corps3d != null else 0]
		var cles := ["type", "classe", "diametre", "atmosphere", "environnement", "temperature", "gravite", "eau", "habitee", "population", "niveau_techno", "gouvernement", "commerce", "cours", "astroport", "securite", "systeme_orbital", "couleur", "description"]
		var lignes: Array = []
		for k in cles:
			if corps_selectionne.has(k):
				lignes.append("[b]%s[/b] : %s" % [k, str(corps_selectionne[k])])
		info_label.text = String.chr(10).join(lignes)

func _ajouter_label_2d(texte: String, cible: Node3D, decal: Vector3, col: Color, cle: String, p_toujours := false) -> Label:
	var lb := Label.new()
	lb.text = texte
	lb.modulate = col
	lb.add_theme_font_size_override("font_size", TAILLE_POLICE_LABEL_2D)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb.visible = p_toujours
	cible.add_child(lb)
	labels_2d.append({"label": lb, "cible": cible, "decal": decal, "cle": cle, "toujours": p_toujours})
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
		if not is_instance_valid(cible) or not cible.is_visible_in_tree() or (not bool(e.get("toujours", false)) and not cles.has(e["cle"])):
			lb.visible = false
			continue
		var monde: Vector3 = cible.to_global(e["decal"])
		if c3d.is_position_behind(monde):
			lb.visible = false
		else:
			lb.visible = true
			lb.position = c3d.unproject_position(monde) + DECALAGE_LABEL_2D

func _touche_sphere_t(depuis: Vector3, dir: Vector3, centre: Vector3, r: float) -> float:
	var d0 := dir.normalized()
	var oc := depuis - centre
	var b := oc.dot(d0)
	var disc := b * b - (oc.dot(oc) - r * r)
	if disc <= 0.0:
		return -1.0
	var t := -b - sqrt(disc)
	if t < 0.0:
		t = 0.0
	return t

func _cell_depuis_rayon(depuis: Vector3, dir: Vector3) -> Vector2i:
	if absf(dir.y) < 0.0001:
		return Vector2i(-1, -1)
	var t := -depuis.y / dir.y
	if t <= 0.0:
		return Vector2i(-1, -1)
	var p := depuis + dir * t
	var col := int(round(p.x / TAILLE_CELL + 20.5))
	var row := int(round(p.z / TAILLE_CELL + 19.5))
	if col < 1 or col > N_CARTE or row < 0 or row >= N_CARTE:
		return Vector2i(-1, -1)
	return Vector2i(col, row)

func _calculer_hover() -> Array:
	if cam == null or bouton_gauche_maintenu:
		return []
	if souris_pos.x < 0.0:
		return []
	var depuis := cam.project_ray_origin(souris_pos)
	var dir := cam.project_ray_normal(souris_pos)
	if mode == "systeme":
		var best_cle := ""
		var best_dot := -1.0
		var d0 := dir.normalized()
		var c_star := system_root.to_global(Vector3.ZERO)
		if _touche_sphere_t(depuis, dir, c_star, RAYON_ETOILE * 1.25) >= 0.0:
			best_dot = d0.dot((c_star - depuis).normalized())
			best_cle = "etoile"
		for i in sys.corps.size():
			var centre := _pos_corps_monde(sys.corps[i])
			var rr := maxf(0.7, _rayon_corps_2d(sys.corps[i]) * 1.25)
			if _touche_sphere_t(depuis, dir, centre, rr) >= 0.0:
				var dd := d0.dot((centre - depuis).normalized())
				if dd > best_dot:
					best_dot = dd
					best_cle = "corps:%d" % i
		if vaisseau_node != null and is_instance_valid(vaisseau_node) and _touche_sphere_t(depuis, dir, vaisseau_node.global_position, 1.2) >= 0.0:
			var dd := d0.dot((vaisseau_node.global_position - depuis).normalized())
			if dd > best_dot:
				best_dot = dd
				best_cle = "vaisseau"
		if best_cle != "":
			return [best_cle]
		return []
	if mode == "galactique":
		var cell := _cell_depuis_rayon(depuis, dir)
		if cell.x < 0:
			return []
		return ["galcell:%d:%d" % [cell.x, cell.y], "col:%d" % cell.x, "row:%d" % cell.y]
	return []

func _process(delta: float) -> void:
	if auto_rotate and system_root != null and mode != "galactique":
		system_root.rotation.y += delta * 0.05
	_apply_camera()
	_maj_labels_2d(_calculer_hover())

func _deselectionner() -> void:
	if mode == "galactique":
		case_sel = Vector2i(-1, -1)
		_maj_pos_gal()
		case_selectionnee.emit(case_sel)
		_maj_ui()
	elif mode == "systeme":
		corps_selectionne = {}
		if torus_selection != null:
			torus_selection.visible = false
		corps_clique.emit(corps_selectionne)
		_maj_ui()
	elif corps3d != null and is_instance_valid(corps3d):
		corps3d.selectionner_poi(-1)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		souris_pos = mm.position
		if corps3d != null and is_instance_valid(corps3d):
			corps3d.souris_pos = mm.position
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT != 0:
			drag_dist += mm.relative.length()
			if drag_dist >= SEUIL_DRAG_PX:
				drag_actif = true
			_orbit(-mm.relative.x * 0.005, -mm.relative.y * 0.005)
			get_viewport().set_input_as_handled()
			hover_label.visible = false
		elif not bouton_gauche_maintenu:
			_maj_hover(mm.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		souris_pos = mb.position
		if corps3d != null and is_instance_valid(corps3d):
			corps3d.souris_pos = mb.position
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				bouton_gauche_maintenu = true
				clic_en_cours = true
				clic_gauche_pos = mb.position
				drag_dist = 0.0
				drag_actif = false
				if corps3d != null and is_instance_valid(corps3d):
					corps3d.bouton_gauche_maintenu = true
			else:
				bouton_gauche_maintenu = false
				if clic_en_cours and (mb.position - clic_gauche_pos).length() < SEUIL_DRAG_PX:
					_clic_souris(mb.position)
				clic_en_cours = false
				clic_gauche_pos = Vector2(-1, -1)
				get_viewport().set_input_as_handled()
				if corps3d != null and is_instance_valid(corps3d):
					corps3d.bouton_gauche_maintenu = bouton_gauche_maintenu
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_deselectionner()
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
			if integre:
				get_viewport().set_input_as_handled()
			elif mode == "corps":
				_on_vue("systeme")
			elif mode == "systeme":
				_on_vue("galactique")
			else:
				_on_retour()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_R:
			auto_rotate = not auto_rotate
			get_viewport().set_input_as_handled()
