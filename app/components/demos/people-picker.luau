-- Multi-select people & group picker: search live, navigate suggestions with
-- ↑ ↓ and Enter/Tab, toggle users or groups with checkmarks, remove chips with
-- ×, and test an optional max selection limit.
local people_picker = use "people-picker"
local switch = use "switch"

local DIRECTORY: { any } = {
	{ id = "maya", name = "Maya Lin", handle = "@maya", role = "Admin", status = "online" },
	{ id = "sam", name = "Sam Okafor", handle = "@sam", role = "Engineering", status = "in-call" },
	{ id = "priya", name = "Priya Patel", handle = "@priya", role = "Product", status = "away" },
	{ id = "elena", name = "Elena Rossi", handle = "@elena", role = "Design", status = "dnd" },
	{ id = "noah", name = "Noah Kim", handle = "@nkim", role = "Platform", status = "presenting" },
	{ id = "daniel", name = "Daniel Reyes", handle = "@dreyes", role = "Security", status = "offline" },
	{ id = "design", name = "Design Team", kind = "group", members = 6 },
	{ id = "platform", name = "Platform Eng", kind = "group", members = 12 },
}

local function find_by_id(id: string): any
	for _, entry in DIRECTORY do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

local function matches(query: string): { any }
	local q = string.lower(query)
	local found = {}
	for _, entry in DIRECTORY do
		if q == "" then
			table.insert(found, entry)
		else
			local hay = string.lower(`{entry.name} {entry.handle or ""} {entry.role or ""}`)
			if string.find(hay, q, 1, true) then
				table.insert(found, entry)
			end
		end
	end
	return found
end

type State = {
	selected: { any },
	query: string,
	highlighted: number,
	open: boolean,
	limit: boolean,
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				selected = {
					DIRECTORY[1],
					DIRECTORY[7],
				},
				query = "",
				highlighted = 1,
				open = true,
				limit = false,
			}
	end,

	update = function(state, msg)
		local max_count = if state.limit then 3 else nil
		local function toggle_id(id: string)
			for index, existing in state.selected do
				if existing.id == id then
					table.remove(state.selected, index)
					return
				end
			end
			if max_count ~= nil and #state.selected >= max_count then
				return
			end
			local entry = find_by_id(id)
			if entry then
				table.insert(state.selected, entry)
				state.query = ""
				state.highlighted = 1
			end
		end

		if msg == "toggle-limit" then
			state.limit = not state.limit
		elseif msg == "close" then
			state.open = false
		elseif msg == "up" or msg == "down" then
			local count = #matches(state.query)
			state.open = true
			state.highlighted = math.clamp(state.highlighted + (if msg == "up" then -1 else 1), 1, math.max(count, 1))
		elseif msg == "add" then
			local found = matches(state.query)
			if found[state.highlighted] then
				toggle_id(found[state.highlighted].id)
			end
		elseif type(msg) == "table" then
			if msg.msg == "query" then
				state.query = msg.value or ""
				state.open = true
				state.highlighted = 1
			elseif msg.msg == "add" then
				local found = matches(state.query)
				if found[state.highlighted] then
					toggle_id(found[state.highlighted].id)
				end
			elseif msg.pick then
				toggle_id(msg.pick)
			elseif msg.remove then
				for index, existing in state.selected do
					if existing.id == msg.remove then
						table.remove(state.selected, index)
						break
					end
				end
			end
		end
	end,

	view = function(state)
		local suggestions = if state.open then matches(state.query) else {}
		return ui.column {
			gap = "normal",
			width = 440,
			ui.row {
				align = "center",
				justify = "between",
				switch { on = state.limit, label = "Limit to 3", small = true, msg = "toggle-limit" },
				ui.text { `{#state.selected} selected`, size = "small", tone = "muted" },
			},
			people_picker {
				id = "demo-people-picker",
				label = "Invite",
				selected = state.selected,
				value = state.query,
				max = if state.limit then 3 else nil,
				change = "query",
				submit = "add",
				dismiss = "close",
				keys = { up = "up", down = "down", tab = "add", escape = "close" },
				suggestions = suggestions,
				highlighted = state.highlighted,
				open = state.open,
				grow = true,
			},
			ui.row { height = 220 },
		}
	end,
}
