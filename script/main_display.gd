extends Control 

# Exported PackedScenes so you can assign them in the Godot Inspector
@export var menu_utama: PackedScene
@export var menu_profil_karyawan: PackedScene
@export var menu_data_karyawan: PackedScene
@export var menu_edit_profil_karyawan: PackedScene
@export var menu_peringkat_karyawan: PackedScene
@export var menu_kriteria: PackedScene
@export var menu_laporan: PackedScene

## Replaces current display content with a new instantiated PackedScene
func change_display(new_scene: PackedScene) -> Node:
	if new_scene == null:
		push_error("mak kau scene nya hilang")
		return null
	# Clear previous active display scenes
	for child in get_children():
		child.queue_free()
	# Instantiate and add the new scene
	var instance: Node = new_scene.instantiate()
	add_child(instance)
	return instance
