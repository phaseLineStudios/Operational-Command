extends GdUnitTestSuite


func test_every_symbol_rasterises() -> void:
	for affiliation: int in MilSymbol.Affiliation.values():
		for kind: int in UnitData.Kind.values():
			for style: int in MilSymbol.Style.values():
				var tex := MilSymbol.texture(
					affiliation as MilSymbol.Affiliation,
					kind as UnitData.Kind,
					UnitData.Size.COMPANY,
					style as MilSymbol.Style,
					64
				)
				assert_object(tex).is_not_null()
				assert_vector(Vector2(tex.get_size())).is_equal(Vector2(64, 64))


func test_textures_are_cached() -> void:
	var a := MilSymbol.texture(
		MilSymbol.Affiliation.FRIEND, UnitData.Kind.ARMOR, UnitData.Size.PLATOON
	)
	var b := MilSymbol.texture(
		MilSymbol.Affiliation.FRIEND, UnitData.Kind.ARMOR, UnitData.Size.PLATOON
	)
	assert_object(a).is_same(b)


func test_filled_friend_has_blue_frame_fill() -> void:
	var img := (
		MilSymbol
		. texture(
			MilSymbol.Affiliation.FRIEND,
			UnitData.Kind.NONE,
			UnitData.Size.NONE,
			MilSymbol.Style.FILLED,
			200
		)
		. get_image()
	)
	assert_float(img.get_pixel(60, 100).b).is_greater(0.9)
	assert_float(img.get_pixel(60, 100).r).is_less(0.6)
	assert_float(img.get_pixel(5, 5).a).is_equal(0.0)


func test_outline_is_white_on_transparent() -> void:
	var img := (
		MilSymbol
		. texture(
			MilSymbol.Affiliation.ENEMY,
			UnitData.Kind.NONE,
			UnitData.Size.NONE,
			MilSymbol.Style.OUTLINE,
			200
		)
		. get_image()
	)
	assert_float(img.get_pixel(100, 100).a).is_equal(0.0)
	var edge := img.get_pixel(100, 29)
	assert_float(edge.a).is_greater(0.5)
	assert_float(minf(edge.r, minf(edge.g, edge.b))).is_greater(0.9)


func test_platoon_has_three_dots_above_frame() -> void:
	var svg := MilSymbol.svg(
		MilSymbol.Affiliation.FRIEND,
		UnitData.Kind.INFANTRY,
		UnitData.Size.PLATOON,
		MilSymbol.Style.FILLED
	)
	assert_int(svg.count('r="6"')).is_equal(3)
	(
		assert_int(
			(
				MilSymbol
				. svg(
					MilSymbol.Affiliation.FRIEND,
					UnitData.Kind.INFANTRY,
					UnitData.Size.BATTALION,
					MilSymbol.Style.FILLED
				)
				. count("<line")
			)
		)
		. is_equal(2)
	)


func test_side_maps_to_affiliation() -> void:
	assert_int(MilSymbol.affiliation_for(Stance.Side.ENEMY)).is_equal(MilSymbol.Affiliation.ENEMY)
