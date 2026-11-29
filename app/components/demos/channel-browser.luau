-- Channel directory: search by name/topic/tag, switch filters, toggle between
-- list and card grid layouts, join or leave channels, and create a new one.

local channel_browser = use "channel-browser"
local segmented = use "segmented"

type Channel = {
	id: string,
	name: string,
	kind: string,
	topic: string,
	members: number,
	joined: boolean,
	archived: boolean?,
	activity: string?,
	tags: { string }?,
}

type State = {
	query: string,
	filter: string,
	layout: string,
	opened: string?,
	channels: { Channel },
}

local function initial_channels(): { Channel }
	return {
		{
			id = "eng",
			name = "engineering",
			kind = "public",
			topic = "Architecture reviews, RFCs, and build status",
			members = 84,
			joined = true,
			activity = "Active 2m ago",
			tags = { "Core" },
		},
		{
			id = "design",
			name = "design-systems",
			kind = "public",
			topic = "Shared tokens, accessibility, and component specs",
			members = 38,
			joined = false,
			activity = "Active 18m ago",
			tags = { "UI" },
		},
		{
			id = "releases",
			name = "announcements",
			kind = "announcement",
			topic = "Weekly ship notes and release windows",
			members = 142,
			joined = true,
			activity = "Yesterday",
		},
		{
			id = "security",
			name = "security-response",
			kind = "private",
			topic = "Incident triage and vulnerability reports",
			members = 12,
			joined = false,
			activity = "Active 1h ago",
		},
		{
			id = "rfcs",
			name = "product-rfcs",
			kind = "forum",
			topic = "Long-form design docs and roadmap proposals",
			members = 51,
			joined = false,
			activity = "Active 3h ago",
			tags = { "Product" },
		},
		{
			id = "lounge",
			name = "pairing-lounge",
			kind = "voice",
			topic = "Drop-in voice rooms for pairing and debugging",
			members = 19,
			joined = true,
			activity = "4 in room",
		},
	}
end

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				query = "",
				filter = "all",
				layout = "list",
				opened = nil,
				channels = initial_channels(),
			}
	end,

	update = function(state, msg)
		if msg == "clear-search" then
			state.query = ""
		elseif msg == "create" then
			local n = #state.channels + 1
			local id = `new-{n}`
			table.insert(state.channels, 1, {
				id = id,
				name = `team-topic-{n}`,
				kind = "public",
				topic = "Freshly created channel",
				members = 1,
				joined = true,
				activity = "Just now",
			})
			state.opened = `team-topic-{n}`
		elseif type(msg) == "table" then
			if msg.msg == "search" and msg.value ~= nil then
				state.query = msg.value
			elseif msg.filter then
				state.filter = msg.filter
			elseif msg.layout then
				state.layout = msg.layout
			elseif msg.join then
				for _, ch in state.channels do
					if ch.id == msg.join and not ch.joined then
						ch.joined = true
						ch.members += 1
					end
				end
			elseif msg.leave then
				for _, ch in state.channels do
					if ch.id == msg.leave and ch.joined then
						ch.joined = false
						ch.members = math.max(0, ch.members - 1)
					end
				end
			elseif msg.open then
				for _, ch in state.channels do
					if ch.id == msg.open then
						state.opened = ch.name
					end
				end
			end
		end
	end,

	view = function(state)
		return ui.column {
			gap = "small",
			ui.row {
				align = "center",
				gap = "normal",
				segmented {
					selected = state.layout,
					event = "layout",
					small = true,
					options = {
						{ id = "list", label = "List", icon = "list" },
						{ id = "cards", label = "Cards", icon = "layout-grid" },
					},
				},
				state.opened and ui.text { `Last opened: #{state.opened}`, size = "small", tone = "muted" },
			},
			channel_browser {
				subtitle = "Discover and join public and private channels across Acme Eng.",
				channels = state.channels :: { any },
				query = state.query,
				search = "search",
				cancel_search = "clear-search",
				filter = state.filter,
				layout = state.layout,
				create = "create",
				height = 420,
			},
		}
	end,
}
