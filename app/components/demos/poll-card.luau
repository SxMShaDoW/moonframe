-- Interactive in-channel poll: click options to vote, switch between single
-- and multiple selection, toggle anonymous mode, show/hide results, or end
-- the poll.
local poll_card = use "poll-card"
local segmented = use "segmented"
local switch = use "switch"

type Option = {
	id: string,
	label: string,
	votes: number,
	voted: boolean,
	voters: { { name: string } },
}

type State = {
	multiple: boolean,
	anonymous: boolean,
	closed: boolean,
	show_results: boolean?,
	options: { Option },
}

local function initial_options(): { Option }
	return {
		{
			id = "huddle",
			label = "Main voice huddle",
			votes = 7,
			voted = true,
			voters = { { name = "Maya Lin" }, { name = "Devon Park" }, { name = "Samir Patel" } },
		},
		{
			id = "room",
			label = "Studio B conference room",
			votes = 4,
			voted = false,
			voters = { { name = "Elena Vance" }, { name = "Noah Brooks" } },
		},
		{
			id = "async",
			label = "Async clip + thread",
			votes = 2,
			voted = false,
			voters = { { name = "Aria Chen" } },
		},
	}
end

return mod<<State>> {
	init = function(previous)
		return previous or {
			multiple = false,
			anonymous = false,
			closed = false,
			show_results = nil,
			options = initial_options(),
		}
	end,

	update = function(state, msg)
		if msg == "toggle-results" then
			local has_voted = false
			for _, option in state.options do
				if option.voted then
					has_voted = true
					break
				end
			end
			local revealed = if state.show_results ~= nil then state.show_results else has_voted
			state.show_results = not revealed
		elseif msg == "end-poll" then
			state.closed = true
		elseif msg == "reopen" then
			state.closed = false
		elseif msg == "toggle-anon" then
			state.anonymous = not state.anonymous
		elseif type(msg) == "table" and msg.select then
			state.multiple = msg.select == "multiple"
		elseif type(msg) == "table" and msg.vote and not state.closed then
			for _, option in state.options do
				if option.id == msg.vote then
					if option.voted then
						option.voted = false
						option.votes = math.max(0, option.votes - 1)
					else
						option.voted = true
						option.votes += 1
					end
				elseif not state.multiple and option.voted then
					option.voted = false
					option.votes = math.max(0, option.votes - 1)
				end
			end
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			ui.row {
				gap = "normal",
				align = "center",
				segmented {
					selected = if state.multiple then "multiple" else "single",
					small = true,
					options = {
						{ id = "single", label = "Single" },
						{ id = "multiple", label = "Multiple" },
					},
				},
				switch { label = "Anonymous", on = state.anonymous, msg = "toggle-anon" },
				state.closed and ui.button { "Reopen", small = true, variant = "outline", msg = "reopen" },
			},
			poll_card {
				question = "Where should we host Friday's design review?",
				multiple = state.multiple,
				anonymous = state.anonymous,
				closed = state.closed,
				show_results = state.show_results,
				remaining = "3h left",
				options = state.options,
				toggle_results = "toggle-results",
				end_poll = "end-poll",
			},
		}
	end,
}
