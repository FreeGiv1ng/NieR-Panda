extends Node

const EXTERNAL := "user://p2f-review-external.wav"
const ABSENT := "user://p2f-review-unavailable.wav"
const SOURCE_NAMES := {"builtin": "内置", "external": "获准外部副本", "silent": "静默"}
@onready var status: Label = $ReviewPanel/Status
@onready var player = $Preview.player
var copy_error := OK


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().title = "NieR:Panda | F.5 单轨试听"
	copy_error = DirAccess.copy_absolute(ProjectSettings.globalize_path(player.SAMPLE),
			ProjectSettings.globalize_path(EXTERNAL))
	update_status()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				player.load_sources(player.candidate(player.SAMPLE), player.candidate(EXTERNAL))
			KEY_2:
				player.load_sources(player.candidate(ABSENT), player.candidate(EXTERNAL))
			KEY_3:
				player.load_sources(player.candidate(ABSENT), player.candidate(ABSENT))
			_:
				return
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	update_status()


func update_status() -> void:
	var position_text := "%.2f / 1.00 秒" % player.get_playback_position() if player.playing else "—"
	status.text = ("P2F-SINE-01    1 内置    2 外部回退    3 两级缺失    Esc 暂停／恢复房间\n"
			+ "来源：%s    房间：%s    播放位置：%s    累计起播：%d" % [
				SOURCE_NAMES[player.selected], "暂停" if get_tree().paused else "运行",
				position_text, player.starts])
	if copy_error != OK:
		status.text += "\n外部试听副本准备失败：" + error_string(copy_error)
