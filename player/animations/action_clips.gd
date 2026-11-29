extends RefCounted

# Each pose contains hip drop, spine tilt, arm angles and two foot offsets.
# The rig's existing IK converts these poses to local skeletal keyframes.
const POSES := {
	&"Jump": [
		[0.00, .16, 26.0, Vector2(21, 18), Vector3(0, .03, .05), Vector3(0, .02, -.05)],
		[0.05, -.025, -8.0, Vector2(-53, -45), Vector3(0, .05, .08), Vector3(0, .03, -.06)],
		[0.18, .01, 15.0, Vector2(-53, -22), Vector3(0, .25, .18), Vector3(0, .14, -.09)],
		[0.36, .00, 8.0, Vector2(-36, -12), Vector3(0, .17, .10), Vector3(0, .10, -.09)],
	],
	&"Fall": [
		[0.00, .00, 8.0, Vector2(-36, -12), Vector3(0, .17, .10), Vector3(0, .10, -.09)],
		[0.14, -.02, -9.0, Vector2(-22, 18), Vector3(0, .06, .04), Vector3(0, .03, -.10)],
		[0.28, -.01, -5.0, Vector2(-15, 11), Vector3(0, .03, .02), Vector3(0, .02, -.05)],
	],
	&"Land": [
		[0.00, .04, 11.0, Vector2(-22, 12), Vector3.ZERO, Vector3.ZERO],
		[0.033, .23, 32.0, Vector2(-45, -18), Vector3.ZERO, Vector3.ZERO],
		[0.08, .09, 13.0, Vector2(-18, -8), Vector3.ZERO, Vector3.ZERO],
	],
	&"Hurt": [
		[0.00, .02, -9.0, Vector2(-19, 12), Vector3.ZERO, Vector3.ZERO],
		[0.055, -.015, -33.0, Vector2(-70, 35), Vector3(0, .13, .23), Vector3(0, .09, -.17)],
		[0.14, .06, -21.0, Vector2(-35, 25), Vector3(0, .12, .12), Vector3(0, .07, -.12)],
		[0.23, .04, -6.0, Vector2(-22, 8), Vector3(0, .06, .06), Vector3(0, .03, -.06)],
	],
	&"Dash": [
		[0.00, .09, 24.0, Vector2(-56, 16), Vector3(0, .13, -.07), Vector3(0, .10, -.09)],
		[0.05, .13, 43.0, Vector2(-91, 31), Vector3(0, .11, -.22), Vector3(0, .17, -.14)],
		[0.14, .09, 39.0, Vector2(-78, 26), Vector3(0, .15, -.19), Vector3(0, .09, -.24)],
		[0.20, .03, 17.0, Vector2(-42, 12), Vector3(0, .11, -.09), Vector3(0, .06, -.13)],
	],
}

static var clips: AnimationLibrary

static func library_for(visual: Node3D, rig: Skeleton3D, rig_path: NodePath) -> AnimationLibrary:
	if clips:
		return clips
	clips = AnimationLibrary.new()
	var hips: int = visual.joint("Hips")
	for action: StringName in POSES:
		var keys: Array = POSES[action]
		var clip := Animation.new()
		clip.length = keys.back()[0]
		for bone in rig.get_bone_count():
			var track := clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, NodePath("%s:%s" % [rig_path, rig.get_bone_name(bone)]))
		var hip_track := clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(hip_track, NodePath("%s:%s" % [rig_path, rig.get_bone_name(hips)]))
		for key: Array in keys:
			rig.reset_bone_poses()
			rig.set_bone_pose_position(hips, rig.get_bone_pose_position(hips) - Vector3.UP * key[1])
			visual.pitch("Spine", key[2])
			visual.pitch("Head", -key[2] * .43)
			visual.pitch("LeftArm", key[3].x)
			visual.pitch("RightArm", key[3].y)
			visual.plant_leg(0, key[4], 0.0)
			visual.plant_leg(1, key[5], 0.0)
			for bone in rig.get_bone_count():
				clip.rotation_track_insert_key(bone, key[0], rig.get_bone_pose_rotation(bone))
			clip.position_track_insert_key(hip_track, key[0], rig.get_bone_pose_position(hips))
		clips.add_animation(action, clip)
	rig.reset_bone_poses()
	return clips
