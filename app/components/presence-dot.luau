-- A chat presence indicator: online (green), away/idle (amber), dnd (red with
-- an inner dash), offline/invisible (hollow grey ring), in-call (accent) and
-- presenting (danger with an inner dot). Supports an avatar cutout `ring`,
-- inline `label`, `chip` pill mode, and optional custom status `emoji` + `text`.

type Props = {
	status: string?,
	size: string?,
	ring: boolean?,
	ring_color: string?,
	chip: boolean?,
	label: string?,
	emoji: string?,
	text: string?,
	tooltip: string?,
}

local LABELS: { [string]: string } = {
	online = "Online",
	away = "Away",
	idle = "Idle",
	dnd = "Do Not Disturb",
	offline = "Offline",
	invisible = "Invisible",
	["in-call"] = "In a call",
	presenting = "Presenting",
}

local CANONICAL: { [string]: string } = {
	online = "online",
	away = "away",
	idle = "away",
	dnd = "dnd",
	offline = "offline",
	invisible = "offline",
	["in-call"] = "in-call",
	presenting = "presenting",
}

local SIZES: { [string]: { dot: number, bar: number, inner: number } } = {
	small = { dot = 8, bar = 4, inner = 3 },
	normal = { dot = 10, bar = 6, inner = 4 },
	large = { dot = 12, bar = 7, inner = 4 },
}

local function normalize(status: string?): (string, string)
	local raw = status or "offline"
	if LABELS[raw] == nil then
		return "offline", "offline"
	end
	return raw, CANONICAL[raw]
end

local function build_dot(canonical: string, size: string, ring: boolean?, ring_color: string?)
	local spec = SIZES[size] or SIZES.normal
	local inner: Element | false = false
	if canonical == "dnd" then
		inner = ui.row {
			class = "presence-dot-dnd-bar",
			width = spec.bar,
			height = 2,
			shrink = false,
		}
	elseif canonical == "presenting" then
		inner = ui.row {
			class = "presence-dot-presenting-core",
			width = spec.inner,
			height = spec.inner,
			shrink = false,
		}
	elseif canonical == "in-call" then
		inner = ui.row {
			class = "presence-dot-call-core",
			width = spec.inner,
			height = spec.inner,
			shrink = false,
		}
	end

	local dot = ui.row {
		class = { "presence-dot", `presence-dot-{canonical}` },
		width = spec.dot,
		height = spec.dot,
		shrink = false,
		align = "center",
		justify = "center",
		inner,
	}

	if ring then
		return ui.row {
			class = "presence-dot-ring",
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			style = if ring_color then { background = ring_color } else nil,
			dot,
		}
	end
	return dot
end

return component {
	title = "Presence Dot",
	category = "Status",
	icon = "circle-dot",
	description = "A chat presence indicator (online, away, dnd with inner bar, offline ring, in-call, presenting) with optional avatar cutout ring, pill chip, and custom status emoji + text.",
	when = "Show a person's live availability in chat: overlaid on an `avatar` with `ring = true`, beside a name with `label`, or as a status pill with `chip = true` and optional custom `emoji` + `text`. For coding-agent states use `status-dot`.",
	props = {
		["status"] = "online | away | idle | dnd | offline | invisible | in-call | presenting (default offline)",
		["size"] = "small | normal | large (dot diameter 8, 10, 12 px)",
		["ring"] = "true adds a background-coloured cutout ring for overlaying on an avatar",
		["ring_color"] = "surface colour for the ring cutout (default \"background\"; e.g. \"sidebar\" or \"card\")",
		["chip"] = "true draws a tinted pill containing the dot and status text (or custom emoji + text)",
		["label"] = "status text shown beside the dot, or overriding the chip's default label",
		["emoji"] = "optional custom status emoji shown beside the dot",
		["text"] = "optional custom status text shown beside the dot or in the chip",
		["tooltip"] = "text shown under the pointer",
	},
	styles = {
		[".presence-dot"] = { radius = 999 },
		[".presence-dot-online"] = { background = "success" },
		[".presence-dot-away"] = { background = "warning" },
		[".presence-dot-dnd"] = { background = "danger" },
		[".presence-dot-dnd-bar"] = { background = "background", radius = 999 },
		[".presence-dot-offline"] = {
			background = "background",
			border = "all",
			border_color = "muted-foreground/70",
		},
		[".presence-dot-in-call"] = { background = "accent" },
		[".presence-dot-call-core"] = { background = "background", radius = 999 },
		[".presence-dot-presenting"] = { background = "danger" },
		[".presence-dot-presenting-core"] = { background = "background", radius = 2 },
		[".presence-dot-ring"] = {
			background = "background",
			padding = 2,
			radius = 999,
		},
		[".presence-dot-inline"] = { gap = 6 },
		[".presence-dot-label"] = { size = "small", color = "muted-foreground" },
		[".presence-dot-emoji"] = { size = "small" },
		[".presence-dot-chip"] = {
			radius = 999,
			padding = { 2, 8 },
			gap = 6,
			background = "muted-foreground/12",
			color = "muted-foreground",
		},
		[".presence-dot-chip-label"] = { size = "small", weight = "medium" },
		[".presence-dot-chip-online"] = { background = "success/15", color = "success" },
		[".presence-dot-chip-away"] = { background = "warning/15", color = "warning" },
		[".presence-dot-chip-dnd"] = { background = "danger/15", color = "danger" },
		[".presence-dot-chip-offline"] = { background = "muted-foreground/12", color = "muted-foreground" },
		[".presence-dot-chip-in-call"] = { background = "accent/15", color = "accent" },
		[".presence-dot-chip-presenting"] = { background = "danger/15", color = "danger" },
	},
	example = { status = "online", chip = true, emoji = "🎧", text = "Deep work" },
	usage = [[local presence_dot = use "presence-dot"

ui.row { align = "center", gap = "normal",
	presence_dot { status = "online" },
	presence_dot { status = "away" },
	presence_dot { status = "dnd" },
	presence_dot { status = "offline" },
	presence_dot { status = "in-call", chip = true },
	presence_dot { status = "online", chip = true, emoji = "🎧", text = "Focus time" },
}]],

	build = function(props: Props)
		local raw, canonical = normalize(props.status)
		local size = props.size or "normal"
		local dot = build_dot(canonical, size, props.ring, props.ring_color)
		local display_text = props.text or props.label

		if props.chip then
			local caption = display_text or LABELS[raw]
			return ui.row {
				class = { "presence-dot-chip", `presence-dot-chip-{canonical}` },
				hug = true,
				shrink = false,
				align = "center",
				tooltip = props.tooltip,
				dot,
				props.emoji ~= nil and props.emoji ~= "" and ui.text { props.emoji, class = "presence-dot-emoji" },
				ui.text { caption, class = "presence-dot-chip-label", truncate = true },
			}
		end

		if display_text ~= nil or (props.emoji ~= nil and props.emoji ~= "") then
			return ui.row {
				class = "presence-dot-inline",
				hug = true,
				shrink = false,
				align = "center",
				tooltip = props.tooltip,
				dot,
				props.emoji ~= nil and props.emoji ~= "" and ui.text { props.emoji, class = "presence-dot-emoji" },
				display_text ~= nil and ui.text { display_text, class = "presence-dot-label", truncate = true },
			}
		end

		return ui.row {
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			tooltip = props.tooltip,
			dot,
		}
	end,
}
