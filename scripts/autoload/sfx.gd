extends Node
## All audio. Autoload: Sfx. STUB - see docs/DESIGN.md for the contract.


func play(_sound: StringName, _pitch: float = 1.0, _volume_db: float = 0.0) -> void:
	pass


## Musical footstep: climbs a scale as `streak` grows.
func play_step(_streak: int) -> void:
	pass


func start_fuse() -> void:
	pass


func stop_fuse() -> void:
	pass


## 0 = calm, 1 = about to blow. Called every frame while the fuse burns.
func set_tension(_amount: float) -> void:
	pass


## &"menu", &"game" or &"credits"; &"" fades music out.
func play_music(_track: StringName) -> void:
	pass


## Duck / low-pass the music (pause menu, stuck, after an explosion).
func set_muffled(_muffled: bool) -> void:
	pass
