extends AudioStreamPlayer

const TRACKS := {
	"Pond": preload("res://audio/pond.wav"),
	"Beach": preload("res://audio/beach.wav"),
	"Desert": preload("res://audio/desert.wav"),
}

func _ready() -> void:
	get_parent().ready.connect(_bind_theme_picker)

func _bind_theme_picker() -> void:
	# These scenes build their theme picker during the parent’s _ready().
	var pickers := get_parent().find_children("*", "OptionButton", true, false)
	if pickers.size() != 1:
		push_error("Theme ambience requires one theme picker in the scene.")
		return
	var picker := pickers[0] as OptionButton
	picker.item_selected.connect(func(index: int): play_theme(picker.get_item_text(index)))
	play_theme(picker.get_item_text(picker.selected))

func play_theme(theme: String) -> void:
	stop()
	var track: AudioStreamWAV = TRACKS.get(theme)
	if track == null:
		return
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	track.loop_end = roundi(track.get_length() * track.mix_rate)
	stream = track
	play()
