class_name D2Folder
extends Control
## Menu design 2: the white board on the right (rounded, with a soft plum shadow) and its section
## headers ("1  WHO ARE YOU?" with a thin pink line to the right edge). Was a paper case file with
## a tab and a paper clip until 2026-12-06; the class name stayed.

const FOLDER_SIZE := Vector2(1060.0, 960.0)
const MARGIN: float = 56.0
const LINE := Color("ffc2dd")

var _board: StyleBoxFlat
var _headers: Array[Label] = []
## Where a header's line stops (x) instead of running to the right margin: the line ends before a
## field that sits on it (the name field).
var _line_ends: Dictionary = {}


func _ready() -> void:
	size = FOLDER_SIZE
	pivot_offset = FOLDER_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board = D2Style.box(D2Style.PAPER, 28)
	_board.shadow_color = Color(D2Style.PLUM, 0.28)
	_board.shadow_size = 30
	_board.shadow_offset = Vector2(0.0, 16.0)


## Center a control vertically on a header's line (the line is at the middle of the header label).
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


## A section header at y (folder coordinates).
func add_header(text: String, y: float) -> Label:
	var header := D2Style.label(text, D2Style.BLACK, 26, D2Style.PINK_INK, 1)
	D2Style.place(header, Vector2(MARGIN, y))
	add_child(header)
	_headers.append(header)
	header.resized.connect(queue_redraw)
	return header


func _draw() -> void:
	draw_style_box(_board, Rect2(Vector2.ZERO, FOLDER_SIZE))
	for header: Label in _headers:
		var start_x: float = header.position.x + header.size.x + 18.0
		var line_y: float = header.position.y + header.size.y * 0.5
		var end_x: float = _line_ends.get(header, FOLDER_SIZE.x - MARGIN)
		if end_x > start_x:
			draw_line(Vector2(start_x, line_y), Vector2(end_x, line_y), LINE, 3.0)
