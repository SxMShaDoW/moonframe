-- A floating pill or banner for scrolled message feeds:
--   - bottom mode (default): "3 new messages · Jump to present ↓"
--   - top unread banner mode: "12 unread messages since 2:14 PM" + "Mark as read"

type Props = {
	mode: string?,
	count: number?,
	since: string?,
	label: string?,
	jump: any,
	msg: any,
	jump_label: string?,
	mark_read: any,
	mark_read_label: string?,
	dismiss: any,
	floating: boolean?,
	to: string?,
}

local function plural(count: number, singular: string, many: string): string
	return if count == 1 then `1 {singular}` else `{count} {many}`
end

return component {
	title = "Jump to Present",
	category = "Messaging",
	icon = "arrow-down",
	description = "A floating pill or banner for scrolled message feeds: bottom \"Jump to present\" pill with new-message count, or top unread banner with \"Mark as read\".",
	when = "Over a scrolled message feed (`at_end = false` on a `ui.column { scroll = true }`) to jump back to live messages, or pinned to the top of a channel to announce unread messages and mark them read. For an inline unread line inside the feed use `date-divider` with `unread = true`.",
	props = {
		["mode"] = "\"bottom\" (default, floating pill) or \"top\" (unread banner bar)",
		["count"] = "number of new or unread messages",
		["since"] = "timestamp for top mode (e.g. \"2:14 PM\" -> \"12 unread messages since 2:14 PM\")",
		["label"] = "custom text instead of the generated count message",
		["jump"] = "message sent when clicked to jump to the latest or first unread message",
		["msg"] = "alias for `jump`",
		["jump_label"] = "action text in bottom mode (default \"Jump to present\")",
		["mark_read"] = "message for the \"Mark as read\" action (shown in top mode or whenever set)",
		["mark_read_label"] = "label for the mark-read action (default \"Mark as read\")",
		["dismiss"] = "optional message for a close × button",
		["floating"] = "float over the parent container (`bottom` or `top` inset) instead of sitting inline",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".jump-to-present"] = {
			gap = 8,
			padding = { 6, 14 },
			radius = 999,
			background = "card",
			border = "all",
			border_color = "border",
			color = "foreground",
			shadow = "medium",
		},
		[".jump-to-present:hover"] = { background = "list-hover", border_color = "accent/60" },
		[".jump-to-present-unread"] = { border_color = "accent/55" },
		[".jump-to-present-count"] = { size = "small", weight = "semibold", color = "accent" },
		[".jump-to-present-sep"] = { size = "small", color = "muted-foreground" },
		[".jump-to-present-label"] = { size = "small", weight = "medium" },
		[".jump-to-present-icon"] = { color = "muted-foreground" },
		[".jump-to-present-bottom-action"] = {
			gap = 4,
			padding = { 2, 8 },
			radius = 999,
			background = "accent/12",
			color = "accent",
		},
		[".jump-to-present-bottom-action:hover"] = { background = "accent/20" },
		[".jump-to-present-bottom-action-text"] = { size = "small", weight = "medium", color = "accent" },
		[".jump-to-present-bottom-close"] = { padding = 3, radius = 999, color = "muted-foreground" },
		[".jump-to-present-bottom-close:hover"] = { background = "list-hover", color = "foreground" },
		[".jump-to-present-top"] = {
			gap = 10,
			padding = { 6, 12 },
			radius = 8,
			background = "accent",
			color = "accent-foreground",
			shadow = "small",
		},
		[".jump-to-present-top-main"] = { gap = 8 },
		[".jump-to-present-top-text"] = { size = "small", weight = "semibold", color = "accent-foreground" },
		[".jump-to-present-top-action"] = {
			gap = 4,
			padding = { 3, 8 },
			radius = 6,
			background = "accent-foreground/15",
			color = "accent-foreground",
		},
		[".jump-to-present-top-action:hover"] = { background = "accent-foreground/25" },
		[".jump-to-present-top-action-text"] = { size = "small", weight = "medium", color = "accent-foreground" },
		[".jump-to-present-close"] = { padding = 3, radius = 6, color = "accent-foreground/80" },
		[".jump-to-present-close:hover"] = { background = "accent-foreground/20", color = "accent-foreground" },
	},
	example = {
		mode = "bottom",
		count = 3,
		jump = "jump-present",
	},
	usage = [[local jump_to_present = use "jump-to-present"

jump_to_present { count = state.new_count, jump = "jump-present", floating = true }
jump_to_present { mode = "top", count = 12, since = "2:14 PM", jump = "jump-unread", mark_read = "mark-read" }]],

	build = function(props: Props)
		local jump = if props.jump ~= nil then props.jump else props.msg
		local count = math.max(0, math.floor(props.count or 0))
		local is_top = props.mode == "top"

		if is_top then
			local base = if count > 0 then plural(count, "unread message", "unread messages") else "Unread messages"
			local fallback = if props.since then `{base} since {props.since}` else base
			local text: string = props.label or fallback
			return ui.row {
				class = "jump-to-present-top",
				align = "center",
				shrink = false,
				float = if props.floating then { top = 8, left = 12, right = 12 } else nil,
				ui.row {
					class = "jump-to-present-top-main",
					grow = true,
					align = "center",
					msg = jump,
					to = if jump ~= nil then props.to else nil,
					ui.icon { name = "bell", size = "small" },
					ui.text { text, class = "jump-to-present-top-text", truncate = true },
				},
				props.mark_read ~= nil and ui.row {
					class = "jump-to-present-top-action",
					align = "center",
					hug = true,
					shrink = false,
					msg = props.mark_read,
					to = props.to,
					ui.icon { name = "check", size = "small" },
					ui.text { props.mark_read_label or "Mark as read", class = "jump-to-present-top-action-text" },
				},
				props.dismiss ~= nil and ui.row {
					class = "jump-to-present-close",
					align = "center",
					justify = "center",
					shrink = false,
					msg = props.dismiss,
					to = props.to,
					tooltip = "Dismiss",
					ui.icon { name = "close", size = "small" },
				},
			}
		end

		local jump_label = props.jump_label or "Jump to present"
		local class = if count > 0 then { "jump-to-present", "jump-to-present-unread" } else "jump-to-present"
		local pill = ui.row {
			class = class,
			align = "center",
			hug = true,
			shrink = false,
			msg = jump,
			to = if jump ~= nil then props.to else nil,
			if props.label ~= nil
				then ui.text { props.label, class = "jump-to-present-label" }
				else (count > 0 and ui.text { plural(count, "new message", "new messages"), class = "jump-to-present-count" }),
			props.label == nil and count > 0 and ui.text { "·", class = "jump-to-present-sep" },
			props.label == nil and ui.text { jump_label, class = "jump-to-present-label" },
			ui.icon { name = "arrow-down", size = "small", class = "jump-to-present-icon" },
			props.mark_read ~= nil and ui.row {
				class = "jump-to-present-bottom-action",
				align = "center",
				hug = true,
				shrink = false,
				msg = props.mark_read,
				to = props.to,
				ui.icon { name = "check", size = "small" },
				ui.text { props.mark_read_label or "Mark as read", class = "jump-to-present-bottom-action-text" },
			},
			props.dismiss ~= nil and ui.row {
				class = "jump-to-present-bottom-close",
				align = "center",
				justify = "center",
				shrink = false,
				msg = props.dismiss,
				to = props.to,
				tooltip = "Dismiss",
				ui.icon { name = "close", size = "small" },
			},
		}
		if props.floating then
			return ui.row {
				float = { bottom = 12, left = 0, right = 0 },
				justify = "center",
				pill,
			}
		end
		return pill
	end,
}
