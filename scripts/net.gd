class_name Net
extends Node
## The line to the other player. It talks to the room server over a WebSocket and, if the connection
## drops, takes the seat again and re-sends whatever was missed, so nothing is lost or repeated.

signal in_room(code: String)          ## a room is open and waiting for a second player
signal paired                         ## both players are here
signal got(m: Dictionary)             ## a message from the other player
signal status(text: String)           ## something to tell the player; empty when all is well again
signal ended(text: String)            ## the game online is over

const DEFAULT_SERVER := "https://trench-line.onrender.com" ## where the PC version looks for rooms
const PATIENCE := 100.0               ## seconds; a sleeping free server takes about a minute to wake
const WHY := {
	"no_room": "There's no room with that code. Check it with your friend.",
	"taken": "That room already has two players.",
	"full": "The server is full right now. Try again in a few minutes.",
	"gone": "The room has closed.",
	"left": "The other player left the game.",
	"lost": "The other player lost their connection and didn't come back.",
}
var ws: WebSocketPeer
var url := ""
var first := {}                       ## what to say when the line opens
var code := ""
var token := ""
var seat := 0
var live := false                     ## the player wants to be online
var greeted := false
var together := false
var trying := 0.0                     ## how long we have been without a line
var again := 0.0
var sent: Array[PackedByteArray] = [] ## everything said so far; message n is at n - 1
var heard := 0                        ## number of the last message taken in

func create(server: String) -> void: _begin(server, {t = "create"})
func join(server: String, c: String) -> void: _begin(server, {t = "join", code = c.strip_edges().to_upper()})
func _begin(server: String, hello: Dictionary) -> void:
	leave()
	url = server.strip_edges().trim_suffix("/").replace("https://", "wss://").replace("http://", "ws://")
	if not url.begins_with("ws"):
		url = "wss://" + url
	url += "/play"
	first = hello
	live = true
	trying = 0.0
	_dial()
func _dial() -> void:
	greeted = false
	again = 3.0
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size = 1 << 20
	ws.outbound_buffer_size = 1 << 20
	ws.max_queued_packets = 8192
	ws.connect_to_url(url)

func leave() -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify({t = "leave"}))
		ws.poll()
		ws.close()
	ws = null
	live = false
	together = false
	code = ""
	token = ""
	sent.clear()
	heard = 0

func send(m: Dictionary) -> void:
	var b := PackedByteArray([0, 0, 0, 0])
	b.encode_u32(0, sent.size() + 1)
	b.append_array(var_to_bytes(m))
	sent.append(b)
	_push(b)
func _push(b: PackedByteArray) -> void:
	if greeted and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send(b)
func _catch_up() -> void: # number 0 is outside the count: it asks for everything after the last one heard
	var b := PackedByteArray([0, 0, 0, 0])
	b.append_array(var_to_bytes({k = "resume", last = heard}))
	_push(b)

func _process(dt: float) -> void:
	if not live:
		return
	ws.poll()
	match ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not greeted:
				greeted = true
				ws.send_text(JSON.stringify(first))
			while live and ws and ws.get_available_packet_count() > 0:
				var p := ws.get_packet()
				if ws.was_string_packet():
					_from_server(p.get_string_from_utf8())
				else:
					_from_player(p)
		WebSocketPeer.STATE_CLOSED:
			if greeted and code and trying == 0.0:
				status.emit("Your connection dropped. Trying to get back in…")
				again = .3
			trying += dt
			again -= dt
			if trying > PATIENCE:
				_end("Couldn't reach the server. Check your internet connection and try again.")
			elif again <= 0.0:
				_dial()
		_:
			trying += dt
			if trying > PATIENCE:
				_end("Couldn't reach the server. Check your internet connection and try again.")

func _end(text: String) -> void:
	leave()
	ended.emit(text)
func _from_server(text: String) -> void:
	var m: Variant = JSON.parse_string(text)
	if not m is Dictionary:
		return
	match m.get("t"):
		"room":
			trying = 0.0
			code = str(m.code)
			token = str(m.token)
			seat = int(m.seat)
			_seat_note()
			in_room.emit(code)
		"paired":
			_pair()
		"back":
			trying = 0.0
			if m.get("both"):
				_catch_up()
				status.emit("")
			elif m.get("paired"):
				status.emit("The other player's connection dropped. Waiting for them to come back.")
			else:
				status.emit("")
			if m.get("paired"):
				_pair()
		"other_away":
			status.emit("The other player's connection dropped. Waiting for them to come back.")
		"other_back":
			_catch_up()
			status.emit("")
		"error", "closed":
			_end(WHY.get(m.get("why"), "The room has closed."))
func _seat_note() -> void: # enough for the server to give back our seat, even if it has restarted
	first = {t = "back", code = code, token = token, seat = seat, paired = together}
func _pair() -> void:
	if not together:
		together = true
		_seat_note()
		paired.emit()
func _from_player(p: PackedByteArray) -> void:
	if p.size() < 8:
		return
	var n := p.decode_u32(0)
	var m: Variant = bytes_to_var(p.slice(4)) # never makes objects, so a message can't carry code
	if not m is Dictionary:
		return
	if n == 0:
		if m.get("k") == "resume" and m.get("last") is int:
			for i in range(clampi(m.last, 0, sent.size()), sent.size()):
				_push(sent[i])
	elif n == heard + 1:
		heard = n
		got.emit(m)
