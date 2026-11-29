class_name RelayBridge
extends Node
## Pont côté HÔTE entre le serveur de jeu local (127.0.0.1) et le relais Node.js (server/relay.js).
## L'hôte ouvre UNE connexion sortante vers le relais ; pour chaque joueur qui arrive par le relais, le pont ouvre une
## connexion locale vers le serveur de jeu et recopie les paquets dans les deux sens. Le serveur de jeu ne voit que des
## clients locaux : aucune redirection de port, aucune autre modification du réseau du jeu.
##
## Protocole avec le relais : texte JSON {"t":"hosted","code"} / {"t":"open","id"} / {"t":"close","id"} ;
## binaire = 4 octets d'identifiant (uint32, gros-boutiste) + paquet.

signal hosted(code: String)
signal failed(reason: String)

const CONNECT_TIMEOUT := 10.0

var code := ""
var _ctl: WebSocketPeer
var _local_port := 0
var _locals: Dictionary = {}         # id -> WebSocketPeer (connexion locale vers le serveur de jeu)
var _pending: Dictionary = {}        # id -> Array[PackedByteArray] (paquets reçus avant l'ouverture locale)
var _wait := 0.0
var _running := false


## `relay_url` : ws://relais:8080 ou wss://relais.exemple.org (sans chemin). Erreur si l'adresse est invalide.
func start(relay_url: String, local_port: int) -> Error:
	stop()
	var base := relay_url.strip_edges().rstrip("/")
	if not (base.begins_with("ws://") or base.begins_with("wss://")):
		return ERR_INVALID_PARAMETER
	_local_port = local_port
	_ctl = WebSocketPeer.new()
	var err := _ctl.connect_to_url(base + "/host")
	if err != OK:
		_ctl = null
		return err
	_running = true
	_wait = CONNECT_TIMEOUT
	code = ""
	return OK


func stop() -> void:
	_running = false
	for id in _locals:
		(_locals[id] as WebSocketPeer).close()
	_locals.clear()
	_pending.clear()
	if _ctl != null:
		_ctl.close()
	_ctl = null
	code = ""


func _fail(reason: String) -> void:
	if not _running:
		return
	stop()
	failed.emit(reason)


func _process(delta: float) -> void:
	if not _running:
		return
	_ctl.poll()
	match _ctl.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			_wait -= delta
			if _wait <= 0.0:
				_fail("Délai dépassé en joignant le relais.")
				return
		WebSocketPeer.STATE_CLOSED:
			_fail("Relais injoignable ou connexion fermée (adresse du relais incorrecte ?)." if code == "" else "Le relais a coupé la connexion.")
			return
		WebSocketPeer.STATE_OPEN:
			if code == "":
				_wait -= delta
				if _wait <= 0.0:
					_fail("Le relais ne répond pas.")
					return
			while _ctl.get_available_packet_count() > 0:
				var pkt := _ctl.get_packet()
				if _ctl.was_string_packet():
					_on_control(pkt.get_string_from_utf8())
				else:
					_on_data(pkt)
	if not _running:
		return
	_pump_locals()


func _on_control(text: String) -> void:
	var m: Variant = JSON.parse_string(text)
	if typeof(m) != TYPE_DICTIONARY:
		return
	match String(m.get("t", "")):
		"hosted":
			code = String(m.get("code", ""))
			if code != "":
				hosted.emit(code)
		"open":
			var id := int(m.get("id", 0))
			if id <= 0 or _locals.has(id):
				return
			var p := WebSocketPeer.new()
			if p.connect_to_url("ws://127.0.0.1:%d" % _local_port) == OK:
				_locals[id] = p
				_pending[id] = []
			else:
				_send_control({"t": "close", "id": id})
		"close":
			var cid := int(m.get("id", 0))
			if _locals.has(cid):
				(_locals[cid] as WebSocketPeer).close()
				_locals.erase(cid)
				_pending.erase(cid)


func _on_data(pkt: PackedByteArray) -> void:
	if pkt.size() < 4:
		return
	var id := (int(pkt[0]) << 24) | (int(pkt[1]) << 16) | (int(pkt[2]) << 8) | int(pkt[3])
	if not _locals.has(id):
		return
	var payload := pkt.slice(4)
	var p: WebSocketPeer = _locals[id]
	if p.get_ready_state() == WebSocketPeer.STATE_OPEN:
		p.put_packet(payload)
	else:
		(_pending[id] as Array).append(payload)


func _pump_locals() -> void:
	for id in _locals.keys():
		var p: WebSocketPeer = _locals[id]
		p.poll()
		match p.get_ready_state():
			WebSocketPeer.STATE_OPEN:
				for payload in (_pending.get(id, []) as Array):
					p.put_packet(payload)
				_pending[id] = []
				while p.get_available_packet_count() > 0:
					var data := p.get_packet()
					var out := PackedByteArray([(id >> 24) & 255, (id >> 16) & 255, (id >> 8) & 255, id & 255])
					out.append_array(data)
					_ctl.put_packet(out)
			WebSocketPeer.STATE_CLOSED:
				_locals.erase(id)
				_pending.erase(id)
				_send_control({"t": "close", "id": id})


func _send_control(o: Dictionary) -> void:
	if _ctl != null and _ctl.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ctl.send_text(JSON.stringify(o))


func _exit_tree() -> void:
	stop()
