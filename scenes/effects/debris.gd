class_name Debris
extends Node2D
## Pool of texture chunks that fly, bounce on the ground and fade.
##
## Every chunk has a point on the ground (`_ground`) and a height above it, so it
## can bounce in a top-down picture. The state lives in packed arrays and all of
## it is drawn from one _draw(): a few hundred chunks cost one node.

const MAX_CHUNKS := 640
const GRAVITY := 520.0
const BOUNCE := 0.42
const SHADOW_COLOR := Color(0.055, 0.05, 0.04, 0.35)
const HOT_COLOR := Color(1.9, 1.05, 0.45)
const WARM_COLOR := Color(1.35, 0.62, 0.36)

var _count := 0
var _ground := PackedVector2Array()
var _velocity := PackedVector2Array()
var _height := PackedFloat32Array()
var _rise := PackedFloat32Array()
var _life := PackedFloat32Array()
var _heat := PackedFloat32Array()      # seconds the chunk still glows
var _source := PackedVector2Array()    # top-left corner in the texture
var _size := PackedFloat32Array()
var _flip := PackedByteArray()         # bit 0/1: mirrored, bit 2: turned
var _texture := PackedInt32Array()     # index into _textures

var _textures: Array[Texture2D] = []
var _solid_cells: Dictionary = {}      # "texture id:cell" -> PackedVector2Array


func _init() -> void:
	_ground.resize(MAX_CHUNKS)
	_velocity.resize(MAX_CHUNKS)
	_height.resize(MAX_CHUNKS)
	_rise.resize(MAX_CHUNKS)
	_life.resize(MAX_CHUNKS)
	_heat.resize(MAX_CHUNKS)
	_source.resize(MAX_CHUNKS)
	_size.resize(MAX_CHUNKS)
	_flip.resize(MAX_CHUNKS)
	_texture.resize(MAX_CHUNKS)


func _ready() -> void:
	set_process(false)


func get_count() -> int:
	return _count


func clear() -> void:
	_count = 0
	set_process(false)
	queue_redraw()


## Reads the texture once and remembers which cells hold any pixels. Called ahead
## of time for the known textures, because reading pixels back is slow on the web.
func prepare(texture: Texture2D, cell: int) -> PackedVector2Array:
	var key := "%d:%d" % [texture.get_instance_id(), cell]
	if _solid_cells.has(key):
		return _solid_cells[key]

	var cells := PackedVector2Array()
	var width := texture.get_width()
	var height := texture.get_height()
	var image := texture.get_image()
	if image != null and image.is_compressed():
		image.decompress()
	for y in range(0, height - cell + 1, cell):
		for x in range(0, width - cell + 1, cell):
			if image == null or not image.get_region(Rect2i(x, y, cell, cell)).is_invisible():
				cells.append(Vector2(x, y))
	_solid_cells[key] = cells
	if not _textures.has(texture):
		_textures.append(texture)
	return cells


## Cuts `texture`, centred on `center`, into chunks thrown away from `origin`.
## `share` 0..1 keeps only a part of them, `floor_y` puts the ground of all chunks
## on one line (things seen from the side) instead of under each chunk.
func shatter(texture: Texture2D, center: Vector2, origin: Vector2, power: float, options: Dictionary = {}) -> void:
	var cell: int = options.get("cell", 4)
	var share: float = options.get("share", 1.0)
	var lift: float = options.get("lift", 110.0)
	var life: float = options.get("life", 0.7)
	var heat: float = options.get("heat", 0.0)
	var push: Vector2 = options.get("push", Vector2.ZERO)
	var floor_y: float = options.get("floor_y", -1.0)

	var cells := prepare(texture, cell)
	var texture_index := _textures.find(texture)
	var corner := center - texture.get_size() * 0.5
	var half := Vector2(cell, cell) * 0.5

	for source in cells:
		if share < 1.0 and randf() > share:
			continue
		if _count >= MAX_CHUNKS:
			break
		var at := corner + source + half
		var away := at - origin
		var direction := away.normalized() if away.length_squared() > 1.0 else Vector2.from_angle(randf() * TAU)
		direction = direction.rotated(randf_range(-0.45, 0.45))

		var i := _count
		_count += 1
		_velocity[i] = direction * power * randf_range(0.35, 1.15) + push * randf_range(0.6, 1.2)
		_rise[i] = lift * randf_range(0.45, 1.25)
		if floor_y >= 0.0:
			_ground[i] = Vector2(at.x, floor_y + randf_range(-5.0, 9.0))
			_height[i] = maxf(0.0, _ground[i].y - at.y)
			_velocity[i].y *= 0.45
		else:
			_ground[i] = at
			_height[i] = 0.0
		_life[i] = life * randf_range(0.6, 1.25)
		_heat[i] = heat * randf_range(0.3, 1.2)
		_source[i] = source
		_size[i] = cell
		_flip[i] = 0
		_texture[i] = texture_index

	if _count > 0:
		set_process(true)
		queue_redraw()


func _process(delta: float) -> void:
	var i := 0
	while i < _count:
		_life[i] -= delta
		if _life[i] <= 0.0:
			_remove(i)
			continue
		if _heat[i] > 0.0:
			_heat[i] -= delta
		var rise := _rise[i]
		var height := _height[i]
		# A chunk that came to rest costs nothing more than its lifetime.
		if rise != 0.0 or height > 0.0:
			_ground[i] += _velocity[i] * delta
			rise -= GRAVITY * delta
			height += rise * delta
			if height <= 0.0:
				height = 0.0
				_velocity[i] *= 0.55
				rise = -rise * BOUNCE
				if rise < 26.0:
					rise = 0.0
				_flip[i] = randi() & 7
			elif randf() < delta * 14.0:
				_flip[i] = randi() & 7
			_rise[i] = rise
			_height[i] = height
		i += 1
	if _count == 0:
		set_process(false)
	queue_redraw()


func _remove(i: int) -> void:
	_count -= 1
	var last := _count
	_ground[i] = _ground[last]
	_velocity[i] = _velocity[last]
	_height[i] = _height[last]
	_rise[i] = _rise[last]
	_life[i] = _life[last]
	_heat[i] = _heat[last]
	_source[i] = _source[last]
	_size[i] = _size[last]
	_flip[i] = _flip[last]
	_texture[i] = _texture[last]


func _draw() -> void:
	# Shadows first, so that no shadow lands on a neighbouring chunk.
	for i in _count:
		if _height[i] > 2.0:
			var width := _size[i] - (1.0 if _height[i] > 18.0 else 0.0)
			draw_rect(Rect2((_ground[i] - Vector2(width * 0.5, 0.0)).round(), Vector2(width, 2.0)), SHADOW_COLOR)

	for i in _count:
		var size := _size[i]
		var life := _life[i]
		# Fading in steps: the chunk crumbles to half its size, then goes pale.
		var drawn := size if life > 0.14 else size * 0.5
		var color := Color.WHITE
		if _heat[i] > 0.0:
			color = HOT_COLOR if _heat[i] > 0.35 else WARM_COLOR
		if life < 0.24:
			color.a = 0.75 if life > 0.07 else 0.4
		var at := _ground[i]
		at = Vector2(at.x - drawn * 0.5, at.y - _height[i] - drawn * 0.5).round()
		var flip := _flip[i]
		var extent := Vector2(-drawn if flip & 1 else drawn, -drawn if flip & 2 else drawn)
		draw_texture_rect_region(_textures[_texture[i]], Rect2(at, extent),
				Rect2(_source[i], Vector2(size, size)), color, (flip & 4) != 0)
