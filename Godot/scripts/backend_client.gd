extends Node
class_name PersiaBackendClient
## Authenticated HTTP client for the server-authoritative game API.
## Set PERSIA_API_BASE_URL at launch or call configure() from a trusted setup UI.
## Passwords are sent only for the current auth request; tokens remain memory-only.

signal request_completed(request_id: int, http_status: int, payload: Variant)
signal request_failed(request_id: int, reason: String)

const REQUEST_TIMEOUT_SECONDS := 20.0
const API_PREFIX := "/v1"

var base_url := ""
var access_token := ""
var _http: HTTPRequest
var _next_request_id := 1
var _active_request_id := 0
var _active_api_path := ""

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT_SECONDS
	add_child(_http)
	_http.request_completed.connect(_on_http_completed)
	var configured_url := OS.get_environment("PERSIA_API_BASE_URL").strip_edges()
	if not configured_url.is_empty():
		configure(configured_url)

func configure(api_base_url: String, bearer_token: String = "") -> bool:
	var candidate := api_base_url.strip_edges().trim_suffix("/")
	var secure_https := candidate.begins_with("https://")
	var local_http := candidate == "http://localhost" or candidate.begins_with("http://localhost:") or candidate == "http://127.0.0.1" or candidate.begins_with("http://127.0.0.1:")
	var authority := candidate.trim_prefix("https://") if secure_https else candidate.trim_prefix("http://")
	var host := authority.split("/", false, 1)[0] if not authority.is_empty() else ""
	if (not secure_https and not local_http) or host.is_empty() or candidate.length() > 2048 or candidate.contains("@") or candidate.contains(" ") or candidate.contains("\\t") or candidate.contains("?") or candidate.contains("#"):
		push_warning("PersiaBackendClient: use a valid HTTPS API URL (HTTP is allowed only for localhost).")
		return false
	base_url = candidate
	access_token = bearer_token.strip_edges()
	return true

func set_access_token(bearer_token: String) -> void:
	## Keep tokens in memory only; never write them to the city save file.
	access_token = bearer_token.strip_edges()

func clear_session() -> void:
	access_token = ""

func is_configured() -> bool:
	return not base_url.is_empty()

func is_authenticated() -> bool:
	return not access_token.is_empty()

func register_account(email: String, password: String) -> int:
	return _auth_request("/v1/auth/register", email, password)

func login(email: String, password: String) -> int:
	return _auth_request("/v1/auth/login", email, password)

func _auth_request(path: String, email: String, password: String) -> int:
	var clean_email := email.strip_edges().to_lower()
	if clean_email.is_empty() or password.length() < 10 or password.length() > 128:
		request_failed.emit(0, "Enter a valid email and a password between 10 and 128 characters.")
		return 0
	return request_json(HTTPClient.METHOD_POST, path, {"email": clean_email, "password": password})

func refresh_player_state() -> int:
	if not is_authenticated():
		request_failed.emit(0, "Sign in before requesting player state.")
		return 0
	return request_json(HTTPClient.METHOD_GET, "/v1/player/state")

func claim_daily_login() -> int:
	if not is_authenticated():
		request_failed.emit(0, "Sign in before claiming daily login.")
		return 0
	return request_json(HTTPClient.METHOD_POST, "/v1/player/daily-login", {}, "daily-login-client")

func get_city_layout() -> int:
	if not is_authenticated():
		request_failed.emit(0, "Sign in before requesting city layout.")
		return 0
	return request_json(HTTPClient.METHOD_GET, "/v1/city/layout")

func save_city_layout(buildings: Array) -> int:
	if not is_authenticated():
		request_failed.emit(0, "Sign in before saving city layout.")
		return 0
	return request_json(HTTPClient.METHOD_PUT, "/v1/city/layout", {"buildings": buildings})

func is_request_in_progress() -> bool:
	return _active_request_id != 0

func claim_free_commander_cards(idempotency_key: String) -> int:
	if not is_authenticated():
		request_failed.emit(0, "Sign in before claiming commander cards.")
		return 0
	if idempotency_key.strip_edges().is_empty():
		request_failed.emit(0, "A unique idempotency key is required.")
		return 0
	return request_json(HTTPClient.METHOD_POST, "/v1/events/daily-commander-cards/claim", {}, idempotency_key)

func request_json(method: int, api_path: String, body: Dictionary = {}, idempotency_key: String = "") -> int:
	if not is_configured():
		request_failed.emit(0, "API base URL is not configured.")
		return 0
	if _active_request_id != 0:
		request_failed.emit(0, "Another API request is still in progress.")
		return 0
	if not api_path.begins_with(API_PREFIX + "/") or api_path.contains("://") or api_path.contains(".."):
		request_failed.emit(0, "Only relative /v1 API paths are allowed.")
		return 0
	if method != HTTPClient.METHOD_GET and method != HTTPClient.METHOD_POST and method != HTTPClient.METHOD_PUT and method != HTTPClient.METHOD_PATCH and method != HTTPClient.METHOD_DELETE:
		request_failed.emit(0, "Unsupported HTTP method.")
		return 0

	var headers := PackedStringArray(["Accept: application/json", "Content-Type: application/json"])
	if not access_token.is_empty():
		headers.append("Authorization: Bearer " + access_token)
	if not idempotency_key.is_empty():
		headers.append("Idempotency-Key: " + idempotency_key)

	var request_body := "" if method == HTTPClient.METHOD_GET or body.is_empty() else JSON.stringify(body)
	var request_id := _next_request_id
	_next_request_id += 1
	_active_request_id = request_id
	_active_api_path = api_path
	var error := _http.request(base_url + api_path, headers, method, request_body)
	if error != OK:
		_active_request_id = 0
		_active_api_path = ""
		request_failed.emit(request_id, "HTTPRequest could not be started (error %d)." % error)
		return 0
	return request_id

func _on_http_completed(result: int, response_code: int, _headers: PackedStringArray, response_body: PackedByteArray) -> void:
	var request_id := _active_request_id
	var completed_path := _active_api_path
	_active_request_id = 0
	_active_api_path = ""
	if result != HTTPRequest.RESULT_SUCCESS:
		request_failed.emit(request_id, "Network request failed (result %d)." % result)
		return
	var raw := response_body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary) and not (parsed is Array) and not raw.is_empty():
		request_failed.emit(request_id, "Server response was not valid JSON.")
		return
	if response_code >= 200 and response_code < 300 and completed_path in ["/v1/auth/register", "/v1/auth/login"] and parsed is Dictionary:
		var received_token := str(parsed.get("access_token", ""))
		if not received_token.is_empty():
			set_access_token(received_token)
			parsed.erase("access_token")
	request_completed.emit(request_id, response_code, parsed)
