class_name FrameProfile
extends RefCounted
## A snapshot of where frame time and memory go (frame rate, memory, draw calls, physics, nodes
## and meshes), as text for the log.


## The report for the tree under [param root].
static func report(root: Node) -> String:
	var mb := 1.0 / (1024.0 * 1024.0)
	var lines := PackedStringArray(
		[
			(
				"FPS %d, process %.2f ms, physics %.2f ms"
				% [
					Engine.get_frames_per_second(),
					Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
					Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				]
			),
			(
				"Video memory %.1f MB, textures %.1f MB, static memory %.1f MB"
				% [
					Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) * mb,
					Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) * mb,
					Performance.get_monitor(Performance.MEMORY_STATIC) * mb,
				]
			),
			(
				"Draw calls %d, objects %d, primitives %d"
				% [
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				]
			),
			(
				"3D bodies %d, islands %d"
				% [
					Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
					Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT),
				]
			),
		]
	)
	var meshes := PackedStringArray()
	var nodes := _walk(root, meshes)
	lines.append("Nodes %d, meshes %d" % [nodes, meshes.size()])
	lines.append_array(meshes)
	return "\n".join(lines)


static func _walk(node: Node, meshes: PackedStringArray) -> int:
	var count := 1
	var mesh_node := node as MeshInstance3D
	if mesh_node and mesh_node.mesh:
		meshes.append("  %s: %d surfaces" % [node.get_path(), mesh_node.mesh.get_surface_count()])
	for child in node.get_children():
		count += _walk(child, meshes)
	return count
