-- A horizontal rule with a pill or tag for a day break ("Today", "Yesterday",
-- "Nov 24") or an unread marker line ("New" / "Unread") in a message feed.

type Props = {
	label: string?,
	unread: boolean?,
	tone: string?,
	pill: boolean?,
	align: string?,
	msg: any,
	to: string?,
}

return component {
	title = "Date Divider",
	category = "Messaging",
	icon = "calendar",
	description = "A horizontal divider rule with a centered pill for day breaks (\"Today\", \"Nov 24\") or a red unread marker line (\"New\").",
	when = "Separate messages by day in a feed or mark the boundary where unread messages begin (`unread = true`). For a plain line with no label use `ui.divider()`; for a collapsible group header use `group-header`.",
	props = {
		["label"] = "divider text (default \"New\" when `unread`, else \"Today\")",
		["unread"] = "draw the red unread marker line and pill",
		["tone"] = "\"normal\" (default), \"muted\", \"accent\", or \"danger\" (default when `unread`)",
		["pill"] = "draw the label inside a rounded pill (default true)",
		["align"] = "\"center\" (default) or \"end\" (right-aligned tag on the rule, e.g. \"New\")",
		["msg"] = "optional message sent when the label pill is clicked (e.g. jump to date)",
		["to"] = "mod to send `msg` to, if not the drawing one",
	},
	styles = {
		[".date-divider"] = { padding = { 8, 12 }, gap = 10 },
		[".date-divider-line"] = { background = "border" },
		[".date-divider-line-accent"] = { background = "accent/55" },
		[".date-divider-line-danger"] = { background = "danger/70" },
		[".date-divider-pill"] = {
			radius = 999,
			padding = { 2, 12 },
			border = "all",
			border_color = "border",
			background = "background",
			color = "muted-foreground",
		},
		[".date-divider-pill-clickable:hover"] = { border_color = "muted-foreground/50", color = "foreground" },
		[".date-divider-pill-accent"] = { background = "accent/12", border_color = "accent/45", color = "accent" },
		[".date-divider-pill-danger"] = { background = "danger", border_color = "danger", color = "#ffffff" },
		[".date-divider-plain"] = { padding = { 0, 4 }, color = "muted-foreground" },
		[".date-divider-plain-accent"] = { color = "accent" },
		[".date-divider-plain-danger"] = { color = "danger" },
		[".date-divider-label"] = { size = "small", weight = "semibold" },
		[".date-divider-label-unread"] = { size = "small", weight = "bold", case = "upper" },
	},
	example = { label = "Today" },
	usage = [[local date_divider = use "date-divider"

date_divider { label = "Yesterday" }
date_divider { label = "Today", msg = "pick-date" }
date_divider { unread = true, label = "New", align = "end" }]],

	build = function(props: Props)
		local unread = props.unread == true
		local tone = props.tone or (if unread then "danger" else "normal")
		local label = props.label or (if unread then "New" else "Today")
		local is_pill = props.pill ~= false
		local at_end = props.align == "end"

		local line_class = { "date-divider-line" }
		if tone == "danger" then
			table.insert(line_class, "date-divider-line-danger")
		elseif tone == "accent" then
			table.insert(line_class, "date-divider-line-accent")
		end

		local badge_class = if is_pill then { "date-divider-pill" } else { "date-divider-plain" }
		if tone == "danger" then
			table.insert(badge_class, if is_pill then "date-divider-pill-danger" else "date-divider-plain-danger")
		elseif tone == "accent" then
			table.insert(badge_class, if is_pill then "date-divider-pill-accent" else "date-divider-plain-accent")
		end
		if props.msg ~= nil and is_pill and tone ~= "danger" then
			table.insert(badge_class, "date-divider-pill-clickable")
		end

		local tag = ui.row {
			class = badge_class,
			align = "center",
			hug = true,
			shrink = false,
			msg = props.msg,
			to = if props.msg ~= nil then props.to else nil,
			ui.text {
				label,
				class = if unread then "date-divider-label-unread" else "date-divider-label",
			},
		}

		return ui.row {
			class = "date-divider",
			align = "center",
			shrink = false,
			ui.row { class = line_class, grow = true, height = 1 },
			tag,
			not at_end and ui.row { class = line_class, grow = true, height = 1 },
		}
	end,
}
