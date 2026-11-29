-- A grid of emoji to react with: an optional search field, a category jump
-- strip, Frequently used, Smileys, Gestures, Objects & Symbols, and optional
-- custom workspace image emoji, plus a `:shortcode:` preview footer and
-- optional Fitzpatrick skin-tone selector. A click sends `{ pick = "👍" }`
-- (or `{ pick = ":code:" }` for custom emoji). Meant for a `ui.popover`.

local search_field = use "search-field"

type CustomEmoji = {
	code: string,
	src: string,
	label: string?,
}

type Props = {
	recent: { string }?,
	event: string?,
	query: string?,
	search: any,
	id: string?,
	focus: boolean?,
	cancel: any,
	columns: number?,
	height: number?,
	to: string?,
	category: string?,
	set_category: any,
	custom: { CustomEmoji }?,
	skin_tone: string?,
	set_skin_tone: any,
	hovered: string?,
	hover: any,
}

type EmojiEntry = {
	char: string,
	code: string,
	keywords: string,
	tone: boolean?,
	src: string?,
	label: string?,
}

type CategoryDef = {
	id: string,
	title: string,
	icon: IconName,
	emoji: { { any } },
}

-- Fitzpatrick skin-tone modifiers (U+1F3FB..U+1F3FF) and swatch colours.
local SKIN_TONES: { { id: string, label: string, color: string, modifier: string } } = {
	{ id = "default", label = "Default skin tone", color = "#ffcc4d", modifier = "" },
	{ id = "light", label = "Light skin tone", color = "#fadcbb", modifier = utf8.char(0x1F3FB) },
	{ id = "medium-light", label = "Medium-light skin tone", color = "#e0bb95", modifier = utf8.char(0x1F3FC) },
	{ id = "medium", label = "Medium skin tone", color = "#bf8f68", modifier = utf8.char(0x1F3FD) },
	{ id = "medium-dark", label = "Medium-dark skin tone", color = "#9b643d", modifier = utf8.char(0x1F3FE) },
	{ id = "dark", label = "Dark skin tone", color = "#594539", modifier = utf8.char(0x1F3FF) },
}

local TONE_MODIFIER: { [string]: string } = {}
for _, tone in SKIN_TONES do
	TONE_MODIFIER[tone.id] = tone.modifier
end

-- Variation selector-16 (U+FE0F) must be stripped before appending a skin-tone
-- modifier to emoji like ✌️ (U+270C U+FE0F) and ☝️ (U+261D U+FE0F).
local VS16 = utf8.char(0xFE0F)

local function normalize_tone(tone: string?): string
	if tone == nil or tone == "" or TONE_MODIFIER[tone] == nil then
		return "default"
	end
	return tone
end

local function apply_skin_tone(char: string, tone: string, supports_tone: boolean?): string
	if not supports_tone then
		return char
	end
	local modifier = TONE_MODIFIER[tone]
	if modifier == nil or modifier == "" then
		return char
	end
	if string.sub(char, -#VS16) == VS16 then
		return string.sub(char, 1, -#VS16 - 1) .. modifier
	end
	return char .. modifier
end

-- Strips Fitzpatrick skin-tone modifiers (U+1F3FB..U+1F3FF) so tinted recent
-- emoji still resolve back to their base `:shortcode:`.
local function strip_skin_tone(text: string): string
	local parts = {}
	for _, code in utf8.codes(text) do
		if code < 0x1F3FB or code > 0x1F3FF then
			table.insert(parts, utf8.char(code))
		end
	end
	return table.concat(parts)
end

-- Each category's emoji: `{ glyph, shortcode, search keywords, supports_skin_tone? }`.
local CATEGORIES: { CategoryDef } = {
	{
		id = "smileys",
		title = "Smileys",
		icon = "smile-plus",
		emoji = {
			{ "😀", "grinning", "grinning smile happy" },
			{ "😃", "smiley", "smiley happy joy" },
			{ "😄", "smile", "smile happy laugh" },
			{ "😁", "grin", "grin beaming" },
			{ "😆", "laughing", "laughing satisfied" },
			{ "😅", "sweat_smile", "sweat smile relief" },
			{ "😂", "joy", "joy tears laugh lol" },
			{ "🙂", "slightly_smiling_face", "slight smile" },
			{ "😉", "wink", "wink" },
			{ "😊", "blush", "blush happy" },
			{ "😍", "heart_eyes", "heart eyes love" },
			{ "🥰", "smiling_face_with_hearts", "hearts love adore" },
			{ "😘", "kissing_heart", "kiss love" },
			{ "😋", "yum", "yum tasty" },
			{ "😎", "sunglasses", "cool sunglasses" },
			{ "🤓", "nerd_face", "nerd geek" },
			{ "🤔", "thinking", "thinking hmm" },
			{ "🤨", "raised_eyebrow", "raised eyebrow skeptic" },
			{ "😐", "neutral_face", "neutral meh" },
			{ "🙄", "rolling_eyes", "eye roll" },
			{ "😏", "smirk", "smirk" },
			{ "😬", "grimacing", "grimace awkward" },
			{ "😮", "open_mouth", "open mouth wow surprised" },
			{ "😲", "astonished", "astonished shocked" },
			{ "🥳", "partying_face", "party celebrate" },
			{ "🤩", "star_struck", "star struck excited" },
			{ "😢", "cry", "cry sad tear" },
			{ "😭", "sob", "sob crying sad" },
			{ "😤", "triumph", "triumph huff" },
			{ "😡", "rage", "angry mad rage" },
			{ "😱", "scream", "scream fear shock" },
			{ "🥲", "smiling_face_with_tear", "smile tear" },
			{ "😴", "sleeping", "sleep tired zzz" },
			{ "🤯", "exploding_head", "mind blown exploding" },
			{ "🫠", "melting_face", "melting" },
			{ "🤗", "hugs", "hug" },
		},
	},
	{
		id = "gestures",
		title = "Gestures",
		icon = "thumbs-up",
		emoji = {
			{ "👍", "thumbs_up", "thumbs up yes like +1 approve", true },
			{ "👎", "thumbs_down", "thumbs down no dislike -1", true },
			{ "👏", "clap", "clap applause bravo", true },
			{ "🙌", "raised_hands", "raised hands hooray celebrate", true },
			{ "🙏", "pray", "pray please thanks", true },
			{ "👋", "wave", "wave hello bye", true },
			{ "👌", "ok_hand", "ok perfect", true },
			{ "✌️", "v", "victory peace", true },
			{ "🤞", "crossed_fingers", "fingers crossed luck", true },
			{ "🤝", "handshake", "handshake deal agree", true },
			{ "💪", "muscle", "muscle strong flex", true },
			{ "👀", "eyes", "eyes look see watching" },
			{ "🫡", "saluting_face", "salute" },
			{ "🤷", "shrug", "shrug dunno", true },
			{ "🤦", "facepalm", "facepalm", true },
			{ "☝️", "point_up", "point up", true },
			{ "👉", "point_right", "point right", true },
			{ "✋", "raised_hand", "hand stop high five", true },
		},
	},
	{
		id = "objects",
		title = "Objects & Symbols",
		icon = "sparkles",
		emoji = {
			{ "❤️", "heart", "heart love red" },
			{ "🧡", "orange_heart", "orange heart" },
			{ "💜", "purple_heart", "purple heart" },
			{ "💔", "broken_heart", "broken heart" },
			{ "🔥", "fire", "fire hot lit" },
			{ "✨", "sparkles", "sparkles shiny new" },
			{ "⭐", "star", "star" },
			{ "🎉", "tada", "tada party celebrate hooray" },
			{ "🎯", "dart", "target bullseye goal" },
			{ "🚀", "rocket", "rocket ship launch fast" },
			{ "💡", "bulb", "bulb idea" },
			{ "📌", "pushpin", "pin pushpin" },
			{ "📎", "paperclip", "paperclip attach" },
			{ "📅", "date", "calendar date" },
			{ "⏰", "alarm_clock", "alarm clock time" },
			{ "🐛", "bug", "bug" },
			{ "🔒", "lock", "lock secure" },
			{ "🏆", "trophy", "trophy win award" },
			{ "☕", "coffee", "coffee break" },
			{ "💯", "100", "hundred perfect score" },
			{ "✅", "white_check_mark", "check done yes" },
			{ "❌", "x", "cross no wrong" },
			{ "⚠️", "warning", "warning caution" },
			{ "❓", "question", "question" },
			{ "❗", "exclamation", "exclamation important" },
			{ "➕", "heavy_plus_sign", "plus add" },
			{ "👆", "point_up_2", "up this", true },
			{ "🚧", "construction", "construction wip" },
		},
	},
}

-- Lookup tables so any emoji glyph or shortcode resolves quickly for preview.
local BY_CHAR: { [string]: EmojiEntry } = {}
local BY_CODE: { [string]: EmojiEntry } = {}
for _, category in CATEGORIES do
	for _, raw in category.emoji do
		local entry: EmojiEntry = {
			char = raw[1],
			code = raw[2],
			keywords = raw[3],
			tone = raw[4],
		}
		BY_CHAR[entry.char] = entry
		BY_CHAR[strip_skin_tone(entry.char)] = entry
		if string.sub(entry.char, -#VS16) == VS16 then
			BY_CHAR[string.sub(entry.char, 1, -#VS16 - 1)] = entry
		end
		BY_CODE[entry.code] = entry
	end
end

local function clean_code(code: string): string
	local stripped = string.gsub(code, "^:", "")
	stripped = string.gsub(stripped, ":$", "")
	return stripped
end

local function make_message(template: any, default_key: string, value: any): any
	if template == nil then
		return nil
	end
	if type(template) == "string" then
		return { [template] = value }
	end
	if type(template) == "table" then
		local copy = table.clone(template)
		copy[default_key] = value
		return copy
	end
	return { [default_key] = value }
end

local function make_hover_message(template: any, entry: EmojiEntry): any
	if template == nil then
		return nil
	end
	local pick = if entry.src then `:{entry.code}:` else entry.char
	local base: { [string]: any } = if type(template) == "table"
		then table.clone(template)
		elseif type(template) == "string" then { msg = template }
		else {}
	base.emoji = pick
	base.code = entry.code
	if entry.label then
		base.label = entry.label
	end
	return base
end

-- Emoji in rows of `columns`, each sending `{ [event] = value }`.
local function grid(list: { EmojiEntry }, columns: number, event: string, to: string?, hover_msg: any)
	local rows: { Element } = {}
	local row: { Element } = {}
	for _, entry in list do
		local pick = if entry.src then `:{entry.code}:` else entry.char
		local tip = if entry.code ~= "" then `:{entry.code}:` else nil
		local glyph: Element = if entry.src
			then ui.image {
				src = entry.src,
				width = 20,
				height = 20,
				fit = "contain",
				class = "emoji-picker-custom",
			}
			else ui.text { entry.char, class = "emoji-picker-emoji" }
		local cell = ui.row {
			class = "emoji-picker-cell",
			width = 32,
			height = 32,
			shrink = false,
			align = "center",
			justify = "center",
			tooltip = tip,
			msg = { [event] = pick },
			to = to,
			glyph,
		}
		if hover_msg ~= nil then
			cell = ui.row {
				width = 32,
				height = 32,
				shrink = false,
				pointer = make_hover_message(hover_msg, entry),
				hover = true,
				to = to,
				cell,
			}
		end
		table.insert(row, cell)
		if #row == columns then
			table.insert(rows, ui.row { gap = "none", shrink = false, table.unpack(row) })
			row = {}
		end
	end
	if #row > 0 then
		table.insert(rows, ui.row { gap = "none", shrink = false, table.unpack(row) })
	end
	return ui.column { gap = "none", shrink = false, table.unpack(rows) }
end

local function heading(title: string)
	return ui.row { shrink = false, ui.text { title, class = "emoji-picker-heading" } }
end

local function resolve_preview(
	hovered: string?,
	tone: string,
	custom_by_code: { [string]: EmojiEntry }
): EmojiEntry?
	if hovered == nil or hovered == "" then
		return nil
	end
	local code = clean_code(hovered)
	local custom = custom_by_code[code]
	if custom then
		return custom
	end
	local by_code = BY_CODE[code]
	if by_code then
		return {
			char = apply_skin_tone(by_code.char, tone, by_code.tone),
			code = by_code.code,
			keywords = by_code.keywords,
			tone = by_code.tone,
		}
	end
	local stripped = strip_skin_tone(hovered)
	local by_char = BY_CHAR[hovered] or BY_CHAR[stripped]
	if by_char then
		return {
			char = hovered,
			code = by_char.code,
			keywords = by_char.keywords,
			tone = by_char.tone,
		}
	end
	return { char = hovered, code = code, keywords = "" }
end

return component {
	title = "Emoji Picker",
	category = "Overlays",
	icon = "heart",
	description = "A grid of common emoji with category tabs, search, Frequently used, optional custom workspace image emoji, a `:shortcode:` preview footer and an optional skin-tone selector.",
	when = "Reacting to a comment or a message, or putting an emoji in a name: open it in a `ui.popover` from an add-reaction button (give the popover `class = \"emoji-picker-popover\"`). For a list of actions use `menu`; for colours use `swatches`.",
	props = {
		["recent"] = "emoji used most, shown first under Frequently used",
		["event"] = "the key a click sends the emoji under (default \"pick\": `{ pick = \"👍\" }`, or `:{code}:` for custom emoji)",
		["search"] = "message each edit of the search field sends, with `value`; no field without it",
		["query"] = "the search text (the mod keeps it from `search`); shows only emoji whose names or shortcodes match",
		["id"] = "keeps the search field's text across renders",
		["focus"] = "focus the search field when it appears",
		["cancel"] = "message Escape sends from the search field (close the popover)",
		["columns"] = "emoji per row (default 8)",
		["height"] = "the most pixels it takes before it scrolls (default 260)",
		["to"] = "mod to send the messages to, if not the drawing one",
		["category"] = "active category id (`frequent`, `smileys`, `gestures`, `objects`, `custom`); highlights its tab and scrolls to it",
		["set_category"] = "message sent when a category tab is clicked (string key, table with `category` added, or `true`); shows the category jump strip when set",
		["custom"] = "list of `{ code, src, label? }` image-based workspace/server emoji rendered with `ui.image`",
		["skin_tone"] = "Fitzpatrick skin tone (`default`, `light`, `medium-light`, `medium`, `medium-dark`, `dark`) applied to compatible hand/gesture emoji",
		["set_skin_tone"] = "message sent when a skin-tone swatch is clicked; shows the skin-tone selector in the footer",
		["hovered"] = "currently hovered or focused emoji or `:shortcode:` shown in the preview footer",
		["hover"] = "message sent via pointer hover with `emoji`, `code`, `label` and `phase` (`hover` or `leave`)",
	},
	styles = {
		[".emoji-picker"] = { gap = 6, padding = 8 },
		[".emoji-picker-popover"] = { padding = 0, radius = 12 },
		[".emoji-picker-tabs"] = { gap = 2, padding = { 0, 0, 4, 0 }, border = "bottom", border_color = "border" },
		[".emoji-picker-tab"] = { radius = 6, color = "muted-foreground" },
		[".emoji-picker-tab:hover"] = { background = "list-hover", color = "foreground" },
		[".emoji-picker-tab:selected"] = { background = "accent/12", color = "accent" },
		[".emoji-picker-heading"] = { size = "small", weight = "medium", color = "muted-foreground", padding = { 4, 4, 2, 4 } },
		[".emoji-picker-cell"] = { radius = 6 },
		[".emoji-picker-cell:hover"] = { background = "list-hover" },
		[".emoji-picker-emoji"] = { size = "large" },
		[".emoji-picker-custom"] = { radius = 4 },
		[".emoji-picker-empty"] = { size = "small", color = "muted-foreground", padding = { 16, 4 } },
		[".emoji-picker-footer"] = { gap = 8, padding = { 6, 2, 0, 2 }, border = "top", border_color = "border" },
		[".emoji-picker-preview-emoji"] = { size = "normal" },
		[".emoji-picker-preview-code"] = { size = "small", weight = "medium", font = "mono" },
		[".emoji-picker-preview-hint"] = { size = "small", color = "muted-foreground" },
		[".emoji-picker-tones"] = { gap = 3 },
		[".emoji-picker-tone"] = { radius = 999, border = "all", border_color = "foreground/15" },
		[".emoji-picker-tone:hover"] = { border_color = "foreground/50" },
		[".emoji-picker-tone:selected"] = { border_color = "accent" },
	},
	example = { recent = { "👍", "🎉", "❤️", "🚀", "👀" }, search = "search", set_category = "category", skin_tone = "default", set_skin_tone = "tone", hovered = "👍" },
	usage = [[local emoji_picker = use "emoji-picker"

ui.popover {
	class = "emoji-picker-popover",
	open = state.picking,
	dismiss = "close",
	content = emoji_picker {
		recent = state.recent,
		query = state.query,
		search = "query",
		cancel = "close",
		focus = true,
		category = state.category,
		set_category = "category",
		skin_tone = state.skin_tone,
		set_skin_tone = "skin_tone",
		hovered = state.hovered,
		hover = { hover_emoji = true },
	},
	ui.button { "React", small = true, msg = "open" },
}

-- in update: msg.pick is the emoji (or ":code:" for custom emoji)]],

	build = function(props: Props)
		local columns = props.columns or 8
		local event = props.event or "pick"
		local query = string.lower(props.query or "")
		local tone = normalize_tone(props.skin_tone)

		local custom_entries: { EmojiEntry } = {}
		local custom_by_code: { [string]: EmojiEntry } = {}
		if props.custom then
			for _, item in props.custom do
				local code = clean_code(item.code)
				local entry: EmojiEntry = {
					char = `:{code}:`,
					code = code,
					keywords = string.lower(code .. " " .. (item.label or "")),
					src = item.src,
					label = item.label,
				}
				table.insert(custom_entries, entry)
				custom_by_code[code] = entry
			end
		end

		local tabs: { { id: string, title: string, icon: IconName } } = {}
		local sections: { Element } = {}
		local section_index: { [string]: number } = {}
		local first_match: EmojiEntry? = nil

		if query == "" then
			if props.recent and #props.recent > 0 then
				local recent: { EmojiEntry } = {}
				for index, item in props.recent do
					if index > columns then
						break
					end
					local resolved = resolve_preview(item, tone, custom_by_code)
					if resolved then
						table.insert(recent, resolved)
					end
				end
				if #recent > 0 then
					table.insert(tabs, { id = "frequent", title = "Frequently used", icon = "clock" :: IconName })
					table.insert(sections, ui.column {
						gap = "none",
						shrink = false,
						heading("Frequently used"),
						grid(recent, columns, event, props.to, props.hover),
					})
					section_index["frequent"] = #sections
				end
			end

			for _, category in CATEGORIES do
				local list: { EmojiEntry } = {}
				for _, raw in category.emoji do
					table.insert(list, {
						char = apply_skin_tone(raw[1], tone, raw[4]),
						code = raw[2],
						keywords = raw[3],
						tone = raw[4],
					})
				end
				table.insert(tabs, { id = category.id, title = category.title, icon = category.icon })
				table.insert(sections, ui.column {
					gap = "none",
					shrink = false,
					heading(category.title),
					grid(list, columns, event, props.to, props.hover),
				})
				section_index[category.id] = #sections
			end

			if #custom_entries > 0 then
				table.insert(tabs, { id = "custom", title = "Custom", icon = "image" :: IconName })
				table.insert(sections, ui.column {
					gap = "none",
					shrink = false,
					heading("Custom"),
					grid(custom_entries, columns, event, props.to, props.hover),
				})
				section_index["custom"] = #sections
			end
		else
			local found: { EmojiEntry } = {}
			for _, entry in custom_entries do
				if string.find(entry.keywords, query, 1, true) then
					table.insert(found, entry)
				end
			end
			for _, category in CATEGORIES do
				for _, raw in category.emoji do
					local hay = raw[2] .. " " .. raw[3]
					if string.find(hay, query, 1, true) then
						table.insert(found, {
							char = apply_skin_tone(raw[1], tone, raw[4]),
							code = raw[2],
							keywords = raw[3],
							tone = raw[4],
						})
					end
				end
			end
			if #found > 0 then
				first_match = found[1]
				table.insert(sections, grid(found, columns, event, props.to, props.hover))
			else
				table.insert(sections, ui.text { "No emoji match", class = "emoji-picker-empty" })
			end
		end

		local active_category = props.category or (if #tabs > 0 then tabs[1].id else nil)
		local scroll_to = if query == "" and props.category then section_index[props.category] else nil

		local tab_buttons: { Element } = {}
		for _, tab in tabs do
			local tab_msg = make_message(props.set_category, "category", tab.id)
			table.insert(tab_buttons, ui.row {
				class = "emoji-picker-tab",
				width = 28,
				height = 24,
				shrink = false,
				align = "center",
				justify = "center",
				selected = active_category == tab.id,
				tooltip = tab.title,
				msg = tab_msg,
				to = if tab_msg ~= nil then props.to else nil,
				ui.icon { name = tab.icon, size = "small" },
			})
		end

		local preview = resolve_preview(props.hovered, tone, custom_by_code) or first_match
		local preview_left: Element = if preview
			then ui.row {
				grow = true,
				gap = "small",
				align = "center",
				if preview.src
					then ui.image {
						src = preview.src,
						width = 18,
						height = 18,
						fit = "contain",
						class = "emoji-picker-custom",
					}
					else ui.text { preview.char, class = "emoji-picker-preview-emoji" },
				ui.text {
					if preview.code ~= "" then `:{preview.code}:` else preview.char,
					class = "emoji-picker-preview-code",
					truncate = true,
				},
			}
			else ui.text { "Hover an emoji", class = "emoji-picker-preview-hint", truncate = true }

		local show_tones = props.set_skin_tone ~= nil or props.skin_tone ~= nil
		local tone_swatches: { Element } = {}
		if show_tones then
			for _, swatch in SKIN_TONES do
				local tone_msg = make_message(props.set_skin_tone, "skin_tone", swatch.id)
				table.insert(tone_swatches, ui.row {
					class = "emoji-picker-tone",
					width = 14,
					height = 14,
					shrink = false,
					selected = tone == swatch.id,
					tooltip = swatch.label,
					style = { background = swatch.color },
					msg = tone_msg,
					to = if tone_msg ~= nil then props.to else nil,
				})
			end
		end

		return ui.column {
			class = "emoji-picker",
			width = columns * 32 + 16,
			props.search ~= nil and search_field {
				id = props.id or "emoji-picker-search",
				value = props.query,
				placeholder = "Search emoji",
				change = props.search,
				cancel = props.cancel,
				focus = props.focus,
				to = props.to,
				icon = true,
			},
			props.set_category ~= nil and query == "" and #tab_buttons > 0 and ui.row {
				class = "emoji-picker-tabs",
				align = "center",
				shrink = false,
				table.unpack(tab_buttons),
			},
			ui.column {
				style = { gap = 2 },
				scroll = true,
				scroll_to = scroll_to,
				max_height = props.height or 260,
				table.unpack(sections),
			},
			ui.row {
				class = "emoji-picker-footer",
				align = "center",
				justify = "between",
				shrink = false,
				preview_left,
				show_tones and ui.row {
					class = "emoji-picker-tones",
					align = "center",
					hug = true,
					shrink = false,
					table.unpack(tone_swatches),
				},
			},
		}
	end,
}
