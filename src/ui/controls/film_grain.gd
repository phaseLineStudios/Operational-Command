class_name FilmGrain
extends RefCounted
## The faint noise drawn over menu panels and buttons in the house style.

## The player's film grain strength (0–1), from the settings; scales every draw.
static var strength := 1.0
static var _textures: Dictionary[int, ImageTexture] = {}


## A 256 px grey noise texture for [param seed] (made once).
static func texture(seed: int) -> ImageTexture:
	if not _textures.has(seed):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var img := Image.create(256, 256, false, Image.FORMAT_L8)
		for y in 256:
			for x in 256:
				img.set_pixel(x, y, Color8(rng.randi_range(0, 255), 0, 0))
		_textures[seed] = ImageTexture.create_from_image(img)
	return _textures[seed]


## Draw the grain over [param item]'s [param size] at [param opacity], each grain
## [param grain] pixels.
static func draw(item: CanvasItem, size: Vector2, seed: int, opacity: float, grain: float) -> void:
	if strength <= 0.0:
		return
	var s := maxf(grain, 1.0)
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	item.draw_texture_rect(
		texture(seed), Rect2(Vector2.ZERO, size / s), true, Color(1, 1, 1, opacity * strength)
	)
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
