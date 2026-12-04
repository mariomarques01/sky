extends RefCounted

static func measure(visible_size: Vector2) -> Array:
	var window_size := Vector2(DisplayServer.window_get_size())
	var area := Rect2(Vector2.ZERO, visible_size)
	if OS.has_feature("web"):
		var region = JavaScriptBridge.eval("""(() => {
			const guide = document.getElementById("skybound-safe-area");
			const canvas = document.getElementById("canvas");
			if (!guide || !canvas) return "";
			const bounds = guide.getBoundingClientRect();
			const frame = canvas.getBoundingClientRect();
			const viewport = window.visualViewport;
			const left = Math.max(bounds.left, frame.left, viewport.offsetLeft);
			const top = Math.max(bounds.top, frame.top, viewport.offsetTop);
			const right = Math.min(bounds.right, frame.right, viewport.offsetLeft + viewport.width);
			const bottom = Math.min(bounds.bottom, frame.bottom, viewport.offsetTop + viewport.height);
			if (right <= left || bottom <= top) return "";
			if (canvas.classList.contains("skybound-rotated")) {
				return JSON.stringify([(top - frame.top) / frame.height, (frame.right - right) / frame.width,
					(bottom - top) / frame.height, (right - left) / frame.width, frame.height, frame.width]);
			}
			return JSON.stringify([(left - frame.left) / frame.width, (top - frame.top) / frame.height,
				(right - left) / frame.width, (bottom - top) / frame.height, frame.width, frame.height]);
		})()""")
		if region is String and not region.is_empty():
			var rectangle = JSON.parse_string(region)
			if rectangle is Array and rectangle.size() == 6:
				window_size = Vector2(rectangle[4], rectangle[5])
				area.position = Vector2(rectangle[0], rectangle[1]) * visible_size
				area.size = Vector2(rectangle[2], rectangle[3]) * visible_size
	elif OS.has_feature("mobile"):
		var window := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var rect := DisplayServer.get_display_safe_area().intersection(window)
		var screen := Vector2(DisplayServer.window_get_size())
		if screen.x>0 and rect.has_area():
			area.position = Vector2(rect.position - window.position)*visible_size/screen
			area.size = Vector2(rect.size)*visible_size/screen
	return [area, window_size]
