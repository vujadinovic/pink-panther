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
## History: version 1 (salt menu_design_v1_a7c3) was an A/A test (both arms opened the old menu)
## to check the pipeline. Version 2 is the real A/B test: design1 = museum exhibit (docs/dizajn1.png),
## design2 = case file (docs/dizajn2.png). Version 3 (2026-12-06): both arms restyled to be easier to
## read (bigger, darker text); design2 became the simple bright "Pink Board" (no longer the dark case
## file). The arm also picks the end banner (match_hud.gd) and the end buttons (net_overlay.gd), so a
## player sees one design for the whole launch.
## Version 4 (2026-12-07): design 3 "Pink Caper" (the full UI redesign, docs/design/) against design 1.
## design2 is no longer an arm (its scene stays: tests/net1/menu_design2_test.tscn opens it directly).
## 2026-12-08: the test ended, design 3 won by the team's choice and is the only menu: enabled = false
## and control = design3, so every launch opens design 3 and no assignment is logged. design1 stays a
## variant only so `-- ab_menu_design=design1` can still show it. A new test needs enabled = true, a
## new version and salt, and tools/ab/abstats.py EXPERIMENTS in step (version, salt, control, weights).

const MENU_EXPERIMENT: StringName = &"menu_design"

const EXPERIMENTS: Dictionary = {
	&"menu_design": {
		"enabled": false,  # A/B test over: design 3 for everyone
		"version": 4,
		"salt": "menu_design_v4_c91e",
		"unit": &"session",
		"control": &"design3",
		"variants": {
			&"design1": {"weight": 50.0, "scene": "res://scenes/net/main_menu_design1.tscn"},
			&"design3": {"weight": 50.0, "scene": "res://scenes/net/main_menu_design3.tscn"},
		},
	},
}
