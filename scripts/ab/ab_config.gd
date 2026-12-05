class_name ABConfig
extends RefCounted
## The A/B experiments the game runs. The only file to edit when a new arm (design) lands.
##
## One experiment = one question ("does menu design 2 get more people into a match?").
## Fields:
##   enabled  false = everyone gets `control`, and nothing is logged for this experiment.
##   version  bump it whenever the arms change (new scene, new weights). Data from different
##            versions must never be pooled; the analysis filters on it.
##   salt     mixed into the hash, so two experiments never split the players the same way.
##            A new version gets a new salt (a fresh, independent split).
##   unit     what is randomized: &"session" = every launch of the game draws again (what the team
##            asked for), &"install" = one computer keeps its arm forever (cleaner statistics:
##            no person sees both arms). The analysis must group by install_id either way.
##   control  the arm used when the experiment is off or something is wrong.
##   variants name -> { weight (any positive numbers, they are normalized), scene (for routing) }.
##
## While the two designs are not merged, both arms open today's menu: an A/A test. It checks the
## whole pipeline (split, logging, analysis): the analysis must find no difference.
## TODO(LEAD): when new-design-1 / new-design-2 land, point the scenes at them, bump version + salt.

const MENU_EXPERIMENT: StringName = &"menu_design"

const EXPERIMENTS: Dictionary = {
	&"menu_design": {
		"enabled": true,
		"version": 1,
		"salt": "menu_design_v1_a7c3",
		"unit": &"session",
		"control": &"design1",
		"variants": {
			&"design1": {"weight": 50.0, "scene": "res://scenes/net/main_menu.tscn"},
			&"design2": {"weight": 50.0, "scene": "res://scenes/net/main_menu.tscn"},
		},
	},
}
