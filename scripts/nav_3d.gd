class_name Nav3D
extends RefCounted

static var mode_integre := false
static var mode_fixe := ""
static var scene_retour := "res://main.tscn"
static var corps: Dictionary = {}
static var graine := -1
static var systeme: Variant = null
static var vaisseau_orbite := -1.0
static var vaisseau_angle := 0.0
static var vaisseau_body: Variant = null
static var seed_globale := 0
static var rotation_auto := true
static var pos := Vector2i(5, 21)
