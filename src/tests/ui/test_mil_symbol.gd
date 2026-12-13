extends GdUnitTestSuite


func _symbol(
	affiliation: MilSymbol.Affiliation = MilSymbol.Affiliation.FRIEND,
	kind: UnitData.Kind = UnitData.Kind.NONE,
	size: UnitData.Size = UnitData.Size.NONE
) -> MilSymbol:
	var s := MilSymbol.new()
	s.affiliation = affiliation
	s.kind = kind
	s.size = size
	return s


func test_every_symbol_rasterises() -> void:
	for affiliation: int in MilSymbol.Affiliation.values():
		for kind: int in UnitData.Kind.values():
			for style: int in MilSymbol.Style.values():
				var s := _symbol(
					affiliation as MilSymbol.Affiliation,
					kind as UnitData.Kind,
					UnitData.Size.COMPANY
				)
				s.style = style as MilSymbol.Style
				var tex := s.texture(64)
				assert_object(tex).is_not_null()
				assert_vector(Vector2(tex.get_size())).is_equal(Vector2(64, 64))


func test_every_mark_rasterises() -> void:
	for m1: int in UnitData.Modifier1.values():
		for m2: int in UnitData.Modifier2.values():
			var s := _symbol(MilSymbol.Affiliation.ENEMY, UnitData.Kind.INFANTRY)
			s.modifier_1 = m1 as UnitData.Modifier1
			s.modifier_2 = m2 as UnitData.Modifier2
			s.status = MilSymbol.Status.PLANNED
			s.strength = MilSymbol.Strength.REINFORCED_AND_REDUCED
			assert_object(s.texture(64)).is_not_null()


func test_textures_are_cached_per_look() -> void:
	var a := _symbol(MilSymbol.Affiliation.FRIEND, UnitData.Kind.ARMOR)
	var b := _symbol(MilSymbol.Affiliation.FRIEND, UnitData.Kind.ARMOR)
	assert_object(a.texture()).is_same(b.texture())
	b.strength = MilSymbol.Strength.REDUCED
	assert_object(a.texture()).is_not_same(b.texture())


func test_filled_friend_has_blue_frame_fill() -> void:
	var img := _symbol().texture(200).get_image()
	assert_float(img.get_pixel(60, 100).b).is_greater(0.9)
	assert_float(img.get_pixel(60, 100).r).is_less(0.6)
	assert_float(img.get_pixel(5, 5).a).is_equal(0.0)


func test_outline_is_white_on_transparent() -> void:
	var s := _symbol(MilSymbol.Affiliation.ENEMY)
	s.style = MilSymbol.Style.OUTLINE
	var img := s.texture(200).get_image()
	assert_float(img.get_pixel(100, 100).a).is_equal(0.0)
	var edge := img.get_pixel(100, 29)
	assert_float(edge.a).is_greater(0.5)
	assert_float(minf(edge.r, minf(edge.g, edge.b))).is_greater(0.9)


func test_planned_frame_is_dashed() -> void:
	var s := _symbol()
	assert_str(s.svg()).not_contains("stroke-dasharray")
	s.status = MilSymbol.Status.PLANNED
	assert_str(s.svg()).contains("stroke-dasharray")


func test_hq_staff_hangs_below_frame() -> void:
	var s := _symbol()
	s.modifier_1 = UnitData.Modifier1.HQ
	var img := s.texture(200).get_image()
	assert_float(img.get_pixel(25, 180).a).is_greater(0.5)
	s.modifier_1 = UnitData.Modifier1.NONE
	assert_float(s.texture(200).get_image().get_pixel(25, 180).a).is_equal(0.0)


func test_strength_mark_sits_above_right_end() -> void:
	var s := _symbol()
	s.strength = MilSymbol.Strength.REINFORCED
	var img := s.texture(200).get_image()
	var inked := false
	for x in range(140, 176):
		for y in range(26, 42):
			inked = inked or img.get_pixel(x, y).a > 0.5
	assert_bool(inked).is_true()


func test_echelon_marks() -> void:
	var platoon := _symbol(
		MilSymbol.Affiliation.FRIEND, UnitData.Kind.INFANTRY, UnitData.Size.PLATOON
	)
	assert_int(platoon.svg().count('r="6"')).is_equal(3)
	var battalion := _symbol(
		MilSymbol.Affiliation.FRIEND, UnitData.Kind.INFANTRY, UnitData.Size.BATTALION
	)
	assert_int(battalion.svg().count("<line")).is_equal(2)


func test_for_unit_takes_kind_size_and_modifiers() -> void:
	var u := UnitData.new()
	u.kind = UnitData.Kind.ENGINEER
	u.size = UnitData.Size.COMPANY
	u.modifier_1 = UnitData.Modifier1.BRIDGE
	u.modifier_2 = UnitData.Modifier2.TRACKED
	var s := MilSymbol.for_unit(u, Stance.Side.ENEMY)
	assert_int(s.affiliation).is_equal(MilSymbol.Affiliation.ENEMY)
	assert_int(s.kind).is_equal(UnitData.Kind.ENGINEER)
	assert_int(s.size).is_equal(UnitData.Size.COMPANY)
	assert_int(s.modifier_1).is_equal(UnitData.Modifier1.BRIDGE)
	assert_int(s.modifier_2).is_equal(UnitData.Modifier2.TRACKED)
