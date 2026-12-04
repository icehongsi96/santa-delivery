extends RefCounted
## 화면 글자와 패널을 같은 모양으로 만드는 도우미.

const NAVY := Color(0.04, 0.07, 0.2, 0.72)
const GOLD := Color(1.0, 0.84, 0.3)
const ICE := Color(0.66, 0.9, 1.0)


static func style(bg: Color, radius := 16, border := Color(0, 0, 0, 0), border_w := 0, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_w)
	s.content_margin_left = pad + 6.0
	s.content_margin_right = pad + 6.0
	s.content_margin_top = pad * 0.5
	s.content_margin_bottom = pad * 0.5
	s.anti_aliasing = true
	return s


static func label(font: Font, size: int, color := Color(1, 1, 1), outline := 8) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.02, 0.1))
	l.add_theme_constant_override("outline_size", outline)
	return l


## 글자 길이에 맞춰 늘어나는 둥근 알약 모양 패널. 반환: [패널, 글자]
static func pill(font: Font, size: int, bg := NAVY) -> Array:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style(bg, 18))
	var l := label(font, size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return [p, l]
