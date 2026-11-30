-- Compact inline styled pill for `@user`, `@here`/`@channel` broadcasts,
-- `#channel-name` references, or message permalinks, with optional
-- self-mention highlight, icon/avatar, click message, and tooltip.

type Props = {
	kind: string?,
	label: string,
	highlight: boolean?,
	icon: string?,
	avatar: string?,
	prefix: boolean?,
	msg: any,
	tooltip: string?,
	to: string?,
}

local KINDS: { [string]: boolean } = {
	user = true,
	channel = true,
	broadcast = true,
	link = true,
}

local function format_label(kind: string, label: string, show_prefix: boolean): string
	if not show_prefix then
		return label
	end
	if kind == "user" or kind == "broadcast" then
		if string.sub(label, 1, 1) == "@" then
			return label
		end
		return "@" .. label
	elseif kind == "channel" then
		if string.sub(label, 1, 1) == "#" then
			return label
		end
		return "#" .. label
	end
	return label
end

return component {
	title = "Mention Chip",
	category = "Data",
	icon = "at-sign",
	description = "Compact inline styled pill for @user, @here/@channel broadcasts, #channel links, or message permalinks, with optional self-mention highlight.",
	when = "Inline references to people, channels, broadcasts, or message links inside a message, thread header, or activity row. For general status or category tags use `pill`; for editable filter chips use `chips`.",
	props = {
		["kind"] = "\"user\" (default) | \"channel\" | \"broadcast\" | \"link\"",
		["label"] = "display text (leading @ or # is added automatically unless already present or `prefix = false`)",
		["highlight"] = "true applies a warm self-mention tint",
		["icon"] = "optional icon before the label (defaults to \"link\" for kind = \"link\")",
		["avatar"] = "optional image path shown as a 14x14 round avatar before the label",
		["prefix"] = "false omits the automatic @ / # prefix (default true)",
		["msg"] = "message sent when clicked",
		["tooltip"] = "text shown under the pointer",
		["to"] = "mod to send `msg` to, if not the drawing one",
	},
	styles = {
		[".mention-chip"] = {
			radius = 5,
			padding = { 1, 6 },
			gap = 4,
			background = "accent/14",
			color = "accent",
		},
		[".mention-chip:hover"] = { background = "accent/24" },
		[".mention-chip-channel"] = { background = "accent/12", color = "accent" },
		[".mention-chip-channel:hover"] = { background = "accent/22" },
		[".mention-chip-broadcast"] = { background = "warning/18", color = "warning" },
		[".mention-chip-broadcast:hover"] = { background = "warning/28" },
		[".mention-chip-link"] = {
			background = "secondary",
			color = "accent",
			border = "all",
			border_color = "border",
		},
		[".mention-chip-link:hover"] = { border_color = "accent/50", background = "accent/10" },
		[".mention-chip-highlight"] = {
			background = "warning/22",
			color = "warning",
			border = "all",
			border_color = "warning/45",
		},
		[".mention-chip-highlight:hover"] = { background = "warning/32" },
		[".mention-chip-avatar"] = { radius = 999, background = "accent/25" },
		[".mention-chip-label"] = { size = "small", weight = "medium" },
		[".mention-chip-label-strong"] = { size = "small", weight = "semibold" },
	},
	example = {
		kind = "user",
		label = "elena",
		highlight = true,
		msg = { open_user = "elena" },
		tooltip = "Elena Vance · Design Systems",
	},
	usage = [[local mention_chip = use "mention-chip"

ui.row { gap = "small", align = "center", wrap = true,
	mention_chip { kind = "user", label = "maya", msg = { profile = "maya" } },
	mention_chip { kind = "user", label = "you", highlight = true, msg = { profile = "me" } },
	mention_chip { kind = "broadcast", label = "here", msg = { info = "here" } },
	mention_chip { kind = "channel", label = "design-systems", msg = { channel = "design-systems" } },
	mention_chip { kind = "link", label = "#releases · Yesterday", msg = { jump = "msg-42" } },
}]],

	build = function(props: Props)
		local kind = if props.kind and KINDS[props.kind] then props.kind else "user"
		local classes = { "mention-chip" }
		if kind ~= "user" then
			table.insert(classes, `mention-chip-{kind}`)
		end
		if props.highlight then
			table.insert(classes, "mention-chip-highlight")
		end

		local icon_name: string? = props.icon
		if icon_name == nil and kind == "link" and props.avatar == nil then
			icon_name = "link"
		end

		local text = format_label(kind, props.label, props.prefix ~= false)
		local strong = props.highlight == true or kind == "broadcast"

		return ui.row {
			class = classes,
			align = "center",
			hug = true,
			shrink = false,
			msg = props.msg,
			to = props.to,
			tooltip = props.tooltip,
			cursor = if props.msg ~= nil then "pointer" else nil,
			props.avatar and ui.image {
				src = props.avatar,
				width = 14,
				height = 14,
				fit = "cover",
				class = "mention-chip-avatar",
			},
			(not props.avatar and icon_name) and ui.icon { name = icon_name :: any, size = "small" },
			ui.text {
				text,
				class = if strong then "mention-chip-label-strong" else "mention-chip-label",
			},
		}
	end,
}
