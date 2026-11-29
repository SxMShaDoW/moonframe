-- Right-side people directory: toggle between role and status grouping, filter
-- members live with search, collapse sections, or trigger Invite people.
local member_list = use "member-list"
local segmented = use "segmented"

local ALL_MEMBERS: { any } = {
	{ id = "maya", name = "Maya Lin", handle = "@maya", status = "online", color = "#8b7cf6", badge = "Admin", emoji = "🎨", status_text = "Design review", group = "Admins" },
	{ id = "alex", name = "Alex Rivera", handle = "@arivera", status = "dnd", color = "#5b8def", badge = "Admin", status_text = "Shipping v1.8", group = "Admins" },
	{ id = "sam", name = "Sam Okafor", handle = "@sam", status = "in-call", activity = "In #standup huddle", group = "Members" },
	{ id = "priya", name = "Priya Patel", handle = "@priya", status = "away", emoji = "☕", status_text = "Coffee break", group = "Members" },
	{ id = "noah", name = "Noah Kim", handle = "@nkim", status = "presenting", activity = "Sharing sprint demo", group = "Members" },
	{ id = "bot", name = "Deploy Bot", status = "online", badge = "BOT", badge_tone = "muted", group = "Members" },
	{ id = "dan", name = "Daniel Reyes", handle = "@dreyes", status = "offline", group = "Offline" },
	{ id = "lucia", name = "Lucía Romero", handle = "@lromero", status = "invisible", group = "Offline" },
}

local FLAT_BY_STATUS: { any } = {}
for index, m in ALL_MEMBERS do
	local copy = table.clone(m)
	copy.group = nil
	FLAT_BY_STATUS[index] = copy
end

type State = {
	mode: string,
	query: string,
	selected: string,
	collapsed: { [string]: boolean },
	note: string,
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				mode = "roles",
				query = "",
				selected = "maya",
				collapsed = {},
				note = "Click a section header to collapse it",
			}
	end,

	update = function(state, msg)
		if msg == "clear-search" then
			state.query = ""
		elseif msg == "invite" then
			state.note = "Invite dialog triggered"
		elseif type(msg) == "table" then
			if msg.msg == "search" then
				state.query = msg.value or ""
			elseif msg.mode then
				state.mode = msg.mode
			elseif msg.toggle then
				state.collapsed[msg.toggle] = not state.collapsed[msg.toggle]
			elseif msg.select then
				state.selected = msg.select
				state.note = `Viewing {msg.select}`
			elseif msg.context then
				state.note = `Right-clicked {msg.context}`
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
					selected = state.mode,
					small = true,
					event = "mode",
					options = {
						{ id = "roles", label = "By role" },
						{ id = "status", label = "Online / Offline" },
					},
				},
				ui.text { state.note, size = "small", tone = "muted" },
			},
			ui.row {
				height = 420,
				member_list {
					title = "Members",
					members = if state.mode == "roles" then ALL_MEMBERS else FLAT_BY_STATUS,
					collapsed = state.collapsed,
					selected = state.selected,
					query = state.query,
					search = "search",
					search_cancel = "clear-search",
					invite = "invite",
					width = 270,
				},
			},
		}
	end,
}
