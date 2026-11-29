-- Inline thread footers: click a thread summary to open it and clear its
-- unread dot, or simulate a new reply arriving.
local thread_summary = use "thread-summary"

type State = {
	replies: number,
	unread: boolean,
	opened: string?,
}

return mod<<State>> {
	init = function(previous)
		return previous or { replies = 4, unread = true, opened = nil }
	end,

	update = function(state, msg)
		if type(msg) == "table" and msg.open then
			state.opened = msg.open
			if msg.open == "design" then
				state.unread = false
			end
		elseif msg == "add-reply" then
			state.replies += 1
			state.unread = true
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			thread_summary {
				participants = { { name = "Sam Lee" }, { name = "Priya Shah" }, { name = "Alex Kim" }, { name = "Mia Chen" } },
				count = state.replies,
				last_reply = "Last reply 2m ago",
				unread = state.unread,
				msg = { open = "design" },
			},
			thread_summary {
				participants = { "Ray Ortiz" },
				count = 1,
				last_reply = "Last reply yesterday at 5:40 PM",
				msg = { open = "release" },
			},
			thread_summary {
				count = 3,
				last_reply = "Last reply 18m ago",
				msg = { open = "compact" },
			},
			ui.row {
				align = "center",
				gap = "normal",
				ui.button { "Simulate new reply", icon = "plus", variant = "outline", small = true, msg = "add-reply" },
				ui.text {
					if state.opened then `Opened thread: {state.opened}` else "Click a thread summary to open it.",
					tone = "muted",
					size = "small",
				},
			},
		}
	end,
}
