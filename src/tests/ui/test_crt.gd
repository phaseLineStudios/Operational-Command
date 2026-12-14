extends GdUnitTestSuite
## The CRT look: on over screens that ask for it, off when the player turns it off.


func test_crt_shows_only_over_a_visible_crt_screen() -> void:
	var was := Crt.enabled
	var screen: Control = auto_free(Control.new())
	add_child(screen)
	screen.add_to_group(CrtLayer.GROUP)
	Crt.enabled = true
	assert_bool(Crt.visible).is_true()
	screen.visible = false
	Crt.enabled = true
	assert_bool(Crt.visible).is_false()
	screen.visible = true
	Crt.enabled = false
	assert_bool(Crt.visible).is_false()
	Crt.enabled = was
