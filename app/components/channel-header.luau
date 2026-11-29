-- The top bar of an open team-chat channel or DM: channel kind icon or DM
-- avatar with presence, title, star/favorite toggle, clickable topic, member
-- count with `avatar-stack`, pinned count, huddle/call trigger, search, and
-- right-panel toggles (threads, pins, members, details) plus custom actions.

local avatar = use "avatar"
local avatar_stack = use "avatar-stack"
local icon_button = use "icon-button"

type Member = {
	name: string,
	src: string?,
	color: string?,
}

type Props = {
	title: string,
	kind: string?,
	icon: string?,
	avatar: string?,
	color: string?,
	presence: string?,
	status_emoji: string?,
	topic: string?,
	topic_placeholder: string?,
	edit_topic: any,
	starred: boolean?,
	star: any,
	pins: number?,
	pins_open: boolean?,
	pins_msg: any,
	threads_open: boolean?,
	threads_msg: any,
	members: { Member }?,
	member_count: number?,
	members_open: boolean?,
	members_msg: any,
	details_open: boolean?,
	details_msg: any,
	call_active: boolean?,
	call: any,
	search: any,
	actions: { any }?,
	to: string?,
}

local KIND_ICONS: { [string]: string } = {
	public = "hash",
	private = "lock",
	announcement = "flag",
	forum = "messages-square",
	voice = "headphones",
	["group-dm"] = "users",
}

local PRESENCE_LABELS: { [string]: string } = {
	online = "Online",
	away = "Away",
	dnd = "Do not disturb",
	offline = "Offline",
}

return component {
	title = "Channel Header",
	category = "Messaging",
	icon = "panel-right",
	description = "Top header bar for an open channel or DM with identity, star toggle, clickable topic, member avatar-stack, pins, huddle trigger, search, and right-panel toggles.",
	when = "The top bar above a team-chat message stream in Slack, Discord, or Teams. For email message headers use `message-header`; for window chrome use `title-bar`.",
	props = {
		["title"] = "channel name or DM participant name",
		["kind"] = "\"public\" (default) | \"private\" | \"announcement\" | \"forum\" | \"voice\" | \"dm\" | \"group-dm\"",
		["icon"] = "icon name overriding the default icon for `kind`",
		["avatar"] = "image path for a DM avatar (used when `kind == \"dm\"`)",
		["color"] = "custom colour for the DM avatar",
		["presence"] = "\"online\" | \"away\" | \"dnd\" | \"offline\" dot on a DM avatar",
		["status_emoji"] = "custom status emoji shown after a DM title",
		["topic"] = "channel topic or description text",
		["topic_placeholder"] = "muted prompt shown when `topic` is empty and `edit_topic` is set (default \"Add a topic\")",
		["edit_topic"] = "message sent when clicking the topic (to open an editor or inline input)",
		["starred"] = "whether the channel or DM is starred/favorited",
		["star"] = "message sent when clicking the star toggle",
		["pins"] = "number of pinned messages",
		["pins_open"] = "highlight the pins toggle as active",
		["pins_msg"] = "message sent when clicking the pins button",
		["threads_open"] = "highlight the threads toggle as active",
		["threads_msg"] = "message sent when clicking the threads button",
		["members"] = "list of `{ name, src? }` drawn in the member button via `avatar-stack`",
		["member_count"] = "total member count (defaults to `#members`)",
		["members_open"] = "highlight the members toggle as active",
		["members_msg"] = "message sent when clicking the members button",
		["details_open"] = "highlight the details toggle as active",
		["details_msg"] = "message sent when clicking the details button",
		["call_active"] = "highlight the huddle/call button as active",
		["call"] = "message sent when clicking the huddle/call trigger",
		["search"] = "message sent when clicking the search trigger",
		["actions"] = "additional custom elements placed at the far right",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".channel-header"] = {
			background = "background",
			border = "bottom",
			border_color = "border",
			padding = { 8, 14 },
			gap = 10,
		},
		[".channel-header-left"] = { gap = 8 },
		[".channel-header-right"] = { gap = 4 },
		[".channel-header-icon"] = { color = "muted-foreground" },
		[".channel-header-title"] = { weight = "bold" },
		[".channel-header-emoji"] = { size = "small" },
		[".channel-header-presence"] = {
			radius = 999,
			border = "all",
			border_color = "background",
		},
		[".channel-header-presence-online"] = { background = "success" },
		[".channel-header-presence-away"] = { background = "warning" },
		[".channel-header-presence-dnd"] = { background = "danger" },
		[".channel-header-presence-offline"] = { background = "background", border_color = "muted-foreground/70" },
		[".channel-header-star"] = { radius = 6, color = "muted-foreground" },
		[".channel-header-star:hover"] = { background = "list-hover", color = "foreground" },
		[".channel-header-starred"] = { color = "warning" },
		[".channel-header-divider"] = { background = "border" },
		[".channel-header-topic"] = { padding = { 3, 6 }, radius = 6, color = "muted-foreground", size = "small" },
		[".channel-header-topic-editable:hover"] = { background = "list-hover", color = "foreground" },
		[".channel-header-pill"] = {
			height = 28,
			padding = { 0, 8 },
			gap = 5,
			radius = 7,
			border = "all",
			border_color = "border",
			color = "muted-foreground",
			size = "small",
		},
		[".channel-header-pill:hover"] = { background = "list-hover", color = "foreground" },
		[".channel-header-pill:selected"] = {
			background = "accent/14",
			border_color = "accent/50",
			color = "accent",
		},
		[".channel-header-tool"] = {
			height = 26,
			padding = { 0, 7 },
			gap = 4,
			radius = 6,
			color = "muted-foreground",
			size = "small",
		},
		[".channel-header-tool:hover"] = { background = "list-hover", color = "foreground" },
		[".channel-header-tool:selected"] = { background = "accent/15", color = "accent" },
		[".channel-header-count"] = { size = "small", weight = "medium" },
		[".channel-header-call-active"] = {
			height = 26,
			padding = { 0, 8 },
			gap = 5,
			radius = 6,
			background = "success/16",
			color = "success",
			size = "small",
			weight = "semibold",
		},
		[".channel-header-call-active:hover"] = { background = "success/24" },
	},
	usage = [[local channel_header = use "channel-header"

channel_header {
	title = "design-systems",
	kind = "public",
	topic = "Tokens, components, and release notes",
	edit_topic = "edit-topic",
	starred = state.starred,
	star = "toggle-star",
	pins = 4,
	pins_open = state.panel == "pins",
	pins_msg = { panel = "pins" },
	threads_open = state.panel == "threads",
	threads_msg = { panel = "threads" },
	members = state.members,
	member_count = 38,
	members_open = state.panel == "members",
	members_msg = { panel = "members" },
	details_open = state.panel == "details",
	details_msg = { panel = "details" },
	call_active = state.in_huddle,
	call = "toggle-huddle",
	search = "open-search",
}]],
	example = {
		title = "design-systems",
		kind = "public",
		topic = "Tokens, component specs, and weekly office hours",
		edit_topic = "edit-topic",
		starred = true,
		star = "toggle-star",
		pins = 4,
		pins_msg = { panel = "pins" },
		threads_msg = { panel = "threads" },
		members = { { name = "Maya Lin" }, { name = "Ray Ortiz" }, { name = "Priya Shah" }, { name = "Cole Bennett" } },
		member_count = 38,
		members_msg = { panel = "members" },
		details_msg = { panel = "details" },
		call = "toggle-huddle",
		search = "open-search",
	},

	build = function(props: Props)
		local kind = props.kind or "public"
		local is_dm = kind == "dm"

		local leading: Element
		if is_dm then
			local presence = if props.presence and PRESENCE_LABELS[props.presence] then props.presence else nil
			leading = ui.row {
				gap = "none",
				shrink = false,
				avatar {
					name = props.title,
					letters = 2,
					src = props.avatar,
					color = props.color,
					shape = "circle",
					size = "normal",
				},
				presence and ui.row {
					class = { "channel-header-presence", `channel-header-presence-{presence}` },
					width = 8,
					height = 8,
					float = { right = -1, bottom = -1 },
					tooltip = PRESENCE_LABELS[presence],
				},
			}
		else
			local icon_name = props.icon or KIND_ICONS[kind] or "hash"
			leading = ui.icon { name = icon_name :: any, class = "channel-header-icon" }
		end

		local star_btn = if props.star ~= nil or props.starred == true
			then ui.row {
				class = "channel-header-star",
				width = 24,
				height = 24,
				align = "center",
				justify = "center",
				shrink = false,
				msg = props.star,
				to = props.to,
				tooltip = if props.starred then "Remove from favorites" else "Add to favorites",
				ui.icon {
					name = (if props.starred then "star-fill" else "star") :: any,
					size = "small",
					class = if props.starred then "channel-header-starred" else nil,
				},
			}
			else nil

		local topic_text = if props.topic and props.topic ~= ""
			then props.topic
			elseif props.edit_topic ~= nil then (props.topic_placeholder or "Add a topic")
			else nil

		local topic_el = if topic_text
			then ui.row {
				class = if props.edit_topic ~= nil
					then { "channel-header-topic", "channel-header-topic-editable" }
					else "channel-header-topic",
				align = "center",
				grow = true,
				msg = props.edit_topic,
				to = props.to,
				tooltip = if props.edit_topic ~= nil then "Click to edit topic" else topic_text,
				ui.text { topic_text, truncate = true },
			}
			else nil

		local has_members = (props.members ~= nil and #props.members > 0) or props.member_count ~= nil or props.members_msg ~= nil
		local members_btn = if has_members
			then ui.row {
				class = "channel-header-pill",
				align = "center",
				hug = true,
				shrink = false,
				selected = props.members_open == true,
				msg = props.members_msg,
				to = props.to,
				tooltip = "View members",
				if props.members ~= nil and #props.members > 0
					then avatar_stack {
						people = props.members :: { any },
						count = props.member_count or #props.members,
						most = 3,
						size = "small",
					}
					else ui.row {
						align = "center",
						gap = "small",
						ui.icon { name = "users", size = "small" },
						props.member_count ~= nil and ui.text { tostring(props.member_count), class = "channel-header-count" },
					},
			}
			else nil

		local pins_btn = if props.pins ~= nil or props.pins_msg ~= nil
			then ui.row {
				class = "channel-header-tool",
				align = "center",
				hug = true,
				shrink = false,
				selected = props.pins_open == true,
				msg = props.pins_msg,
				to = props.to,
				tooltip = "Pinned messages",
				ui.icon { name = "pin", size = "small" },
				props.pins ~= nil and props.pins > 0 and ui.text { tostring(props.pins), class = "channel-header-count" },
			}
			else nil

		local call_btn = if props.call ~= nil
			then (if props.call_active
				then ui.row {
					class = "channel-header-call-active",
					align = "center",
					hug = true,
					shrink = false,
					msg = props.call,
					to = props.to,
					tooltip = "Leave huddle",
					ui.icon { name = "headphones", size = "small" },
					ui.text { "In huddle" },
				}
				else icon_button {
					icon = "headphones",
					tooltip = "Start huddle",
					msg = props.call,
					size = "small",
					to = props.to,
				})
			else nil

		local actions: { any } = props.actions or {}

		return ui.row {
			class = "channel-header",
			align = "center",
			shrink = false,
			ui.row {
				class = "channel-header-left",
				align = "center",
				grow = true,
				leading,
				ui.text { props.title, class = "channel-header-title", truncate = true },
				props.status_emoji and ui.text { props.status_emoji, class = "channel-header-emoji" },
				star_btn,
				topic_el and ui.row { class = "channel-header-divider", width = 1, height = 16, shrink = false },
				topic_el,
			},
			ui.row {
				class = "channel-header-right",
				align = "center",
				shrink = false,
				members_btn,
				pins_btn,
				props.threads_msg ~= nil and icon_button {
					icon = "messages-square",
					tooltip = "Threads",
					msg = props.threads_msg,
					active = props.threads_open == true,
					size = "small",
					to = props.to,
				},
				call_btn,
				props.search ~= nil and icon_button {
					icon = "search",
					tooltip = "Search in channel",
					msg = props.search,
					size = "small",
					to = props.to,
				},
				props.details_msg ~= nil and icon_button {
					icon = "info",
					tooltip = "Channel details",
					msg = props.details_msg,
					active = props.details_open == true,
					size = "small",
					to = props.to,
				},
				table.unpack(actions),
			},
		}
	end,
}
