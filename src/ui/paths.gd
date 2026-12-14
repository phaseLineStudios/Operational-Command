class_name Paths
extends RefCounted
## Loading content files named by path in data.


## The image at [param path], or null when the path is empty or missing.
static func texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
