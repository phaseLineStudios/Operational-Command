extends GdUnitTestSuite
## Tree scattering: spacing kept, and no tree in a clearing or on a prop's ground.


func test_trees_keep_spacing_and_stay_out_of_clearings_and_props() -> void:
	var spawner: TreeSpawner = auto_free(TreeSpawner.new())
	spawner.tree_count = 400
	spawner.area_size = Vector2(40, 40)
	spawner.min_tree_spacing = 1.0
	spawner.clearings = [Rect2(-20, -20, 10, 40)]
	add_child(spawner)
	spawner.position = Vector3(5, 0, 0)
	var prop: Node3D = auto_free(Node3D.new())
	add_child(prop)
	prop.add_to_group(TreeSpawner.CLEARING_GROUP)
	prop.set_meta(&"clearing_size", Vector2(8, 2))
	prop.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(10, 0, 0))
	spawner.regenerate()
	var placed := spawner.placed
	assert_int(placed.size()).is_greater(100)
	for i in placed.size():
		var p := placed[i].origin
		assert_bool(p.x < -10.0).is_false()
		# the prop is turned: its 8 x 2 m box runs along z, padded by half the spacing
		var world := p + spawner.position
		var inside := absf(world.x - 10.0) <= 1.5 and absf(world.z) <= 4.5
		assert_bool(inside).override_failure_message("tree on the prop at %s" % world).is_false()
		for j in i:
			assert_float(p.distance_to(placed[j].origin)).is_greater_equal(1.0)
