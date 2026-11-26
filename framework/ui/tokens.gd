class_name Tokens
extends RefCounted
## Design tokens for the studio design system. Every screen and game reads
## colours, radii and sizes from here so the whole portfolio looks consistent.

# Surfaces
const BG_TOP := Color("#252b63")
const BG_BOTTOM := Color("#11152e")
const SURFACE := Color("#232a55")
const SURFACE_2 := Color("#2e3769")
const SURFACE_HC := Color("#0b0e1f")
const STROKE := Color(1, 1, 1, 0.08)

# Brand
const PRIMARY := Color("#ff5a7a")
const PRIMARY_DARK := Color("#d63c5e")
const SECONDARY := Color("#3ad1c8")
const SECONDARY_DARK := Color("#20a39b")
const ACCENT := Color("#ffc93c")
const SUCCESS := Color("#5ee38a")
const DANGER := Color("#ff6b5a")

# Text
const TEXT := Color("#f4f6ff")
const TEXT_MUTED := Color("#a7afd9")
const TEXT_ON_ACCENT := Color("#2a1630")

# Shape
const RADIUS := 22
const RADIUS_SM := 14
const PAD := 24
const GAP := 14
const MAX_CONTENT_W := 680.0

# Touch: minimum 88 px tall buttons at the 720-wide base resolution (~48dp on a phone).
const BUTTON_H := 88
const BUTTON_H_SM := 64

# Type scale (multiplied by Settings.text_scale)
const FS_DISPLAY := 64
const FS_TITLE := 44
const FS_HEADING := 32
const FS_BODY := 26
const FS_SMALL := 21

# Colour-blind safe game palette (Okabe–Ito) and the default vivid palette.
const VIVID := [Color("#ff5a7a"), Color("#ffc93c"), Color("#5ee38a"), Color("#3ad1c8"), Color("#6c8cff"), Color("#b46cff"), Color("#ff8f4a")]
const CB_SAFE := [Color("#e69f00"), Color("#56b4e9"), Color("#009e73"), Color("#f0e442"), Color("#0072b2"), Color("#d55e00"), Color("#cc79a7")]


static func game_palette() -> Array:
	return CB_SAFE if Settings.colorblind else VIVID


static func fs(base: int) -> int:
	return int(round(base * Settings.text_scale))
