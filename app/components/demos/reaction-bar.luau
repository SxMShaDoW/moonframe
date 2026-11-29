-- Click a reaction pill to add or remove yours; click the smiley button to
-- open the emoji picker popover and add another reaction.
local emoji_picker = use "emoji-picker"
local reaction_bar = use "reaction-bar"

type Reaction = {
	emoji: string,
	others: number,
	mine: boolean,
	tooltip: string?,
}

type State = {
	reactions: { Reaction },
	picking: boolean,
	query: string,
	recent: { string },
	small: boolean,
}

local function shown(list: { Reaction }): { any }
	local out = {}
	for _, item in list do
		local count = item.others + (if item.mine then 1 else 0)
		if count > 0 then
			table.insert(out, {
				emoji = item.emoji,
				count = count,
				mine = item.mine,
				tooltip = item.tooltip,
			})
		end
	end
	return out
end

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				reactions = {
					{ emoji = "👍", others = 3, mine = true, tooltip = "You, Sam, Priya, and Alex" },
					{ emoji = "🚀", others = 2, mine = false, tooltip = "Sam and Priya" },
					{ emoji = "🎉", others = 1, mine = true, tooltip = "You and Mia" },
					{ emoji = "👀", others = 1, mine = false, tooltip = "Alex" },
				},
				picking = false,
				query = "",
				recent = { "👍", "🚀", "🎉", "❤️", "👀", "🔥" },
				small = false,
			}
	end,

	update = function(state, msg)
		if msg == "toggle-picker" then
			state.picking = not state.picking
			state.query = ""
		elseif msg == "toggle-size" then
			state.small = not state.small
		elseif type(msg) == "table" and msg.search then
			state.query = msg.value or ""
		elseif type(msg) == "table" and (msg.react or msg.pick) then
			local emoji = msg.react or msg.pick
			local found: Reaction? = nil
			for _, item in state.reactions do
				if item.emoji == emoji then
					found = item
					break
				end
			end
			if found == nil then
				table.insert(state.reactions, { emoji = emoji, others = 0, mine = true, tooltip = "You" })
			elseif msg.pick then
				found.mine = true
			else
				found.mine = not found.mine
			end
			local at = table.find(state.recent, emoji)
			if at then
				table.remove(state.recent, at)
			end
			table.insert(state.recent, 1, emoji)
			state.picking = false
			state.query = ""
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			reaction_bar {
				reactions = shown(state.reactions),
				size = if state.small then "small" else "normal",
				add_reaction = "toggle-picker",
				picker_open = state.picking,
				picker = emoji_picker {
					recent = state.recent,
					query = state.query,
					search = { search = true },
					cancel = "toggle-picker",
					focus = true,
				},
			},
			ui.row {
				align = "center",
				gap = "small",
				ui.button {
					if state.small then "Normal size" else "Small size",
					variant = "outline",
					small = true,
					msg = "toggle-size",
				},
				ui.text { "Click any pill to toggle your reaction, or + to pick another.", tone = "muted", size = "small" },
			},
		}
	end,
}
