class_name VVPaletteTokens
extends Resource
## Semantic colour tokens for Vaadivaasal 3.0 (docs/ART_BIBLE.md).
## This resource is the ONLY place palette hex values live in revamp code.
## Switching palette = swapping this resource; screens never hardcode colours.
##
## Default (Vi, 21 Dec 2026): "Sunrise Crimson" — complementary Crimson x Cyan
## plus ancient orange and gold, BRIGHT golden sunrise, not dark. Proportions:
## bone + ice cyan maximum, ancient orange + antique gold supporting,
## signal red / dark crimson only ~10-20% accents.

@export var theme_name: String = "Sunrise Crimson"
@export var base: Color = Color("#f5efe0")        # bone: dominant ground / sky glow
@export var surface: Color = Color("#f5efe0")     # bone UI surfaces
@export var secondary: Color = Color("#00e5ff")   # cyan (complementary to crimson)
@export var text: Color = Color("#1a0505")        # blood black ink on bone
@export var warm: Color = Color("#d2691e")        # ancient orange, supporting
@export var accent: Color = Color("#e10600")      # signal red, accent only
@export var gold: Color = Color("#d4af37")        # antique gold, rewards / zari
@export var success: Color = Color("#00e5ff")     # cyan
@export var danger: Color = Color("#e10600")      # signal red
@export var legendary: Color = Color("#8b0000")   # dark crimson, rare
@export var crimson: Color = Color("#8b0000")     # dark crimson accent
@export var ice: Color = Color("#18ffff")         # ice cyan, dominant with bone
@export var on_accent: Color = Color("#f5efe0")   # bone text on red/crimson
@export var shadow: Color = Color("#8b0000")      # title shadow on bright art

func color(token: String) -> Color:
	match token:
		"base": return base
		"surface": return surface
		"secondary": return secondary
		"text": return text
		"muted": return Color(text, 0.68)
		"warm": return warm
		"accent": return accent
		"gold": return gold
		"success": return success
		"danger": return danger
		"legendary": return legendary
		"crimson": return crimson
		"ice": return ice
		"on_accent": return on_accent
		"shadow": return shadow
		"card": return Color(base).lerp(ice, 0.08)
		"card_alt": return Color(base).lerp(secondary, 0.16)
		_: return text

static func sunrise_crimson() -> VVPaletteTokens:
	var t := VVPaletteTokens.new()
	t.theme_name = "Sunrise Crimson"
	t.base = Color("#f5efe0")
	t.surface = Color("#f5efe0")
	t.secondary = Color("#00e5ff")
	t.text = Color("#1a0505")
	t.warm = Color("#d2691e")
	t.accent = Color("#e10600")
	t.gold = Color("#d4af37")
	t.success = Color("#00e5ff")
	t.danger = Color("#e10600")
	t.legendary = Color("#8b0000")
	t.crimson = Color("#8b0000")
	t.ice = Color("#18ffff")
	t.on_accent = Color("#f5efe0")
	t.shadow = Color("#8b0000")
	return t

static func navy_teal_dawn() -> VVPaletteTokens:
	# Alternate theme (former working palette, kept per Vi 21 Dec 2026).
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
	t.crimson = Color("#f85525")
	t.ice = Color("#028391")
	t.on_accent = Color("#f6dcac")
	t.shadow = Color("#01204e")
	return t

static func crimson_noir() -> VVPaletteTokens:
	# Documented alternate theme in ART_BIBLE.md.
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
	t.crimson = Color("#e10600")
	t.ice = Color("#8b0000")
	t.on_accent = Color("#f5efe0")
	t.shadow = Color("#050505")
	return t
