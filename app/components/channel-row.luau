-- A sidebar row for a team-chat channel: kind icon (public `#`, private lock,
-- announcement, forum, voice), name, unread bold, muted dimming, mention count
-- bubble, active-call/live badge, and optional trailing quick actions.

local count_bubble = use "count-bubble"

type Props = {
	name: string,
	kind: string?,
	icon: string?,
	selected: boolean?,
	unread: boolean?,
	muted: boolean?,
	mentions: number?,
	active_call: boolean?,
	live: any,
	participants: number?,
	actions: { any }?,
	msg: any,
	context: any,
	to: string?,
	tooltip: string?,
}

local KIND_ICONS: { [string]: string } = {
	public = "hash",
	private = "lock",
	announcement = "flag",
	forum = "messages-square",
	voice = "headphones",
}

return component {
	title = "Channel Row",
	category = "Messaging",
	icon = "hash",
	description = "A sidebar row for public, private, announcement, forum, or voice channels with unread, muted, mention badge, live call indicator, and trailing actions.",
	when = "Listing channels inside a team-chat sidebar (Slack, Discord, or Teams). For 1-on-1 or group direct messages use `dm-row`; for general sidebar entries use `ui.item`.",
	props = {
		["name"] = "channel name (without the leading `#`)",
		["kind"] = "\"public\" (default, `#`), \"private\" (lock), \"announcement\" (flag), \"forum\" (threads), or \"voice\" (headphones)",
		["icon"] = "icon name overriding the default icon for `kind`",
		["selected"] = "highlight as the active channel",
		["unread"] = "draw the channel name in bold (and an unread dot when no mention count is shown)",
		["muted"] = "dim the row and show a quiet bell-off cue",
		["mentions"] = "unread mention count shown as a `count-bubble`",
		["active_call"] = "show a live huddle/voice call badge",
		["live"] = "true for a \"Live\" badge, or a custom short label (e.g. \"Live · 4\")",
		["participants"] = "optional count shown inside the active call badge when `active_call` is true",
		["actions"] = "optional trailing quick-action elements (small icon buttons)",
		["msg"] = "message sent when the row is clicked",
		["context"] = "message sent on right-click (e.g. to open a `context-menu`)",
		["to"] = "mod to send `msg` and `context` to, if not the drawing one",
		["tooltip"] = "text shown under the pointer",
	},
	styles = {
		[".channel-row"] = {
			padding = { 5, 8 },
			gap = 7,
			radius = 7,
			color = "muted-foreground",
		},
		[".channel-row:hover"] = { background = "list-hover", color = "foreground" },
		[".channel-row:selected"] = { background = "accent/14", color = "accent" },
		[".channel-row-unread"] = { color = "foreground" },
		[".channel-row-muted"] = { opacity = 0.55 },
		[".channel-row-icon"] = { size = "small" },
		[".channel-row-name"] = { weight = "normal" },
		[".channel-row-name-unread"] = { weight = "semibold" },
		[".channel-row-name-selected"] = { weight = "semibold" },
		[".channel-row-dot"] = { background = "accent", radius = 999 },
		[".channel-row-muted-icon"] = { color = "muted-foreground", size = "small" },
		[".channel-row-live"] = {
			radius = 999,
			padding = { 1, 6 },
			gap = 4,
			background = "success/16",
			color = "success",
		},
		[".channel-row-live-dot"] = { background = "success", radius = 999 },
		[".channel-row-live-text"] = { size = "small", weight = "semibold" },
		[".channel-row-actions"] = { gap = 2 },
	},
	usage = [[local channel_row = use "channel-row"

ui.column { gap = "none",
	channel_row { name = "general", kind = "public", selected = true, msg = { channel = "general" } },
	channel_row { name = "releases", kind = "announcement", unread = true, mentions = 2, msg = { channel = "releases" } },
	channel_row { name = "security", kind = "private", muted = true, msg = { channel = "security" } },
	channel_row { name = "standup", kind = "voice", active_call = true, participants = 4, msg = { channel = "standup" } },
}]],
	example = {
		name = "design-systems",
		kind = "public",
		unread = true,
		mentions = 3,
		active_call = true,
		participants = 4,
		msg = { channel = "design-systems" },
	},

	build = function(props: Props)
		local kind = props.kind or "public"
		local icon_name = props.icon or KIND_ICONS[kind] or "hash"
		local selected = props.selected == true
		local unread = props.unread == true and not selected
		local muted = props.muted == true and not selected
		local mentions = props.mentions or 0

		local row_classes = { "channel-row" }
		if unread and not muted then
			table.insert(row_classes, "channel-row-unread")
		end
		if muted then
			table.insert(row_classes, "channel-row-muted")
		end

		local name_classes = { "channel-row-name" }
		if selected then
			table.insert(name_classes, "channel-row-name-selected")
		elseif unread then
			table.insert(name_classes, "channel-row-name-unread")
		end

		local show_live = props.active_call == true or (props.live ~= nil and props.live ~= false)
		local live_label: string? = nil
		if show_live then
			if type(props.live) == "string" then
				live_label = props.live
			elseif props.participants and props.participants > 0 then
				live_label = tostring(props.participants)
			else
				live_label = "Live"
			end
		end

		local actions: { any } = props.actions or {}

		return ui.row {
			class = row_classes,
			align = "center",
			selected = selected,
			msg = props.msg,
			context = props.context,
			to = props.to,
			tooltip = props.tooltip,
			ui.icon { name = icon_name :: any, class = "channel-row-icon" },
			ui.text { props.name, class = name_classes, truncate = true },
			ui.spacer(),
			show_live and ui.row {
				class = "channel-row-live",
				align = "center",
				hug = true,
				shrink = false,
				tooltip = "Active call",
				if props.active_call then ui.icon { name = "headphones", size = "small" } else ui.row { class = "channel-row-live-dot", width = 6, height = 6 },
				live_label and ui.text { live_label, class = "channel-row-live-text" },
			},
			muted and mentions == 0 and ui.icon { name = "bell-off", class = "channel-row-muted-icon" },
			mentions > 0 and count_bubble { count = mentions, tone = "danger" },
			unread and not muted and mentions == 0 and ui.row {
				class = "channel-row-dot",
				width = 6,
				height = 6,
				shrink = false,
			},
			#actions > 0 and ui.row {
				class = "channel-row-actions",
				align = "center",
				shrink = false,
				table.unpack(actions),
			},
		}
	end,
}
