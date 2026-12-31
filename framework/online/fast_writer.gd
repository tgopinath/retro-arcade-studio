class_name RaFastWriter
extends Node
## "Latest value wins" writer for real-time matches: one kept-alive HTTP
## connection that PUTs snapshots / inputs with ?print=silent. While a write is
## on its way, newer values for the same path replace the waiting one, so a
## slow network sends fewer, fresher updates instead of a growing queue (and
## no new TLS handshake per write, which matters at 10 writes a second).
## Falls back to RaRtdb.request() if the connection can't be kept.

var db: RaRtdb
var sent := 0
var failed := 0
var _pending := {}      # path -> body (latest)
var _order: Array = []  # paths, oldest first
var _hc: HTTPClient
var _stage := 0         # 0 idle/connecting, 1 waiting for response, 2 reading body
var _busy := false
var _cur_path := ""
var _started := 0.0
var _fails := 0
var _fallback := false


func setup(d: RaRtdb) -> void:
	db = d
	# Browsers pool and keep connections alive themselves (HTTP/2), and the
	# web HTTPClient closes after every response: use plain requests there.
	_fallback = OS.has_feature("web")


func put(path: String, body: Variant) -> void:
	if db == null or not db.enabled:
		return
	if not _pending.has(path):
		_order.append(path)
	_pending[path] = body


func pending() -> int:
	return _pending.size() + (1 if _busy else 0)


func close() -> void:
	_pending.clear()
	_order.clear()
	_busy = false
	if _hc:
		_hc.close()
		_hc = null


func _process(_delta: float) -> void:
	if _busy:
		if not _fallback:
			_pump()
		return
	if _order.is_empty():
		return
	var path: String = _order.pop_front()
	var body: Variant = _pending[path]
	_pending.erase(path)
	_busy = true
	_cur_path = path
	if _fallback or db.auth == null:
		_send_slow(path, body)
	else:
		_send_fast(path, body)


func _send_slow(path: String, body: Variant) -> void:
	var r: Dictionary = await db.request("PUT", path, body, true)
	if r["code"] == 200:
		sent += 1
	else:
		failed += 1
	_busy = false


func _send_fast(path: String, body: Variant) -> void:
	if db.auth and (db.auth.token() == "" or int(db.auth.state.get("expires", 0)) - int(Time.get_unix_time_from_system()) < 120):
		if not await db.auth.ensure():
			failed += 1
			_busy = false
			return
	if _hc == null or _hc.get_status() != HTTPClient.STATUS_CONNECTED:
		if not await _connect():
			_fails += 1
			if _fails >= 3:
				_fallback = true
			_send_slow(path, body)
			return
	var u := db._url(path, "print=silent")
	var p := u.substr(u.find("/", u.find("://") + 3))
	var data := JSON.stringify(body)
	db.bytes_out += data.length() + 200
	if _hc.request(HTTPClient.METHOD_PUT, p, PackedStringArray(["Content-Type: application/json", "Connection: keep-alive"]), data) != OK:
		_hc.close()
		_hc = null
		_send_slow(path, body)
		return
	_stage = 1
	_started = Time.get_ticks_msec() / 1000.0


func _connect() -> bool:
	if _hc:
		_hc.close()
	_hc = HTTPClient.new()
	var hp := db.db_url.split("://")
	var tls := hp[0] == "https"
	var host_port := hp[1].split("/")[0]
	var host := host_port.split(":")[0]
	var port := int(host_port.split(":")[1]) if host_port.contains(":") else (443 if tls else 80)
	if _hc.connect_to_host(host, port, TLSOptions.client() if tls else null) != OK:
		return false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000:
		_hc.poll()
		var st := _hc.get_status()
		if st == HTTPClient.STATUS_CONNECTED:
			return true
		if st in [HTTPClient.STATUS_CANT_CONNECT, HTTPClient.STATUS_CANT_RESOLVE, HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_TLS_HANDSHAKE_ERROR]:
			return false
		await get_tree().process_frame
	return false


func _pump() -> void:
	if _hc == null:
		return
	_hc.poll()
	var st := _hc.get_status()
	var age := Time.get_ticks_msec() / 1000.0 - _started
	if age > RaRtdb.TIMEOUT or st in [HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_DISCONNECTED, HTTPClient.STATUS_CANT_CONNECT]:
		failed += 1
		_hc.close()
		_hc = null
		_busy = false
		return
	if st == HTTPClient.STATUS_REQUESTING:
		return
	if st == HTTPClient.STATUS_BODY:
		var chunk := _hc.read_response_body_chunk()
		db.bytes_in += chunk.size()
		return
	if st == HTTPClient.STATUS_CONNECTED and _hc.has_response():
		var code := _hc.get_response_code()
		db.bytes_in += 150
		if code == 200 or code == 204:
			sent += 1
		else:
			failed += 1
			if code == 401 and db.auth:
				db.auth.invalidate()
		_busy = false
