extends Node
## HTTPS room directory only. Gameplay continues directly through existing ENet.
const DEFAULT_ENDPOINT := "https://phoria-directory.pages.dev"
const CONFIG_PATH := "user://internet_rooms.cfg"
const HEARTBEAT_SECONDS := 20.0
const REFRESH_SECONDS := 8.0
var endpoint := ""
var rooms: Dictionary = {}
var directory_status := "Internet directory not configured"
var publish_status := "Private / LAN only"
var public_room := false
var browser_open := false
var owner_token := ""
var room_id := ""
var next_heartbeat := 0.0
var next_refresh := 0.0
var list_request: HTTPRequest
var publish_request: HTTPRequest
var lan

func setup(local_server) -> void:
	lan = local_server
	endpoint = str(ProjectSettings.get_setting("network/delirium/directory_url", DEFAULT_ENDPOINT))
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		endpoint = str(config.get_value("directory", "endpoint", endpoint))
	if endpoint.is_empty():endpoint=DEFAULT_ENDPOINT
	list_request = HTTPRequest.new()
	list_request.timeout = 6.0
	list_request.body_size_limit = 262144
	add_child(list_request)
	list_request.request_completed.connect(_list_done)
	publish_request = HTTPRequest.new()
	publish_request.timeout = 6.0
	publish_request.body_size_limit = 8192
	add_child(publish_request)
	publish_request.request_completed.connect(_publish_done)
	if not endpoint.is_empty(): directory_status = "Ready to refresh internet rooms"

func configure(value: String) -> bool:
	if public_room:
		directory_status = "Stop public hosting before changing the directory"
		return false
	var url := value.strip_edges().trim_suffix("/")
	if not url.is_empty() and (not url.begins_with("https://") or url.length() > 240 or url.contains("?") or url.contains("#") or url.contains(" ")):
		directory_status = "Use a valid HTTPS directory URL"
		return false
	list_request.cancel_request()
	endpoint = DEFAULT_ENDPOINT if url.is_empty() else url
	rooms.clear()
	var config := ConfigFile.new()
	config.set_value("directory", "endpoint", endpoint)
	config.save(CONFIG_PATH)
	directory_status = "Internet directory not configured" if endpoint.is_empty() else "Directory saved"
	next_refresh = 0.0
	return true

func begin_public() -> bool:
	if endpoint.is_empty():
		publish_status = "No internet directory configured"
		return false
	var crypto := Crypto.new()
	owner_token = crypto.generate_random_bytes(32).hex_encode()
	room_id = crypto.generate_random_bytes(16).hex_encode()
	if owner_token.length() != 64 or room_id.length() != 32:
		publish_status = "Could not create room identity"
		return false
	public_room = true
	next_heartbeat = 0.0
	publish_status = "Waiting for hosted world to start"
	return true

func end_public() -> void:
	if is_instance_valid(publish_request): publish_request.cancel_request()
	public_room = false
	owner_token = ""
	room_id = ""
	publish_status = "Private / LAN only"

func refresh() -> void:
	if endpoint.is_empty() or not is_instance_valid(list_request): return
	if list_request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED: return
	var err := list_request.request(endpoint + "/rooms?protocol=" + str(lan.PROTOCOL), PackedStringArray(["Accept: application/json"]))
	if err != OK: directory_status = "Directory request could not start (%d)" % err
	next_refresh = REFRESH_SECONDS

func _process(delta: float) -> void:
	if lan == null: return
	if browser_open:
		next_refresh -= delta
		if next_refresh <= 0.0: refresh(); next_refresh = REFRESH_SECONDS
	if not public_room or not lan.is_host() or not lan.ready_for_clients: return
	next_heartbeat -= delta
	if next_heartbeat > 0.0: return
	next_heartbeat = HEARTBEAT_SECONDS
	if publish_request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED: return
	var payload := {"id": room_id, "token": owner_token, "name": lan.room_name, "port": lan.port, "players": lan.guests.size() + 1, "mode": 4 if lan.skate_room else 5, "map": str(lan.host.stage).left(64), "protocol": lan.PROTOCOL}
	var err := publish_request.request(endpoint + "/rooms", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK: publish_status = "Public listing request failed (%d)" % err

func _list_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	rooms.clear()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		directory_status = "Directory unavailable (%d / HTTP %d); LAN still works" % [result, code]
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary or not parsed.get("rooms") is Array:
		directory_status = "Invalid directory response"
		return
	for item in parsed["rooms"]:
		if not item is Dictionary: continue
		var addr := str(item.get("address", ""))
		var p := int(item.get("port", 0))
		var game_mode := int(item.get("mode", 0))
		if not addr.is_valid_ip_address() or p < 1024 or p > 65535 or game_mode not in [4, 5] or int(item.get("protocol", 0)) != lan.PROTOCOL: continue
		if str(item.get("id", "")) == room_id: continue
		rooms[addr + ":" + str(p)] = {"address": addr, "port": p, "name": str(item.get("name", "Delirium")).left(40), "mode": game_mode, "players": clampi(int(item.get("players", 1)), 1, 4), "region": str(item.get("region", "Unknown")).left(24), "country": str(item.get("country", "XX")).left(2), "map": str(item.get("map", "Room")).left(64)}
		if rooms.size() >= 200: break
	directory_status = "%d internet room(s) · reachability not verified" % rooms.size()

func _publish_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not public_room: return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		publish_status = "Public listing failed (%d / HTTP %d); LAN remains active" % [result, code]
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if data is Dictionary and data.get("ok", false) == true:
		publish_status = "Listed publicly · UDP port must be reachable"
	else:
		publish_status = "Directory returned an invalid response"
