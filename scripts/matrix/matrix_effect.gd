class_name MatrixEffect
extends RefCounted

## Base class for composable dot-matrix visual effects (spell FX, pulses, hacking modes).

var id: StringName = &""
var duration: float = -1.0 # < 0 means persistent until explicitly removed
var elapsed: float = 0.0
var intensity: float = 1.0
var blocks_face: bool = false
var shader_cast_fx: float = 0.0
var shader_glitch: float = 0.0

## Advances effect state. Return false when the effect has finished.
func step(delta: float, _grid_cols: int, _grid_rows: int) -> bool:
	elapsed += delta
	if duration >= 0.0 and elapsed >= duration:
		return false
	return true

## Stamps this effect into the dot-matrix buffer.
func stamp(_buf: DotMatrixBuffer, _ctx: Dictionary) -> void:
	pass
