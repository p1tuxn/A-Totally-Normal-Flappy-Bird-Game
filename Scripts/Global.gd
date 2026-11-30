extends Node

const SUPABASE_CONFIG_PATH := "res://Secrets/supabase.cfg"
const PLAYER_PROFILE_PATH := "user://player_profile.cfg"
const SUPABASE_TABLE := "leaderboard"
const LEGACY_RANDOM_NAME_PREFIXES: Array[String] = ["SkyFlap", "CloudWing", "PipBird", "Breezy", "Feather"]

var _supabase_url := ""
var _supabase_anon_key := ""
var username: String = ""
var personal_best: int = 0
var player_id: String = ""
var leaderboard_username: String = ""
# This request is reused for reads; uploads use their own request nodes.
var _leaderboard_request: HTTPRequest

signal leaderboard_loaded(entries: Array, is_online: bool, message: String)


func _ready() -> void:
	_load_supabase_config()
	_load_player_profile()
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


func _load_player_profile() -> void:
	var profile := ConfigFile.new()
	var load_error := profile.load(PLAYER_PROFILE_PATH)
	if load_error != OK:
		if FileAccess.file_exists(PLAYER_PROFILE_PATH):
			push_warning("Could not read the local player profile; clearing it.")
			_clear_local_player_data()
		return
	username = _normalize_name(str(profile.get_value("player", "username", "")))
	if _is_legacy_random_username(username):
		username = ""
	if username.is_empty():
		_clear_local_player_data()
		return
	personal_best = max(0, int(profile.get_value("player", "personal_best", 0)))
	player_id = str(profile.get_value("player", "player_id", ""))
	leaderboard_username = _normalize_name(str(profile.get_value("player", "leaderboard_username", username)))
	if player_id.is_empty():
		player_id = _generate_player_id()
		_save_player_profile()


func set_username(player_name: String) -> String:
	var previous_name := username
	username = _normalize_name(player_name)
	if username.is_empty():
		_clear_local_player_data()
		return username
	if player_id.is_empty():
		player_id = _generate_player_id()
	_save_player_profile()
	if previous_name != username and is_supabase_configured():
		var old_leaderboard_name := leaderboard_username if not leaderboard_username.is_empty() else previous_name
		submit_score(username, personal_best, old_leaderboard_name)
	return username


func save_personal_best(score: int) -> bool:
	if score <= personal_best:
		return false
	personal_best = score
	if not username.is_empty():
		_save_player_profile()
	return true


func _save_player_profile() -> void:
	if username.is_empty():
		_clear_local_player_data()
		return
	var profile := ConfigFile.new()
	profile.set_value("player", "username", username)
	profile.set_value("player", "personal_best", personal_best)
	profile.set_value("player", "player_id", player_id)
	profile.set_value("player", "leaderboard_username", leaderboard_username)
	var err := profile.save(PLAYER_PROFILE_PATH)
	if err != OK:
		push_warning("Could not save the local player profile (error %d)." % err)


func _clear_local_player_data() -> void:
	username = ""
	personal_best = 0
	player_id = ""
	leaderboard_username = ""
	if not FileAccess.file_exists(PLAYER_PROFILE_PATH):
		return
	var user_directory := DirAccess.open("user://")
	if user_directory == null:
		push_warning("Could not open local storage to remove the player profile.")
		return
	var err := user_directory.remove(PLAYER_PROFILE_PATH.get_file())
	if err != OK:
		push_warning("Could not remove the local player profile (error %d)." % err)


func _is_legacy_random_username(player_name: String) -> bool:
	for prefix in LEGACY_RANDOM_NAME_PREFIXES:
		if not player_name.begins_with(prefix):
			continue
		var suffix := player_name.substr(prefix.length())
		if suffix.is_valid_int() and suffix.length() >= 2 and suffix.length() <= 4:
			return true
	return false


func _generate_player_id() -> String:
	return "%s-%s-%s" % [str(Time.get_unix_time_from_system()), str(randi()), str(randi())]


func is_supabase_configured() -> bool:
	return not _supabase_url.is_empty() and not _supabase_anon_key.is_empty()


func submit_score(player_name: String, player_score: int, previous_name: String = "") -> void:
	if not is_supabase_configured():
		return
	var normalized_name := _normalize_name(player_name)
	if normalized_name.is_empty() or player_score < 0:
		return
	var request := HTTPRequest.new()
	request.timeout = 12.0
	add_child(request)
	request.request_completed.connect(_on_submit_completed.bind(request, normalized_name))
	# The RPC updates this player's row, including when their display name changes.
	var url := _supabase_url.trim_suffix("/") + "/rest/v1/rpc/submit_leaderboard_score"
	var headers := _supabase_headers()
	var old_name := previous_name if not previous_name.is_empty() else leaderboard_username
	var body := JSON.stringify({
		"p_player_id": player_id,
		"p_username": normalized_name,
		"p_score": player_score,
		"p_previous_username": old_name
	})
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


func _on_submit_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray, request: HTTPRequest, submitted_name: String) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		push_warning("Supabase score upload failed (HTTP %d). Check the project URL, anon key, table, and RLS policies." % response_code)
	elif username == submitted_name:
		leaderboard_username = submitted_name
		_save_player_profile()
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
