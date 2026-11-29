-- Day breaks and unread markers in a message feed. Click the date pill or
-- toggle the unread marker alignment.
local date_divider = use "date-divider"

type State = {
	unread_end: boolean,
	picked: string?,
}

return mod<<State>> {
	init = function(previous)
		return previous or { unread_end = true, picked = nil }
	end,

	update = function(state, msg)
		if msg == "toggle-align" then
			state.unread_end = not state.unread_end
		elseif type(msg) == "table" and msg.jump then
			state.picked = msg.jump
		end
	end,

	view = function(state)
		return ui.column {
			gap = "small",
			date_divider { label = "Nov 24", msg = { jump = "Nov 24" } },
			date_divider { label = "Yesterday", msg = { jump = "Yesterday" } },
			date_divider { label = "Today", tone = "accent", msg = { jump = "Today" } },
			date_divider {
				unread = true,
				label = if state.unread_end then "New" else "Unread messages",
				align = if state.unread_end then "end" else "center",
			},
			ui.row {
				align = "center",
				gap = "normal",
				padding = "small",
				ui.button {
					if state.unread_end then "Center unread pill" else "Align unread to right",
					variant = "outline",
					small = true,
					msg = "toggle-align",
				},
				state.picked ~= nil and ui.text { `Jumped to {state.picked}`, tone = "muted", size = "small" },
			},
		}
	end,
}
