-- Member rows with overlaid presence dots, Discord-style role colours, bot
-- badges, custom status subtext, trailing quick actions and right-click context.
local icon_button = use "icon-button"
local member_row = use "member-row"
local segmented = use "segmented"

type State = {
	selected: string,
	size: string,
	last_event: string,
}

local MEMBERS: { any } = {
	{
		id = "maya",
		name = "Maya Lin",
		status = "online",
		color = "#8b7cf6",
		badge = "Admin",
		badge_tone = "accent",
		emoji = "🎨",
		status_text = "Polishing presence tokens",
	},
	{
		id = "sam",
		name = "Sam Okafor",
		status = "in-call",
		color = "#22a99a",
		activity = "In #design-review huddle",
	},
	{
		id = "priya",
		name = "Priya Patel",
		status = "dnd",
		emoji = "🎯",
		status_text = "Heads down until 3 PM",
	},
	{
		id = "bot",
		name = "Release Bot",
		status = "online",
		badge = "BOT",
		badge_tone = "muted",
		activity = "Watching main branch",
	},
	{
		id = "daniel",
		name = "Daniel Reyes",
		handle = "@dreyes",
		status = "offline",
	},
}

return mod<<State>> {
	init = function(previous)
		return previous or { selected = "maya", size = "normal", last_event = "Click or right-click a member" }
	end,

	update = function(state, msg)
		if type(msg) ~= "table" then
			return
		end
		if msg.select then
			state.selected = msg.select
			state.last_event = `Selected {msg.select}`
		elseif msg.size then
			state.size = msg.size
		elseif msg.context then
			state.last_event = `Context menu for {msg.context}`
		elseif msg.dm then
			state.last_event = `Opening DM with {msg.dm}`
		end
	end,

	view = function(state)
		local rows: { Element } = {}
		for index, member in MEMBERS do
			rows[index] = member_row {
				name = member.name,
				handle = member.handle,
				status = member.status,
				color = member.color,
				badge = member.badge,
				badge_tone = member.badge_tone,
				emoji = member.emoji,
				status_text = member.status_text,
				activity = member.activity,
				size = state.size,
				selected = state.selected == member.id,
				msg = { select = member.id },
				context = { context = member.id },
				actions = if state.selected == member.id
					then {
						icon_button {
							icon = "message-square",
							size = "small",
							tooltip = `Message {member.name}`,
							msg = { dm = member.id },
						},
					}
					else nil,
			}
		end

		return ui.column {
			gap = "normal",
			width = 300,
			ui.row {
				align = "center",
				justify = "between",
				segmented {
					selected = state.size,
					small = true,
					event = "size",
					options = {
						{ id = "normal", label = "Normal" },
						{ id = "compact", label = "Compact" },
					},
				},
			},
			ui.column { gap = "none", table.unpack(rows) },
			ui.text { state.last_event, size = "small", tone = "muted" },
		}
	end,
}
