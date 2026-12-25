## The e-ink look: paper white, black ink, one red kept for alerts. Fonts are the two OFL families
## shipped in assets/fonts: Space Mono for the workstation, Literata for prose (mail, debriefs).
class_name Palette
extends RefCounted

const PAPER := Color("#f3f1eb")
const PAPER_SHADE := Color("#e6e3d9")
const PAPER_DEEP := Color("#d6d2c6")
const INK := Color("#151515")
const INK_SOFT := Color("#3b3a37")
const GREY := Color("#7a776f")
const FAINT := Color(0.082, 0.082, 0.082, 0.10)
const RED := Color("#c42b1c")

const MONO_REGULAR := preload("res://assets/fonts/SpaceMono-Regular.ttf")
const MONO_BOLD := preload("res://assets/fonts/SpaceMono-Bold.ttf")
const SERIF_VARIABLE := preload("res://assets/fonts/Literata-Variable.ttf")

const SIZE_UI := 15
const SIZE_SMALL := 13
const SIZE_PROSE := 17

static var _serif_cache: Dictionary = {}
static var _dither: ImageTexture = null


static func mono() -> Font:
	return MONO_REGULAR


static func mono_bold() -> Font:
	return MONO_BOLD


## Literata at a weight (400 regular, 600 semibold, 700 bold).
static func serif(weight: int = 400) -> Font:
	if _serif_cache.has(weight):
		return _serif_cache[weight]
	var fv := FontVariation.new()
	fv.base_font = SERIF_VARIABLE
	var ts := TextServerManager.get_primary_interface()
	fv.variation_opentype = {ts.name_to_tag("wght"): weight, ts.name_to_tag("opsz"): 14}
	_serif_cache[weight] = fv
	return fv


## A 2x2 checker of white and nothing, tiled and tinted for dithered shadows and overlays.
static func dither() -> ImageTexture:
	if _dither != null:
		return _dither
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.set_pixel(0, 0, Color.WHITE)
	img.set_pixel(1, 1, Color.WHITE)
	_dither = ImageTexture.create_from_image(img)
	return _dither


## Draws a dithered rectangle (every other pixel in ink, or in the colour given) on a CanvasItem.
static func draw_dither(ci: CanvasItem, rect: Rect2, alpha: float = 1.0, color: Color = INK) -> void:
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	ci.draw_texture_rect(dither(), rect, true, Color(color, alpha))
