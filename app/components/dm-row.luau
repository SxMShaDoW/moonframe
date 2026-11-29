-- A sidebar row for 1-on-1 and multi-person group direct messages: avatar or
-- `avatar-stack`, presence dot (online/away/dnd/offline), custom status emoji,
-- optional last-message preview and relative time, unread count bubble, and an
-- optional close (`×`) action.

local avatar = use "avatar"
local avatar_stack = use "avatar-stack"
local count_bubble = use "count-bubble"

type Member = {
	name: string,
	src: string?,
	color: string?,
}

type Props = {
	name: string,
	avatar: string?,
	color: string?,
	members: { Member }?,
	presence: string?,
	status_emoji: string?,
	status_text: string?,
	preview: string?,
	time: string?,
	selected: boolean?,
	unread: boolean?,
	muted: boolean?,
	mentions: number?,
	close: any,
	close_tooltip: string?,
	msg: any,
	context: any,
	to: string?,
	tooltip: string?,
}

local PRESENCE_LABELS: { [string]: string } = {
	online = "Online",
	away = "Away",
	dnd = "Do not disturb",
	offline = "Offline",
}

return component {
	title = "DM Row",
	category = "Messaging",
	icon = "message-square",
	description = "A sidebar row for 1-on-1 and group DMs with avatar or avatar-stack, presence dot, status emoji, optional message preview and time, unread badge, and close button.",
	when = "Direct messages and group DMs in a Slack, Discord, or Teams sidebar. For channels use `channel-row`; for email inbox rows use `mail-row`.",
	props = {
		["name"] = "display name (or comma-separated names for a group DM)",
		["avatar"] = "image path for a 1-on-1 DM avatar",
		["color"] = "custom colour for the 1-on-1 avatar",
		["members"] = "list of `{ name, src?, color? }` for a multi-person group DM (renders `avatar-stack`)",
		["presence"] = "\"online\" | \"away\" | \"dnd\" | \"offline\" dot on a 1-on-1 avatar",
		["status_emoji"] = "custom status emoji shown beside the name (e.g. \"🌴\", \"🎧\")",
		["status_text"] = "tooltip text for the custom status emoji",
		["preview"] = "optional last-message preview line (enables two-line compact Slack/Teams style)",
		["time"] = "optional relative timestamp shown at the top-right (e.g. \"2m\", \"Yesterday\")",
		["selected"] = "highlight as the active conversation",
		["unread"] = "bold name and unread indicator",
		["muted"] = "dim the row",
		["mentions"] = "unread count shown as a `count-bubble`",
		["close"] = "message sent by an optional trailing `×` close button",
		["close_tooltip"] = "tooltip for the close button (default \"Close conversation\")",
		["msg"] = "message sent when the row is clicked",
		["context"] = "message sent on right-click",
		["to"] = "mod to send messages to, if not the drawing one",
		["tooltip"] = "text shown under the pointer",
	},
	styles = {
		[".dm-row"] = {
			padding = { 6, 8 },
			gap = 9,
			radius = 7,
			color = "muted-foreground",
		},
		[".dm-row:hover"] = { background = "list-hover", color = "foreground" },
		[".dm-row:selected"] = { background = "accent/14", color = "accent" },
		[".dm-row-unread"] = { color = "foreground" },
		[".dm-row-muted"] = { opacity = 0.55 },
		[".dm-row-presence"] = {
			radius = 999,
			border = "all",
			border_color = "sidebar",
		},
		[".dm-row-presence-online"] = { background = "success" },
		[".dm-row-presence-away"] = { background = "warning" },
		[".dm-row-presence-dnd"] = { background = "danger" },
		[".dm-row-presence-offline"] = { background = "background", border_color = "muted-foreground/70" },
		[".dm-row-body"] = { gap = 1 },
		[".dm-row-top"] = { gap = 5 },
		[".dm-row-name"] = { weight = "normal" },
		[".dm-row-name-unread"] = { weight = "semibold" },
		[".dm-row-name-selected"] = { weight = "semibold" },
		[".dm-row-emoji"] = { size = "small" },
		[".dm-row-time"] = { size = "small", color = "muted-foreground" },
		[".dm-row-preview"] = { size = "small", color = "muted-foreground" },
		[".dm-row-preview-unread"] = { size = "small", color = "foreground" },
		[".dm-row-dot"] = { background = "accent", radius = 999 },
		[".dm-row-close"] = { radius = 5, color = "muted-foreground" },
		[".dm-row-close:hover"] = { background = "muted-foreground/20", color = "foreground" },
	},
	usage = [[local dm_row = use "dm-row"

ui.column { gap = "none",
	dm_row {
		name = "Maya Lin", presence = "online", status_emoji = "🎧", status_text = "In a huddle",
		preview = "Pushed the fix to staging!", time = "2m", unread = true, mentions = 2,
		msg = { dm = "maya" }, close = { close_dm = "maya" },
	},
	dm_row {
		name = "Maya, Ray, Priya",
		members = { { name = "Maya Lin" }, { name = "Ray Ortiz" }, { name = "Priya Shah" } },
		preview = "Ray: Ship it after lunch", time = "14m", msg = { dm = "group-1" },
	},
}]],
	example = {
		name = "Maya Lin",
		presence = "online",
		status_emoji = "🎧",
		status_text = "Focusing",
		preview = "Pushed the fix to staging — ready for a quick look.",
		time = "2m",
		unread = true,
		mentions = 2,
		close = "close-dm",
	},

	build = function(props: Props)
		local selected = props.selected == true
		local unread = props.unread == true and not selected
		local muted = props.muted == true and not selected
		local mentions = props.mentions or 0
		local rich = props.preview ~= nil or props.time ~= nil
		local is_group = props.members ~= nil and #props.members > 1

		local row_classes = { "dm-row" }
		if unread and not muted then
			table.insert(row_classes, "dm-row-unread")
		end
		if muted then
			table.insert(row_classes, "dm-row-muted")
		end

		local name_classes = { "dm-row-name" }
		if selected then
			table.insert(name_classes, "dm-row-name-selected")
		elseif unread then
			table.insert(name_classes, "dm-row-name-unread")
		end

		local face: Element
		if is_group then
			face = avatar_stack {
				people = props.members :: { any },
				count = #(props.members :: { any }),
				most = 2,
				size = "small",
			}
		else
			local presence = if props.presence and PRESENCE_LABELS[props.presence] then props.presence else nil
			local dot_size = if rich then 10 else 8
			face = ui.row {
				gap = "none",
				shrink = false,
				avatar {
					name = props.name,
					letters = 2,
					src = props.avatar,
					color = props.color,
					shape = "circle",
					size = if rich then "large" else "normal",
				},
				presence and ui.row {
					class = { "dm-row-presence", `dm-row-presence-{presence}` },
					width = dot_size,
					height = dot_size,
					float = { right = -1, bottom = -1 },
					tooltip = PRESENCE_LABELS[presence],
				},
			}
		end

		local name_line = ui.row {
			class = "dm-row-top",
			align = "center",
			grow = not rich,
			ui.text { props.name, class = name_classes, truncate = true },
			props.status_emoji and ui.text {
				props.status_emoji,
				class = "dm-row-emoji",
				tooltip = props.status_text,
			},
			rich and ui.spacer(),
			props.time and ui.text { props.time, class = "dm-row-time" },
		}

		local body: Element = if rich
			then ui.column {
				class = "dm-row-body",
				grow = true,
				name_line,
				props.preview and ui.text {
					props.preview,
					class = if unread and not muted then "dm-row-preview-unread" else "dm-row-preview",
					truncate = true,
				},
			}
			else name_line

		return ui.row {
			class = row_classes,
			align = "center",
			selected = selected,
			msg = props.msg,
			context = props.context,
			to = props.to,
			tooltip = props.tooltip,
			face,
			body,
			mentions > 0 and count_bubble { count = mentions, tone = "danger" },
			unread and not muted and mentions == 0 and ui.row {
				class = "dm-row-dot",
				width = 6,
				height = 6,
				shrink = false,
			},
			props.close ~= nil and ui.row {
				class = "dm-row-close",
				width = 20,
				height = 20,
				align = "center",
				justify = "center",
				shrink = false,
				msg = props.close,
				to = props.to,
				tooltip = props.close_tooltip or "Close conversation",
				ui.icon { name = "close", size = "small" },
			},
		}
	end,
}
