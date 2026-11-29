-- Chat presence indicators: click any status to cycle it, switch dot size,
-- toggle pill chips, or preview avatar corner overlays with background rings.
local avatar = use "avatar"
local presence_dot = use "presence-dot"
local segmented = use "segmented"
local switch = use "switch"

local ORDER = { "online", "away", "dnd", "in-call", "presenting", "offline" }
local NEXT: { [string]: string } = {}
for index, status in ORDER do
	NEXT[status] = ORDER[index % #ORDER + 1]
end

type State = {
	size: string,
	chip: boolean,
	people: { { name: string, status: string, emoji: string?, text: string? } },
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				size = "normal",
				chip = false,
				people = {
					{ name = "Maya Lin", status = "online", emoji = "🎨", text = "Design review" },
					{ name = "Sam Okafor", status = "in-call", text = "Standup huddle" },
					{ name = "Priya Patel", status = "away", emoji = "☕", text = "Stepped away" },
					{ name = "Elena Rossi", status = "dnd", text = "Focus block" },
					{ name = "Noah Kim", status = "presenting", text = "Sharing screen" },
					{ name = "Daniel Reyes", status = "offline" },
				},
			}
	end,

	update = function(state, msg)
		if msg == "toggle-chip" then
			state.chip = not state.chip
		elseif type(msg) == "table" and msg.select then
			state.size = msg.select
		elseif type(msg) == "table" and msg.cycle then
			local person = state.people[msg.cycle]
			if person then
				person.status = NEXT[person.status] or "online"
			end
		end
	end,

	view = function(state)
		local rows: { Element } = {}
		local avatars: { Element } = {}
		for index, person in state.people do
			rows[index] = ui.row {
				gap = "normal",
				align = "center",
				msg = { cycle = index },
				tooltip = "Click to cycle presence",
				presence_dot {
					status = person.status,
					size = state.size,
					chip = state.chip,
					emoji = if state.chip then person.emoji else nil,
					text = if state.chip then person.text else nil,
					label = if not state.chip then person.name else nil,
				},
				state.chip and ui.text { person.name, size = "small", tone = "muted" },
			}
			avatars[index] = ui.row {
				hug = true,
				shrink = false,
				msg = { cycle = index },
				tooltip = `{person.name} ({person.status})`,
				avatar { name = person.name, size = "large", shape = "circle", letters = 2 },
				ui.row {
					hug = true,
					shrink = false,
					float = { right = -2, bottom = -2 },
					presence_dot { status = person.status, size = state.size, ring = true },
				},
			}
		end

		return ui.column {
			gap = "large",
			ui.row {
				gap = "normal",
				align = "center",
				segmented {
					selected = state.size,
					small = true,
					options = {
						{ id = "small", label = "Small" },
						{ id = "normal", label = "Normal" },
						{ id = "large", label = "Large" },
					},
				},
				switch { on = state.chip, label = "Chip", small = true, msg = "toggle-chip" },
			},
			ui.row { gap = "normal", align = "center", table.unpack(avatars) },
			ui.column { gap = "small", table.unpack(rows) },
		}
	end,
}
