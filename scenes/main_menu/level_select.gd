extends MenuPage
## Campaign level select.

signal level_chosen(index: int)

const COLUMNS: int = 5
const CELL_SIZE := Vector2(40, 34)

var _cells: Array[LevelCell] = []

@onready var grid: GridContainer = $Grid
@onready var name_label: Label = $Info/Lines/Name
@onready var note_label: Label = $Info/Lines/Note
@onready var total_label: Label = $Total


func _ready() -> void:
	super()
	grid.columns = COLUMNS
	for i in Levels.COUNT:
		var cell := LevelCell.new()
		cell.custom_minimum_size = CELL_SIZE
		grid.add_child(cell)
		MenuKit.wire(cell, &"")
		cell.focus_entered.connect(_show_info.bind(i))
		cell.pressed.connect(_on_cell_pressed.bind(cell))
		_cells.append(cell)
	_link_focus()


func _on_open() -> void:
	for i in _cells.size():
		_cells[i].setup(i)
	total_label.text = "%d/%d" % [Progress.total_stars(), Levels.COUNT * 3]
	$TotalStar.queue_redraw()
	# start on the newest unlocked bomb, or on the one just played
	var index := clampi(Progress.unlocked_levels - 1, 0, _cells.size() - 1)
	if Progress.mode == Progress.Mode.CAMPAIGN and Progress.level_index > 0:
		index = clampi(Progress.level_index, 0, index)
	first_focus = _cells[index]
	_show_info(index)


func _link_focus() -> void:
	var count := _cells.size()
	for i in count:
		var cell := _cells[i]
		cell.focus_neighbor_left = cell.get_path_to(_cells[posmod(i - 1, count)])
		cell.focus_neighbor_right = cell.get_path_to(_cells[(i + 1) % count])
		cell.focus_neighbor_top = cell.get_path_to(_cells[i - COLUMNS] if i >= COLUMNS else back_button)
		cell.focus_neighbor_bottom = cell.get_path_to(_cells[i + COLUMNS] if i + COLUMNS < count else back_button)
	back_button.focus_neighbor_top = back_button.get_path_to(_cells[count - COLUMNS])
	back_button.focus_neighbor_bottom = back_button.get_path_to(_cells[0])


func _show_info(index: int) -> void:
	var cell := _cells[index]
	if cell.locked:
		name_label.text = "LOCKED"
		note_label.text = "Defuse bomb %d first" % index
		return
	name_label.text = String(Levels.get_level(index).get("name", "BOMB %d" % (index + 1))).to_upper()
	match cell.stars:
		0: note_label.text = "Not defused yet"
		1: note_label.text = "Finish with 20 % of the fuse for 2 stars"
		2: note_label.text = "Finish with %d %% of the fuse for 3 stars" % roundi(Game.THREE_STARS_RATIO * 100)
		_: note_label.text = "Perfectly defused"


func _on_cell_pressed(cell: LevelCell) -> void:
	if cell.locked:
		Sfx.play(&"blocked")
		return
	Sfx.play(&"ui_accept")
	level_chosen.emit(cell.index)
