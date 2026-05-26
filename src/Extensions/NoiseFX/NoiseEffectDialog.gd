extends ImageEffect


const NOISE_GEN_UI := preload("res://src/UI/Nodes/NoiseGenerator.tscn")
const MIN_HEIGHT := 200
const DEFAULT_NOISE_SIZE := 512 # Godot's default NoiseTexture size
const DEFAULT_NOISE_FREQUENCY := 0.01 # Godot's default FaseNoiseLite frequency

var noise_generator: NoiseGenerator
var defaults: Dictionary[String, Variant]


func _ready() -> void:
	super._ready()
	_setup_ui()
	_setup_defaults()


func _setup_ui() -> void:
	noise_generator = NOISE_GEN_UI.instantiate()
	aspect_ratio_container.add_sibling(noise_generator)
	
	# Use preview from ImageEffectParent instead
	noise_generator.preview.hide()
	noise_generator.preview = preview
	noise_generator.noise_texture.generate_mipmaps = false
	
	noise_generator.find_child("SizeLabel").hide()
	noise_generator.size_slider.hide()
	noise_generator.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	noise_generator.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	noise_generator.size_flags_vertical = Control.SIZE_EXPAND_FILL
	noise_generator.custom_minimum_size.y = MIN_HEIGHT
	
	noise_generator.draw.connect(_fix_color_ramp_cursors)


func _fix_color_ramp_cursors() -> void:
	# Fix color ramp cursors glitching out on popup
	noise_generator.properties.color_ramp._create_cursors()


func _setup_defaults() -> void:
	for prop in noise_generator.properties:
		defaults[prop] = noise_generator.noise_texture.get_indexed(prop)


func _resize() -> void:
	noise_generator.noise_texture.width = Global.current_project.size.x
	noise_generator.noise_texture.height = Global.current_project.size.y


func update_preview(using_timer := false) -> void:
	# Generator UI handles updating the preview image, all we need to do is
	# keep ours in sync
	
	_resize()
	preview_image.copy_from(noise_generator.noise_texture.get_image())
	preview.texture = noise_generator.noise_texture


func commit_action(cel: Image, _project := Global.current_project) -> void:
	var image := noise_generator.noise_texture.get_image()
	image.convert(cel.get_format())
	cel.copy_from(image)


func _reset() -> void:
	for prop in noise_generator.properties:
		if prop in ["noise:seed", "noise:frequency"]:
			# These get changed anyway
			continue
		
		noise_generator.noise_texture.set_indexed(prop, defaults[prop])


func _about_to_popup() -> void:
	super()
	
	_reset()
	
	randomize()
	noise_generator.noise_texture.noise.seed = randi()
	
	var average_size := (Global.current_project.size.x + Global.current_project.size.y) * 0.5
	var scale := DEFAULT_NOISE_SIZE / average_size
	noise_generator.noise_texture.noise.frequency = DEFAULT_NOISE_FREQUENCY * scale
	noise_generator._set_node_values()
	
	_resize()
