extends Node
## Opens this launch's main-menu arm (ABConfig "menu_design") and logs the exposure once the menu
## is really on screen. Net.MENU_SCENE points here, so every way back to the menu (start, Leave,
## the host left) goes through the router and keeps the same arm for the whole launch.

const FALLBACK_MENU: String = "res://scenes/net/main_menu.tscn"


func _ready() -> void:
	ABTest.ensure_started()
	var path: String = ABTest.get_variant_scene(ABConfig.MENU_EXPERIMENT)
	var packed := load(path) as PackedScene if path != "" and ResourceLoader.exists(path) else null
	if packed == null:
		push_warning("MenuRouter: cannot load '%s', opening the default menu" % path)
		path = FALLBACK_MENU
		packed = load(FALLBACK_MENU) as PackedScene
	var menu: Node = packed.instantiate()
	# A static callable: the router itself is freed when the menu replaces it.
	menu.ready.connect(ABTest.log_exposure.bind(ABConfig.MENU_EXPERIMENT, {"scene": path}), CONNECT_ONE_SHOT)
	get_tree().change_scene_to_node.call_deferred(menu)
