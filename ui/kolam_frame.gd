class_name KolamFrame
extends Control
## Lightweight native Godot geometric backdrop ornament inspired by Tamil kolam
## corners, temple-festival torana borders, and warm terracotta horizons.

@export var accent_color: Color = Color(VVTheme.GOLD, 0.42)
@export var show_top_band: bool = true

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func _draw():
	var w := size.x
	var h := size.y
	if w <= 10.0 or h <= 10.0:
		return
	# Warm inner terracotta/teal horizon panel feel
	if show_top_band:
		draw_rect(Rect2(0, 74, w, h - 74), Color(VVTheme.SAND, 0.10))
		draw_line(Vector2(28, 76), Vector2(w - 28, 76), Color(VVTheme.GOLD, 0.35), 2.0)

	# Outer thin brass kolam border inset
	var inset := 14.0
	var r := Rect2(inset, inset, w - inset * 2.0, h - inset * 2.0)
	draw_rect(r, Color(VVTheme.GOLD, 0.14), false, 1.5)

	# Four corner kolam diamond flourishes
	var corners := [
		Vector2(inset, inset),
		Vector2(w - inset, inset),
		Vector2(inset, h - inset),
		Vector2(w - inset, h - inset)
	]
	for i in corners.size():
		var c: Vector2 = corners[i]
		var sx := 1.0 if i % 2 == 0 else -1.0
		var sy := 1.0 if i < 2 else -1.0
		var d := 14.0
		var pts := PackedVector2Array([
			c + Vector2(sx * d, 0),
			c + Vector2(sx * d * 2.0, sy * d),
			c + Vector2(sx * d, sy * d * 2.0),
			c + Vector2(0, sy * d)
		])
		draw_colored_polygon(pts, Color(VVTheme.GOLD, 0.16))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), accent_color, 1.5)
		draw_circle(c + Vector2(sx * d, sy * d), 3.0, Color(VVTheme.GOLD, 0.55))
