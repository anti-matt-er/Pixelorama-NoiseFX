extends Node


const IMAGE_EFFECT_PARENT := preload("res://src/UI/Dialogs/ImageEffects/ImageEffectParent.tscn")
const DIALOG_SCRIPT := preload("res://src/Extensions/NoiseFX/NoiseEffectDialog.gd")

var item_id: int
var noisefx_dialog: ImageEffect


func _enter_tree() -> void:
	item_id = ExtensionsApi.menu.add_menu_item(ExtensionsApi.menu.EFFECTS, "Generate Noise", self)

	noisefx_dialog = IMAGE_EFFECT_PARENT.instantiate()
	noisefx_dialog.set_script(DIALOG_SCRIPT)
	noisefx_dialog.title = "Generate Noise"
	ExtensionsApi.dialog.get_dialogs_parent_node().add_child(noisefx_dialog)


func menu_item_clicked() -> void:
	noisefx_dialog.popup_centered()


func _exit_tree() -> void:
	ExtensionsApi.menu.remove_menu_item(ExtensionsApi.menu.EFFECTS, item_id)
	noisefx_dialog.queue_free()
