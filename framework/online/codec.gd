class_name RaCodec
extends RefCounted
## Compact snapshot encoding for online matches: a byte buffer written with
## small unsigned / signed integers and bit sets, sent as base64 text (RTDB
## stores strings). A typical 4-player snapshot is 60-200 bytes, so ~10 a
## second stays far below the free tier (see README "Online multiplayer" for the numbers).
##
##   var w := RaCodec.new()
##   w.u8(3); w.u16(900); w.bits(mask)
##   var s := w.text()
##   var r := RaCodec.reader(s)   # same order back: r.u8(), r.u16(), r.bits(n)
## Reading past the end returns zeros and sets `bad` (a damaged snapshot is
## then ignored by the caller, never crashes).

static var _B64 := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")

var buf := PackedByteArray()
var pos := 0
var bad := false


static func reader(text: String) -> RaCodec:
	var r := RaCodec.new()
	if text == "" or text.length() % 4 != 0 or not _B64.search(text):
		r.bad = true
		return r
	r.buf = Marshalls.base64_to_raw(text)
	if r.buf.is_empty():
		r.bad = true
	return r


func text() -> String:
	return Marshalls.raw_to_base64(buf)


func u8(v: int) -> void:
	buf.append(clampi(v, 0, 255))


func u16(v: int) -> void:
	v = clampi(v, 0, 65535)
	buf.append(v >> 8)
	buf.append(v & 255)


## Signed 16-bit (two's complement).
func s16(v: int) -> void:
	u16(clampi(v, -32768, 32767) & 0xFFFF)


func u32(v: int) -> void:
	v = clampi(v, 0, 0xFFFFFFFF)
	u16(v >> 16)
	u16(v & 0xFFFF)


## A bool array as packed bits (8 per byte).
func bits(flags: Array) -> void:
	var byte := 0
	for i in flags.size():
		if flags[i]:
			byte |= 1 << (i % 8)
		if i % 8 == 7:
			buf.append(byte)
			byte = 0
	if flags.size() % 8 != 0:
		buf.append(byte)


func r8() -> int:
	if pos >= buf.size():
		bad = true
		return 0
	pos += 1
	return buf[pos - 1]


func r16() -> int:
	var hi := r8()
	return (hi << 8) | r8()


func rs16() -> int:
	var v := r16()
	return v - 65536 if v >= 32768 else v


func r32() -> int:
	var hi := r16()
	return (hi << 16) | r16()


func rbits(n: int) -> Array:
	var out: Array = []
	var byte := 0
	for i in n:
		if i % 8 == 0:
			byte = r8()
		out.append((byte >> (i % 8)) & 1 == 1)
	return out


func at_end() -> bool:
	return pos >= buf.size()


## Stable 32-bit FNV-1a of a string (state hashes in tests / e2e).
static func hash32(s: String) -> int:
	var h := 2166136261
	for b in s.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h
