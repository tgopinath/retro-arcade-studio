extends RefCounted
## Colour palettes for Gold Escape. A palette is a free item in the "palette"
## skin slot (chosen on the Skins screen and saved with the other skins). It
## recolours the whole scene: sky, tiles, ladders, ropes, spikes, gold, gems,
## guards, the door and the hunter.
##
## Classic keeps each world's own colours. Amber CRT and Green phosphor are
## one-hue monitors where everything is told apart by brightness and shape.
## Pastel is a light scheme, Night a dark one.
##
## Accessibility on top of any palette:
## - Colour-blind: guard eyes (chasing vs trapped), gems and the open door use
##   Okabe–Ito colours in the chromatic palettes (the monochrome ones are
##   already readable by brightness alone).
## - High contrast: the background is pushed away from the bricks and gold,
##   guards and the hunter get dark outlines (see `outline`).

const DEFAULT := "pal_classic"
const IDS := ["pal_classic", "pal_amber", "pal_green", "pal_pastel", "pal_night"]

## Hand-picked colours. Classic's tile colours come from the world.
const SETS := {
	"pal_classic": {"mono": false, "ladder": "#a8743a", "rung": "#c98f4a", "bar": "#e9dcc0", "bar_knot": "#c9b28a",
			"spikes": "#e9ecff", "gold": "#ffc93c", "gold_hi": "#ffffff", "sack": "#c98f4a", "gem": "#b46cff",
			"guard": "#8a93b8", "guard_stuck": "#5a5f72", "eye": "#ff5a5a", "eye_stuck": "#7fe7ff",
			"door_locked": "#5a5f72", "door_inner": "#3a3f52", "lock": "#d9dce8", "skin": "#ffd9b8", "face": "#1b1b2b"},
	"pal_pastel": {"mono": false, "sky": "#dfe3f3", "brick": "#f2a7b8", "stone": "#a9b3d1", "accent": "#5fc79a",
			"ladder": "#7fb8a4", "rung": "#9ed3c0", "bar": "#8a93b8", "bar_knot": "#6e769a",
			"spikes": "#6a5a8a", "gold": "#f2b632", "gold_hi": "#fff8e0", "sack": "#d79a5a", "gem": "#9a6ad6",
			"guard": "#8e97c8", "guard_stuck": "#b9bfd8", "eye": "#e0466a", "eye_stuck": "#3a8fd0",
			"door_locked": "#9aa0b8", "door_inner": "#7a8098", "lock": "#ffffff", "skin": "#ffd9b8", "face": "#2a2a3a"},
	"pal_night": {"mono": false, "sky": "#0a0e22", "brick": "#3d4f86", "stone": "#252b45", "accent": "#7fe7ff",
			"ladder": "#7a6a48", "rung": "#9a8a5e", "bar": "#9aa0c0", "bar_knot": "#6a7090",
			"spikes": "#c8d0ff", "gold": "#ffd75e", "gold_hi": "#ffffff", "sack": "#8a6a3a", "gem": "#c08cff",
			"guard": "#5c6590", "guard_stuck": "#353b58", "eye": "#ff4a6a", "eye_stuck": "#5ee3ff",
			"door_locked": "#353b58", "door_inner": "#1c2036", "lock": "#aab0d0", "skin": "#d8b89a", "face": "#0a0e22"},
}

## One-hue monitor ramps: dark -> bright.
const MONO := {
	"pal_amber": ["#140900", "#ffb000", "#fff0c8"],
	"pal_green": ["#001406", "#33ff66", "#d8ffe0"],
}

## Okabe–Ito overrides for the colour-blind setting.
const CB := {"eye": "#d55e00", "eye_stuck": "#56b4e9", "gem": "#cc79a7", "accent": "#009e73", "gold": "#f0e442"}


static func valid(id: String) -> bool:
	return id in IDS


## Full colour set for palette `id` in `world`. hunter = the equipped
## hunter skin's two colours. Every value is a Color.
static func build(id: String, world: Dictionary, hunter: Array, hc := false, cb := false) -> Dictionary:
	if not valid(id):
		id = DEFAULT
	var out := {}
	if MONO.has(id):
		var ramp: Array = MONO[id]
		var tone := func(l: float) -> Color: return _ramp(ramp, l)
		out = {"sky": tone.call(0.06), "brick": tone.call(0.42), "stone": tone.call(0.22), "accent": tone.call(0.95),
			"ladder": tone.call(0.62), "rung": tone.call(0.7), "bar": tone.call(0.75), "bar_knot": tone.call(0.55),
			"spikes": tone.call(1.0), "gold": tone.call(0.9), "gold_hi": tone.call(1.0), "sack": tone.call(0.5), "gem": tone.call(1.0),
			"guard": tone.call(0.3), "guard_stuck": tone.call(0.16), "eye": tone.call(1.0), "eye_stuck": tone.call(0.5),
			"door_locked": tone.call(0.26), "door_inner": tone.call(0.12), "lock": tone.call(0.8), "skin": tone.call(0.82), "face": tone.call(0.05),
			"hunter_a": tone.call(0.55 + 0.45 * Color(hunter[0]).get_luminance()),
			"hunter_b": tone.call(0.35 + 0.4 * Color(hunter[1]).get_luminance())}
	else:
		var src: Dictionary = SETS[id]
		for k in src:
			if k != "mono":
				out[k] = Color(src[k])
		if id == "pal_classic":
			out["sky"] = Color(world.sky)
			out["brick"] = Color(world.brick)
			out["stone"] = Color(world.stone)
			out["accent"] = Color(world.accent)
			out["hunter_a"] = Color(hunter[0])
			out["hunter_b"] = Color(hunter[1])
		elif id == "pal_pastel":
			out["hunter_a"] = Color(hunter[0]).lerp(Color.WHITE, 0.25)
			out["hunter_b"] = Color(hunter[1]).lerp(Color.WHITE, 0.2)
		else:
			out["hunter_a"] = Color(hunter[0]).darkened(0.1)
			out["hunter_b"] = Color(hunter[1]).darkened(0.2)
		if cb:
			for k in CB:
				out[k] = Color(CB[k])
	out["mono"] = MONO.has(id)
	out["light"] = out.sky.get_luminance() > 0.5
	# Backdrop around the play area.
	out["backdrop"] = out.sky.darkened(0.3) if not out.light else out.sky.darkened(0.12)
	out["outline"] = Color(0, 0, 0, 0)
	if hc:
		# Push the sky away from the bricks and outline the moving pieces.
		out.sky = out.sky.lightened(0.25) if out.light else out.sky.darkened(0.5)
		out.backdrop = out.sky
		out.outline = Color.BLACK
	return out


static func _ramp(ramp: Array, l: float) -> Color:
	l = clampf(l, 0.0, 1.0)
	if l < 0.8:
		return Color(ramp[0]).lerp(Color(ramp[1]), l / 0.8)
	return Color(ramp[1]).lerp(Color(ramp[2]), (l - 0.8) / 0.2)
