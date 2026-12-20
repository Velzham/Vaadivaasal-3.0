class_name VVPaletteTokens
extends Resource
## Semantic colour tokens for Vaadivaasal 3.0 (docs/ART_BIBLE.md).
## This resource is the ONLY place palette hex values live in revamp code.
## Switching palette = swapping this resource; screens never hardcode colours.

@export var theme_name: String = "Navy-Teal Dawn"
@export var base: Color = Color("#01204e")        # deep base / night sky
@export var surface: Color = Color("#01204e")     # UI surfaces
@export var secondary: Color = Color("#028391")   # dawn fog / secondary
@export var text: Color = Color("#f6dcac")        # cream, primary text
@export var warm: Color = Color("#faa968")        # peach dawn light
@export var accent: Color = Color("#f85525")      # orange-red signal
@export var gold: Color = Color("#ffc400")        # rewards / zari (bible: gold)
@export var success: Color = Color("#00e676")     # neon paddy (bible alternate)
@export var danger: Color = Color("#f85525")
@export var legendary: Color = Color("#7c4dff")   # electric grape, rare only

func color(token: String) -> Color:
	match token:
		"base": return base
		"surface": return surface
		"secondary": return secondary
		"text": return text
		"muted": return Color(text, 0.72)
		"warm": return warm
		"accent": return accent
		"gold": return gold
		"success": return success
		"danger": return danger
		"legendary": return legendary
		"card": return Color(secondary, 0.28).blend(Color(base, 0.72))
		"card_alt": return Color(secondary, 0.45).blend(Color(base, 0.55))
		_: return text

static func navy_teal_dawn() -> VVPaletteTokens:
	var t := VVPaletteTokens.new()
	t.theme_name = "Navy-Teal Dawn"
	t.base = Color("#01204e")
	t.surface = Color("#01204e")
	t.secondary = Color("#028391")
	t.text = Color("#f6dcac")
	t.warm = Color("#faa968")
	t.accent = Color("#f85525")
	t.gold = Color("#ffc400")
	t.success = Color("#00e676")
	t.danger = Color("#f85525")
	t.legendary = Color("#7c4dff")
	return t

static func crimson_noir() -> VVPaletteTokens:
	# Documented alternate theme in ART_BIBLE.md; activating is Vi's decision,
	# exposed in Settings only to prove the palette is changeable.
	var t := VVPaletteTokens.new()
	t.theme_name = "Crimson Noir"
	t.base = Color("#050505")
	t.surface = Color("#1a0505")
	t.secondary = Color("#8b0000")
	t.text = Color("#f5efe0")
	t.warm = Color("#ff9100")
	t.accent = Color("#e10600")
	t.gold = Color("#ffc400")
	t.success = Color("#00e676")
	t.danger = Color("#ff3d00")
	t.legendary = Color("#7c4dff")
	return t
