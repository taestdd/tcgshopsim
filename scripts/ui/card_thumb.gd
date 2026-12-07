class_name CardThumb
extends RefCounted
## 표와 목록에서 쓰는 카드 아트 도우미.

const EMOJI_DIR := "res://art/emoji/"


static func emoji_path(emoji: String) -> String:
	var codes := PackedStringArray()
	for i in emoji.length():
		var cp := emoji.unicode_at(i)
		if cp != 0xFE0F:
			codes.append("%x" % cp)
	return EMOJI_DIR + "-".join(codes) + ".png"


static func emoji_texture(emoji: String) -> Texture2D:
	var p := emoji_path(emoji)
	return load(p) if ResourceLoader.exists(p) else null


## RichTextLabel 안에 넣는 이모지 이미지 태그 (없으면 글자 그대로)
static func bb(emoji: String, px := 26) -> String:
	var p := emoji_path(emoji)
	return "[img=%d]%s[/img]" % [px, p] if ResourceLoader.exists(p) else emoji


## 이모지 그림 + 글자 한 줄
static func row(emoji: String, text: String, px := 34, size := 19, weight := 600) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var t := TextureRect.new()
	t.texture = emoji_texture(emoji)
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(t)
	var l := UiStyle.label(text, size, weight)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h
