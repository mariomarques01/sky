extends Node

func _ready() -> void:
	var world := $World
	var args := OS.get_cmdline_user_args()
	var benchmark := "--benchmark-low" in args
	world.set_quality(0 if benchmark else 2)
	var camera := world.get_node("CameraRig") as Camera3D
	var player := world.get_node("Player") as CharacterBody3D
	if "--cascades" in args:
		await capture_cascades(world, camera, player, benchmark, "antes" if "--before" in args else "depois")
		get_tree().quit()
		return
	for shot: Array in [["inicio",-3.0,0.05],["ponte",6.4,0.08],["arco",18.1,1.52]]:
		world.get_node("CanvasLayer").pad.visible = shot[0]=="ponte"
		player.position = Vector3(shot[1],shot[2],0)
		camera.position.x = player.position.x+1.65
		camera.position.y = 2.55+player.position.y*.73
		for frame in 24: await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://docs/"+str(shot[0])+".png")
	get_tree().quit()


func capture_cascades(world: Node3D, camera: Camera3D, player: CharacterBody3D, benchmark: bool, suffix: String) -> void:
	var hud := world.get_node("CanvasLayer")
	hud.pad.show()
	camera.set_process(false)
	player.set_physics_process(false)
	for shot: Array in [
		["oeste", Vector3(131.75, 6.62, 0), Vector3(134.7, 8.65, 15.5), Vector3(134.7, 5.15, -.8)],
		["leste", Vector3(143.6, 8.9, 0), Vector3(147.0, 11.8, 12.5), Vector3(147.0, 8.8, -.6)],
	]:
		player.position = shot[1]
		if not benchmark and shot[0] == "oeste":
			camera.fov = 42.0
		else:
			camera.fov = 39.0
		camera.position = shot[2]
		camera.look_at(shot[3])
		for frame in 24:
			await get_tree().physics_frame
		if benchmark:
			var samples: Array[float] = []
			await RenderingServer.frame_post_draw
			var start := Time.get_ticks_usec()
			for frame in 75:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				samples.append((now - start) / 1000.0)
				start = now
			samples.sort()
			print("LOW FRAME ", shot[0], " median ", samples[37], " p90 ", samples[67])
			continue
		if shot[0] == "leste":
			hud.show_checkpoint()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://docs/cascatas_%s_%s.png" % [shot[0], suffix])
