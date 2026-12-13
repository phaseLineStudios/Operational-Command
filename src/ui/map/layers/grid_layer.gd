class_name GridLayer
extends MapLayer
## The 100 m grid, with heavier lines every kilometre.
##
## Baked into one texture; crossing lines overwrite rather than blend, so
## crossings are not darker than the lines.

## Colour of the 100 m lines.
@export var line_color: Color = Color(0.275, 0.22, 0.22, 0.8)
## Colour of the 1 km lines.
@export var km_line_color: Color = Color(0.27450982, 0.21960784, 0.21960784, 0.9098039)
## Width of the 100 m lines in px (rounded down to an odd number).
@export var line_px: int = 3
## Width of the 1 km lines in px (rounded down to an odd number).
@export var km_line_px: int = 5

var _texture: ImageTexture


func _rebuild() -> void:
	_texture = null
	if model == null:
		return
	var size_px := Vector2i(model.size_m())
	var img := Image.create_empty(maxi(1, size_px.x), maxi(1, size_px.y), false, Image.FORMAT_RGBA8)
	for axis in 2:
		var length := size_px[axis]
		var x := 0
		while x < length:
			_rule(img, axis, x, x % 1000 == 0)
			x += int(MapGrid.SQUARE_M)
		_rule(img, axis, length - 1, (length - 1) % 1000 == 0)
	_texture = ImageTexture.create_from_image(img)


func _draw() -> void:
	if _texture:
		draw_texture(_texture, Vector2.ZERO)


# A line across the map at [param at] px: vertical for axis 0, horizontal for 1.
func _rule(img: Image, axis: int, at: int, km: bool) -> void:
	@warning_ignore("integer_division")
	var half := maxi(1, km_line_px if km else line_px) / 2
	var color := km_line_color if km else line_color
	var r := Rect2i(at - half, 0, half * 2 + 1, img.get_height())
	if axis == 1:
		r = Rect2i(0, at - half, img.get_width(), half * 2 + 1)
	img.fill_rect(r.intersection(Rect2i(Vector2i.ZERO, img.get_size())), color)
