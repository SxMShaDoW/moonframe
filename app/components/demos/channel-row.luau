-- Sidebar channel list showing every channel kind (public, private,
-- announcement, forum, voice), unread bold, muted dimming, mentions, live call
-- badges, trailing quick actions, and right-click context feedback.

local channel_row = use "channel-row"
local icon_button = use "icon-button"

type Channel = {
	id: string,
	name: string,
	kind: string,
	unread: boolean?,
	muted: boolean?,
	mentions: number?,
	active_call: boolean?,
	live: any,
	participants: number?,
}

type State = {
	selected: string,
	last_context: string?,
	channels: { Channel },
}

local function find_channel(state: State, id: string): Channel?
	for _, ch in state.channels do
		if ch.id == id then
			return ch
		end
	end
	return nil
end

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				selected = "general",
				last_context = nil,
				channels = {
					{ id = "general", name = "general", kind = "public" },
					{ id = "design", name = "design-systems", kind = "public", unread = true, mentions = 3 },
					{ id = "releases", name = "announcements", kind = "announcement", unread = true },
					{ id = "rfcs", name = "architecture-rfcs", kind = "forum", mentions = 1 },
					{ id = "security", name = "security-triage", kind = "private", muted = true },
					{ id = "standup", name = "daily-standup", kind = "voice", active_call = true, participants = 4 },
					{ id = "townhall", name = "all-hands", kind = "voice", live = "Live" },
				},
			}
	end,

	update = function(state, msg)
		if type(msg) == "table" then
			if msg.open then
				state.selected = msg.open
				local ch = find_channel(state, msg.open)
				if ch then
					ch.unread = false
					ch.mentions = 0
				end
			elseif msg.mute then
				local ch = find_channel(state, msg.mute)
				if ch then
					ch.muted = not ch.muted
				end
			elseif msg.call then
				local ch = find_channel(state, msg.call)
				if ch then
					ch.active_call = not ch.active_call
					ch.participants = if ch.active_call then 1 else nil
				end
			elseif msg.menu then
				state.last_context = msg.menu
			end
		end
	end,

	view = function(state)
		local rows: { Element } = {}
		for index, ch in state.channels do
			rows[index] = channel_row {
				name = ch.name,
				kind = ch.kind,
				selected = ch.id == state.selected,
				unread = ch.unread,
				muted = ch.muted,
				mentions = ch.mentions,
				active_call = ch.active_call,
				live = ch.live,
				participants = ch.participants,
				msg = { open = ch.id },
				context = { menu = ch.name },
				tooltip = `#{ch.name} ({ch.kind})`,
				actions = {
					icon_button {
						icon = if ch.muted then "bell" else "bell-off",
						tooltip = if ch.muted then "Unmute" else "Mute",
						size = "small",
						msg = { mute = ch.id },
					},
				},
			}
		end

		return ui.row {
			gap = "large",
			align = "start",
			ui.column {
				width = 280,
				surface = "sidebar",
				border = true,
				padding = "small",
				gap = "none",
				table.unpack(rows),
			},
			ui.column {
				grow = true,
				gap = "small",
				ui.text {
					`Selected: #{if find_channel(state, state.selected) then (find_channel(state, state.selected) :: Channel).name else state.selected}`,
					weight = "semibold",
				},
				ui.text {
					if state.last_context
						then `Right-clicked: #{state.last_context}`
						else "Click a channel to clear its unread state, use the bell button to mute, or right-click a row.",
					size = "small",
					tone = "muted",
				},
				ui.row {
					ui.button {
						"Toggle standup call",
						icon = "headphones",
						small = true,
						variant = "outline",
						msg = { call = "standup" },
					},
				},
			},
		}
	end,
}
