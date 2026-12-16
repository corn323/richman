class_name UiTheme
extends RefCounted
## Richman 2.1 design system: Premium Stylized Board Game UI.
## Deep slate carries the always-on HUD; warm paper carries reading and
## transaction panels; brass marks the primary action and key numbers.
## District colors (from board data) stay reserved for property identity.

const INK := Color("#26313D")
const INK_SOFT := Color("#5D6C7A")
const PAPER := Color("#F7F0DF")
const PAPER_CARD := Color("#FCF8EE")
const PAPER_DARK := Color("#E9DFC8")
const SLATE := Color("#1B2836")
const SLATE_DARK := Color("#141E29")
const SLATE_SOFT := Color("#33465E")
const BRASS := Color("#C9962E")
const BRASS_LIGHT := Color("#E4BE6A")
const BRASS_DARK := Color("#8A6512")
const CORAL := Color("#C94F38")
const GREEN := Color("#4FA65B")
const GREEN_DARK := Color("#3E7C4F")
const WHITE := Color("#FFFFFF")
const LINE := Color("#D8C9A8")
# Back-compat aliases used by older call sites.
const NAVY := SLATE
const NAVY_SOFT := SLATE_SOFT
const GOLD := BRASS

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
	sb.content_margin_top = margin * 0.62
	sb.content_margin_bottom = margin * 0.62
	sb.anti_aliasing = true
	return sb

static func _shadowed(sb: StyleBoxFlat, strength := 0.35, size := 16) -> StyleBoxFlat:
	sb.shadow_color = Color(0.04, 0.06, 0.09, strength)
	sb.shadow_size = size
	sb.shadow_offset = Vector2(0, 5)
	return sb

static func build() -> Theme:
	var theme := Theme.new()
	var font := _font()
	theme.default_font = font
	theme.default_font_size = 17

	# Labels -----------------------------------------------------------
	theme.set_color("font_color", "Label", INK)
	theme.set_font_size("font_size", "Label", 17)
	_register_variation(theme, "TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", 46)
	theme.set_color("font_color", "TitleLabel", PAPER)
	_register_variation(theme, "H1Label", "Label")
	theme.set_font_size("font_size", "H1Label", 30)
	_register_variation(theme, "H2Label", "Label")
	theme.set_font_size("font_size", "H2Label", 24)
	_register_variation(theme, "SmallLabel", "Label")
	theme.set_font_size("font_size", "SmallLabel", 14)
	theme.set_color("font_color", "SmallLabel", INK_SOFT)
	_register_variation(theme, "CaptionLabel", "Label")
	theme.set_font_size("font_size", "CaptionLabel", 13)
	theme.set_color("font_color", "CaptionLabel", INK_SOFT)
	_register_variation(theme, "MoneyLabel", "Label")
	theme.set_font_size("font_size", "MoneyLabel", 19)
	theme.set_color("font_color", "MoneyLabel", GREEN_DARK)
	_register_variation(theme, "GoldLabel", "Label")
	theme.set_font_size("font_size", "GoldLabel", 19)
	theme.set_color("font_color", "GoldLabel", BRASS_DARK)
	_register_variation(theme, "DangerLabel", "Label")
	theme.set_font_size("font_size", "DangerLabel", 15)
	theme.set_color("font_color", "DangerLabel", CORAL)
	_register_variation(theme, "LightLabel", "Label")
	theme.set_color("font_color", "LightLabel", PAPER)
	_register_variation(theme, "MutedLightLabel", "Label")
	theme.set_color("font_color", "MutedLightLabel", Color("#A9B8C6"))
	theme.set_font_size("font_size", "MutedLightLabel", 14)
	_register_variation(theme, "GoldLightLabel", "Label")
	theme.set_color("font_color", "GoldLightLabel", BRASS_LIGHT)
	theme.set_font_size("font_size", "GoldLightLabel", 19)

	# Buttons ----------------------------------------------------------
	# Base Button: quiet paper button for use on dark surfaces via Ghost.
	theme.set_stylebox("normal", "Button", flat(PAPER_CARD, 10, LINE, 1, 14))
	theme.set_stylebox("hover", "Button", flat(Color("#FFFDF6"), 10, BRASS, 1, 14))
	theme.set_stylebox("pressed", "Button", flat(PAPER_DARK, 10, BRASS, 2, 14))
	theme.set_stylebox("disabled", "Button", flat(Color("#DDD5C2"), 10, Color("#CFC4AB"), 1, 14))
	theme.set_stylebox("focus", "Button", flat(Color(0, 0, 0, 0), 10, BRASS, 2, 14))
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_focus_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("#9A948A"))
	theme.set_font_size("font_size", "Button", 17)

	_register_variation(theme, "PrimaryButton", "Button")
	theme.set_stylebox("normal", "PrimaryButton", flat(BRASS, 11, Color("#9A7118"), 1, 16))
	theme.set_stylebox("hover", "PrimaryButton", flat(BRASS_LIGHT, 11, Color("#9A7118"), 1, 16))
	theme.set_stylebox("pressed", "PrimaryButton", flat(Color("#B8862A"), 11, Color("#7A5A10"), 2, 16))
	theme.set_stylebox("disabled", "PrimaryButton", flat(Color("#CDBB8E"), 11, Color("#B3A075"), 1, 16))
	theme.set_color("font_color", "PrimaryButton", SLATE_DARK)
	theme.set_color("font_hover_color", "PrimaryButton", SLATE_DARK)
	theme.set_color("font_pressed_color", "PrimaryButton", SLATE_DARK)
	theme.set_color("font_disabled_color", "PrimaryButton", Color("#8D8465"))

	_register_variation(theme, "SecondaryButton", "Button")
	theme.set_stylebox("normal", "SecondaryButton", flat(PAPER_CARD, 10, LINE, 1, 14))
	theme.set_stylebox("hover", "SecondaryButton", flat(Color("#FFFDF6"), 10, BRASS, 1, 14))
	theme.set_stylebox("pressed", "SecondaryButton", flat(PAPER_DARK, 10, BRASS, 2, 14))
	theme.set_stylebox("disabled", "SecondaryButton", flat(Color("#E7E0CE"), 10, Color("#D6CDBB"), 1, 14))
	theme.set_color("font_color", "SecondaryButton", INK)
	theme.set_color("font_hover_color", "SecondaryButton", INK)
	theme.set_color("font_pressed_color", "SecondaryButton", INK)
	theme.set_color("font_disabled_color", "SecondaryButton", Color("#9A948A"))

	_register_variation(theme, "DangerButton", "Button")
	theme.set_stylebox("normal", "DangerButton", flat(CORAL, 10, Color("#9E3B28"), 1, 14))
	theme.set_stylebox("hover", "DangerButton", flat(Color("#D65A44"), 10, Color("#9E3B28"), 1, 14))
	theme.set_stylebox("pressed", "DangerButton", flat(Color("#B04430"), 10, Color("#8A301F"), 2, 14))
	theme.set_color("font_color", "DangerButton", WHITE)
	theme.set_color("font_hover_color", "DangerButton", WHITE)
	theme.set_color("font_pressed_color", "DangerButton", WHITE)

	# Ghost: for dark HUD/menu surfaces (light text on translucent slate).
	_register_variation(theme, "GhostButton", "Button")
	theme.set_stylebox("normal", "GhostButton", flat(Color(1, 1, 1, 0.07), 10, Color(1, 1, 1, 0.16), 1, 12))
	theme.set_stylebox("hover", "GhostButton", flat(Color(1, 1, 1, 0.14), 10, BRASS_LIGHT, 1, 12))
	theme.set_stylebox("pressed", "GhostButton", flat(Color(1, 1, 1, 0.20), 10, BRASS_LIGHT, 2, 12))
	theme.set_color("font_color", "GhostButton", PAPER)
	theme.set_color("font_hover_color", "GhostButton", WHITE)
	theme.set_color("font_pressed_color", "GhostButton", WHITE)
	theme.set_color("font_disabled_color", "GhostButton", Color("#7E8FA3"))

	# Panels -----------------------------------------------------------
	theme.set_stylebox("panel", "PanelContainer", flat(PAPER_CARD, 14, LINE, 1, 16))
	_register_variation(theme, "DarkPanel", "PanelContainer")
	theme.set_stylebox("panel", "DarkPanel", _shadowed(flat(Color(0.09, 0.13, 0.19, 0.94), 14, Color(1, 1, 1, 0.12), 1, 16), 0.3, 12))
	_register_variation(theme, "CardPanel", "PanelContainer")
	theme.set_stylebox("panel", "CardPanel", flat(PAPER_CARD, 12, LINE, 1, 14))
	_register_variation(theme, "PaperPanel", "PanelContainer")
	theme.set_stylebox("panel", "PaperPanel", flat(PAPER_CARD, 14, LINE, 1, 16))
	_register_variation(theme, "ModalPanel", "PanelContainer")
	var modal_sb := flat(PAPER_CARD, 16, BRASS, 2, 18)
	modal_sb.border_width_top = 5
	_shadowed(modal_sb, 0.42, 22)
	theme.set_stylebox("panel", "ModalPanel", modal_sb)
	_register_variation(theme, "HudPanel", "PanelContainer")
	theme.set_stylebox("panel", "HudPanel", _shadowed(flat(Color(0.08, 0.12, 0.17, 0.92), 12, Color(1, 1, 1, 0.14), 1, 12), 0.3, 10))
	_register_variation(theme, "CurrentHudPanel", "PanelContainer")
	var cur_sb := flat(PAPER_CARD, 12, BRASS, 2, 12)
	_shadowed(cur_sb, 0.35, 14)
	theme.set_stylebox("panel", "CurrentHudPanel", cur_sb)
	_register_variation(theme, "ToastPanel", "PanelContainer")
	theme.set_stylebox("panel", "ToastPanel", flat(Color(0.08, 0.11, 0.16, 0.94), 10, Color(1, 1, 1, 0.12), 1, 12))

	# Inputs -----------------------------------------------------------
	theme.set_stylebox("normal", "LineEdit", flat(WHITE, 8, LINE, 1, 10))
	theme.set_stylebox("focus", "LineEdit", flat(WHITE, 8, BRASS, 2, 10))
	theme.set_color("font_color", "LineEdit", INK)
	theme.set_color("caret_color", "LineEdit", INK)

	theme.set_stylebox("normal", "OptionButton", flat(WHITE, 8, LINE, 1, 10))
	theme.set_stylebox("hover", "OptionButton", flat(Color("#FFFDF6"), 8, BRASS, 1, 10))
	theme.set_stylebox("pressed", "OptionButton", flat(PAPER_DARK, 8, BRASS, 1, 10))
	theme.set_stylebox("disabled", "OptionButton", flat(Color("#E4DDCF"), 8, Color("#D6CDBB"), 1, 10))
	theme.set_stylebox("focus", "OptionButton", flat(Color(0, 0, 0, 0), 8, BRASS, 2, 10))
	theme.set_color("font_color", "OptionButton", INK)
	theme.set_color("font_hover_color", "OptionButton", INK)
	theme.set_color("font_pressed_color", "OptionButton", INK)
	theme.set_color("font_disabled_color", "OptionButton", Color("#9A948A"))

	theme.set_stylebox("panel", "PopupMenu", _shadowed(flat(PAPER_CARD, 10, LINE, 1, 6), 0.35, 14))
	theme.set_color("font_color", "PopupMenu", INK)
	theme.set_color("font_hovered_color", "PopupMenu", INK)
	theme.set_stylebox("hover", "PopupMenu", flat(PAPER_DARK, 6, Color.TRANSPARENT, 0, 6))

	theme.set_stylebox("normal", "MenuButton", flat(Color(1, 1, 1, 0.07), 10, Color(1, 1, 1, 0.16), 1, 12))
	theme.set_stylebox("hover", "MenuButton", flat(Color(1, 1, 1, 0.14), 10, BRASS_LIGHT, 1, 12))
	theme.set_stylebox("pressed", "MenuButton", flat(Color(1, 1, 1, 0.20), 10, BRASS_LIGHT, 2, 12))
	theme.set_color("font_color", "MenuButton", PAPER)
	theme.set_color("font_hover_color", "MenuButton", WHITE)
	theme.set_color("font_pressed_color", "MenuButton", WHITE)
	theme.set_color("font_disabled_color", "MenuButton", Color("#7E8FA3"))

	# CheckBox AND CheckButton need every state styled explicitly: a missing
	# hover/focus font color falls back to a light default that vanishes on
	# the paper panel (the "hover makes the label disappear" bug).
	for toggle_type in ["CheckBox", "CheckButton"]:
		theme.set_stylebox("normal", toggle_type, flat(Color(0, 0, 0, 0), 6, Color.TRANSPARENT, 0, 4))
		theme.set_stylebox("hover", toggle_type, flat(Color(1, 1, 1, 0.45), 6, BRASS, 1, 4))
		theme.set_stylebox("pressed", toggle_type, flat(PAPER_DARK, 6, BRASS, 1, 4))
		theme.set_stylebox("focus", toggle_type, flat(Color(0, 0, 0, 0), 6, BRASS, 2, 4))
		theme.set_stylebox("disabled", toggle_type, flat(Color(0, 0, 0, 0), 6, Color.TRANSPARENT, 0, 4))
		theme.set_color("font_color", toggle_type, INK)
		theme.set_color("font_hover_color", toggle_type, INK)
		theme.set_color("font_pressed_color", toggle_type, INK)
		theme.set_color("font_focus_color", toggle_type, INK)
		theme.set_color("font_disabled_color", toggle_type, Color("#9A948A"))
		theme.set_font_size("font_size", toggle_type, 17)

	theme.set_stylebox("normal", "HSlider", flat(Color(0, 0, 0, 0), 4, Color.TRANSPARENT, 0, 0))
	theme.set_stylebox("slider", "HSlider", flat(Color("#B7A67F"), 5, Color.TRANSPARENT, 0, 9))
	theme.set_stylebox("grabber_area", "HSlider", flat(BRASS, 6, Color.TRANSPARENT, 0, 0))
	theme.set_stylebox("grabber_area_highlight", "HSlider", flat(BRASS_LIGHT, 6, Color.TRANSPARENT, 0, 0))

	theme.set_stylebox("separator", "HSeparator", flat(Color("#B7A67F"), 1, Color.TRANSPARENT, 0, 0))
	theme.set_constant("separation", "HSeparator", 10)

	# Slim scrollbars that stay out of the way on paper panels.
	theme.set_stylebox("grabber", "VScrollBar", flat(Color("#C4B48C"), 4, Color.TRANSPARENT, 0, 0))
	theme.set_stylebox("grabber_highlight", "VScrollBar", flat(BRASS, 4, Color.TRANSPARENT, 0, 0))
	theme.set_stylebox("scroll", "VScrollBar", flat(Color(0, 0, 0, 0), 4, Color.TRANSPARENT, 0, 0))

	theme.set_color("font_color", "RichTextLabel", INK)
	theme.set_font("normal_font", "RichTextLabel", font)
	theme.set_font_size("normal_font_size", "RichTextLabel", 15)
	return theme

static func _register_variation(theme: Theme, name: String, base: String) -> void:
	if not theme.is_type_variation(name, base):
		theme.set_type_variation(name, base)
