-- A wrapping row of emoji reaction pills (`👍 3`, `🎉 1`) with an optional
-- add-reaction trigger and an `emoji-picker` popover. Clicking a pill toggles
-- the reader's reaction; `mine = true` tints the pill in the accent colour.

local emoji_picker = use "emoji-picker"

type Reaction = {
	emoji: string,
	count: number?,
	mine: boolean?,
	tooltip: string?,
	msg: any,
}

type Props = {
	reactions: { Reaction }?,
	react: string?,
	add_reaction: any,
	picker: any,
	picker_open: boolean?,
	dismiss: any,
	recent: { string }?,
	size: string?,
	to: string?,
}

local EXAMPLE_REACTIONS: { Reaction } = {
	{ emoji = "👍", count = 4, mine = true, tooltip = "You, Sam, Priya, and Alex" },
	{ emoji = "🚀", count = 2, mine = false, tooltip = "Sam and Priya" },
	{ emoji = "👀", count = 1, mine = false, tooltip = "Alex" },
}

return component {
	title = "Reaction Bar",
	category = "Messaging",
	icon = "smile-plus",
	description = "A wrapping row of emoji reaction pills with counts, reader-selected highlight, and an optional add-reaction button with an emoji picker popover.",
	when = "Reactions under a chat message, thread reply, or post. Composed automatically by `message-row` when `reactions` is given, or used standalone under any card or media item. For picking an emoji alone use `emoji-picker`.",
	props = {
		["reactions"] = "list of `{ emoji, count?, mine?, tooltip?, msg? }`; `mine` tints the pill as the reader's own",
		["react"] = "message key a reaction pill sends its emoji under (default \"react\": `{ react = \"👍\" }`)",
		["add_reaction"] = "message the add-reaction trigger sends; no trigger without it",
		["picker"] = "an `emoji-picker` element (or `true` for a default picker) shown in a popover on the add-reaction button",
		["picker_open"] = "show the picker popover",
		["dismiss"] = "message sent when the picker popover dismisses (default `add_reaction`)",
		["recent"] = "frequently used emoji passed to the default picker when `picker = true`",
		["size"] = "\"normal\" (default, 24px) or \"small\" (22px)",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".reaction-bar"] = { gap = 6 },
		[".reaction-bar-pill"] = {
			height = 24,
			radius = 999,
			padding = { 0, 8 },
			gap = 5,
			border = "all",
			border_color = "border",
			background = "muted/40",
			color = "foreground",
		},
		[".reaction-bar-pill:hover"] = { border_color = "muted-foreground/45", background = "list-hover" },
		[".reaction-bar-pill-small"] = { height = 22, padding = { 0, 7 }, gap = 4 },
		[".reaction-bar-pill-mine"] = { background = "accent/12", border_color = "accent/50", color = "accent" },
		[".reaction-bar-pill-mine:hover"] = { background = "accent/18", border_color = "accent" },
		[".reaction-bar-emoji"] = { size = "small" },
		[".reaction-bar-count"] = { size = "small", weight = "medium" },
		[".reaction-bar-add"] = {
			height = 24,
			radius = 999,
			padding = { 0, 7 },
			border = "all",
			border_color = "border",
			background = "background",
			color = "muted-foreground",
		},
		[".reaction-bar-add-small"] = { height = 22, padding = { 0, 6 } },
		[".reaction-bar-add:hover"] = { color = "foreground", border_color = "muted-foreground/45", background = "list-hover" },
		[".reaction-bar-add:selected"] = { color = "accent", border_color = "accent/50", background = "accent/12" },
	},
	example = {
		reactions = EXAMPLE_REACTIONS,
		add_reaction = "toggle-picker",
	},
	usage = [[local reaction_bar = use "reaction-bar"
local emoji_picker = use "emoji-picker"

reaction_bar {
	reactions = state.reactions,
	add_reaction = "toggle-picker",
	picker_open = state.picking,
	picker = emoji_picker { recent = state.recent, query = state.query, search = "search", cancel = "toggle-picker", focus = true },
}]],

	build = function(props: Props)
		local small = props.size == "small"
		local key = props.react or "react"
		local pills: { Element } = {}
		local list: { Reaction } = props.reactions or {}

		for _, reaction in list do
			local count = reaction.count or 1
			if count <= 0 then
				continue
			end
			local class = { "reaction-bar-pill" }
			if small then
				table.insert(class, "reaction-bar-pill-small")
			end
			if reaction.mine then
				table.insert(class, "reaction-bar-pill-mine")
			end
			local msg = if reaction.msg ~= nil then reaction.msg else { [key] = reaction.emoji }
			table.insert(pills, ui.row {
				class = class,
				align = "center",
				hug = true,
				shrink = false,
				msg = msg,
				to = props.to,
				tooltip = reaction.tooltip,
				ui.text { reaction.emoji, class = "reaction-bar-emoji" },
				ui.text { tostring(count), class = "reaction-bar-count" },
			})
		end

		if props.add_reaction ~= nil then
			local add_class = if small then { "reaction-bar-add", "reaction-bar-add-small" } else "reaction-bar-add"
			local trigger = ui.row {
				class = add_class,
				align = "center",
				justify = "center",
				hug = true,
				shrink = false,
				selected = props.picker_open == true,
				msg = props.add_reaction,
				to = props.to,
				tooltip = "Add reaction",
				ui.icon { name = "smile-plus", size = "small" },
			}
			local picker_content: any = nil
			if props.picker == true then
				picker_content = emoji_picker {
					recent = props.recent,
					event = key,
					to = props.to,
				}
			elseif props.picker then
				picker_content = props.picker
			end
			if picker_content then
				trigger = ui.popover {
					class = "emoji-picker-popover",
					open = props.picker_open == true,
					dismiss = if props.dismiss ~= nil then props.dismiss else props.add_reaction,
					to = props.to,
					side = "bottom",
					align = "start",
					gap = 4,
					content = picker_content,
					trigger,
				}
			end
			table.insert(pills, trigger)
		end

		return ui.row {
			class = "reaction-bar",
			align = "center",
			wrap = true,
			table.unpack(pills),
		}
	end,
}
