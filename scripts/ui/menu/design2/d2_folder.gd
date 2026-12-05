class_name D2Folder
extends Control
## Menu design 2: the paper case file on the right (paper, tab, paper clip) and its section
## headers ("01 · WHO ARE YOU?" with a dashed line to the right edge).

const FOLDER_SIZE := Vector2(1060.0, 960.0)
const MARGIN: float = 56.0
const PAPER_TOP := Color("f3e7cf")
const PAPER_BOTTOM := Color("e8d8b8")

var _paper: GradientTexture2D
var _shadow_box: StyleBoxFlat
var _tab_box: StyleBoxFlat
var _headers: Array[Label] = []


func _ready() -> void:
	size = FOLDER_SIZE
	pivot_offset = FOLDER_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.set_color(0, PAPER_TOP)
	gradient.set_color(1, PAPER_BOTTOM)
	_paper = GradientTexture2D.new()
	_paper.gradient = gradient
	_paper.fill_from = Vector2(0.5, 0.0)
	_paper.fill_to = Vector2(0.5, 1.0)
	_shadow_box = D2Style.box(Color(0, 0, 0, 0), 18)
	_shadow_box.corner_radius_top_left = 6
	_shadow_box.shadow_color = Color(0, 0, 0, 0.65)
	_shadow_box.shadow_size = 40
	_shadow_box.shadow_offset = Vector2(0.0, 30.0)
	_tab_box = D2Style.box(PAPER_TOP, 12)
	_tab_box.corner_radius_bottom_left = 0
	_tab_box.corner_radius_bottom_right = 0
	var tab_label := D2Style.label("DOSSIER  PH-1963", D2Style.MONO_BOLD, 20, D2Style.PAPER_BROWN, 4)
	tab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tab_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	D2Style.place(tab_label, Vector2(0.0, -44.0), Vector2(330.0, 46.0))
	add_child(tab_label)


## A section header at y (folder coordinates).
## Where a header's dashed line stops (x) instead of running to the right margin: the line ends before a field that
## sits on it (the name field).
var _line_ends: Dictionary = {}


## Center a control vertically on a header's dashed line (the line is at the middle of the header label).
## It follows the header when its size changes.
func center_on_header_line(control: Control, header: Label) -> void:
	var center := func() -> void:
		var height: float = maxf(control.size.y, control.get_combined_minimum_size().y)
		control.size.y = height
		control.position.y = header.position.y + header.size.y * 0.5 - height * 0.5
	center.call()
	header.resized.connect(center)


func end_header_line_at(header: Label, x: float) -> void:
	_line_ends[header] = x
	queue_redraw()


func add_header(text: String, y: float) -> Label:
	var header := D2Style.label(text, D2Style.MONO_BOLD, 20, D2Style.PAPER_BROWN, 5)
	D2Style.place(header, Vector2(MARGIN, y))
	add_child(header)
	_headers.append(header)
	header.resized.connect(queue_redraw)
	return header


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, FOLDER_SIZE)
	draw_style_box(_shadow_box, area)
	draw_style_box(_tab_box, Rect2(0.0, -44.0, 330.0, 50.0))
	# Paper with rounded corners: the gradient is masked by a rounded style box of the same color.
	var paper_box := D2Style.box(PAPER_TOP, 18)
	paper_box.corner_radius_top_left = 6
	draw_style_box(paper_box, area)
	draw_texture_rect(_paper, Rect2(0.0, 18.0, FOLDER_SIZE.x, FOLDER_SIZE.y - 36.0), false)
	var bottom := D2Style.box(PAPER_BOTTOM, 18)
	bottom.corner_radius_top_left = 0
	bottom.corner_radius_top_right = 0
	draw_style_box(bottom, Rect2(0.0, FOLDER_SIZE.y - 18.0, FOLDER_SIZE.x, 18.0))
	draw_rect(area.grow(-1.0), Color(0.47, 0.35, 0.2, 0.25), false, 2.0)
	for header: Label in _headers:
		var start_x: float = header.position.x + header.size.x + 16.0
		var line_y: float = header.position.y + header.size.y * 0.5
		var x: float = start_x
		var end_x: float = _line_ends.get(header, FOLDER_SIZE.x - MARGIN)
		while x < end_x:
			draw_line(Vector2(x, line_y), Vector2(minf(x + 10.0, end_x), line_y), Color("b89a72"), 2.0)
			x += 18.0
	_draw_clip(Vector2(FOLDER_SIZE.x - 166.0, -26.0))


## A paper clip over the top edge.
func _draw_clip(at: Vector2) -> void:
	var color := Color("9aa3ad")
	var w: float = 7.0
	var radius: float = 19.0
	var left: float = at.x + w * 0.5
	var right: float = at.x + 46.0 - w * 0.5
	draw_arc(Vector2((left + right) * 0.5, at.y + radius + w * 0.5), (right - left) * 0.5, PI, TAU, 20, color, w, true)
	draw_line(Vector2(left, at.y + radius + w * 0.5), Vector2(left, at.y + 104.0), color, w, true)
	draw_line(Vector2(right, at.y + radius + w * 0.5), Vector2(right, at.y + 104.0), color, w, true)
