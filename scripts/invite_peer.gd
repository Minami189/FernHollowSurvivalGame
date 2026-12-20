extends MultiplayerPeerExtension

signal failed(reason: String)
signal hosted(invite: String)
const SETTINGS := "user://online_host.cfg"
const LIMIT := 4194304
var socket := WebSocketPeer.new()
var state := MultiplayerPeer.CONNECTION_DISCONNECTED
var identity := 0
var serving := false
var target := 0
var channel := 0
var mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var inbox: Array[PackedByteArray] = []
var refused := false
var greeting := ""
var token := ""
var service := ""
var deadline := 0

static func slug(url: String) -> String:
	var name := url.strip_edges().to_lower().trim_prefix("https://").trim_suffix("/").trim_suffix(".onrender.com")
	var rule := RegEx.new()
	rule.compile("^[a-z0-9][a-z0-9-]{0,61}[a-z0-9]$")
	return name if rule.search(name) else ""

static func parse_invite(text: String) -> PackedStringArray:
	var rule := RegEx.new()
	rule.compile("^FH-([0-9A-F]{16})@([A-Z0-9-]{2,63})$")
	var found := rule.search(text.strip_edges().to_upper())
	if not found or slug(found.get_string(2))=="":
		return []
	return [found.get_string(1),slug(found.get_string(2))]

static func settings() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	return cfg

func start(as_host: bool,endpoint: String,key: String) -> Error:
	serving = as_host
	identity = 1 if serving else 0
	service = slug(endpoint)
	if service.is_empty():
		return ERR_INVALID_PARAMETER
	var url := "wss://"+service+".onrender.com/fern/v1"
	if OS.has_feature("editor") and OS.get_cmdline_user_args().has("--local-relay") and service=="localhost":
		url = "ws://127.0.0.1:18947/fern/v1"
	greeting = ("HOST " if serving else "JOIN ")+key
	socket.inbound_buffer_size = LIMIT*2
	socket.outbound_buffer_size = LIMIT*2
	socket.max_queued_packets = 2048
	socket.heartbeat_interval = 10
	state = MultiplayerPeer.CONNECTION_CONNECTING
	deadline = Time.get_ticks_msec()+95000
	return socket.connect_to_url(url)

func stop(reason: String) -> void:
	if state==MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	var active := state==MultiplayerPeer.CONNECTION_CONNECTED
	_close()
	if active and not serving:
		peer_disconnected.emit(1)
	failed.emit(reason)

func _poll() -> void:
	if state==MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	socket.poll()
	if state==MultiplayerPeer.CONNECTION_CONNECTING and Time.get_ticks_msec()>deadline:
		stop("Relay timed out • Try again")
		return
	if socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		var messages := {4001:"Host left",4002:"Check the relay host key",4003:"Relay full",4004:"Invite expired or unknown",4005:"World full",4007:"Connection overloaded"}
		stop(messages.get(socket.get_close_code(),"Relay unavailable • Check connection"))
		return
	if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN:
		return
	if not greeting.is_empty():
		socket.send_text(greeting)
		greeting = ""
	while socket.get_available_packet_count()>0:
		var packet := socket.get_packet()
		if socket.was_string_packet():
			control(packet.get_string_from_ascii().split(" "))
		elif state==MultiplayerPeer.CONNECTION_CONNECTED and packet.size()>=7:
			inbox.append(packet)

func control(parts: PackedStringArray) -> void:
	if parts.size()<2:
		return
	var id := parts[1].to_int()
	if parts[0]=="READY" and parts.size()==3 and state==MultiplayerPeer.CONNECTION_CONNECTING:
		identity = id
		token = parts[2]
		state = MultiplayerPeer.CONNECTION_CONNECTED
		if serving:
			hosted.emit("FH-"+token+"@"+service)
		else:
			peer_connected.emit(1)
	elif serving and parts[0]=="PEER":
		if refused:
			_disconnect_peer(id,true)
		else:
			peer_connected.emit(id)
	elif serving and parts[0]=="LEFT":
		peer_disconnected.emit(id)

func _put_packet_script(buffer: PackedByteArray) -> Error:
	if state!=MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNAVAILABLE
	if mode!=MultiplayerPeer.TRANSFER_MODE_RELIABLE and socket.get_current_outbound_buffered_amount()>131072:
		return OK
	var packet := PackedByteArray()
	packet.resize(6)
	packet.encode_s32(0,target)
	packet[4] = channel
	packet[5] = mode
	packet.append_array(buffer)
	return socket.put_packet(packet)

func _get_packet_script() -> PackedByteArray:
	return inbox.pop_front().slice(6) if not inbox.is_empty() else PackedByteArray()

func _get_packet_peer() -> int:
	return inbox[0].decode_s32(0) if not inbox.is_empty() else 0

func _get_packet_channel() -> int:
	return inbox[0][4] if not inbox.is_empty() else 0

func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return inbox[0][5] if not inbox.is_empty() else MultiplayerPeer.TRANSFER_MODE_RELIABLE

func _get_available_packet_count() -> int:
	return inbox.size()

func _get_max_packet_size() -> int:
	return LIMIT-6

func _get_unique_id() -> int:
	return identity

func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return state

func _is_server() -> bool:
	return serving

func _is_server_relay_supported() -> bool:
	return false

func _set_target_peer(id: int) -> void:
	target = id

func _set_transfer_channel(value: int) -> void:
	channel = value

func _get_transfer_channel() -> int:
	return channel

func _set_transfer_mode(value: MultiplayerPeer.TransferMode) -> void:
	mode = value

func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return mode

func _set_refuse_new_connections(value: bool) -> void:
	refused = value

func _is_refusing_new_connections() -> bool:
	return refused

func _disconnect_peer(id: int,_force: bool) -> void:
	if serving:
		socket.send_text("KICK "+str(id))
	else:
		_close()

func _close() -> void:
	state = MultiplayerPeer.CONNECTION_DISCONNECTED
	inbox.clear()
	socket.close()
