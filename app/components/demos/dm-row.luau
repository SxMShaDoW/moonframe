-- Direct messages and group DMs: toggle between compact sidebar mode and
-- preview+time mode, click to clear unreads, and close or restore rows.

local dm_row = use "dm-row"
local segmented = use "segmented"

type Dm = {
	id: string,
	name: string,
	presence: string?,
	status_emoji: string?,
	status_text: string?,
	members: { { name: string } }?,
	preview: string,
	time: string,
	unread: boolean?,
	mentions: number?,
	muted: boolean?,
	closed: boolean?,
}

type State = {
	selected: string,
	mode: string,
	dms: { Dm },
}

local function initial_dms(): { Dm }
	return {
		{
			id = "maya",
			name = "Maya Lin",
			presence = "online",
			status_emoji = "🎧",
			status_text = "In a huddle",
			preview = "Pushed the fix to staging — ready for a quick look.",
			time = "2m",
			unread = true,
			mentions = 2,
		},
		{
			id = "ray",
			name = "Ray Ortiz",
			presence = "away",
			status_emoji = "☕",
			status_text = "Coffee break",
			preview = "Sounds good, let's sync after standup.",
			time = "18m",
			unread = true,
		},
		{
			id = "group-launch",
			name = "Maya, Ray, Priya",
			members = { { name = "Maya Lin" }, { name = "Ray Ortiz" }, { name = "Priya Shah" } },
			preview = "Priya: Release notes draft is up!",
			time = "1h",
			mentions = 1,
		},
		{
			id = "cole",
			name = "Cole Bennett",
			presence = "dnd",
			status_emoji = "🔥",
			status_text = "On call",
			preview = "Triaging the staging alert now.",
			time = "3h",
		},
		{
			id = "imani",
			name = "Imani Bennett",
			presence = "offline",
			preview = "See you tomorrow!",
			time = "Yesterday",
			muted = true,
		},
	}
end

return mod<<State>> {
	init = function(previous)
		return previous or { selected = "cole", mode = "preview", dms = initial_dms() }
	end,

	update = function(state, msg)
		if msg == "restore" then
			for _, dm in state.dms do
				dm.closed = false
			end
		elseif type(msg) == "table" then
			if msg.mode then
				state.mode = msg.mode
			elseif msg.open then
				state.selected = msg.open
				for _, dm in state.dms do
					if dm.id == msg.open then
						dm.unread = false
						dm.mentions = 0
					end
				end
			elseif msg.close then
				for _, dm in state.dms do
					if dm.id == msg.close then
						dm.closed = true
					end
				end
			end
		end
	end,

	view = function(state)
		local rows: { Element } = {}
		local hidden = 0
		local show_preview = state.mode == "preview"
		for _, dm in state.dms do
			if dm.closed then
				hidden += 1
			else
				rows[#rows + 1] = dm_row {
					name = dm.name,
					presence = dm.presence,
					status_emoji = dm.status_emoji,
					status_text = dm.status_text,
					members = dm.members,
					preview = if show_preview then dm.preview else nil,
					time = if show_preview then dm.time else nil,
					selected = dm.id == state.selected,
					unread = dm.unread,
					mentions = dm.mentions,
					muted = dm.muted,
					msg = { open = dm.id },
					close = { close = dm.id },
				}
			end
		end

		return ui.column {
			gap = "normal",
			ui.row {
				align = "center",
				gap = "normal",
				segmented {
					selected = state.mode,
					event = "mode",
					small = true,
					options = {
						{ id = "preview", label = "With preview" },
						{ id = "compact", label = "Compact" },
					},
				},
				hidden > 0 and ui.button {
					`Restore {hidden} closed`,
					icon = "rotate-ccw",
					small = true,
					variant = "outline",
					msg = "restore",
				},
			},
			ui.column {
				width = 300,
				surface = "sidebar",
				border = true,
				padding = "small",
				gap = "none",
				table.unpack(rows),
			},
		}
	end,
}
