class_name VVTheme
extends RefCounted
# Single source for colours, font sizes and widget styles. Change a value here to restyle every screen.
# build() returns the Theme applied to the root window by GameState, so Button, Label and Panel need no per-widget overrides.
const HEX_TEAL="15544e"
const HEX_DEEP="103631"
const HEX_GOLD="efaa32"
const HEX_RED="bd4124"
const HEX_IVORY="fff0cc"
const HEX_SAND="c97a35"
const HEX_CLAY="8c4a22"
const HEX_LIGHT_AMBIENT="ffeddb"
const HEX_LIGHT_SUN="fff3dd"
const TEAL=Color(HEX_TEAL)
const DEEP=Color(HEX_DEEP)
const GOLD=Color(HEX_GOLD)
const RED=Color(HEX_RED)
const IVORY=Color(HEX_IVORY)
const SAND=Color(HEX_SAND)
const CLAY=Color(HEX_CLAY)
const BAR_BG=Color(HEX_DEEP+"f7")
# Font: Godot's default UI font. Set FONT_PATH to a .ttf/.otf to change it everywhere.
const FONT_PATH=""
const FS_BODY=26
const FS_SMALL=22
const FS_BUTTON=28
const FS_HEADER=38
const FS_TITLE=56
const FS_PROMPT=40
# Touch overlay
const TOUCH_LINE=Color(1,.94,.8,.6)
const TOUCH_FILL=Color(1,.94,.8,.10)
const TOUCH_GOLD=Color(.94,.67,.2)
const TOUCH_TEAL=Color(.08,.33,.3)

static func style(bg:Color=DEEP,border:Color=GOLD,radius:int=14,bw:int=3)->StyleBoxFlat:
	var sb=StyleBoxFlat.new()
	sb.bg_color=bg
	sb.border_color=border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left=16
	sb.content_margin_right=16
	return sb

static var _shared:Theme
static func shared()->Theme:
	if _shared==null:_shared=build()
	return _shared

static func build()->Theme:
	var th=Theme.new()
	th.default_font_size=FS_BODY
	if FONT_PATH!="" and ResourceLoader.exists(FONT_PATH):th.default_font=load(FONT_PATH)
	th.set_color("font_color","Label",IVORY)
	th.set_stylebox("panel","Panel",style())
	th.set_font_size("font_size","Button",FS_BUTTON)
	th.set_color("font_color","Button",IVORY)
	th.set_color("font_hover_color","Button",IVORY)
	th.set_color("font_pressed_color","Button",IVORY)
	th.set_color("font_focus_color","Button",IVORY)
	th.set_color("font_disabled_color","Button",Color(IVORY,.5))
	th.set_stylebox("normal","Button",style(TEAL,GOLD))
	th.set_stylebox("hover","Button",style(TEAL.lightened(.15),IVORY))
	th.set_stylebox("pressed","Button",style(RED,IVORY))
	th.set_stylebox("disabled","Button",style(Color(DEEP,.7),Color(IVORY,.25)))
	th.set_stylebox("focus","Button",style(Color(0,0,0,0),IVORY,14,3))
	# Primary action
	th.set_type_variation("AccentButton","Button")
	th.set_color("font_color","AccentButton",DEEP)
	th.set_color("font_hover_color","AccentButton",DEEP)
	th.set_color("font_pressed_color","AccentButton",IVORY)
	th.set_color("font_focus_color","AccentButton",DEEP)
	th.set_stylebox("normal","AccentButton",style(GOLD,IVORY))
	th.set_stylebox("hover","AccentButton",style(GOLD.lightened(.15),IVORY))
	th.set_stylebox("pressed","AccentButton",style(RED,IVORY))
	return th
