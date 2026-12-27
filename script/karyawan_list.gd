extends VBoxContainer

signal edit_candidate_requested(candidate: CandidateData)

@onready var project_list: VBoxContainer = %ProjectList
@onready var search_box: LineEdit = $Header/SearchBox
@onready var add_data_button: Button = $Header/TambahData

var file_dialog: FileDialog
var all_candidates: Array[CandidateData] = []

func _ready() -> void:
	_setup_file_dialog()
	add_data_button.pressed.connect(_on_add_data_pressed)
	search_box.text_changed.connect(_render_candidate_list)
	load_candidates()

func _setup_file_dialog() -> void:
	file_dialog = FileDialog.new()
	file_dialog.title = "Pilih File Data Karyawan"
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.filters = PackedStringArray([
		"*.csv ; CSV Files (*.csv)",
		"*.xlsx ; Excel Workbook (*.xlsx)",
		"*.tres ; Resource Files (*.tres)"
	])
	file_dialog.use_native_dialog = true
	file_dialog.file_selected.connect(_on_file_selected)
	add_child(file_dialog)

func _on_add_data_pressed() -> void:
	if ProjectManager.active_project_dir.is_empty():
		push_warning("KaryawanList: Create or open a project before importing candidate data.")
		return
	print(edit_candidate_requested)
	file_dialog.popup_centered(Vector2i(700, 500))

func _on_file_selected(path: String) -> void:
	match path.get_extension().to_lower():
		"csv":
			var converter := CsvConverter.new()
			if converter.import_from_path(path):
				load_candidates()
		"xlsx":
			var xlsx_importer := XlsxImporter.new()
			var csv_path := "user://xlsx_import.csv"
			if xlsx_importer.convert_to_csv(path, csv_path):
				var converter := CsvConverter.new()
				if converter.import_from_path(csv_path):
					load_candidates()
		"tres":
			_import_candidate_resource(path)
		_:
			push_warning("KaryawanList: Unsupported file format: " + path.get_extension())

func _import_candidate_resource(path: String) -> void:
	if ProjectManager.active_project_dir.is_empty():
		push_warning("KaryawanList: Create or open a project before importing candidate data.")
		return
	var candidate := ResourceLoader.load(path) as CandidateData
	if candidate == null:
		push_error("KaryawanList: Cannot load candidate resource: " + path)
		return

	var resource_path := ProjectManager.get_active_candidate_resources_dir().path_join(
		"kandidat_import_" + str(Time.get_ticks_usec()) + ".tres"
	)
	var save_error := ResourceSaver.save(candidate, resource_path)
	if save_error != OK:
		push_error("KaryawanList: Cannot save imported candidate: " + error_string(save_error))
		return
	load_candidates()

func load_candidates() -> void:
	all_candidates.clear()
	if not ProjectManager.active_project_dir.is_empty():
		var resources_dir := ProjectManager.get_active_candidate_resources_dir()
		var dir := DirAccess.open(resources_dir)
		if dir == null:
			push_error("KaryawanList: Cannot open project resources: " + resources_dir)
		else:
			for file_name in dir.get_files():
				var clean_filename := file_name.trim_suffix(".remap")
				if clean_filename.ends_with(".tres"):
					var candidate_path := resources_dir.path_join(clean_filename)
					var candidate := ResourceLoader.load(
						candidate_path,
						"",
						ResourceLoader.CACHE_MODE_REPLACE
					) as CandidateData
					if candidate == null:
						push_error("KaryawanList: Cannot load project candidate: " + candidate_path)
					else:
						all_candidates.append(candidate)
	_render_candidate_list(search_box.text)

func _render_candidate_list(query: String = "") -> void:
	for child in project_list.get_children():
		child.queue_free()

	var normalized_query := query.strip_edges().to_lower()
	var visible_count := 0
	for candidate in all_candidates:
		if not normalized_query.is_empty():
			var search_text := (candidate.id + " " + candidate.nama).to_lower()
			if not search_text.contains(normalized_query):
				continue
		project_list.add_child(_create_candidate_button(candidate))
		visible_count += 1

	if visible_count == 0:
		var empty_label := Label.new()
		empty_label.text = "Tidak ada data karyawan. Import CSV/XLSX atau tambahkan file TRES."
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		project_list.add_child(empty_label)

func _create_candidate_button(candidate: CandidateData) -> Button:
	var button := Button.new()
	var criteria_summary := PackedStringArray()
	for key in candidate.criteria:
		criteria_summary.append("%s: %s" % [str(key).capitalize(), str(candidate.criteria[key])])
	button.text = "%s  |  %s" % [candidate.id, candidate.nama]
	if not criteria_summary.is_empty():
		button.text += "  |  " + "  ".join(criteria_summary)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(_on_candidate_pressed.bind(candidate))
	return button

func _on_candidate_pressed(candidate: CandidateData) -> void:
	edit_candidate_requested.emit(candidate)
