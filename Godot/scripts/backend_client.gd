extends Node
class_name PersiaBackendClient
## Small HTTP transport for the Godot client.
## Configure the HTTPS base URL and short-lived bearer token at runtime.
## This node deliberately stores no credentials and grants no local authority.

signal request_completed(request_id: int, http_status: int, payload: Variant)
signal request_failed(request_id: int, reason: String)

const REQUEST_TIMEOUT_SECONDS := 20.0
const API_PREFIX := "/v1"

var base_url := ""
var access_token := ""
var _http: HTTPRequest
var _next_request_id := 1
var _active_request_id := 0

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT_SECONDS
	add_child(_http)
	_http.request_completed.connect(_on_http_completed)

func configure(api_base_url: String, bearer_token: String = "") -> bool:
	var candidate := api_base_url.strip_edges().trim_suffix("/")
	if not (candidate.begins_with("https://") or candidate.begins_with("http://127.0.0.1") or candidate.begins_with("http://localhost")):
		push_warning("PersiaBackendClient: API URL must use HTTPS (HTTP is allowed only for localhost).")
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
	if method != HTTPClient.METHOD_GET and method != HTTPClient.METHOD_POST and method != HTTPClient.METHOD_PATCH and method != HTTPClient.METHOD_DELETE:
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
	var error := _http.request(base_url + api_path, headers, method, request_body)
	if error != OK:
		_active_request_id = 0
		request_failed.emit(request_id, "HTTPRequest could not be started (error %d)." % error)
		return 0
	return request_id

func _on_http_completed(result: int, response_code: int, _headers: PackedStringArray, response_body: PackedByteArray) -> void:
	var request_id := _active_request_id
	_active_request_id = 0
	if result != HTTPRequest.RESULT_SUCCESS:
		request_failed.emit(request_id, "Network request failed (result %d)." % result)
		return
	var raw := response_body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary) and not (parsed is Array) and not raw.is_empty():
		request_failed.emit(request_id, "Server response was not valid JSON.")
		return
	request_completed.emit(request_id, response_code, parsed)
