class_name WeekClock
extends RefCounted
## Weekly schedules that every player shares without a server: Monday-to-Sunday
## weeks on the phone's local calendar, ISO week keys ("2026-W53"), and the
## countdown to the next Monday 00:00. Used by Balloon Pop's sky events and
## Block Master's Weekly Cup.

## Tests fake the clock: "YYYY-MM-DD" (midnight) or "YYYY-MM-DD HH:MM:SS".
static var now_override := ""


## The local date and time: {year, month, day, hour, minute, second}.
static func now() -> Dictionary:
	if now_override == "":
		return Time.get_datetime_dict_from_system()
	var s := now_override.strip_edges().replace("T", " ")
	var d := s.get_slice(" ", 0).split("-")
	var t := (s.get_slice(" ", 1) if " " in s else "00:00:00").split(":")
	return {"year": int(d[0]), "month": int(d[1]), "day": int(d[2]),
		"hour": int(t[0]), "minute": int(t[1]) if t.size() > 1 else 0, "second": int(t[2]) if t.size() > 2 else 0}


static func today() -> String:
	var n := now()
	return "%04d-%02d-%02d" % [int(n.year), int(n.month), int(n.day)]


## Days since 1970-01-01 for a "YYYY-MM-DD" date (pure calendar maths, no time zone).
static func day_index(date: String) -> int:
	return int(floor(Time.get_unix_time_from_datetime_string(date) / 86400.0))


static func date_of(day: int) -> String:
	return Time.get_date_string_from_unix_time(day * 86400)


## 0 = Monday ... 6 = Sunday (1970-01-01 was a Thursday).
static func weekday(date: String) -> int:
	return posmod(day_index(date) + 3, 7)


## The Monday that starts the week of `date`.
static func monday(date: String) -> String:
	return date_of(day_index(date) - weekday(date))


## Weeks since the Monday before 1970-01-01. Same counter GlobalBoards uses for "week" bests.
static func week_index(date: String) -> int:
	return int(floor((day_index(date) + 3) / 7.0))


## ISO 8601 week: {year, week, key}. The week belongs to the year of its Thursday.
static func iso_week(date: String) -> Dictionary:
	var thu := day_index(date) - weekday(date) + 3
	var y := int(date_of(thu).substr(0, 4))
	var w := int((thu - day_index("%04d-01-01" % y)) / 7) + 1
	return {"year": y, "week": w, "key": "%04d-W%02d" % [y, w]}


## Seconds until next Monday 00:00 on this device's clock (never below 0).
static func seconds_left() -> int:
	var n := now()
	var into := int(n.hour) * 3600 + int(n.minute) * 60 + int(n.second)
	return maxi(0, (7 - weekday(today())) * 86400 - into)


## "3d 04:12:09", or "04:12:09" on the last day.
static func countdown_text(secs: int) -> String:
	secs = maxi(0, secs)
	var d := secs / 86400
	var hms := "%02d:%02d:%02d" % [(secs / 3600) % 24, (secs / 60) % 60, secs % 60]
	return ("%dd %s" % [d, hms]) if d > 0 else hms


## A short, readable date: "Mon 4 Jan".
static func short_date(date: String) -> String:
	const DAYS := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
	const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	var p := date.split("-")
	return "%s %d %s" % [DAYS[weekday(date)], int(p[2]), MONTHS[clampi(int(p[1]) - 1, 0, 11)]]


## Stable 31-bit FNV-1a hash of a string, the same on every platform and engine build.
static func stable_hash(s: String) -> int:
	var h := 2166136261
	for b in s.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xffffffff
	return h & 0x7fffffff
