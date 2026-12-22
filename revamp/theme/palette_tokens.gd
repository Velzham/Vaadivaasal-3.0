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
# Character tokens (stylised skin/hide, docs/ART_BIBLE.md character section;
# player reference Vi 21 Dec 2026). Same character tones in every theme.
@export var bull_hide: Color = Color("#43301f")       # Kangayam flank, dark smooth hide
@export var bull_hide_dark: Color = Color("#241812")  # cape/hump/head, leg points
@export var bull_hide_light: Color = Color("#8a6844") # muzzle, belly, forehead
@export var bull_horn: Color = Color("#e8dcc0")       # bone horn
@export var player_skin: Color = Color("#5d3a22")     # warm brown skin
@export var player_skin_light: Color = Color("#6f4527") # skin topline/front gradient (round 2)
@export var player_cloth: Color = Color("#0e0c0a")    # black tank + shorts
@export var player_hair: Color = Color("#17120e")     # curly hair / moustache
@export var dust: Color = Color("#c99a63")            # arena dust on skin/cloth/legs
@export var ink: Color = Color("#1a0505")             # broadcast panels, same dark in every theme
# Bull coats (BullData.COATS). A coat tints the painted hide, it never replaces it.
@export var coat_black: Color = Color("#2b2a35")
@export var coat_brown: Color = Color("#5a3a22")
@export var coat_ash: Color = Color("#8f9197")
@export var coat_red: Color = Color("#8a4426")
@export var coat_cream: Color = Color("#e6d8bd")
# Field and timber (arena props, grazing field)
@export var timber: Color = Color("#744629")
@export var bamboo: Color = Color("#b97946")
@export var leaf: Color = Color("#527c3d")
@export var grass: Color = Color("#7f9a3c")
@export var marigold: Color = Color("#f59b1d")        # garland flowers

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
		"bull_hide": return bull_hide
		"bull_hide_dark": return bull_hide_dark
		"bull_hide_light": return bull_hide_light
		"bull_horn": return bull_horn
		"player_skin": return player_skin
		"player_skin_light": return player_skin_light
		"player_cloth": return player_cloth
		"player_hair": return player_hair
		"dust": return dust
		"marigold": return marigold
		"ink": return ink
		"Dark navy-black": return coat_black
		"Deep brown": return coat_brown
		"Ash grey": return coat_ash
		"Red-brown": return coat_red
		"Cream white": return coat_cream
		"timber": return timber
		"bamboo": return bamboo
		"leaf": return leaf
		"grass": return grass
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
