extends Node

const SUPABASE_CONFIG_PATH := "res://Secrets/supabase.cfg"
const SUPABASE_TABLE := "leaderboard"

var _supabase_url := ""
var _supabase_anon_key := ""
var username: String = ""
# This request is reused for reads; uploads use their own request nodes.
var _leaderboard_request: HTTPRequest

signal leaderboard_loaded(entries: Array, is_online: bool, message: String)


func _ready() -> void:
	_load_supabase_config()
	_leaderboard_request = HTTPRequest.new()
	_leaderboard_request.timeout = 12.0
	_leaderboard_request.request_completed.connect(_on_leaderboard_request_completed)
	add_child(_leaderboard_request)


func _load_supabase_config() -> void:
	# This local file is ignored by Git; use supabase.example.cfg as a template.
	var config := ConfigFile.new()
	if config.load(SUPABASE_CONFIG_PATH) == OK:
		_supabase_url = str(config.get_value("supabase", "url", "")).strip_edges()
		_supabase_anon_key = str(config.get_value("supabase", "anon_key", "")).strip_edges()

func is_supabase_configured() -> bool:
	return not _supabase_url.is_empty() and not _supabase_anon_key.is_empty()


func submit_score(player_name: String, player_score: int) -> void:
	if not is_supabase_configured():
		return
	var normalized_name := _normalize_name(player_name)
	if normalized_name.is_empty() or player_score < 0:
		return
	var request := HTTPRequest.new()
	request.timeout = 12.0
	add_child(request)
	request.request_completed.connect(_on_submit_completed.bind(request))
	# The RPC keeps the larger score for each player name in Supabase.
	var url := _supabase_url.trim_suffix("/") + "/rest/v1/rpc/submit_leaderboard_score"
	var headers := _supabase_headers()
	var body := JSON.stringify({"username": normalized_name, "score": player_score})
	var err := request.request(url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		request.queue_free()


func fetch_leaderboard() -> void:
	if not is_supabase_configured():
		leaderboard_loaded.emit([], false, "Set the Supabase URL and anon key in Secrets/supabase.cfg to load scores.")
		return
	if _leaderboard_request.get_http_client_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING, HTTPClient.STATUS_BODY]:
		return
	# Load the top 100 all-time scores, breaking ties by name.
	var url := _supabase_url.trim_suffix("/") + "/rest/v1/" + SUPABASE_TABLE + "?select=username,score&order=score.desc,username.asc&limit=100"
	var err := _leaderboard_request.request(url, _supabase_headers())
	if err != OK:
		leaderboard_loaded.emit([], false, "Could not start the online request. Check the Supabase URL and key.")


func _on_submit_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray, request: HTTPRequest) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		push_warning("Supabase score upload failed (HTTP %d). Check the project URL, anon key, table, and RLS policies." % response_code)
	request.queue_free()


func _on_leaderboard_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Array:
			var entries: Array[Dictionary] = []
			for item in parsed:
				if item is Dictionary and item.has("username") and item.has("score"):
					entries.append({"username": _normalize_name(str(item.username)), "score": int(item.score)})
			leaderboard_loaded.emit(entries, true, "All time · online")
			return
	var error_message := "Leaderboard request failed (HTTP %d)." % response_code
	if result != HTTPRequest.RESULT_SUCCESS:
		error_message = "Could not reach Supabase (network result %d). Check your internet connection." % result
	elif response_code == 401 or response_code == 403:
		error_message = "Supabase rejected the publishable/anon key or read access (HTTP %d)." % response_code
	elif response_code == 404:
		error_message = "Supabase could not find the leaderboard table. Run the setup SQL in README.md."
	push_warning("Supabase leaderboard: " + error_message)
	leaderboard_loaded.emit([], false, error_message)


func _supabase_headers() -> PackedStringArray:
	return PackedStringArray([
		"apikey: " + _supabase_anon_key,
		"Authorization: Bearer " + _supabase_anon_key,
		"Content-Type: application/json"
	])


func _normalize_name(player_name: String) -> String:
	return player_name.strip_edges().left(15)
