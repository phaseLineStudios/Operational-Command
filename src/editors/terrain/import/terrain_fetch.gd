class_name TerrainFetch
extends Node
## Downloads for the terrain importer over HTTPS: elevation tiles, Overpass features and place
## search, at most [constant PARALLEL] at once. Add it to the tree before use.

## One of [method many]'s downloads finished.
signal fetched(done: int, total: int)
## A download slot came free (for downloads waiting their turn).
signal slot_free

## Who is asking, as the public servers' usage rules want.
const USER_AGENT := "OperationalCommand-TerrainImporter/1.0"
## Downloads running at once.
const PARALLEL := 6
## Seconds before a download is given up.
const TIMEOUT_S := 240.0
## Overpass servers asked for map features, in turn: the public ones are often full.
const OVERPASS_URLS: Array[String] = [
	"https://overpass-api.de/api/interpreter",
	"https://maps.mail.ru/osm/tools/overpass/api/interpreter",
	"https://overpass.kumi.systems/api/interpreter",
	"https://overpass.private.coffee/api/interpreter",
]
## Seconds to wait before going round the Overpass servers again.
const OVERPASS_RETRY_S := 10.0
## Place search (OpenStreetMap Nominatim).
const SEARCH_URL := "https://nominatim.openstreetmap.org/search?format=json&limit=1&q="

## Why the last failed download failed.
var last_error := ""
## HTTP status of the last failed download (0 when no server answered).
var last_code := 0

var _running := 0


## Bytes received so far by the downloads running now.
func received_bytes() -> int:
	var total := 0
	for http: HTTPRequest in find_children("*", "HTTPRequest", false, false):
		total += http.get_downloaded_bytes()
	return total


## The body at [param url] (sent [param post] as a form when given, with the [param extra]
## headers, e.g. a Range), or empty when it failed.
func download(url: String, post := "", extra := PackedStringArray()) -> PackedByteArray:
	while _running >= PARALLEL:
		await slot_free
	_running += 1
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_S
	http.use_threads = true
	add_child(http)
	var headers := PackedStringArray(["User-Agent: " + USER_AGENT]) + extra
	var method := HTTPClient.METHOD_GET
	if post != "":
		headers.append("Content-Type: application/x-www-form-urlencoded")
		method = HTTPClient.METHOD_POST
	var body := PackedByteArray()
	if http.request(url, headers, method, post) != OK:
		last_error = "Could not reach %s" % url.get_slice("/", 2)
		last_code = 0
	else:
		var answer: Array = await http.request_completed
		var result: int = answer[0]
		var code: int = answer[1]
		if result == HTTPRequest.RESULT_SUCCESS and code in [200, 206]:
			body = answer[3]
		else:
			last_code = code
			last_error = (
				"%s answered %d" % [url.get_slice("/", 2), code]
				if result == HTTPRequest.RESULT_SUCCESS
				else "Download from %s failed (%d)" % [url.get_slice("/", 2), result]
			)
	http.queue_free()
	_running -= 1
	slot_free.emit()
	return body


## The bodies at [param urls], in order (empty where one failed); [signal fetched] counts them.
## [param ranges] gives each a byte range ("first-last") to ask for, when not empty.
func many(urls: PackedStringArray, ranges := PackedStringArray()) -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	out.resize(urls.size())
	var state := {"done": 0}
	for i in urls.size():
		var one := func() -> void:
			var extra := PackedStringArray()
			if not ranges.is_empty():
				extra.append("Range: bytes=" + ranges[i])
			out[i] = await download(urls[i], "", extra)
			state["done"] += 1
			fetched.emit(state["done"], urls.size())
		one.call()
	while state["done"] < urls.size():
		await fetched
	return out


## The Overpass answer to [param query], or an empty Dictionary when no server gave a whole one
## (each is tried, then all once more after a pause).
func overpass(query: String) -> Dictionary:
	for round_trip in 2:
		if round_trip > 0:
			await get_tree().create_timer(OVERPASS_RETRY_S).timeout
		for url in OVERPASS_URLS:
			var body := await download(url, "data=" + query.uri_encode())
			var answer: Variant = (
				null if body.is_empty() else JSON.parse_string(body.get_string_from_utf8())
			)
			# a full server answers with an HTML page; one that ran out of time with a remark
			if (
				answer is Dictionary
				and not str((answer as Dictionary).get("remark", "")).contains("error")
			):
				return answer
			if answer is Dictionary:
				last_error = "%s: %s" % [url.get_slice("/", 2), (answer as Dictionary)["remark"]]
			elif not body.is_empty():
				last_error = "%s is busy" % url.get_slice("/", 2)
	return {}


## Longitude, latitude of the first place named [param text], or Vector2.INF.
func find_place(text: String) -> Vector2:
	var body := await download(SEARCH_URL + text.uri_encode())
	if body.is_empty():
		return Vector2.INF
	var found: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not found is Array or (found as Array).is_empty():
		return Vector2.INF
	var first: Dictionary = (found as Array)[0]
	return Vector2(str(first.get("lon", "")).to_float(), str(first.get("lat", "")).to_float())
