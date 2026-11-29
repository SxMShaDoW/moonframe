-- An agent's state or a chat member's presence as a small dot: working
-- (yellow), blocked (red), done (teal), idle (a hollow green ring), unknown
-- (a smaller grey dot), or chat presence: online (green), away (yellow),
-- dnd (red with a bar) and offline (hollow grey ring).
-- `spin` turns working into a loader; `chip` shows a labelled pill instead,
-- "Needs you" when blocked.

type Props = {
	status: string?,
	size: string?,
	spin: boolean?,
	chip: boolean?,
	label: string?,
	tooltip: string?,
}

local LABELS = {
	working = "Working",
	blocked = "Needs you",
	done = "Done",
	idle = "Idle",
	unknown = "Unknown",
	online = "Online",
	away = "Away",
	dnd = "Do not disturb",
	offline = "Offline",
}

-- Dot diameters by size, the unknown dot two pixels smaller.
local DIAMETER = { small = 6, normal = 8, large = 10 }

local function dot(status: string, size: string)
	local diameter = DIAMETER[size] or 8
	if status == "unknown" then
		diameter -= 2
	end
	return ui.row {
		class = { "status-dot", `status-dot-{status}` },
		width = diameter,
		height = diameter,
		align = "center",
		justify = "center",
		status == "dnd" and ui.row {
			class = "status-dot-dnd-bar",
			width = math.max(3, math.floor(diameter * 0.5)),
			height = if diameter >= 10 then 2 else 1,
		},
	}
end

return component {
	title = "Status Dot",
	category = "Status",
	icon = "circle-check",
	description = "An agent's state (working, blocked, done, idle, unknown) or chat presence (online, away, dnd, offline) as a coloured dot; spins or becomes a labelled pill.",
	when = "Show the state of an agent, job or session, or a chat member's presence, beside its name: in sidebar rows, tabs, direct-message lists and headers. Use `chip = true` where the state must catch the eye (a blocked agent or Do not disturb). For a count use `count-bubble`; for a PR's state use `pr-badge`; for CI results use `checks`.",
	props = {
		["status"] = "agent state (working | blocked | done | idle | unknown) or chat presence (online | away | dnd | offline); default unknown",
		["size"] = "small | normal | large (dot diameter 6, 8, 10)",
		["spin"] = "when working, show a spinning loader instead of the dot",
		["chip"] = "show a pill with the dot and a label (\"Needs you\" when blocked, \"Do not disturb\" when dnd)",
		["label"] = "the chip's text instead of the default for the status",
		["tooltip"] = "text under the pointer",
	},
	styles = {
		[".status-dot"] = { radius = 999 },
		[".status-dot-working"] = { background = "warning" },
		[".status-dot-blocked"] = { background = "danger" },
		[".status-dot-done"] = { background = "success" },
		[".status-dot-idle"] = { border = "all", border_color = "success" },
		[".status-dot-unknown"] = { background = "muted-foreground/60" },
		[".status-dot-online"] = { background = "success" },
		[".status-dot-away"] = { background = "warning" },
		[".status-dot-dnd"] = { background = "danger" },
		[".status-dot-dnd-bar"] = { background = "background", radius = 999 },
		[".status-dot-offline"] = { border = "all", border_color = "muted-foreground" },
		[".status-dot-spin"] = { color = "warning", size = "small" },
		[".status-dot-chip"] = {
			radius = 999,
			padding = { 1, 8 },
			gap = 5,
			background = "muted-foreground/12",
			color = "muted-foreground",
		},
		[".status-dot-chip-label"] = { size = "small", weight = "medium" },
		[".status-dot-chip-working"] = { background = "warning/15", color = "warning" },
		[".status-dot-chip-blocked"] = { background = "danger/15", color = "danger" },
		[".status-dot-chip-done"] = { background = "success/15", color = "success" },
		[".status-dot-chip-idle"] = { background = "success/10", color = "success" },
		[".status-dot-chip-online"] = { background = "success/15", color = "success" },
		[".status-dot-chip-away"] = { background = "warning/15", color = "warning" },
		[".status-dot-chip-dnd"] = { background = "danger/15", color = "danger" },
		[".status-dot-chip-offline"] = { background = "muted-foreground/12", color = "muted-foreground" },
	},
	example = { status = "blocked", chip = true },
	usage = [[local status_dot = use "status-dot"

ui.row { align = "center", gap = "normal",
	status_dot { status = "working", spin = true },
	status_dot { status = "blocked" },
	status_dot { status = "done" },
	status_dot { status = "idle" },
	status_dot { status = "online" },
	status_dot { status = "away" },
	status_dot { status = "dnd", chip = true },
	status_dot { status = "offline" },
}]],

	build = function(props: Props)
		local status = props.status or "unknown"
		if LABELS[status] == nil then
			status = "unknown"
		end
		local size = props.size or "normal"
		local mark = if props.spin and status == "working"
			then ui.icon { name = "loader-circle", spin = true, class = "status-dot-spin" }
			else dot(status, size)
		if props.chip then
			return ui.row {
				class = { "status-dot-chip", `status-dot-chip-{status}` },
				hug = true,
				shrink = false,
				align = "center",
				tooltip = props.tooltip,
				mark,
				ui.text { props.label or LABELS[status], class = "status-dot-chip-label" },
			}
		end
		return ui.row {
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			tooltip = props.tooltip,
			mark,
		}
	end,
}
