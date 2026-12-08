extends Node2D

const TARGET = preload("res://target.tscn")
const REQUIRED_TAPS := 16
const ROUND_SECONDS := 10.0
const MILESTONE_MESSAGES := {
	4: "Good!",
	8: "Amazing!",
	12: "Outstanding!",
}

@onready var targets: Node2D = $Targets
@onready var deadline: Timer = $Deadline
@onready var clock: Label = $HUD/Header/Clock
@onready var charge: ProgressBar = $HUD/Header/Charge
@onready var milestone: Label = $HUD/Header/Milestone
@onready var respawn_timer: Timer = $RespawnTimer
@onready var milestone_timer: Timer = $MilestoneTimer
@onready var result: CenterContainer = $HUD/Result
@onready var message: Label = $HUD/Result/Actions/Message
@onready var play: Button = $HUD/Result/Actions/Play
@onready var reward_audio: AudioStreamPlayer = $RewardAudio

var hits := 0
var round_active := false
var burst: CPUParticles2D

func _ready() -> void:
	clock.text = "Surge · 10.0 s"
	message.text = "Tap to charge"
	charge.max_value = REQUIRED_TAPS
	deadline.timeout.connect(func(): finish_round(false))
	milestone_timer.timeout.connect(clear_milestone)
	respawn_timer.timeout.connect(spawn_target)
	play.pressed.connect(start_round)
	$HUD/Result/Actions/Menu.pressed.connect(
		func(): get_tree().change_scene_to_file("res://main.tscn")
	)
	reward_audio.stream = build_reward_sound()

func _process(_delta: float) -> void:
	if round_active:
		clock.text = "Surge · %.1f s" % deadline.time_left

func start_round() -> void:
	if is_instance_valid(burst):
		burst.queue_free()
	reward_audio.stop()
	hits = 0
	charge.value = 0
	clear_milestone()
	result.hide()
	round_active = true
	deadline.start(ROUND_SECONDS)
	spawn_target()

func spawn_target() -> void:
	if not round_active or deadline.time_left <= 0.0:
		return
	var screen := get_viewport_rect().size
	var target := TARGET.instantiate() as Area2D
	target.position = Vector2(
		randf_range(36.0, maxf(36.0, screen.x - 36.0)),
		randf_range(160.0, maxf(160.0, screen.y - 52.0))
	)
	target.connect("tapped", register_hit)
	targets.add_child(target)

func register_hit() -> void:
	if not round_active:
		return
	if deadline.time_left <= 0.0:
		finish_round(false)
		return
	hits += 1
	charge.value = hits
	if MILESTONE_MESSAGES.has(hits):
		milestone.text = MILESTONE_MESSAGES[hits]
		milestone_timer.start()
	if hits == REQUIRED_TAPS:
		finish_round(true)
		return
	respawn_timer.start()
	Input.vibrate_handheld(22)

func clear_milestone() -> void:
	milestone_timer.stop()
	milestone.text = ""

func finish_round(won: bool) -> void:
	round_active = false
	deadline.stop()
	respawn_timer.stop()
	clear_milestone()
	for target in targets.get_children():
		target.queue_free()
	if not won:
		clock.text = "Surge · 0.0 s"
	message.text = "Fully charged!" if won else "Time’s up"
	play.text = "Play again"
	result.show()
	if won:
		show_reward()

func show_reward() -> void:
	burst = CPUParticles2D.new()
	burst.position = get_viewport_rect().size * Vector2(0.5, 0.28)
	burst.emitting = false
	burst.one_shot = true
	burst.amount = 80
	burst.lifetime = 1.1
	burst.explosiveness = 1.0
	burst.spread = 180.0
	burst.initial_velocity_min = 95.0
	burst.initial_velocity_max = 280.0
	burst.gravity = Vector2(0, 180)
	burst.scale_amount_min = 2.0
	burst.scale_amount_max = 5.0
	burst.color = Color("#45ebc4")
	add_child(burst)
	burst.emitting = true
	reward_audio.play()
	Input.vibrate_handheld(120)

func build_reward_sound() -> AudioStreamWAV:
	const SAMPLE_RATE := 22050
	const LENGTH := 0.42
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = SAMPLE_RATE
	var samples := PackedByteArray()
	var sample_count := int(SAMPLE_RATE * LENGTH)
	samples.resize(sample_count * 2)
	for index in range(sample_count):
		var time := float(index) / SAMPLE_RATE
		var envelope := minf(time / 0.01, 1.0) * pow(1.0 - time / LENGTH, 2.0)
		var wave := sin(TAU * 95.0 * time) + 0.3 * sin(TAU * 190.0 * time)
		samples.encode_s16(index * 2, int(wave * envelope * 13000.0))
	sound.data = samples
	return sound
