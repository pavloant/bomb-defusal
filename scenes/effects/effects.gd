class_name Effects
extends Node2D
## Every visual effect of the Game scene. STUB - see docs/DESIGN.md.
## All positions are global.


func plate_landed(_pos: Vector2) -> void:
	pass


func plate_stepped(_pos: Vector2, _value_left: int) -> void:
	pass


func plate_cleared(_pos: Vector2, _texture: Texture2D) -> void:
	pass


func portal_jump(_from: Vector2, _to: Vector2) -> void:
	pass


func coolant_released(_from: Vector2, _bomb_pos: Vector2) -> void:
	pass


func move_blocked(_pos: Vector2, _dir: Vector2i) -> void:
	pass


func stuck_warning(_pos: Vector2) -> void:
	pass


func rewind() -> void:
	pass


func explode(_bomb_pos: Vector2, _plates: Array[Node2D]) -> void:
	pass


func defused(_bomb_pos: Vector2, _path: PackedVector2Array) -> void:
	pass


## 0 = calm, 1 = about to blow. Called every frame while the fuse burns.
func set_danger(_amount: float) -> void:
	pass


## Clears everything left over from the previous bomb.
func reset() -> void:
	pass
