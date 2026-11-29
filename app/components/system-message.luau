-- A compact muted event row in a message feed: an icon aligned to the message
-- gutter, rich text parts or plain text, an optional timestamp, and an
-- optional inline action (e.g. "Sam joined #design", "Priya pinned a message").

type Part = {
	text: string?,
	strong: boolean?,
	muted: boolean?,
	mono: boolean?,
	tag: string?,
	tone: string?,
	icon: string?,
	msg: any,
}

type Action = {
	label: string,
	msg: any,
	icon: string?,
}

type Props = {
	kind: string?,
	icon: string?,
	tone: string?,
	text: string?,
	parts: { any }?,
	time: string?,
	tooltip: string?,
	action: Action?,
	to: string?,
}

local KINDS: { [string]: { icon: string, tone: string } } = {
	join = { icon = "user-plus", tone = "success" },
	leave = { icon = "log-out", tone = "muted" },
	pin = { icon = "pin", tone = "warning" },
	topic = { icon = "hash", tone = "accent" },
	call = { icon = "headphones", tone = "success" },
	info = { icon = "info", tone = "muted" },
}

local EXAMPLE_PARTS: { any } = {
	{ text = "Priya Shah", strong = true },
	{ text = "pinned a message to", muted = true },
	{ tag = "#design-systems" },
}

local function render_parts(parts: { any }, to: string?): Element
	local runs: { Element } = {}
	for _, entry in parts do
		local part: Part = if type(entry) == "string" then { text = entry } else entry
		local part_to = if part.msg ~= nil then to else nil
		if part.tag then
			local class = { "system-message-tag" }
			if part.tone then
				table.insert(class, "system-message-tag-" .. part.tone)
			end
			table.insert(runs, ui.row {
				class = class,
				shrink = false,
				align = "center",
				msg = part.msg,
				to = part_to,
				ui.text { part.tag, class = "system-message-tag-text" },
			})
		else
			local class = { "system-message-part" }
			if part.strong then
				table.insert(class, "system-message-part-strong")
			end
			if part.muted then
				table.insert(class, "system-message-part-muted")
			end
			if part.mono then
				table.insert(class, "system-message-part-mono")
			end
			if part.msg ~= nil then
				table.insert(class, "system-message-part-link")
			end
			table.insert(runs, ui.row {
				gap = "small",
				align = "center",
				msg = part.msg,
				to = part_to,
				part.icon and ui.icon { name = part.icon :: any, size = "small", class = class },
				ui.text { part.text or "", class = class, size = "small", truncate = true },
			})
		end
	end
	return ui.row { class = "system-message-parts", align = "center", wrap = true, table.unpack(runs) }
end

return component {
	title = "System Message",
	category = "Messaging",
	icon = "info",
	description = "A compact muted event row with an icon, rich inline parts or plain text, a timestamp, and an optional action.",
	when = "In-feed channel events: someone joined or left, a message was pinned, the topic changed, or a huddle/call started. Aligns with `message-row`'s left gutter. For authored messages use `message-row`; for day breaks use `date-divider`.",
	props = {
		["kind"] = "shorthand preset: \"join\", \"leave\", \"pin\", \"topic\", \"call\", or \"info\" (default)",
		["icon"] = "icon name overriding `kind`'s default",
		["tone"] = "icon tint: \"muted\" (default), \"accent\", \"success\", \"warning\", or \"danger\"",
		["text"] = "plain event text (used when `parts` is omitted)",
		["parts"] = "inline runs for mixed emphasis and tags (strings or `{ text, strong?, muted?, mono?, icon?, msg? }` or `{ tag, tone?, msg? }`)",
		["time"] = "short timestamp shown at the end (e.g. \"2:14 PM\")",
		["tooltip"] = "full timestamp shown under the pointer",
		["action"] = "optional inline button `{ label, msg, icon? }` (e.g. \"View pinned\" or \"Join call\")",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".system-message"] = { padding = { 4, 12 }, gap = 12 },
		[".system-message-icon"] = { color = "muted-foreground" },
		[".system-message-icon-accent"] = { color = "accent" },
		[".system-message-icon-success"] = { color = "success" },
		[".system-message-icon-warning"] = { color = "warning" },
		[".system-message-icon-danger"] = { color = "danger" },
		[".system-message-text"] = { size = "small", color = "muted-foreground" },
		[".system-message-parts"] = { gap = 5 },
		[".system-message-part"] = { size = "small", color = "foreground" },
		[".system-message-part-strong"] = { weight = "medium", color = "foreground" },
		[".system-message-part-muted"] = { color = "muted-foreground" },
		[".system-message-part-mono"] = { font = "mono" },
		[".system-message-part-link:hover"] = { color = "accent" },
		[".system-message-tag"] = {
			padding = { 1, 7 },
			radius = 6,
			border = "all",
			border_color = "border",
			background = "background",
		},
		[".system-message-tag-text"] = { size = "small", weight = "medium" },
		[".system-message-tag-accent"] = { border_color = "accent/40", background = "accent/8", color = "accent" },
		[".system-message-tag-success"] = { border_color = "success/40", background = "success/8", color = "success" },
		[".system-message-tag-warning"] = { border_color = "warning/40", background = "warning/8", color = "warning" },
		[".system-message-tag-danger"] = { border_color = "danger/40", background = "danger/8", color = "danger" },
		[".system-message-time"] = { size = "small", color = "muted-foreground/75" },
	},
	example = {
		kind = "pin",
		parts = EXAMPLE_PARTS,
		time = "2:14 PM",
		action = { label = "View", msg = "view-pinned" },
	},
	usage = [[local system_message = use "system-message"

system_message {
	kind = "join",
	parts = { { text = "Sam Lee", strong = true }, { text = "joined the channel", muted = true } },
	time = "9:02 AM",
}
system_message { kind = "call", text = "Alex started a huddle", time = "2:15 PM", action = { label = "Join", msg = "join-call" } }]],

	build = function(props: Props)
		local preset = if props.kind then KINDS[props.kind] else nil
		local icon_name = props.icon or (if preset then preset.icon else "info")
		local tone = props.tone or (if preset then preset.tone else "muted")

		local icon_class = { "system-message-icon" }
		if tone ~= "muted" and tone ~= "normal" then
			table.insert(icon_class, `system-message-icon-{tone}`)
		end

		local content = if props.parts and #props.parts > 0
			then render_parts(props.parts, props.to)
			else ui.text { props.text or "", class = "system-message-text", wrap = true }

		return ui.row {
			class = "system-message",
			align = "center",
			shrink = false,
			ui.row {
				width = 36,
				justify = "center",
				align = "center",
				shrink = false,
				ui.icon { name = icon_name :: any, size = "small", class = icon_class },
			},
			ui.row {
				grow = true,
				align = "center",
				gap = "small",
				wrap = true,
				content,
				props.time ~= nil and ui.text {
					props.time,
					class = "system-message-time",
					tooltip = props.tooltip,
				},
			},
			props.action ~= nil and ui.button {
				props.action.label,
				icon = props.action.icon :: any,
				variant = "ghost",
				small = true,
				msg = props.action.msg,
				to = if props.action.msg ~= nil then props.to else nil,
			},
		}
	end,
}
