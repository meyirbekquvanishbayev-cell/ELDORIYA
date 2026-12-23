extends RefCounted

const VERSION=9
const ALPHABET="ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const CAPACITY=8
const ERRORS=["join_error","link_down","version_mismatch","room_unknown","room_full","seat_busy","server_full","bad_server","cloud_save_error","room_limit"]

static func issue() -> String:
	var bytes=Crypto.new().generate_random_bytes(12)
	var s=""
	for b in bytes: s+=ALPHABET[b%32]
	return s

static func clean(value:String) -> String:
	return value.strip_edges().to_upper().replace("-","").replace(" ","")

static func valid(code:String) -> bool:
	if code.length()!=12: return false
	for letter in code:
		if not ALPHABET.contains(letter): return false
	return true

static func pretty(code:String) -> String:
	return code.left(4)+"-"+code.substr(4,4)+"-"+code.right(4)

static func address(raw:String) -> String:
	var s=raw.strip_edges().trim_suffix("/")
	if s.is_empty() or s.length()>192: return ""
	if not s.contains("://"): s="wss://"+s
	var scheme=s.get_slice("://",0)
	if scheme not in ["ws","wss"]: return ""
	var target=s.substr(scheme.length()+3)
	var authority=target.get_slice("/",0)
	var host=authority.get_slice(":",0).to_lower()
	if host.is_empty() or authority.count(":")>1: return ""
	if scheme=="ws" and host!="127.0.0.1": return ""
	if authority.contains(":"):
		var port=authority.get_slice(":",1)
		if not port.is_valid_int() or int(port)<1 or int(port)>65535 or port!=str(int(port)): return ""
	for part in host.split("."):
		if part.is_empty() or part.begins_with("-") or part.ends_with("-"): return ""
		for ch in part:
			if not "0123456789abcdefghijklmnopqrstuvwxyz-".contains(ch): return ""
	for ch in target.substr(authority.length()):
		if not "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-_./".contains(ch): return ""
	if target.contains(".."): return ""
	return scheme+"://"+authority.to_lower()+target.substr(authority.length())

static func ticket(url:String,code:String) -> String:
	return url+"#"+pretty(code)

static func parse(text:String) -> Array:
	var value=text.strip_edges()
	if value.count("#")!=1: return []
	var url=address(value.get_slice("#",0))
	var code=clean(value.get_slice("#",1))
	return [url,code] if not url.is_empty() and valid(code) else []
