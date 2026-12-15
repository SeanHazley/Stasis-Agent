class_name AudioFx
extends RefCounted

## Positional 3D gunfire, bullet flyby, impact, shell-casing, and Time Leap slow-mo audio.

static var _cache: Dictionary = {}
static var _bus_ready := false
static var _lp_idx := -1
static var _lp_cutoff := 20500.0
static var _last_whiz_msec := 0
static var _last_impact_msec := 0


static func get_stream(clip: String) -> AudioStream:
	if _cache.has(clip):
		return _cache[clip] as AudioStream
	var path := "res://assets/sfx/%s.wav" % clip
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStream
	if st != null:
		_cache[clip] = st
	return st


static func ensure_bus_effects() -> void:
	if _bus_ready:
		return
	_bus_ready = true
	if AudioServer.bus_count <= 0:
		return
	# Find or add a gentle low-pass filter for Time Leap / Focus slow-mo audio warping.
	var count := AudioServer.get_bus_effect_count(0)
	for i in count:
		if AudioServer.get_bus_effect(0, i) is AudioEffectLowPassFilter:
			_lp_idx = i
			return
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 20500.0
	lp.resonance = 0.55
	AudioServer.add_bus_effect(0, lp)
	_lp_idx = AudioServer.get_bus_effect_count(0) - 1
	# Subtle urban/warehouse room reverb tail so gunshots breathe naturally.
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.42
	rev.damping = 0.58
	rev.wet = 0.14
	rev.dry = 1.0
	AudioServer.add_bus_effect(0, rev)


static func apply_master_volume(volume_01: float) -> void:
	if AudioServer.bus_count <= 0:
		return
	var v := clampf(volume_01, 0.0, 1.0)
	AudioServer.set_bus_mute(0, v <= 0.005)
	if v > 0.005:
		AudioServer.set_bus_volume_db(0, linear_to_db(v))


static func update_temporal_audio(time_scale: float, real_dt: float) -> void:
	ensure_bus_effects()
	if _lp_idx < 0 or AudioServer.bus_count <= 0:
		return
	var fx := AudioServer.get_bus_effect(0, _lp_idx) as AudioEffectLowPassFilter
	if fx == null:
		return
	var target_hz := 20500.0
	if time_scale < 0.12:
		target_hz = 1650.0
	elif time_scale < 0.85:
		target_hz = 2800.0
	var rate := 10.0 if target_hz < _lp_cutoff else 7.5
	_lp_cutoff = lerpf(_lp_cutoff, target_hz, 1.0 - exp(-rate * clampf(real_dt, 0.0001, 0.05)))
	fx.cutoff_hz = _lp_cutoff


static func temporal_pitch(base_pitch: float) -> float:
	var ts := Engine.time_scale
	if ts >= 0.9:
		return base_pitch
	var mult := lerpf(0.58, 0.92, clampf(ts, 0.0, 1.0))
	return clampf(base_pitch * mult, 0.35, 2.5)


static func play_3d(
	host: Node,
	clip: String,
	pos: Vector3,
	volume_db: float = -4.0,
	pitch_scale: float = 1.0,
	max_dist: float = 46.0
) -> void:
	if host == null or not host.is_inside_tree():
		return
	var world := Fx._world(host)
	if world == null or not world.is_inside_tree():
		return
	var stream := get_stream(clip)
	if stream == null:
		return
	ensure_bus_effects()
	var ap := AudioStreamPlayer3D.new()
	ap.stream = stream
	ap.volume_db = volume_db
	ap.pitch_scale = temporal_pitch(pitch_scale)
	ap.unit_size = 7.5
	ap.max_distance = max_dist
	ap.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	ap.max_db = 2.0
	ap.bus = "Master"
	world.add_child(ap)
	ap.global_position = pos
	ap.finished.connect(ap.queue_free)
	ap.play()


static func play_2d(
	host: Node,
	clip: String,
	volume_db: float = -6.0,
	pitch_scale: float = 1.0,
	respect_time_scale: bool = false
) -> void:
	if host == null or not host.is_inside_tree():
		return
	var world := Fx._world(host)
	if world == null or not world.is_inside_tree():
		return
	var stream := get_stream(clip)
	if stream == null:
		return
	ensure_bus_effects()
	var ap := AudioStreamPlayer.new()
	ap.stream = stream
	ap.volume_db = volume_db
	ap.pitch_scale = temporal_pitch(pitch_scale) if respect_time_scale else clampf(pitch_scale, 0.35, 2.5)
	ap.bus = "Master"
	world.add_child(ap)
	ap.finished.connect(ap.queue_free)
	ap.play()


static func play_delayed_2d(
	host: Node,
	clip: String,
	delay_sec: float,
	volume_db: float = -16.0,
	pitch_scale: float = 1.0
) -> void:
	if host == null or not host.is_inside_tree():
		return
	var world := Fx._world(host)
	if world == null or not world.is_inside_tree():
		return
	var timer := world.get_tree().create_timer(delay_sec, false)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(world) and world.is_inside_tree():
			play_2d(world, clip, volume_db, pitch_scale, true))


static func play_whiz(host: Node, pos: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_whiz_msec < 75:
		return
	_last_whiz_msec = now
	play_3d(host, "bullet_whiz", pos, -2.5, randf_range(0.90, 1.15), 14.0)


static func play_impact(host: Node, pos: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_impact_msec < 55:
		return
	_last_impact_msec = now
	play_3d(host, "bullet_impact", pos, -7.5, randf_range(0.84, 1.18), 26.0)
