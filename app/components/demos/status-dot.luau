-- Agents and chat members with their state or presence: click any row to
-- cycle its status; the controls switch dot size, spinning and the chip form.
local status_dot = use "status-dot"
local segmented = use "segmented"
local switch = use "switch"

local AGENT_CYCLE: { [string]: string } = { working = "blocked", blocked = "done", done = "idle", idle = "unknown", unknown = "working" }
local PRESENCE_CYCLE: { [string]: string } = { online = "away", away = "dnd", dnd = "offline", offline = "online" }

type State = {
	size: string,
	spin: boolean,
	chip: boolean,
	agents: { { name: string, status: string } },
	people: { { name: string, status: string } },
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				size = "normal",
				spin = true,
				chip = false,
				agents = {
					{ name = "Claude · feature/inspect", status = "working" },
					{ name = "Codex · fix/menus", status = "blocked" },
					{ name = "Gemini · docs/readme", status = "done" },
					{ name = "Claude · main", status = "idle" },
				},
				people = {
					{ name = "Alex Kim · #engineering", status = "online" },
					{ name = "Maya Lin · away 12m", status = "away" },
					{ name = "Sam Rivera · in a call", status = "dnd" },
					{ name = "Jordan Park · last seen 2h ago", status = "offline" },
				},
			}
	end,

	update = function(state, msg)
		if msg == "toggle-spin" then
			state.spin = not state.spin
		elseif msg == "toggle-chip" then
			state.chip = not state.chip
		elseif type(msg) == "table" and msg.select then
			state.size = msg.select
		elseif type(msg) == "table" and msg.cycle then
			local agent = state.agents[msg.cycle]
			agent.status = AGENT_CYCLE[agent.status]
		elseif type(msg) == "table" and msg.presence then
			local person = state.people[msg.presence]
			person.status = PRESENCE_CYCLE[person.status]
		end
	end,

	view = function(state)
		local rows: { Element } = {}
		for index, agent in state.agents do
			rows[index] = ui.row {
				gap = "normal",
				align = "center",
				msg = { cycle = index },
				tooltip = "Click to change its state",
				status_dot { status = agent.status, size = state.size, spin = state.spin, chip = state.chip },
				ui.text { agent.name },
			}
		end
		local presence: { Element } = {}
		for index, person in state.people do
			presence[index] = ui.row {
				gap = "normal",
				align = "center",
				msg = { presence = index },
				tooltip = "Click to change presence",
				status_dot { status = person.status, size = state.size, chip = state.chip },
				ui.text { person.name },
			}
		end
		return ui.column {
			gap = "normal",
			ui.row {
				gap = "normal",
				align = "center",
				segmented {
					selected = state.size,
					small = true,
					options = { { id = "small", label = "Small" }, { id = "normal", label = "Normal" }, { id = "large", label = "Large" } },
				},
				switch { on = state.spin, label = "Spin", small = true, msg = "toggle-spin" },
				switch { on = state.chip, label = "Chip", small = true, msg = "toggle-chip" },
			},
			ui.column {
				gap = "small",
				ui.text { "Agent status", size = "small", tone = "muted" },
				table.unpack(rows),
			},
			ui.column {
				gap = "small",
				ui.text { "Chat presence", size = "small", tone = "muted" },
				table.unpack(presence),
			},
		}
	end,
}
