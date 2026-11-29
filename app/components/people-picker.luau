-- A multi-select people & group picker for chat (inspired by `recipient-field`):
-- removable chips with mini-avatars, a live search field, a keyboard-navigable
-- suggestion popover showing avatar + presence-dot + name + handle/role and
-- selected checkmarks, and an optional `max` selection limit.

local avatar = use "avatar"
local presence_dot = use "presence-dot"

type Person = {
	id: string?,
	name: string,
	handle: string?,
	role: string?,
	detail: string?,
	src: string?,
	avatar_color: string?,
	status: string?,
	kind: string?,
	members: number?,
}

type Props = {
	label: string?,
	selected: { Person }?,
	id: string?,
	value: string?,
	placeholder: string?,
	change: any,
	submit: any,
	focus: boolean?,
	keys: { [string]: any }?,
	suggestions: { Person }?,
	highlighted: number?,
	open: boolean?,
	pick: string?,
	remove: string?,
	dismiss: any,
	max: number?,
	show_selected: boolean?,
	trailing: { any }?,
	width: number?,
	grow: boolean?,
	to: string?,
}

local function person_key(person: Person): string
	return person.id or person.handle or person.name
end

local function is_group(person: Person): boolean
	return person.kind == "group" or person.members ~= nil
end

local function group_badge(size: number): Element
	return ui.row {
		class = "people-picker-group-icon",
		width = size,
		height = size,
		shrink = false,
		align = "center",
		justify = "center",
		ui.icon { name = "users", size = "small" },
	}
end

local EXAMPLE_SELECTED: { any } = {
	{ id = "maya", name = "Maya Lin", handle = "@maya", status = "online" },
	{ id = "design", name = "Design Team", kind = "group", members = 6 },
}

local EXAMPLE_SUGGESTIONS: { any } = {
	{ id = "maya", name = "Maya Lin", handle = "@maya", role = "Admin", status = "online" },
	{ id = "sam", name = "Sam Okafor", handle = "@sam", role = "Engineering", status = "in-call" },
	{ id = "priya", name = "Priya Patel", handle = "@priya", role = "Product", status = "away" },
	{ id = "platform", name = "Platform Eng", kind = "group", members = 12 },
}

return component {
	title = "People Picker",
	category = "Forms",
	icon = "users",
	description = "A multi-select people and group picker: removable chips with mini-avatars, live search input, keyboard-navigable suggestion popover with presence dots, handles/roles, selected checkmarks and optional max limit.",
	when = "Start a group DM, invite teammates to a channel, or assign reviewers by chat user or group. For email addresses use `recipient-field`; for inline `@` mentions inside text use `mention-field`.",
	props = {
		["label"] = "optional leading label (e.g. \"To\" or \"Invite\")",
		["selected"] = "chosen people/groups rendered as removable chips: `{ id?, name, handle?, src?, avatar_color?, status?, kind?, members? }`",
		["id"] = "input id keeping typed text across renders (default \"people-picker\")",
		["value"] = "controlled search query text; reset to \"\" after picking",
		["placeholder"] = "placeholder shown while empty (default \"Search people or groups…\")",
		["change"] = "message sent on each edit, with `value`",
		["submit"] = "message sent on Enter, with `value`",
		["focus"] = "take keyboard focus when it appears",
		["keys"] = "keybindings while typing, e.g. `{ up = \"up\", down = \"down\", tab = \"add\", escape = \"close\" }`",
		["suggestions"] = "matching people/groups shown in the popover: `{ id?, name, handle?, role?, detail?, src?, status?, kind?, members? }`",
		["highlighted"] = "1-based index of the keyboard-highlighted suggestion",
		["open"] = "explicitly force the suggestions popover closed (`false`) or open when suggestions exist (default true)",
		["pick"] = "message key sent when a suggestion is clicked (default \"pick\": `{ pick = id }`)",
		["remove"] = "message key sent when a chip's × is clicked (default \"remove\": `{ remove = id }`)",
		["dismiss"] = "message sent on a click outside the suggestions popover",
		["max"] = "optional maximum number of selections; shows a counter and prevents adding beyond the limit",
		["show_selected"] = "show checkmarks on already-selected suggestions (default true)",
		["trailing"] = "optional elements at the right end of the input bar",
		["width"] = "suggestions popover width in pixels (default 320)",
		["grow"] = "fill the parent's width",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".people-picker"] = {
			background = "background",
			border = "all",
			border_color = "border",
			radius = 10,
			padding = { 6, 10 },
			gap = 6,
		},
		[".people-picker-label"] = {
			size = "small",
			weight = "medium",
			color = "muted-foreground",
			padding = { 0, 4, 0, 0 },
		},
		[".people-picker-chip"] = {
			background = "secondary",
			border = "all",
			border_color = "border",
			radius = 999,
			padding = { 2, 6, 2, 3 },
			gap = 6,
		},
		[".people-picker-chip-name"] = {
			size = "small",
			weight = "medium",
		},
		[".people-picker-remove"] = {
			radius = 999,
			padding = 2,
			color = "muted-foreground",
		},
		[".people-picker-remove:hover"] = {
			background = "foreground/10",
			color = "foreground",
		},
		[".people-picker-input"] = {
			background = "#00000000",
			border = "none",
			shadow = "none",
			padding = { 2, 0 },
		},
		[".people-picker-count"] = {
			size = "small",
			color = "muted-foreground",
		},
		[".people-picker-count-full"] = {
			color = "warning",
			weight = "medium",
		},
		[".people-picker-popover"] = {
			padding = 4,
			radius = 10,
		},
		[".people-picker-row"] = {
			padding = { 6, 8 },
			radius = 8,
			gap = 10,
		},
		[".people-picker-row:hover"] = {
			background = "list-hover",
		},
		[".people-picker-row:selected"] = {
			background = "accent/12",
		},
		[".people-picker-row-disabled"] = {
			opacity = 0.45,
		},
		[".people-picker-row-name"] = {
			weight = "medium",
		},
		[".people-picker-row-detail"] = {
			size = "small",
			color = "muted-foreground",
		},
		[".people-picker-check"] = {
			color = "accent",
			size = "small",
		},
		[".people-picker-group-icon"] = {
			background = "accent/15",
			color = "accent",
			radius = 999,
		},
		[".people-picker-limit-note"] = {
			padding = { 4, 8 },
			size = "small",
			color = "warning",
		},
	},
	example = {
		label = "Invite",
		selected = EXAMPLE_SELECTED,
		value = "p",
		suggestions = EXAMPLE_SUGGESTIONS,
		highlighted = 2,
		max = 5,
	},
	usage = [[local people_picker = use "people-picker"

people_picker {
	label = "Invite", selected = state.selected, value = state.query,
	max = 5, change = "query", submit = "add", dismiss = "close",
	keys = { up = "up", down = "down", tab = "add", escape = "close" },
	suggestions = matching(state.query), highlighted = state.highlighted,
}]],

	build = function(props: Props)
		local pick_key = props.pick or "pick"
		local remove_key = props.remove or "remove"
		local selected: { Person } = props.selected or {}
		local suggestions: { Person } = props.suggestions or {}
		local show_selected = props.show_selected ~= false
		local at_limit = props.max ~= nil and #selected >= props.max

		local selected_set: { [string]: boolean } = {}
		local chips: { Element } = {}
		for _, person in selected do
			local key = person_key(person)
			selected_set[key] = true
			local mini_face = if is_group(person)
				then group_badge(18)
				else avatar {
					name = person.name,
					src = person.src,
					color = person.avatar_color,
					size = "small",
					shape = "circle",
					letters = 2,
				}
			chips[#chips + 1] = ui.row {
				class = "people-picker-chip",
				hug = true,
				shrink = false,
				align = "center",
				tooltip = person.handle or person.name,
				mini_face,
				ui.text { person.name, class = "people-picker-chip-name" },
				ui.row {
					class = "people-picker-remove",
					msg = { [remove_key] = key },
					to = props.to,
					tooltip = `Remove {person.name}`,
					ui.icon { name = "close", size = "small" },
				},
			}
		end

		chips[#chips + 1] = ui.input {
			id = props.id or "people-picker",
			value = props.value,
			placeholder = if #selected == 0
				then (props.placeholder or "Search people or groups…")
				elseif at_limit then "Selection limit reached"
				else "Add more…",
			change = props.change,
			submit = props.submit,
			keys = props.keys,
			focus = props.focus,
			to = props.to,
			width = 140,
			grow = true,
			class = "people-picker-input",
		}

		local rows: { Element } = {}
		local highlighted = props.highlighted or 0
		for index, person in suggestions do
			local key = person_key(person)
			local chosen = selected_set[key] == true
			local disabled = at_limit and not chosen
			local row_classes = { "people-picker-row" }
			if disabled then
				table.insert(row_classes, "people-picker-row-disabled")
			end

			local face: Element
			if is_group(person) then
				face = group_badge(28)
			else
				face = ui.row {
					hug = true,
					shrink = false,
					align = "center",
					justify = "center",
					avatar {
						name = person.name,
						src = person.src,
						color = person.avatar_color,
						size = "normal",
						shape = "circle",
						letters = 2,
					},
					person.status ~= nil and ui.row {
						hug = true,
						shrink = false,
						float = { right = -2, bottom = -2 },
						presence_dot {
							status = person.status,
							size = "small",
							ring = true,
							ring_color = "card",
						},
					},
				}
			end

			local subtitle: string? = nil
			if is_group(person) and person.members ~= nil then
				subtitle = `{person.members} members`
			elseif person.handle and person.role then
				subtitle = `{person.handle} · {person.role}`
			else
				subtitle = person.handle or person.role or person.detail
			end

			table.insert(
				rows,
				ui.row {
					class = row_classes,
					align = "center",
					selected = index == highlighted,
					msg = if disabled then nil else { [pick_key] = key },
					to = props.to,
					face,
					ui.column {
						grow = true,
						gap = "none",
						ui.text { person.name, class = "people-picker-row-name", truncate = true },
						subtitle ~= nil and ui.text { subtitle, class = "people-picker-row-detail", truncate = true },
					},
					show_selected and chosen and ui.icon { name = "check", class = "people-picker-check" },
				}
			)
		end

		if at_limit and #rows > 0 then
			table.insert(rows, 1, ui.text {
				`Maximum of {props.max} selected`,
				class = "people-picker-limit-note",
			})
		end

		local is_open = props.open ~= false and #suggestions > 0
		local trailing: { any } = props.trailing or {}
		local reveal = if highlighted >= 1 and highlighted <= #suggestions
			then highlighted + (if at_limit then 1 else 0)
			else nil

		return ui.popover {
			class = "people-picker-popover",
			open = is_open,
			dismiss = props.dismiss,
			anchor_clicks = true,
			to = props.to,
			side = "bottom",
			align = "start",
			gap = 4,
			width = props.width or 320,
			content = ui.column {
				gap = "none",
				max_height = 260,
				scroll = true,
				scroll_to = reveal,
				table.unpack(rows),
			},
			ui.row {
				class = "people-picker",
				align = "center",
				grow = props.grow,
				props.label ~= nil and ui.text { props.label, class = "people-picker-label" },
				ui.row {
					align = "center",
					gap = "small",
					wrap = true,
					grow = true,
					table.unpack(chips),
				},
				props.max ~= nil and ui.text {
					`{#selected}/{props.max}`,
					class = if at_limit then "people-picker-count people-picker-count-full" else "people-picker-count",
				},
				table.unpack(trailing),
			},
		}
	end,
}
