-- An inline thread footer under a parent message: overlapping participant
-- avatars (`avatar-stack`), the reply count ("4 replies"), the last reply
-- timestamp, an optional unread dot, and a click message to open the thread.

local avatar_stack = use "avatar-stack"

type Props = {
	participants: { any }?,
	count: number,
	last_reply: string?,
	unread: boolean?,
	most: number?,
	msg: any,
	to: string?,
}

-- Normalize string names or `{ name, src? }` records for `avatar-stack`.
local function normalize(list: { any }?): { any }
	if not list then
		return {}
	end
	local people: { any } = {}
	for _, entry in list do
		if type(entry) == "string" then
			table.insert(people, { name = entry })
		elseif type(entry) == "table" and entry.name then
			table.insert(people, entry)
		end
	end
	return people
end

return component {
	title = "Thread Summary",
	category = "Messaging",
	icon = "messages-square",
	description = "An inline footer under a parent message showing participant avatars, reply count, last reply time, and an unread indicator.",
	when = "Under a parent `message-row` that has thread replies, to open the `thread-panel` on click. Composed automatically by `message-row` when `thread` is given.",
	props = {
		["participants"] = "list of `{ name, src? }` (or name strings) rendered with `avatar-stack`",
		["count"] = "number of replies (`1` -> \"1 reply\", `4` -> \"4 replies\")",
		["last_reply"] = "last reply timestamp text, e.g. \"Last reply today at 2:18 PM\" or \"2m ago\"",
		["unread"] = "show an accent unread dot",
		["most"] = "maximum avatars shown in `avatar-stack` (default 3)",
		["msg"] = "message sent when clicked to open the thread",
		["to"] = "mod to send `msg` to, if not the drawing one",
	},
	styles = {
		[".thread-summary"] = {
			gap = 8,
			padding = { 4, 8 },
			radius = 8,
			border = "all",
			border_color = "#00000000",
		},
		[".thread-summary:hover"] = { background = "list-hover", border_color = "border" },
		[".thread-summary-dot"] = { radius = 999, background = "accent" },
		[".thread-summary-icon"] = { color = "accent" },
		[".thread-summary-count"] = { size = "small", weight = "semibold", color = "accent" },
		[".thread-summary-time"] = { size = "small", color = "muted-foreground" },
		[".thread-summary-chevron"] = { color = "muted-foreground" },
	},
	example = {
		participants = { { name = "Sam Lee" }, { name = "Priya Shah" }, { name = "Alex Kim" } },
		count = 4,
		last_reply = "Last reply 2m ago",
		unread = true,
		msg = "open-thread",
	},
	usage = [[local thread_summary = use "thread-summary"

thread_summary {
	participants = { { name = "Sam Lee" }, { name = "Priya Shah" } },
	count = 4,
	last_reply = "Last reply today at 2:18 PM",
	unread = true,
	msg = { open_thread = "m1" },
}]],

	build = function(props: Props)
		local count = math.max(0, math.floor(props.count or 0))
		local replies = if count == 1 then "1 reply" else `{count} replies`
		local people = normalize(props.participants)

		return ui.row {
			class = "thread-summary",
			align = "center",
			hug = true,
			shrink = false,
			msg = props.msg,
			to = if props.msg ~= nil then props.to else nil,
			props.unread == true and ui.row {
				class = "thread-summary-dot",
				width = 7,
				height = 7,
				shrink = false,
			},
			if #people > 0
				then avatar_stack { people = people, most = props.most or 3, size = "small" }
				else ui.icon { name = "messages-square", size = "small", class = "thread-summary-icon" },
			ui.text { replies, class = "thread-summary-count" },
			props.last_reply ~= nil and ui.text { props.last_reply, class = "thread-summary-time", truncate = true },
			props.msg ~= nil and ui.icon { name = "chevron-right", size = "small", class = "thread-summary-chevron" },
		}
	end,
}
