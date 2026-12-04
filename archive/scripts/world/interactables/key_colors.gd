class_name KeyColors
extends RefCounted
## The key / door colors used everywhere (owned by area A).
## Use these StringNames in signals: Events.key_collected.emit(&"red").

const ALL: Array[StringName] = [&"red", &"blue", &"green", &"yellow"]

const VALUES: Dictionary[StringName, Color] = {
	&"red": Color("e8434f"),
	&"blue": Color("4a8cf0"),
	&"green": Color("4cc96a"),
	&"yellow": Color("f2c945"),
}


static func get_color(color_name: StringName) -> Color:
	return VALUES.get(color_name, Color.MAGENTA)
