class_name Tokens
extends RefCounted
## Design tokens for the studio design system. Every screen and game reads
## colours, type, radii, elevation and sizes from here so the portfolio looks
## like one premium product, while game_theme() gives each game its own skin.

# Surfaces (deep indigo night)
const BG_TOP := Color("#232a6b")
const BG_BOTTOM := Color("#0c0f26")
const SURFACE := Color("#1c2350")
const SURFACE_2 := Color("#2a336e")
const SURFACE_3 := Color("#38438a")
const SURFACE_HC := Color("#070918")
const STROKE := Color(1, 1, 1, 0.09)
const SCRIM := Color(0.02, 0.03, 0.09, 0.78)
const SHADOW := Color(0.01, 0.01, 0.06, 0.45)

# Brand
const PRIMARY := Color("#ff4f7b")
const PRIMARY_DARK := Color("#c92f5a")
const SECONDARY := Color("#33d6c9")
const SECONDARY_DARK := Color("#169c94")
const ACCENT := Color("#ffc93c")
const SUCCESS := Color("#5ee38a")
const DANGER := Color("#ff6b5a")

# Text
const TEXT := Color("#f6f7ff")
const TEXT_MUTED := Color("#aab2e0")
const TEXT_FAINT := Color("#7d86b8")
const TEXT_ON_ACCENT := Color("#2a1630")

# Shape & spacing (8-pt grid at the 720-wide base)
const RADIUS := 26
const RADIUS_SM := 16
const RADIUS_LG := 36
const PAD := 24
const GAP := 16
const MAX_CONTENT_W := 680.0
const MAX_WIDE_W := 1180.0

# Touch targets: 96 px primary (≈52dp), 72 px secondary, 88 px icon buttons.
const BUTTON_H := 96
const BUTTON_H_SM := 72
const ICON_BTN := 88
const LIP := 8.0               # 3D "lip" depth on arcade buttons

# Type scale (multiplied by Settings.text_scale). Display/Title/Score use the
# rounded display face; body/UI uses Nunito.
const FS_DISPLAY := 76
const FS_TITLE := 46
const FS_HEADING := 32
const FS_BODY := 26
const FS_SMALL := 22
const FS_CAPTION := 18

# Motion
const T_FAST := 0.12
const T_MED := 0.24
const T_SLOW := 0.42
const STAGGER := 0.045

# Colour-blind safe game palette (Okabe–Ito) and the default vivid palette.
const VIVID := [Color("#ff5a7a"), Color("#ffc93c"), Color("#5ee38a"), Color("#3ad1c8"), Color("#6c8cff"), Color("#b46cff"), Color("#ff8f4a")]
const CB_SAFE := [Color("#e69f00"), Color("#56b4e9"), Color("#009e73"), Color("#f0e442"), Color("#0072b2"), Color("#d55e00"), Color("#cc79a7")]


static func game_palette() -> Array:
	return CB_SAFE if Settings.colorblind else VIVID


static func fs(base: int) -> int:
	return int(round(base * Settings.text_scale))


## Per-game skin derived from the descriptor: background gradient, surfaces
## and accents. Keeps every game inside the studio system but recognisable.
static func game_theme(g: GameDescriptor) -> Dictionary:
	if g == null:
		return {"primary": PRIMARY, "secondary": SECONDARY, "bg_top": BG_TOP, "bg_bottom": BG_BOTTOM,
			"surface": SURFACE, "glow": PRIMARY, "pattern": "grid"}
	var c := g.color
	var t := {
		"primary": c,
		"secondary": g.color2,
		"bg_top": BG_TOP.lerp(c.darkened(0.55), 0.55),
		"bg_bottom": BG_BOTTOM.lerp(c.darkened(0.85), 0.35),
		"surface": SURFACE.lerp(c.darkened(0.6), 0.22),
		"glow": c,
		"pattern": str(g.theme.get("pattern", "grid")),
	}
	for k in g.theme:
		if k != "pattern":
			t[k] = Color(g.theme[k])
	return t


## Readable text colour on top of a filled colour.
static func on_color(c: Color) -> Color:
	return TEXT_ON_ACCENT if c.get_luminance() > 0.62 else TEXT
