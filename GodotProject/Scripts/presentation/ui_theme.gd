class_name UiTheme
extends RefCounted
## Builds the shared UI Theme in code (warm paper + navy ink + district accents).

const INK := Color("#22303c")
const INK_SOFT := Color("#4b5a68")
const PAPER := Color("#f6eedd")
const PAPER_DARK := Color("#e9ddc6")
const NAVY := Color("#1b2635")
const NAVY_SOFT := Color("#27364a")
const GOLD := Color("#e8b53a")
const CORAL := Color("#e8634a")
const GREEN := Color("#4fa65b")
const WHITE := Color("#ffffff")
const LINE := Color("#cdbfa4")

static func _font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Microsoft JhengHei UI", "Microsoft JhengHei", "Noto Sans TC",
		"Yu Gothic UI", "Segoe UI", "Arial",
	])
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return f

static func flat(bg: Color, radius := 10, border := Color.TRANSPARENT, border_w := 0,
		margin := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border_w)
	sb.border_color = border
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin * 0.6
	sb.content_margin_bottom = margin * 0.6
	sb.anti_aliasing = true
	return sb

static func build() -> Theme:
	var theme := Theme.new()
	var font := _font()
	theme.default_font = font
	theme.default_font_size = 18

	# Labels -----------------------------------------------------------
	theme.set_color("font_color", "Label", INK)
	theme.set_font_size("font_size", "Label", 18)
	_register_variation(theme, "TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", 46)
	theme.set_color("font_color", "TitleLabel", PAPER)
	_register_variation(theme, "H2Label", "Label")
	theme.set_font_size("font_size", "H2Label", 26)
	_register_variation(theme, "SmallLabel", "Label")
	theme.set_font_size("font_size", "SmallLabel", 14)
	theme.set_color("font_color", "SmallLabel", INK_SOFT)
	_register_variation(theme, "MoneyLabel", "Label")
	theme.set_font_size("font_size", "MoneyLabel", 20)
	theme.set_color("font_color", "MoneyLabel", GREEN)
	_register_variation(theme, "DangerLabel", "Label")
	theme.set_color("font_color", "DangerLabel", CORAL)
	_register_variation(theme, "LightLabel", "Label")
	theme.set_color("font_color", "LightLabel", PAPER)
	_register_variation(theme, "MutedLightLabel", "Label")
	theme.set_color("font_color", "MutedLightLabel", Color("#b9c4d0"))
	theme.set_font_size("font_size", "MutedLightLabel", 14)

	# Buttons ----------------------------------------------------------
	theme.set_stylebox("normal", "Button", flat(PAPER, 10, LINE, 1, 14))
	theme.set_stylebox("hover", "Button", flat(Color("#fdf6e6"), 10, GOLD, 2, 14))
	theme.set_stylebox("pressed", "Button", flat(PAPER_DARK, 10, GOLD, 2, 14))
	theme.set_stylebox("disabled", "Button", flat(Color("#e4ddcf"), 10, Color("#d6cdbb"), 1, 14))
	theme.set_stylebox("focus", "Button", flat(Color(0, 0, 0, 0), 10, GOLD, 2, 14))
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_focus_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("#9a948a"))
	theme.set_font_size("font_size", "Button", 18)

	_register_variation(theme, "PrimaryButton", "Button")
	theme.set_stylebox("normal", "PrimaryButton", flat(GOLD, 10, Color("#c49526"), 1, 16))
	theme.set_stylebox("hover", "PrimaryButton", flat(Color("#f2c65a"), 10, WHITE, 2, 16))
	theme.set_stylebox("pressed", "PrimaryButton", flat(Color("#cfa02c"), 10, WHITE, 2, 16))
	theme.set_stylebox("disabled", "PrimaryButton", flat(Color("#d8cfae"), 10, Color("#c4b995"), 1, 16))
	theme.set_color("font_color", "PrimaryButton", NAVY)
	theme.set_color("font_hover_color", "PrimaryButton", NAVY)
	theme.set_color("font_pressed_color", "PrimaryButton", NAVY)
	theme.set_color("font_disabled_color", "PrimaryButton", Color("#8d8465"))

	_register_variation(theme, "DangerButton", "Button")
	theme.set_stylebox("normal", "DangerButton", flat(CORAL, 10, Color("#b74a34"), 1, 14))
	theme.set_stylebox("hover", "DangerButton", flat(Color("#f2765e"), 10, WHITE, 2, 14))
	theme.set_stylebox("pressed", "DangerButton", flat(Color("#c94f38"), 10, WHITE, 2, 14))
	theme.set_color("font_color", "DangerButton", WHITE)
	theme.set_color("font_hover_color", "DangerButton", WHITE)
	theme.set_color("font_pressed_color", "DangerButton", WHITE)

	_register_variation(theme, "GhostButton", "Button")
	theme.set_stylebox("normal", "GhostButton", flat(Color(0, 0, 0, 0), 10, Color(1, 1, 1, 0.25), 1, 12))
	theme.set_stylebox("hover", "GhostButton", flat(Color(1, 1, 1, 0.08), 10, GOLD, 1, 12))
	theme.set_stylebox("pressed", "GhostButton", flat(Color(1, 1, 1, 0.15), 10, GOLD, 1, 12))
	theme.set_color("font_color", "GhostButton", PAPER)
	theme.set_color("font_hover_color", "GhostButton", WHITE)
	theme.set_color("font_pressed_color", "GhostButton", WHITE)

	# Panels -----------------------------------------------------------
	theme.set_stylebox("panel", "PanelContainer", flat(PAPER, 14, LINE, 1, 16))
	_register_variation(theme, "DarkPanel", "PanelContainer")
	theme.set_stylebox("panel", "DarkPanel", flat(Color("#1b2635ee"), 16, Color(1, 1, 1, 0.10), 1, 16))
	_register_variation(theme, "CardPanel", "PanelContainer")
	theme.set_stylebox("panel", "CardPanel", flat(Color("#fffaf0"), 12, LINE, 1, 14))
	_register_variation(theme, "ModalPanel", "PanelContainer")
	var modal_sb := flat(Color("#fdf8ec"), 16, GOLD, 2, 18)
	modal_sb.shadow_color = Color(0.05, 0.08, 0.12, 0.45)
	modal_sb.shadow_size = 18
	modal_sb.shadow_offset = Vector2(0, 6)
	theme.set_stylebox("panel", "ModalPanel", modal_sb)
	_register_variation(theme, "HudPanel", "PanelContainer")
	theme.set_stylebox("panel", "HudPanel", flat(Color("#16202fee"), 12, Color(1, 1, 1, 0.14), 1, 12))
	_register_variation(theme, "ToastPanel", "PanelContainer")
	theme.set_stylebox("panel", "ToastPanel", flat(Color(0.1, 0.14, 0.2, 0.9), 10, Color(1, 1, 1, 0.08), 1, 12))
	theme.set_stylebox("panel", "Panel", flat(NAVY, 0, Color.TRANSPARENT, 0, 0))

	# Inputs -----------------------------------------------------------
	theme.set_stylebox("normal", "LineEdit", flat(WHITE, 8, LINE, 1, 10))
	theme.set_stylebox("focus", "LineEdit", flat(WHITE, 8, GOLD, 2, 10))
	theme.set_color("font_color", "LineEdit", INK)
	theme.set_color("caret_color", "LineEdit", INK)

	theme.set_stylebox("normal", "OptionButton", flat(WHITE, 8, LINE, 1, 10))
	theme.set_stylebox("hover", "OptionButton", flat(Color("#fdf6e6"), 8, GOLD, 1, 10))
	theme.set_stylebox("pressed", "OptionButton", flat(PAPER_DARK, 8, GOLD, 1, 10))
	theme.set_stylebox("disabled", "OptionButton", flat(Color("#e4ddcf"), 8, Color("#d6cdbb"), 1, 10))
	theme.set_stylebox("focus", "OptionButton", flat(WHITE, 8, GOLD, 2, 10))
	theme.set_color("font_color", "OptionButton", INK)
	theme.set_color("font_hover_color", "OptionButton", INK)
	theme.set_color("font_pressed_color", "OptionButton", INK)
	theme.set_color("font_disabled_color", "OptionButton", Color("#9a948a"))

	theme.set_stylebox("panel", "PopupMenu", flat(PAPER, 8, LINE, 1, 6))
	theme.set_color("font_color", "PopupMenu", INK)

	# CheckBox AND CheckButton need every state styled explicitly: a missing
	# hover/focus font color falls back to a light default that vanishes on
	# the paper panel (the "hover makes the label disappear" bug).
	for toggle_type in ["CheckBox", "CheckButton"]:
		theme.set_stylebox("normal", toggle_type, flat(Color(0, 0, 0, 0), 6, Color.TRANSPARENT, 0, 4))
		theme.set_stylebox("hover", toggle_type, flat(Color(1, 1, 1, 0.45), 6, GOLD, 1, 4))
		theme.set_stylebox("pressed", toggle_type, flat(PAPER_DARK, 6, GOLD, 1, 4))
		theme.set_stylebox("focus", toggle_type, flat(Color(0, 0, 0, 0), 6, GOLD, 2, 4))
		theme.set_stylebox("disabled", toggle_type, flat(Color(0, 0, 0, 0), 6, Color.TRANSPARENT, 0, 4))
		theme.set_color("font_color", toggle_type, INK)
		theme.set_color("font_hover_color", toggle_type, INK)
		theme.set_color("font_pressed_color", toggle_type, INK)
		theme.set_color("font_focus_color", toggle_type, INK)
		theme.set_color("font_disabled_color", toggle_type, Color("#9a948a"))
		theme.set_font_size("font_size", toggle_type, 18)

	theme.set_stylebox("normal", "HSlider", flat(Color(0, 0, 0, 0), 4, Color.TRANSPARENT, 0, 0))
	theme.set_stylebox("slider", "HSlider", flat(PAPER_DARK, 6, LINE, 1, 0))
	theme.set_stylebox("grabber_area", "HSlider", flat(GOLD, 6, Color.TRANSPARENT, 0, 0))
	theme.set_stylebox("grabber_area_highlight", "HSlider", flat(GOLD, 6, Color.TRANSPARENT, 0, 0))

	theme.set_stylebox("separator", "HSeparator", flat(LINE, 1, Color.TRANSPARENT, 0, 0))
	theme.set_constant("separation", "HSeparator", 10)

	theme.set_color("font_color", "RichTextLabel", INK)
	theme.set_font("normal_font", "RichTextLabel", font)
	theme.set_font_size("normal_font_size", "RichTextLabel", 15)
	return theme

static func _register_variation(theme: Theme, name: String, base: String) -> void:
	if not theme.is_type_variation(name, base):
		theme.set_type_variation(name, base)
