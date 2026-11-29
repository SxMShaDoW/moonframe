-- Muted in-feed system events aligned to the message gutter: joins, topic
-- updates, pinned messages, huddles, and departures.
local system_message = use "system-message"

type State = {
	last: string?,
	in_call: boolean,
}

return mod<<State>> {
	init = function(previous)
		return previous or { last = nil, in_call = false }
	end,

	update = function(state, msg)
		if msg == "join-call" then
			state.in_call = not state.in_call
			state.last = if state.in_call then "Joined huddle" else "Left huddle"
		elseif type(msg) == "table" and msg.event then
			state.last = msg.event
		end
	end,

	view = function(state)
		return ui.column {
			gap = "small",
			system_message {
				kind = "join",
				parts = {
					{ text = "Sam Lee", strong = true, msg = { event = "Viewed Sam Lee" } },
					{ text = "joined", muted = true },
					{ tag = "#design-systems", tone = "accent" },
				},
				time = "9:02 AM",
				tooltip = "Today at 9:02:14 AM",
			},
			system_message {
				kind = "topic",
				parts = {
					{ text = "Priya Shah", strong = true },
					{ text = "set the channel topic to", muted = true },
					{ text = "Q4 component polish & dark mode audit", strong = true },
				},
				time = "11:15 AM",
			},
			system_message {
				kind = "pin",
				parts = {
					{ text = "Alex Kim", strong = true },
					{ text = "pinned a message to this channel", muted = true },
				},
				time = "2:14 PM",
				action = { label = "View", msg = { event = "Opened pinned message" } },
			},
			system_message {
				kind = "call",
				text = "Mia Chen started a huddle with 3 people",
				time = "2:20 PM",
				action = {
					label = if state.in_call then "Leave" else "Join",
					icon = "headphones",
					msg = "join-call",
				},
			},
			system_message {
				kind = "leave",
				text = "Build Bot left the channel",
				time = "2:28 PM",
			},
			state.last ~= nil and ui.text { state.last, tone = "muted", size = "small" },
		}
	end,
}
