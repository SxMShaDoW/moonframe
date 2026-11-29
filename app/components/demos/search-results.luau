-- Message search results demo: edit the query to see live snippet highlights,
-- add or remove filter token chips, switch sort order, toggle loading state,
-- load more results, and jump to a message.

local search_results = use "search-results"

type Token = { id: string, key: string, value: string }

type Entry = {
	id: string,
	channel: string,
	channel_kind: string,
	date: string,
	order: number,
	relevance: number,
	author: string,
	handle: string,
	time: string,
	snippet: string,
	attachments: { any }?,
	reactions: { any }?,
	replies: number?,
}

local ALL_RESULTS: { Entry } = {
	{
		id = "m1",
		channel = "#engineering",
		channel_kind = "public",
		date = "Today",
		order = 5,
		relevance = 100,
		author = "Alex Kim",
		handle = "@alex",
		time = "10:42 AM",
		snippet = "Uploaded the rollout benchmark showing search latency dropped below 40ms across every shard.",
		attachments = { { name = "rollout-benchmark.pdf", detail = "PDF · 1.4 MB", kind = "file" } },
		reactions = { { emoji = "🚀", count = 4 }, { emoji = "👀", count = 2 } },
		replies = 3,
	},
	{
		id = "m2",
		channel = "#engineering",
		channel_kind = "public",
		date = "Yesterday",
		order = 4,
		relevance = 85,
		author = "Maya Patel",
		handle = "@maya",
		time = "4:18 PM",
		snippet = "Before we start the rollout, let's verify the staging index snapshot and alert thresholds.",
		reactions = { { emoji = "👍", count = 3 } },
		replies = 2,
	},
	{
		id = "m3",
		channel = "#releases",
		channel_kind = "private",
		date = "Nov 25, 2026",
		order = 3,
		relevance = 72,
		author = "Alex Kim",
		handle = "@alex",
		time = "11:05 AM",
		snippet = "Attached the canary rollout timeline and rollback checklist for v2.4.",
		attachments = { { name = "canary-timeline.png", detail = "PNG · 620 KB", kind = "image" } },
		reactions = { { emoji = "🎉", count = 5 } },
	},
	{
		id = "m4",
		channel = "DM · Priya Shah",
		channel_kind = "dm",
		date = "Nov 22, 2026",
		order = 2,
		relevance = 64,
		author = "Priya Shah",
		handle = "@priya",
		time = "2:30 PM",
		snippet = "Can we include the dark mode token sweep in the same rollout window?",
		replies = 1,
	},
	{
		id = "m5",
		channel = "#engineering",
		channel_kind = "public",
		date = "Oct 29, 2026",
		order = 1,
		relevance = 55,
		author = "Sam Lee",
		handle = "@sam",
		time = "9:12 AM",
		snippet = "Drafted initial rollout metrics dashboard and attached the SQL queries.",
		attachments = { { name = "rollout-queries.sql", detail = "SQL · 12 KB", kind = "file" } },
	},
}

local FILTER_PRESETS: { [string]: Token } = {
	["in:#engineering"] = { id = "in:#engineering", key = "in", value = "#engineering" },
	["from:@alex"] = { id = "from:@alex", key = "from", value = "@alex" },
	["has:file"] = { id = "has:file", key = "has", value = "file" },
	["before:2026-11-01"] = { id = "before:2026-11-01", key = "before", value = "2026-11-01" },
}

local FILTER_OPTIONS: { any } = {
	{ id = "in:#engineering", label = "in:#engineering", icon = "hash" },
	{ id = "from:@alex", label = "from:@alex", icon = "user" },
	{ id = "has:file", label = "has:file", icon = "paperclip" },
	{ id = "before:2026-11-01", label = "before:2026-11-01", icon = "calendar" },
}

type State = {
	query: string,
	tokens: { Token },
	sort: string,
	limit: number,
	loading: boolean,
	filter_open: boolean,
	jumped: string?,
}

local function has_token(tokens: { Token }, id: string): boolean
	for _, token in tokens do
		if token.id == id then
			return true
		end
	end
	return false
end

local function filter_and_sort(state: State): { Entry }
	local out: { Entry } = {}
	local q = string.lower(state.query)
	for _, entry in ALL_RESULTS do
		local ok = true
		if q ~= "" and not string.find(string.lower(entry.snippet), q, 1, true) then
			ok = false
		end
		for _, token in state.tokens do
			if token.key == "in" and entry.channel ~= token.value then
				ok = false
			elseif token.key == "from" and entry.handle ~= token.value then
				ok = false
			elseif token.key == "has" and token.value == "file" and not (entry.attachments and #entry.attachments > 0) then
				ok = false
			elseif token.key == "before" and entry.order > 1 then
				ok = false
			end
		end
		if ok then
			table.insert(out, entry)
		end
	end
	table.sort(out, function(a: Entry, b: Entry)
		if state.sort == "newest" then
			return a.order > b.order
		elseif state.sort == "oldest" then
			return a.order < b.order
		end
		return a.relevance > b.relevance
	end)
	return out
end

return mod<<State>> {
	init = function(previous)
		return previous or {
			query = "rollout",
			tokens = { FILTER_PRESETS["in:#engineering"] },
			sort = "relevant",
			limit = 2,
			loading = false,
			filter_open = false,
			jumped = nil,
		}
	end,

	update = function(state, msg)
		local action = if type(msg) == "table" then msg.msg else msg
		if action == "clear" then
			state.query = ""
		elseif action == "toggle-loading" then
			state.loading = not state.loading
		elseif action == "toggle-filter" then
			state.filter_open = not state.filter_open
		elseif action == "close-filter" then
			state.filter_open = false
		elseif action == "load-more" then
			state.limit += 3
		elseif action == "reset" then
			state.query = "rollout"
			state.tokens = { FILTER_PRESETS["in:#engineering"] }
			state.sort = "relevant"
			state.limit = 2
			state.loading = false
			state.jumped = nil
		elseif type(msg) == "table" then
			if msg.msg == "query" then
				state.query = msg.value or ""
			elseif msg.remove_token then
				for index, token in state.tokens do
					if token.id == msg.remove_token then
						table.remove(state.tokens, index)
						break
					end
				end
			elseif msg.add_filter then
				state.filter_open = false
				local preset = FILTER_PRESETS[msg.add_filter]
				if preset and not has_token(state.tokens, preset.id) then
					table.insert(state.tokens, preset)
				end
			elseif msg.sort then
				state.sort = msg.sort
			elseif msg.jump then
				state.jumped = `Jumped to message {msg.jump}`
			end
		end
	end,

	view = function(state)
		local matched = filter_and_sort(state)
		local visible: { any } = {}
		for i = 1, math.min(state.limit, #matched) do
			visible[i] = matched[i]
		end
		local quick_filters: { any } = {
			{ id = "from:@alex", label = "from:@alex", icon = "user", active = has_token(state.tokens, "from:@alex") },
			{ id = "has:file", label = "has:file", icon = "paperclip", active = has_token(state.tokens, "has:file") },
		}

		return ui.column {
			gap = "small",
			ui.row {
				align = "center",
				gap = "small",
				ui.button {
					if state.loading then "Show results" else "Preview loading",
					small = true,
					variant = "outline",
					msg = "toggle-loading",
				},
				ui.button { "Reset", small = true, variant = "ghost", msg = "reset" },
				state.jumped ~= nil and ui.text { state.jumped, size = "small", tone = "muted" },
			},
			search_results {
				title = "Search messages",
				query = state.query,
				tokens = state.tokens,
				quick_filters = quick_filters,
				filter_options = FILTER_OPTIONS,
				filter_menu_open = state.filter_open,
				filter_menu_toggle = "toggle-filter",
				filter_menu_dismiss = "close-filter",
				results = visible,
				total = #matched,
				sort = state.sort,
				loading = state.loading,
				has_more = #visible < #matched,
				load_more = "load-more",
				clear = "clear",
				empty_action = "Clear filters",
				empty_msg = "reset",
				width = 480,
				height = 480,
			},
		}
	end,
}
