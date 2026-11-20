class_name TargetRadarCanvas
extends Control

## Canvas surface inside the SubViewport that receives draw calls from TargetAcquisitionDisplay

var display_controller: TargetAcquisitionDisplay = null

func _draw() -> void:
	if display_controller:
		display_controller.render_radar_canvas(self)

