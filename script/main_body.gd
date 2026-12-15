extends HBoxContainer

@onready var main_display = $MainDisplay
@onready var v_box_container: VBoxContainer = $ListMenu/SideNavbar/VBoxContainer

func _ready() -> void:
	ProjectManager.project_activated.connect(_on_project_activated)
	ProjectManager.project_closed.connect(_on_project_closed)

	# Map each button node name to its corresponding display target
	var menu_map = {
		"MenuUtama": main_display.menu_utama,
		"ProfilKaryawan": main_display.menu_profil_karyawan,
		"DataKaryawan": main_display.menu_data_karyawan,
		"PeringkatKaryawan": main_display.menu_peringkat_karyawan,
		"Kriteria": main_display.menu_kriteria,
		"Laporan": main_display.menu_laporan
	}
	
	# Configure buttons and dynamically connect pressed signals
	for child in v_box_container.get_children():
		if child is Button and child.name in menu_map:
			child.toggle_mode = true # Enables visual toggle state strictly via code
			var target_display = menu_map[child.name]
			child.pressed.connect(_select_menu.bind(child, target_display))
			
	# Set default starting page to MenuUtama
	var default_button = v_box_container.get_node_or_null("MenuUtama")
	if default_button:
		_select_menu(default_button, main_display.menu_utama)

	if ProjectManager.active_project_dir.is_empty():
		_set_project_menus_enabled(false)
	else:
		_on_project_activated(
			ProjectManager.active_project_dir,
			ProjectManager.active_project_manifest
		)

# Handles display switching and visual updates in one central place
func _select_menu(active_button: Button, target_display: PackedScene) -> void:
	var instance: Node = main_display.change_display(target_display)
	if active_button.name == "ProfilKaryawan" and instance != null:
		if instance.has_signal("edit_candidate_requested"):
			instance.connect("edit_candidate_requested", _open_candidate_profile)
	
	# Highlight only the active button visually without triggering signals
	for child in v_box_container.get_children():
		if child is Button:
			child.set_pressed_no_signal(child == active_button)

func _open_candidate_profile(candidate: CandidateData) -> void:
	var editor: Node = main_display.change_display(main_display.menu_edit_profil_karyawan)
	if editor == null:
		return
	if editor.has_signal("close_requested"):
		editor.connect("close_requested", _return_to_candidate_list)
	if editor.has_method("set_candidate"):
		editor.call("set_candidate", candidate)

func _return_to_candidate_list() -> void:
	var profile_button := v_box_container.get_node_or_null("ProfilKaryawan") as Button
	if profile_button != null:
		_select_menu(profile_button, main_display.menu_profil_karyawan)

func _on_project_activated(_project_dir: String, _manifest: Dictionary) -> void:
	_set_project_menus_enabled(true)
	var profile_button := v_box_container.get_node_or_null("ProfilKaryawan") as Button
	if profile_button != null:
		_select_menu(profile_button, main_display.menu_profil_karyawan)

func _on_project_closed() -> void:
	_set_project_menus_enabled(false)
	var home_button := v_box_container.get_node_or_null("MenuUtama") as Button
	if home_button != null:
		_select_menu(home_button, main_display.menu_utama)

func _set_project_menus_enabled(enabled: bool) -> void:
	for button_name in ["ProfilKaryawan", "DataKaryawan", "PeringkatKaryawan", "Kriteria", "Laporan"]:
		var button := v_box_container.get_node_or_null(button_name) as Button
		if button != null:
			button.disabled = not enabled
