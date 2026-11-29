-- Both scrolled-feed bars: top unread banner ("12 unread messages since 2:14 PM"
-- + "Mark as read") and bottom floating pill ("3 new messages · Jump to present").
local jump_to_present = use "jump-to-present"

type State = {
	unread: number,
	new_count: number,
	scrolled: boolean,
	note: string,
}

return mod<<State>> {
	init = function(previous)
		return previous or { unread = 12, new_count = 3, scrolled = true, note = "Scrolled back in history" }
	end,

	update = function(state, msg)
		if msg == "jump-bottom" then
			state.new_count = 0
			state.scrolled = false
			state.note = "Jumped to latest message"
		elseif msg == "jump-unread" then
			state.note = "Jumped to first unread message (2:14 PM)"
		elseif msg == "mark-read" then
			state.unread = 0
			state.new_count = 0
			state.note = "Marked channel as read"
		elseif msg == "arrive" then
			state.scrolled = true
			state.new_count += 1
			state.unread += 1
			state.note = "New message arrived while scrolled up"
		elseif msg == "reset" then
			state.unread = 12
			state.new_count = 3
			state.scrolled = true
			state.note = "Scrolled back in history"
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			ui.column {
				height = 170,
				border = "all",
				surface = "muted",
				padding = "normal",
				justify = "center",
				align = "center",
				state.unread > 0 and jump_to_present {
					mode = "top",
					count = state.unread,
					since = "2:14 PM",
					jump = "jump-unread",
					mark_read = "mark-read",
					floating = true,
				},
				ui.text { state.note, tone = "muted", size = "small" },
				state.scrolled and jump_to_present {
					mode = "bottom",
					count = state.new_count,
					jump = "jump-bottom",
					floating = true,
				},
			},
			ui.row {
				align = "center",
				gap = "small",
				ui.button { "Simulate new message", icon = "plus", variant = "outline", small = true, msg = "arrive" },
				ui.button { "Reset demo", variant = "ghost", small = true, msg = "reset" },
			},
		}
	end,
}
