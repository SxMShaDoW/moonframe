-- A person/member list row for chat directories and DM lists: an `avatar`
-- overlaid with a `presence-dot`, display name (with optional Discord-style
-- role `color`), role/bot `badge`, custom status emoji + text or activity
-- subtext, `selected` state, `msg`, `context` right-click, and trailing `actions`.

local avatar = use "avatar"
local presence_dot = use "presence-dot"

type Props = {
	name: string,
	handle: string?,
	src: string?,
	avatar_color: string?,
	avatar_shape: string?,
	status: string?,
	color: string?,
	badge: string?,
	badge_tone: string?,
	emoji: string?,
	status_text: string?,
	activity: string?,
	size: string?,
	selected: boolean?,
	dim_offline: boolean?,
	ring_color: string?,
	msg: any,
	context: any,
	to: string?,
	tooltip: string?,
	actions: { any }?,
}

local function is_offline(status: string?): boolean
	return status == "offline" or status == "invisible"
end

return component {
	title = "Member Row",
	category = "Lists",
	icon = "user",
	description = "A chat member row: avatar with overlaid presence-dot, optional coloured name, role/bot badge, custom status or activity subtext, selected state, context menu and trailing actions.",
	when = "List people in a right-hand member sidebar, channel roster, DM switcher or search results. Group several with `member-list`; show full details on click with `profile-card`.",
	props = {
		["name"] = "display name",
		["handle"] = "optional @handle shown muted beside the name when no subtext is present",
		["src"] = "avatar image path (passed to `avatar`)",
		["avatar_color"] = "explicit avatar background colour",
		["avatar_shape"] = "\"circle\" (default) or \"square\"",
		["status"] = "presence-dot status (online | away | idle | dnd | offline | invisible | in-call | presenting); omit for no dot",
		["color"] = "optional Discord-style colour for the display name",
		["badge"] = "role or bot badge label beside the name (e.g. \"BOT\", \"Admin\")",
		["badge_tone"] = "badge tone: normal | muted | accent | success | warning | danger",
		["emoji"] = "custom status emoji shown on the subtext line",
		["status_text"] = "custom status message shown under the name",
		["activity"] = "activity subtext (e.g. \"In #design-review\") used when `status_text` is unset",
		["size"] = "\"normal\" (32px avatar, default) or \"compact\" (24px avatar)",
		["selected"] = "highlight the row as selected",
		["dim_offline"] = "slightly dim the row when offline/invisible (default true)",
		["ring_color"] = "cutout ring colour for the presence dot (default \"background\")",
		["msg"] = "message sent when the row is clicked",
		["context"] = "message sent on right-click (for a context menu)",
		["to"] = "mod to send messages to, if not the drawing one",
		["tooltip"] = "text shown under the pointer",
		["actions"] = "optional trailing elements (e.g. quick message/call icon buttons)",
	},
	styles = {
		[".member-row"] = {
			padding = { 6, 8 },
			radius = 8,
			gap = 10,
		},
		[".member-row-compact"] = {
			padding = { 4, 8 },
			gap = 8,
		},
		[".member-row:hover"] = { background = "list-hover" },
		[".member-row:selected"] = { background = "accent/12" },
		[".member-row-offline"] = { opacity = 0.6 },
		[".member-row-name"] = { weight = "medium" },
		[".member-row-handle"] = { size = "small", color = "muted-foreground" },
		[".member-row-subtext"] = { size = "small", color = "muted-foreground" },
		[".member-row-emoji"] = { size = "small" },
		[".member-row-badge"] = {
			padding = { 1, 5 },
			radius = 4,
			size = "small",
			weight = "semibold",
		},
	},
	example = {
		name = "Maya Lin",
		status = "online",
		color = "#8b7cf6",
		badge = "Admin",
		badge_tone = "accent",
		emoji = "🎨",
		status_text = "Reviewing design tokens",
		selected = true,
	},
	usage = [[local member_row = use "member-row"

member_row {
	name = "Maya Lin", status = "online", color = "#8b7cf6",
	badge = "Admin", emoji = "🎨", status_text = "Reviewing design tokens",
	selected = state.selected == "maya",
	msg = { select = "maya" }, context = { menu = "maya" },
}]],

	build = function(props: Props)
		local compact = props.size == "compact"
		local avatar_size = if compact then "normal" else "large"
		local classes = { "member-row" }
		if compact then
			table.insert(classes, "member-row-compact")
		end
		local dim = props.dim_offline ~= false
		if dim and not props.selected and is_offline(props.status) then
			table.insert(classes, "member-row-offline")
		end

		local avatar_box = ui.row {
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			avatar {
				name = props.name,
				src = props.src,
				color = props.avatar_color,
				size = avatar_size,
				shape = props.avatar_shape or "circle",
				letters = 2,
			},
			props.status ~= nil and ui.row {
				hug = true,
				shrink = false,
				float = { right = -2, bottom = -2 },
				presence_dot {
					status = props.status,
					size = "small",
					ring = true,
					ring_color = props.ring_color,
				},
			},
		}

		local subtext = props.status_text or props.activity
		local has_subtext = subtext ~= nil and subtext ~= "" or (props.emoji ~= nil and props.emoji ~= "")
		local actions: { any } = props.actions or {}

		local name_row = ui.row {
			gap = "small",
			align = "center",
			ui.text {
				props.name,
				class = "member-row-name",
				truncate = true,
				style = if props.color then { color = props.color } else nil,
			},
			props.badge ~= nil and ui.badge {
				props.badge,
				class = "member-row-badge",
				tone = (props.badge_tone or "accent") :: any,
			},
			not has_subtext and props.handle ~= nil and ui.text {
				props.handle,
				class = "member-row-handle",
				truncate = true,
			},
		}

		local detail_row: Element | false = false
		if has_subtext then
			detail_row = ui.row {
				gap = "small",
				align = "center",
				props.emoji ~= nil and props.emoji ~= "" and ui.text { props.emoji, class = "member-row-emoji" },
				subtext ~= nil and subtext ~= "" and ui.text {
					subtext,
					class = "member-row-subtext",
					truncate = true,
				},
			}
		end

		return ui.row {
			class = classes,
			align = "center",
			selected = props.selected == true,
			msg = props.msg,
			context = props.context,
			to = props.to,
			tooltip = props.tooltip,
			avatar_box,
			ui.column {
				grow = true,
				gap = "none",
				name_row,
				detail_row,
			},
			#actions > 0 and ui.row {
				gap = "small",
				align = "center",
				shrink = false,
				table.unpack(actions),
			},
		}
	end,
}
