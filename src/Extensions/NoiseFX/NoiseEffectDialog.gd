extends ImageEffect


const NOISE_GEN_UI := preload("res://src/UI/Nodes/NoiseGenerator.tscn")
const MIN_HEIGHT := 200
const DEFAULT_NOISE_SIZE := 512 # Godot's default NoiseTexture size
const DEFAULT_NOISE_FREQUENCY := 0.01 # Godot's default FaseNoiseLite frequency
const MAX_SEED := 2147483647 # FastNoiseLite only allows 32-bit integers
const MIN_SEED := -MAX_SEED - 1

var noise_generator: NoiseGenerator
var defaults: Dictionary[String, Variant]
var animated_properties: Array[String]
var bulk_update := false
var previous_noise_size := Vector2i(DEFAULT_NOISE_SIZE, DEFAULT_NOISE_SIZE)
var scaled_frequency_slider: ValueSlider
var blend_skirt_label: Label
var blend_skirt_slider: ValueSlider


func _ready() -> void:
	super._ready()
	_setup_ui()
	_setup_defaults()
	_setup_animated_properties()


func _setup_ui() -> void:
	# This is where content goes in ImageEffectParent
	noise_generator = NOISE_GEN_UI.instantiate()
	aspect_ratio_container.add_sibling(noise_generator)
	
	# Use preview from ImageEffectParent instead
	noise_generator.preview.hide()
	noise_generator.noise_texture.generate_mipmaps = false
	noise_generator.value_changed.connect(_update_on_change)
	
	# The size is set from the project instead
	noise_generator.find_child("SizeLabel").hide()
	noise_generator.size_slider.hide()
	
	# We don't need normal maps
	noise_generator.find_child("NormalMapLabel").hide()
	noise_generator.properties["as_normal_map"].hide()
	
	# NoiseGenerator doesn't include an input for seamless_blend_skirt. Probably an oversight
	# considering it's hidden by default until seamless it checked
	blend_skirt_label = Label.new()
	blend_skirt_label.text = "Seamless Blend Skirt:"
	blend_skirt_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	noise_generator.properties["normalize"].add_sibling(blend_skirt_label)
	blend_skirt_slider = ValueSlider.new()
	blend_skirt_slider.min_value = 0.0
	blend_skirt_slider.max_value = 1.0
	blend_skirt_slider.step = 0.001
	blend_skirt_slider.snap_step = 0.005
	blend_skirt_slider.snap_by_default = true
	blend_skirt_slider.value = 0.1
	blend_skirt_slider.value_changed.connect(
		noise_generator._property_value_changed.bind("seamless_blend_skirt")
	)
	blend_skirt_label.add_sibling(blend_skirt_slider)
	noise_generator.properties["seamless_blend_skirt"] = blend_skirt_slider
	noise_generator.properties["seamless"].toggled.connect(_toggle_seamless)
	
	# Seed slider needs to be constrained to 32-bit int
	var seed_slider: ValueSlider = noise_generator.properties["noise:seed"]
	seed_slider.value_changed.connect(_fix_seed)
	seed_slider.show_progress = false
	
	# Add randomize seed button
	var seed_container := HBoxContainer.new()
	seed_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_slider.add_sibling(seed_container)
	seed_slider.reparent(seed_container)
	var randomize_seed_button := Button.new()
	randomize_seed_button.text = "Randomize"
	randomize_seed_button.pressed.connect(_randomize_seed)
	seed_container.add_child(randomize_seed_button)
	
	# We want a frequency independent of image size instead of the raw value
	var raw_frequency_slider: ValueSlider = noise_generator.properties["noise:frequency"]
	scaled_frequency_slider = ValueSlider.new()
	scaled_frequency_slider.snap_step = raw_frequency_slider.snap_step
	scaled_frequency_slider.show_progress = raw_frequency_slider.show_progress
	scaled_frequency_slider.show_arrows = raw_frequency_slider.show_arrows
	scaled_frequency_slider.min_value = raw_frequency_slider.min_value
	scaled_frequency_slider.max_value = raw_frequency_slider.max_value
	scaled_frequency_slider.step = raw_frequency_slider.step
	scaled_frequency_slider.value = raw_frequency_slider.value
	scaled_frequency_slider.allow_greater = raw_frequency_slider.allow_greater
	scaled_frequency_slider.allow_lesser = raw_frequency_slider.allow_lesser
	scaled_frequency_slider.value_changed.connect(_set_frequency)
	raw_frequency_slider.add_sibling(scaled_frequency_slider)
	raw_frequency_slider.hide()
	
	# Make the ScrollContainer behave well in the popup
	noise_generator.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	noise_generator.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	noise_generator.size_flags_vertical = Control.SIZE_EXPAND_FILL
	noise_generator.custom_minimum_size.y = MIN_HEIGHT
	
	noise_generator.draw.connect(_on_draw)


func _on_draw() -> void:
	# These need to be visible on first draw to stop the dialog resizing when toggling seamless
	blend_skirt_label.visible = noise_generator.properties["seamless"].button_pressed
	blend_skirt_slider.visible = noise_generator.properties["seamless"].button_pressed
	
	# Fix color ramp cursors glitching out on popup
	noise_generator.properties.color_ramp._create_cursors()


func _fix_seed(value: float) -> void:
	var int_value := int(value)
	if int_value < MIN_SEED or int_value > MAX_SEED:
		int_value = clampi(int_value, MIN_SEED, MAX_SEED)
		noise_generator.properties["noise:seed"].value = int_value


func _randomize_seed() -> void:
	var new_seed := randi_range(MIN_SEED, MAX_SEED)
	noise_generator.properties["noise:seed"].value = new_seed
	noise_generator.value_changed.emit(noise_generator.noise_texture)


func _toggle_seamless(value: bool) -> void:
	blend_skirt_label.visible = value
	blend_skirt_slider.visible = value


func _setup_defaults() -> void:
	for prop in noise_generator.properties:
		defaults[prop] = noise_generator.noise_texture.get_indexed(prop)


func _add_animated_float_property(prop_name: String, prop: String) -> void:
	animate_panel.add_float_property(prop_name, noise_generator.properties[prop])
	animated_properties.append(prop)


func _add_animated_vector3_property(prop_name: String, prop: String) -> void:
	var node: ValueSliderV3 = noise_generator.properties[prop]
	var sliders := node.get_sliders()
	animate_panel.add_float_property(prop_name + " X", sliders[0])
	animate_panel.add_float_property(prop_name + " Y", sliders[1])
	animate_panel.add_float_property(prop_name + " Z", sliders[2])
	animated_properties.append(prop + ":x")
	animated_properties.append(prop + ":y")
	animated_properties.append(prop + ":z")


func _add_animated_frequency() -> void:
	animate_panel.add_float_property("Frequency", scaled_frequency_slider)
	animated_properties.append("noise:frequency")


func _setup_animated_properties() -> void:
	_add_animated_frequency()
	_add_animated_vector3_property("Offset", "noise:offset")
	_add_animated_float_property("Fractal Lacunarity", "noise:fractal_lacunarity")
	_add_animated_float_property("Fractal Gain", "noise:fractal_gain")
	_add_animated_float_property("Fractal Weighted Strength", "noise:fractal_weighted_strength")
	_add_animated_float_property("Domain Warp Amplitude", "noise:domain_warp_amplitude")
	_add_animated_float_property("Domain Warp Frequency", "noise:domain_warp_frequency")
	_add_animated_float_property("Domain Warp Lacunarity", "noise:domain_warp_fractal_lacunarity")
	_add_animated_float_property("Domain Warp Gain", "noise:domain_warp_fractal_gain")


func _set_scaled_frequency(value: float) -> void:
	var average_size := (Global.current_project.size.x + Global.current_project.size.y) * 0.5
	var scale := DEFAULT_NOISE_SIZE / average_size
	noise_generator.noise_texture.noise.frequency = value * scale


func _set_frequency(value: float) -> void:
	_set_scaled_frequency(value)
	if !bulk_update:
		update_preview()


func _resize() -> void:
	noise_generator.noise_texture.width = Global.current_project.size.x
	noise_generator.noise_texture.height = Global.current_project.size.y


func update_preview(using_timer := false) -> void:
	_resize()
	super(using_timer)


func _update_on_change(_noise_texture: NoiseTexture2D) -> void:
	if bulk_update:
		return
	
	update_preview()


func _get_animated_float_value(prop: String) -> float:
	return animate_panel.get_animated_value(commit_idx, animated_properties.find(prop))


func _get_animated_vector3_value(prop: String) -> Vector3:
	var first_index := animated_properties.find(prop + ":x")
	
	return Vector3(
		animate_panel.get_animated_value(commit_idx, first_index),
		animate_panel.get_animated_value(commit_idx, first_index+1),
		animate_panel.get_animated_value(commit_idx, first_index+2)
	)


func _update_animated_float_property(prop: String) -> void:
	noise_generator.noise_texture.set_indexed(prop, _get_animated_float_value(prop))


func _update_animated_vector3_property(prop: String) -> void:
	noise_generator.noise_texture.set_indexed(prop, _get_animated_vector3_value(prop))


func _update_animated_frequency() -> void:
	_set_scaled_frequency(_get_animated_float_value("noise:frequency"))


func commit_action(cel: Image, _project := Global.current_project) -> void:
	bulk_update = true
	_update_animated_frequency()
	_update_animated_vector3_property("noise:offset")
	_update_animated_float_property("noise:fractal_lacunarity")
	_update_animated_float_property("noise:fractal_gain")
	_update_animated_float_property("noise:fractal_weighted_strength")
	_update_animated_float_property("noise:domain_warp_amplitude")
	_update_animated_float_property("noise:domain_warp_frequency")
	_update_animated_float_property("noise:domain_warp_fractal_lacunarity")
	_update_animated_float_property("noise:domain_warp_fractal_gain")
	bulk_update = false
	
	# NoiseTexture2D.get_image is threaded, meaning multiple consecutive calls to commit_action
	# would not update the image fast enough using that function. So we have to reimplement
	# the behaviour of get_image on the main thread
	
	var texture: NoiseTexture2D = noise_generator.noise_texture
	var noise: FastNoiseLite = texture.noise
	var image_size := cel.get_size()
	
	var noise_image: Image

	if noise_generator.noise_texture.seamless:
		noise_image = noise.get_seamless_image(
			image_size.x,
			image_size.y,
			texture.invert,
			texture.in_3d_space,
			texture.seamless_blend_skirt,
			texture.normalize
		)
	else:
		noise_image = noise.get_image(
			image_size.x,
			image_size.y,
			texture.invert,
			texture.in_3d_space,
			texture.normalize
		)
	
	if texture.color_ramp:
		var image := Image.create_empty(image_size.x, image_size.y, false, cel.get_format())
		for x in range(image_size.x):
			for y in range(image_size.y):
				image.set_pixel(x, y, texture.color_ramp.sample(noise_image.get_pixel(x, y).r))
		
		cel.copy_from(image)
	else:
		noise_image.convert(cel.get_format())
		cel.copy_from(noise_image)


func _about_to_popup() -> void:
	bulk_update = true
	
	_randomize_seed()
	super()
	
	bulk_update = false
