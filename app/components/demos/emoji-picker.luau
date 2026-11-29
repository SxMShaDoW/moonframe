-- React to a message: the button opens the picker in a popover; jump between
-- categories, switch Fitzpatrick skin tones, hover to preview `:shortcode:`,
-- search built-in and custom workspace emoji, and pick one to add it to the
-- reactions. Escape or a click outside closes it.
local emoji_picker = use "emoji-picker"

local CUSTOM = {
	{ code = "whiteboard", src = "demos/scan.jpg", label = "Whiteboard scan" },
	{ code = "ship_it", src = "demos/scan.jpg", label = "Ship it" },
}

type State = {
	open: boolean,
	query: string,
	category: string,
	skin_tone: string,
	hovered: string?,
	picked: { string },
	recent: { string },
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				open = true,
				query = "",
				category = "frequent",
				skin_tone = "default",
				hovered = "👍",
				picked = {},
				recent = { "👍", "🎉", "❤️", "🚀", "👀" },
			}
	end,

	update = function(state, msg)
		if msg == "open" then
			state.open = not state.open
			state.query = ""
		elseif msg == "close" then
			state.open = false
		elseif type(msg) == "table" and msg.value ~= nil then
			state.query = msg.value
		elseif type(msg) == "table" and msg.category then
			state.category = msg.category
		elseif type(msg) == "table" and msg.skin_tone then
			state.skin_tone = msg.skin_tone
		elseif type(msg) == "table" and msg.hover_emoji then
			if msg.phase == "hover" then
				state.hovered = msg.emoji
			elseif msg.phase == "leave" and state.hovered == msg.emoji then
				state.hovered = nil
			end
		elseif type(msg) == "table" and msg.pick then
			table.insert(state.picked, msg.pick)
			local at = table.find(state.recent, msg.pick)
			if at then
				table.remove(state.recent, at)
			end
			table.insert(state.recent, 1, msg.pick)
			state.open = false
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			ui.row {
				gap = "normal",
				align = "center",
				ui.popover {
					class = "emoji-picker-popover",
					open = state.open,
					dismiss = "close",
					side = "bottom",
					align = "start",
					gap = 6,
					content = emoji_picker {
						recent = state.recent,
						query = state.query,
						search = { search = true },
						cancel = "close",
						focus = true,
						category = state.category,
						set_category = "category",
						custom = CUSTOM,
						skin_tone = state.skin_tone,
						set_skin_tone = "skin_tone",
						hovered = state.hovered,
						hover = { hover_emoji = true },
					},
					ui.button { "Add reaction", icon = "plus", small = true, variant = "outline", msg = "open" },
				},
				ui.text { if #state.picked > 0 then table.concat(state.picked, " ") else "No reactions yet", tone = "muted" },
			},
		}
	end,
}
