-- A searchable, filterable directory for discovering, previewing, and
-- joining or leaving team-chat channels and groups. Composes `search-field`,
-- `segmented`, and `pill` in either a list or two-column card layout.

local pill = use "pill"
local search_field = use "search-field"
local segmented = use "segmented"

type Channel = {
	id: string,
	name: string,
	kind: string?,
	topic: string?,
	members: number?,
	joined: boolean?,
	archived: boolean?,
	activity: string?,
	tags: { string }?,
	preview_msg: any,
	join_msg: any,
	leave_msg: any,
}

type Filter = {
	id: string,
	label: string,
	count: number?,
}

type Props = {
	title: string?,
	subtitle: string?,
	channels: { Channel },
	query: string?,
	query_id: string?,
	placeholder: string?,
	search: any,
	cancel_search: any,
	filter: string?,
	filters: { Filter }?,
	filter_event: string?,
	layout: string?,
	open_event: string?,
	join_event: string?,
	leave_event: string?,
	create: any,
	create_label: string?,
	empty_title: string?,
	empty_detail: string?,
	to: string?,
	height: number?,
	fill: boolean?,
}

local KIND_ICONS: { [string]: string } = {
	public = "hash",
	private = "lock",
	announcement = "flag",
	forum = "messages-square",
	voice = "headphones",
}

local BUILTIN_FILTERS: { [string]: boolean } = {
	all = true,
	joined = true,
	discover = true,
	unjoined = true,
	public = true,
	private = true,
	announcement = true,
	forum = true,
	voice = true,
	archived = true,
}

-- Lists in the preview mix optional fields; typed loosely for the checker.
local function loose(list: { any }): { any }
	return list
end

local function matches_query(channel: Channel, needle: string): boolean
	if needle == "" then
		return true
	end
	if string.find(string.lower(channel.name), needle, 1, true) then
		return true
	end
	if channel.topic and string.find(string.lower(channel.topic), needle, 1, true) then
		return true
	end
	if channel.tags then
		for _, tag in channel.tags do
			if string.find(string.lower(tag), needle, 1, true) then
				return true
			end
		end
	end
	return false
end

local function matches_filter(channel: Channel, filter: string): boolean
	if filter == "all" or not BUILTIN_FILTERS[filter] then
		return true
	elseif filter == "joined" then
		return channel.joined == true
	elseif filter == "discover" or filter == "unjoined" then
		return channel.joined ~= true and channel.archived ~= true
	elseif filter == "archived" then
		return channel.archived == true
	end
	return (channel.kind or "public") == filter
end

local function member_label(count: number?): string?
	if count == nil then
		return nil
	end
	return if count == 1 then "1 member" else `{count} members`
end

local function status_pills(channel: Channel): { Element }
	local out: { Element } = {}
	if channel.joined then
		out[#out + 1] = pill { label = "Joined", icon = "check", tone = "success" }
	end
	if channel.kind == "private" then
		out[#out + 1] = pill { label = "Private", icon = "lock", tone = "accent" }
	elseif channel.kind == "announcement" then
		out[#out + 1] = pill { label = "Announcements", icon = "flag", tone = "warning" }
	elseif channel.kind == "voice" then
		out[#out + 1] = pill { label = "Voice", icon = "headphones", tone = "neutral" }
	end
	if channel.archived then
		out[#out + 1] = pill { label = "Archived", tone = "neutral" }
	end
	if channel.tags then
		for _, tag in channel.tags do
			out[#out + 1] = pill { label = tag, tone = "neutral" }
		end
	end
	return out
end

local function action_buttons(channel: Channel, props: Props): Element
	local open_event = props.open_event or "open"
	local join_event = props.join_event or "join"
	local leave_event = props.leave_event or "leave"
	local preview_msg = channel.preview_msg or { [open_event] = channel.id }
	local toggle_btn: Element? = nil
	if not channel.archived then
		if channel.joined then
			toggle_btn = ui.button {
				"Leave",
				small = true,
				variant = "outline",
				msg = channel.leave_msg or { [leave_event] = channel.id },
				to = props.to,
			}
		else
			toggle_btn = ui.button {
				"Join",
				small = true,
				variant = "primary",
				msg = channel.join_msg or { [join_event] = channel.id },
				to = props.to,
			}
		end
	end
	return ui.row {
		class = "channel-browser-actions",
		align = "center",
		shrink = false,
		ui.button {
			if channel.joined then "Open" else "Preview",
			small = true,
			variant = "ghost",
			msg = preview_msg,
			to = props.to,
		},
		toggle_btn or false,
	}
end

local function list_row(channel: Channel, props: Props): Element
	local kind = channel.kind or "public"
	local icon_name = KIND_ICONS[kind] or "hash"
	local open_event = props.open_event or "open"
	local pills = status_pills(channel)
	local members = member_label(channel.members)
	return ui.row {
		class = "channel-browser-row",
		align = "center",
		shrink = false,
		msg = channel.preview_msg or { [open_event] = channel.id },
		to = props.to,
		ui.row {
			class = "channel-browser-icon-box",
			width = 32,
			height = 32,
			align = "center",
			justify = "center",
			shrink = false,
			ui.icon { name = icon_name :: any },
		},
		ui.column {
			class = "channel-browser-info",
			grow = true,
			ui.row {
				class = "channel-browser-title-row",
				align = "center",
				wrap = true,
				ui.text { channel.name, class = "channel-browser-name", truncate = true },
				table.unpack(pills),
			},
			channel.topic and ui.text { channel.topic, class = "channel-browser-topic", truncate = true },
			(members or channel.activity) and ui.row {
				class = "channel-browser-meta",
				align = "center",
				members and ui.icon { name = "users", size = "small" },
				members and ui.text { members, size = "small", tone = "muted" },
				members and channel.activity and ui.text { "·", size = "small", tone = "muted" },
				channel.activity and ui.text { channel.activity, size = "small", tone = "muted" },
			},
		},
		action_buttons(channel, props),
	}
end

local function card_item(channel: Channel, props: Props): Element
	local kind = channel.kind or "public"
	local icon_name = KIND_ICONS[kind] or "hash"
	local open_event = props.open_event or "open"
	local pills = status_pills(channel)
	local members = member_label(channel.members)
	return ui.column {
		class = "channel-browser-card",
		grow = true,
		msg = channel.preview_msg or { [open_event] = channel.id },
		to = props.to,
		ui.row {
			class = "channel-browser-title-row",
			align = "center",
			ui.icon { name = icon_name :: any, class = "channel-browser-card-icon" },
			ui.text { channel.name, class = "channel-browser-name", truncate = true },
		},
		#pills > 0 and ui.row { class = "channel-browser-pills", align = "center", wrap = true, table.unpack(pills) },
		channel.topic and ui.text { channel.topic, class = "channel-browser-topic", lines = 2 },
		ui.spacer(),
		ui.row {
			class = "channel-browser-card-footer",
			align = "center",
			members and ui.row {
				class = "channel-browser-meta",
				align = "center",
				ui.icon { name = "users", size = "small" },
				ui.text { members, size = "small", tone = "muted" },
			},
			ui.spacer(),
			action_buttons(channel, props),
		},
	}
end

return component {
	title = "Channel Browser",
	category = "Messaging",
	icon = "globe",
	description = "A searchable, filterable directory for discovering, previewing, and joining or leaving channels in a list or card grid.",
	when = "Browsing and joining public or private channels and groups in a team-chat workspace. For the active channel list in the left sidebar use `channel-row`.",
	props = {
		["title"] = "header title (default \"Browse channels\")",
		["subtitle"] = "optional subtitle under the title",
		["channels"] = "list of `{ id, name, kind?, topic?, members?, joined?, archived?, activity?, tags?, preview_msg?, join_msg?, leave_msg? }`",
		["query"] = "current search text; matches channel name, topic, and tags",
		["query_id"] = "input id for the search field (default \"channel-browser-search\")",
		["placeholder"] = "placeholder for the search field (default \"Search channels…\")",
		["search"] = "message sent as the user types in the search field (carries `value`)",
		["cancel_search"] = "message sent when pressing Escape in the search field",
		["filter"] = "active filter id (default \"all\"); built-in filters: \"all\", \"joined\", \"discover\", \"public\", \"private\", \"announcement\", \"forum\", \"voice\", \"archived\"",
		["filters"] = "optional custom list of `{ id, label, count? }` for the `segmented` filter bar",
		["filter_event"] = "message key sent when switching filter (default \"filter\": `{ filter = id }`)",
		["layout"] = "\"list\" (default) or \"cards\" (two-column card grid)",
		["open_event"] = "message key sent on Preview/Open or row click (default \"open\": `{ open = id }`)",
		["join_event"] = "message key sent on Join (default \"join\": `{ join = id }`)",
		["leave_event"] = "message key sent on Leave (default \"leave\": `{ leave = id }`)",
		["create"] = "message sent by an optional \"Create channel\" button in the header",
		["create_label"] = "label for the create button (default \"Create channel\")",
		["empty_title"] = "empty-state heading when no channels match",
		["empty_detail"] = "empty-state hint when no channels match",
		["to"] = "mod to send messages to, if not the drawing one",
		["height"] = "fixed height in pixels (enables vertical scrolling of results)",
		["fill"] = "grow to fill its parent's height and scroll results",
	},
	styles = {
		[".channel-browser"] = { background = "background", gap = 12, padding = 16 },
		[".channel-browser-header"] = { gap = 8 },
		[".channel-browser-title"] = { size = "large", weight = "bold" },
		[".channel-browser-subtitle"] = { size = "small", color = "muted-foreground" },
		[".channel-browser-controls"] = { gap = 10 },
		[".channel-browser-count"] = { size = "small", color = "muted-foreground" },
		[".channel-browser-list"] = {
			border = "all",
			border_color = "border",
			radius = 10,
			background = "card",
			gap = 0,
		},
		[".channel-browser-row"] = {
			padding = { 12, 14 },
			gap = 12,
			border = "bottom",
			border_color = "border",
		},
		[".channel-browser-row:hover"] = { background = "list-hover" },
		[".channel-browser-icon-box"] = {
			radius = 8,
			background = "muted",
			color = "muted-foreground",
		},
		[".channel-browser-info"] = { gap = 3 },
		[".channel-browser-title-row"] = { gap = 6 },
		[".channel-browser-name"] = { weight = "semibold" },
		[".channel-browser-topic"] = { size = "small", color = "muted-foreground" },
		[".channel-browser-meta"] = { gap = 5, color = "muted-foreground" },
		[".channel-browser-actions"] = { gap = 6 },
		[".channel-browser-grid"] = { gap = 10 },
		[".channel-browser-grid-row"] = { gap = 10 },
		[".channel-browser-card"] = {
			padding = 14,
			gap = 8,
			radius = 10,
			border = "all",
			border_color = "border",
			background = "card",
		},
		[".channel-browser-card:hover"] = { border_color = "accent/45" },
		[".channel-browser-card-icon"] = { color = "muted-foreground" },
		[".channel-browser-pills"] = { gap = 5 },
		[".channel-browser-card-footer"] = { padding = { 4, 0, 0, 0 }, gap = 8 },
		[".channel-browser-empty"] = {
			padding = { 32, 16 },
			gap = 6,
			radius = 10,
			border = "all",
			border_color = "border",
			color = "muted-foreground",
		},
		[".channel-browser-empty-title"] = { weight = "semibold", color = "foreground" },
	},
	usage = [[local channel_browser = use "channel-browser"

channel_browser {
	channels = state.channels,
	query = state.query,
	search = "search",
	cancel_search = "clear-search",
	filter = state.filter,
	layout = state.layout,
	create = "create-channel",
}]],
	example = {
		query = "",
		filter = "all",
		create = "create-channel",
		channels = loose {
			{
				id = "eng",
				name = "engineering",
				kind = "public",
				topic = "Architecture reviews, RFCs, and build status",
				members = 84,
				joined = true,
				activity = "Active 2m ago",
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
			},
		},
	},

	build = function(props: Props)
		local filter = props.filter or "all"
		local needle = string.lower(props.query or "")
		local joined_count = 0
		local discover_count = 0
		local visible: { Channel } = {}

		for _, channel in props.channels do
			if channel.joined then
				joined_count += 1
			elseif not channel.archived then
				discover_count += 1
			end
			if matches_filter(channel, filter) and matches_query(channel, needle) then
				visible[#visible + 1] = channel
			end
		end

		local filters: { any } = props.filters
			or {
				{ id = "all", label = "All", count = #props.channels },
				{ id = "joined", label = "Joined", count = joined_count },
				{ id = "discover", label = "Discover", count = discover_count },
			}

		local body: Element
		if #visible == 0 then
			body = ui.column {
				class = "channel-browser-empty",
				align = "center",
				justify = "center",
				ui.icon { name = "search", size = "large" },
				ui.text { props.empty_title or "No matching channels", class = "channel-browser-empty-title" },
				ui.text { props.empty_detail or "Try a different search term or filter.", size = "small", tone = "muted" },
			}
		elseif props.layout == "cards" then
			local grid_rows: { Element } = {}
			for index = 1, #visible, 2 do
				local left = card_item(visible[index], props)
				local right: Element = if visible[index + 1]
					then card_item(visible[index + 1], props)
					else ui.column { grow = true }
				grid_rows[#grid_rows + 1] = ui.row {
					class = "channel-browser-grid-row",
					align = "stretch",
					shrink = false,
					left,
					right,
				}
			end
			body = ui.column { class = "channel-browser-grid", table.unpack(grid_rows) }
		else
			local rows: { Element } = {}
			for index, channel in visible do
				rows[index] = list_row(channel, props)
			end
			body = ui.column { class = "channel-browser-list", table.unpack(rows) }
		end

		local count_label = if #visible == 1 then "1 channel" else `{#visible} channels`
		local scrolls = props.fill == true or props.height ~= nil

		return ui.column {
			class = "channel-browser",
			grow = props.fill == true,
			height = props.height,
			ui.row {
				class = "channel-browser-header",
				align = "center",
				shrink = false,
				ui.column {
					gap = "none",
					grow = true,
					ui.text { props.title or "Browse channels", class = "channel-browser-title" },
					props.subtitle and ui.text { props.subtitle, class = "channel-browser-subtitle" },
				},
				props.create ~= nil and ui.button {
					props.create_label or "Create channel",
					icon = "plus",
					variant = "primary",
					small = true,
					msg = props.create,
					to = props.to,
				},
			},
			ui.row {
				class = "channel-browser-controls",
				align = "center",
				wrap = true,
				shrink = false,
				search_field {
					id = props.query_id or "channel-browser-search",
					value = props.query or "",
					placeholder = props.placeholder or "Search channels…",
					icon = true,
					grow = true,
					change = props.search,
					cancel = props.cancel_search,
					to = props.to,
				},
				segmented {
					options = filters,
					selected = filter,
					event = props.filter_event or "filter",
					small = true,
					to = props.to,
				},
			},
			ui.text { count_label, class = "channel-browser-count" },
			ui.column {
				grow = scrolls,
				scroll = if scrolls then "y" else nil,
				body,
			},
		}
	end,
}
