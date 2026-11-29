-- A subtle indicator strip above a composer showing animated dots and who is
-- typing ("Sam is typing…", "Sam and Alex are typing…", "Several people are
-- typing…"). Pass `reserve = true` to keep a fixed height when empty.

type Props = {
	people: { string }?,
	text: string?,
	max_names: number?,
	phase: number?,
	reserve: boolean?,
}

-- Format the list of typing names cleanly for 1, 2, 3+, or many people.
local function describe(people: { string }, max_names: number): (string?, string)
	local count = #people
	if count == 0 then
		return nil, ""
	elseif count == 1 then
		return people[1], " is typing…"
	elseif count == 2 then
		return `{people[1]} and {people[2]}`, " are typing…"
	elseif count <= max_names then
		local head = table.concat(people, ", ", 1, count - 1)
		return `{head}, and {people[count]}`, " are typing…"
	end
	return nil, "Several people are typing…"
end

return component {
	title = "Typing Indicator",
	category = "Messaging",
	icon = "ellipsis",
	description = "A subtle indicator strip above a composer showing animated dots and formatted text (\"Sam is typing…\", \"Sam and Alex are typing…\", \"Several people are typing…\").",
	when = "Directly above a chat or thread composer while one or more participants are composing a message. For an AI agent's reasoning fold use `thinking`; for general loading use `loading`.",
	props = {
		["people"] = "list of names currently typing (formatted automatically for 1, 2, 3, or more)",
		["text"] = "custom text instead of formatting `people`",
		["max_names"] = "most names listed before switching to \"Several people are typing…\" (default 3)",
		["phase"] = "1, 2, or 3: highlights that dot in sequence (e.g. driven by a timer); without it, draws a static staggered wave",
		["reserve"] = "keep a 22px strip even when nobody is typing, so the composer does not jump",
	},
	styles = {
		[".typing-indicator"] = { gap = 8, padding = { 2, 12 }, height = 22 },
		[".typing-indicator-dots"] = { gap = 3, padding = { 4, 6 }, radius = 999, background = "muted/60" },
		[".typing-indicator-dot"] = {
			radius = 999,
			background = "muted-foreground",
			opacity = 0.35,
			transition = "fade 220ms ease-in-out",
		},
		[".typing-indicator-dot:active"] = { background = "accent", opacity = 1 },
		[".typing-indicator-dot:mid"] = { background = "muted-foreground", opacity = 0.65 },
		[".typing-indicator-names"] = { size = "small", weight = "medium", color = "foreground" },
		[".typing-indicator-verb"] = { size = "small", color = "muted-foreground" },
	},
	example = { people = { "Sam", "Alex" }, phase = 1 },
	usage = [[local typing_indicator = use "typing-indicator"

typing_indicator { people = { "Sam" } }
typing_indicator { people = { "Sam", "Alex" }, phase = state.tick }
typing_indicator { people = state.typing, reserve = true }]],

	build = function(props: Props)
		local people = props.people or {}
		local has_text = props.text ~= nil and props.text ~= ""
		if not has_text and #people == 0 then
			if props.reserve then
				return ui.row { class = "typing-indicator", height = 22, shrink = false }
			end
			return nil
		end

		local phase = props.phase
		local active = if phase then ((math.floor(phase) - 1) % 3) + 1 else 1
		local dots: { Element } = {}
		for index = 1, 3 do
			local dot_state: string? = if index == active
				then "active"
				elseif index == (active % 3) + 1 then "mid"
				else nil
			local size = if index == active then 5 else 4
			dots[index] = ui.row {
				class = "typing-indicator-dot",
				state = dot_state,
				width = size,
				height = size,
				shrink = false,
				style = { delay = `{(index - 1) * 70}ms` },
			}
		end

		local label: Element
		if has_text then
			label = ui.text { props.text :: string, class = "typing-indicator-verb", truncate = true }
		else
			local names, verb = describe(people, props.max_names or 3)
			if names then
				label = ui.row {
					gap = "none",
					align = "center",
					ui.text { names, class = "typing-indicator-names" },
					ui.text { verb, class = "typing-indicator-verb", truncate = true },
				}
			else
				label = ui.text { verb, class = "typing-indicator-verb", truncate = true }
			end
		end

		return ui.row {
			class = "typing-indicator",
			align = "center",
			shrink = false,
			ui.row {
				class = "typing-indicator-dots",
				align = "center",
				hug = true,
				shrink = false,
				table.unpack(dots),
			},
			label,
		}
	end,
}
