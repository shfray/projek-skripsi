extends VBoxContainer

signal close_requested

@onready var summary_label: Label = $HeaderCard/ColorRect2/PanelContainer/HBoxContainer/TextEdit2
@onready var info_label: Label = $HBoxContainer2/PanelContainer/HBoxContainer/PanelContainer2/TextEdit2
@onready var criteria_list: VBoxContainer = $HBoxContainer2/PanelContainer2/HBoxContainer/PanelContainer2/VBoxContainer
@onready var back_button: Button = $HeaderCard/ColorRect2/PanelContainer/HBoxContainer/BackButton
@onready var edit_button: Button = $HeaderCard/ColorRect2/PanelContainer/HBoxContainer/Button

var candidate: CandidateData
var status_label: Label
var edit_dialog: ConfirmationDialog
var edit_form: VBoxContainer
var id_input: LineEdit
var name_input: LineEdit
var criteria_inputs: Dictionary = {}

func _ready() -> void:
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status_label)
	back_button.pressed.connect(func() -> void: close_requested.emit())
	edit_button.pressed.connect(_show_edit_dialog)
	_create_edit_dialog()

func set_candidate(candidate_data: CandidateData) -> void:
	candidate = candidate_data
	_render_profile()

func _render_profile() -> void:
	if candidate == null:
		summary_label.text = "Data karyawan tidak tersedia."
		info_label.text = ""
		edit_button.disabled = true
		return

	edit_button.disabled = false
	summary_label.text = "%s\nID: %s" % [candidate.nama, candidate.id]
	info_label.text = "Nama: %s\nID Karyawan: %s" % [candidate.nama, candidate.id]
	for child in criteria_list.get_children():
		child.queue_free()

	if candidate.criteria.is_empty():
		var empty_label := Label.new()
		empty_label.text = "Belum ada kriteria penilaian."
		criteria_list.add_child(empty_label)
		return

	for key in candidate.criteria:
		var score := float(candidate.criteria[key])
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var criterion_label := Label.new()
		criterion_label.text = str(key).capitalize()
		criterion_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(criterion_label)

		var progress := ProgressBar.new()
		progress.min_value = 0.0
		progress.max_value = maxf(100.0, score)
		progress.value = score
		progress.show_percentage = false
		progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(progress)

		var score_label := Label.new()
		score_label.text = str(score)
		score_label.custom_minimum_size = Vector2(64.0, 0.0)
		score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(score_label)
		criteria_list.add_child(row)

func _create_edit_dialog() -> void:
	edit_dialog = ConfirmationDialog.new()
	edit_dialog.title = "Edit Profil Karyawan"
	edit_dialog.dialog_text = "Ubah ID, nama, dan nilai kriteria karyawan."
	edit_dialog.confirmed.connect(_save_candidate)
	add_child(edit_dialog)

	edit_form = VBoxContainer.new()
	edit_dialog.add_child(edit_form)

func _show_edit_dialog() -> void:
	if candidate == null:
		return

	for child in edit_form.get_children():
		child.queue_free()
	criteria_inputs.clear()

	id_input = _add_text_field("ID Karyawan", candidate.id)
	name_input = _add_text_field("Nama Karyawan", candidate.nama)
	for key in candidate.criteria:
		var field := _add_text_field(str(key).capitalize(), str(candidate.criteria[key]))
		criteria_inputs[key] = field

	edit_dialog.popup_centered(Vector2i(520, 600))

func _add_text_field(label_text: String, initial_value: String) -> LineEdit:
	var label := Label.new()
	label.text = label_text
	edit_form.add_child(label)

	var input := LineEdit.new()
	input.text = initial_value
	edit_form.add_child(input)
	return input

func _save_candidate() -> void:
	if candidate == null or ProjectManager.active_project_dir.is_empty():
		_show_error("Tidak ada project aktif atau profil yang dipilih.")
		return

	var updated_id := id_input.text.strip_edges()
	var updated_name := name_input.text.strip_edges()
	if updated_id.is_empty() or updated_name.is_empty():
		_show_error("ID dan nama karyawan wajib diisi.")
		return

	var updated_criteria: Dictionary = {}
	for key in criteria_inputs:
		var value_input := criteria_inputs[key] as LineEdit
		var value_text := value_input.text.strip_edges()
		if not value_text.is_valid_float():
			_show_error("Nilai kriteria %s harus berupa angka." % str(key))
			return
		updated_criteria[key] = value_text.to_float()

	var resources_dir := ProjectManager.get_active_candidate_resources_dir()
	var project_resources_prefix := resources_dir.trim_suffix("/") + "/"
	if not candidate.resource_path.begins_with(project_resources_prefix):
		_show_error("Profil ini bukan bagian dari project yang sedang aktif.")
		return

	candidate.id = updated_id
	candidate.nama = updated_name
	candidate.criteria = updated_criteria
	var save_error := ResourceSaver.save(candidate, candidate.resource_path)
	if save_error != OK:
		_show_error("Tidak dapat menyimpan profil karyawan: " + error_string(save_error))
		return
	if not _sync_project_csv(resources_dir):
		_show_error("Profil tersimpan, tetapi CSV project gagal diperbarui.")
		return

	status_label.text = "Profil berhasil disimpan."
	_render_profile()

func _sync_project_csv(resources_dir: String) -> bool:
	var dir := DirAccess.open(resources_dir)
	if dir == null:
		push_error("ProfilKaryawan: Cannot open project resources: " + resources_dir)
		return false

	var rows: Array = []
	for file_name in dir.get_files():
		if not file_name.ends_with(".tres"):
			continue
		var resource_path := resources_dir.path_join(file_name)
		var loaded_candidate := ResourceLoader.load(
			resource_path,
			"",
			ResourceLoader.CACHE_MODE_REPLACE
		) as CandidateData
		if loaded_candidate == null:
			push_error("ProfilKaryawan: Cannot load project candidate: " + resource_path)
			return false
		var row_candidate := candidate if loaded_candidate.resource_path == candidate.resource_path else loaded_candidate
		rows.append({
			"id": row_candidate.id,
			"nama": row_candidate.nama,
			"criteria": row_candidate.criteria.duplicate(true)
		})

	if rows.is_empty():
		push_error("ProfilKaryawan: No project candidates were found to synchronize.")
		return false
	return CsvConverter.new().save_candidates_to_csv(
		rows,
		ProjectManager.get_active_candidate_csv_path()
	)

func _show_error(message: String) -> void:
	status_label.text = message
	push_error("ProfilKaryawan: " + message)
