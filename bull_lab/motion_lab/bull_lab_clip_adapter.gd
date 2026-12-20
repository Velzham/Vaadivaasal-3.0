class_name BullLabClipAdapter
extends RefCounted
## Lightweight M2 Bull Engine integration adapter for Motion Lab exported clips.
## Bridges exported Animation + BullMotionClipMeta into the existing AnimationPlayer /
## AnimationTree / BullRig / BullEmphasis setup WITHOUT replacing production arena clips.
##
## Guarantees:
##   1. Single skeleton-owner rule (BullRig.active = false while clip plays, reset_contacts() on handoff).
##   2. No double root motion (exposes root_motion_delta from meta while clip plays in-place).
##   3. No conflicting IK controllers (suspends BullEmphasis leg IK override during clip playback).

var _bull_root: Node3D
var _anim_player: AnimationPlayer
var _anim_tree: AnimationTree
var _bull_rig: BullRig
var _emph: BullEmphasis
var _registered: Dictionary = {} # clip_id -> { "anim_name": String, "meta": BullMotionClipMeta }
var _active_clip_id: String = ""
var _elapsed: float = 0.0

func attach(
	bull_root: Node3D,
	anim_player: AnimationPlayer,
	anim_tree: AnimationTree = null,
	bull_rig: BullRig = null,
	emph: BullEmphasis = null
) -> void:
	_bull_root = bull_root
	_anim_player = anim_player
	_anim_tree = anim_tree
	_bull_rig = bull_rig
	_emph = emph

func register_clip(clip_id: String, anim_path: String, meta_path: String) -> bool:
	if _anim_player == null:
		return false
	var anim := ResourceLoader.load(anim_path, "", ResourceLoader.CACHE_MODE_IGNORE) as Animation
	var meta := ResourceLoader.load(meta_path, "", ResourceLoader.CACHE_MODE_IGNORE) as BullMotionClipMeta
	if anim == null or meta == null:
		return false
	if meta.rig_version != "Stride03_v1_62bones":
		push_warning("BullLabClipAdapter: rig_version mismatch (%s)" % meta.rig_version)
		return false
	var lib_name := ""
	if not _anim_player.has_animation_library(lib_name):
		_anim_player.add_animation_library(lib_name, AnimationLibrary.new())
	var lib := _anim_player.get_animation_library(lib_name)
	var anim_key := "lab_" + clip_id
	if lib.has_animation(anim_key):
		lib.remove_animation(anim_key)
	lib.add_animation(anim_key, anim)
	_registered[clip_id] = {"anim_key": anim_key, "meta": meta}
	return true

func can_play(clip_id: String, current_speed_m_s: float) -> bool:
	if not _registered.has(clip_id):
		return false
	var meta: BullMotionClipMeta = _registered[clip_id].meta
	return current_speed_m_s >= meta.applicable_speed_range.x - 0.15 and current_speed_m_s <= meta.applicable_speed_range.y + 0.35

func play_clip(clip_id: String) -> Dictionary:
	if not _registered.has(clip_id) or _anim_player == null:
		return {"ok": false, "error": "Clip not registered: " + clip_id}
	var entry: Dictionary = _registered[clip_id]
	var meta: BullMotionClipMeta = entry.meta
	var anim_key: String = entry.anim_key

	# Single-owner handoff: release procedural BullRig and BullEmphasis before AnimationPlayer plays
	if _bull_rig != null:
		_bull_rig.active = false
	if _emph != null:
		_emph.active = false
		_emph.lock = 0.0
	if _anim_tree != null:
		_anim_tree.active = false

	var blend_in := float(meta.transition_info.get("blend_in_s", 0.15))
	_anim_player.play(anim_key, blend_in)
	_active_clip_id = clip_id
	_elapsed = 0.0
	return {
		"ok": true,
		"clip_id": clip_id,
		"duration": meta.duration,
		"root_motion_delta": meta.root_motion_delta,
		"root_motion_mode": meta.root_motion_mode,
		"transition_info": meta.transition_info,
	}

func step(dt: float) -> Dictionary:
	if _active_clip_id == "" or not _registered.has(_active_clip_id):
		return {"active": false}
	var meta: BullMotionClipMeta = _registered[_active_clip_id].meta
	_elapsed += dt
	var finished := (not meta.loop) and _elapsed >= meta.duration
	return {
		"active": not finished,
		"clip_id": _active_clip_id,
		"elapsed": _elapsed,
		"progress": clampf(_elapsed / maxf(meta.duration, 0.01), 0.0, 1.0),
		"finished": finished,
	}

func handoff_to_procedural(restore_tree: bool = false) -> void:
	_active_clip_id = ""
	if _anim_player != null:
		_anim_player.stop()
	if _bull_rig != null and not restore_tree:
		_bull_rig.reset_contacts()
		_bull_rig.active = true
		if _anim_tree != null:
			_anim_tree.active = false
		if _emph != null:
			_emph.active = false
	elif restore_tree and _anim_tree != null:
		if _bull_rig != null:
			_bull_rig.active = false
		_anim_tree.active = true
		if _emph != null:
			_emph.active = true
			_emph.lock = 1.0
