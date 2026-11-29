-- Add or remove people typing and step the dot animation phase to see all
-- formatting modes ("Sam is typing…", "Sam and Alex are typing…", "Several
-- people are typing…").
local typing_indicator = use "typing-indicator"

local ROSTER = { "Sam", "Alex", "Priya", "Mia" }

type State = {
	count: number,
	phase: number,
	reserve: boolean,
}

return mod<<State>> {
	init = function(previous)
		return previous or { count = 2, phase = 1, reserve = true }
	end,

	update = function(state, msg)
		if msg == "more" then
			state.count = math.min(#ROSTER, state.count + 1)
		elseif msg == "less" then
			state.count = math.max(0, state.count - 1)
		elseif msg == "step" then
			state.phase = (state.phase % 3) + 1
		elseif msg == "reserve" then
			state.reserve = not state.reserve
		end
	end,

	view = function(state)
		local people: { string } = {}
		for i = 1, state.count do
			people[i] = ROSTER[i]
		end
		return ui.column {
			gap = "normal",
			ui.column {
				gap = "small",
				typing_indicator { people = people, phase = state.phase, reserve = state.reserve },
				ui.row {
					padding = "small",
					border = "all",
					surface = "muted",
					ui.text { "Message #design-systems…", tone = "muted", size = "small" },
				},
			},
			ui.row {
				align = "center",
				gap = "small",
				wrap = true,
				ui.button { "Add person", icon = "plus", variant = "outline", small = true, msg = "more", disabled = state.count >= #ROSTER },
				ui.button { "Remove", icon = "minus", variant = "outline", small = true, msg = "less", disabled = state.count <= 0 },
				ui.button { `Step dots ({state.phase}/3)`, variant = "outline", small = true, msg = "step" },
				ui.button { if state.reserve then "Reserve: on" else "Reserve: off", variant = "ghost", small = true, msg = "reserve" },
			},
		}
	end,
}
