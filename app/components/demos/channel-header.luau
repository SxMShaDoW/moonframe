-- Interactive channel and DM header: switch between channel and DM mode, star
-- it, edit the topic, start a huddle, and toggle right-panel drawers.

local channel_header = use "channel-header"
local icon_button = use "icon-button"
local segmented = use "segmented"

type State = {
	mode: string,
	starred: boolean,
	topic: string,
	editing_topic: boolean,
	draft_topic: string,
	panel: string?,
	in_huddle: boolean,
	search_count: number,
}

local MEMBERS = {
	{ name = "Maya Lin" },
	{ name = "Ray Ortiz" },
	{ name = "Priya Shah" },
	{ name = "Cole Bennett" },
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				mode = "channel",
				starred = true,
				topic = "Tokens, component specs, and weekly office hours",
				editing_topic = false,
				draft_topic = "",
				panel = "members",
				in_huddle = false,
				search_count = 0,
			}
	end,

	update = function(state, msg)
		if msg == "star" then
			state.starred = not state.starred
		elseif msg == "edit-topic" then
			state.editing_topic = true
			state.draft_topic = state.topic
		elseif msg == "save-topic" then
			state.topic = state.draft_topic
			state.editing_topic = false
		elseif msg == "cancel-topic" then
			state.editing_topic = false
		elseif msg == "huddle" then
			state.in_huddle = not state.in_huddle
		elseif msg == "search" then
			state.search_count += 1
		elseif type(msg) == "table" then
			if msg.mode then
				state.mode = msg.mode
				state.editing_topic = false
			elseif msg.panel then
				state.panel = if state.panel == msg.panel then nil else msg.panel
			elseif msg.msg == "topic-draft" and msg.value ~= nil then
				state.draft_topic = msg.value
			end
		end
	end,

	view = function(state)
		local is_dm = state.mode == "dm"
		return ui.column {
			gap = "normal",
			ui.row {
				align = "center",
				gap = "normal",
				segmented {
					selected = state.mode,
					event = "mode",
					small = true,
					options = {
						{ id = "channel", label = "Channel" },
						{ id = "dm", label = "Direct message" },
					},
				},
				ui.text {
					`Active drawer: {state.panel or "none"}`
						.. (if state.search_count > 0 then ` · search opened {state.search_count}x` else ""),
					size = "small",
					tone = "muted",
				},
			},
			ui.column {
				border = true,
				gap = "none",
				channel_header {
					title = if is_dm then "Maya Lin" else "design-systems",
					kind = if is_dm then "dm" else "public",
					presence = if is_dm then "online" else nil,
					status_emoji = if is_dm then "🎧" else nil,
					topic = if is_dm then "Staff Designer · San Francisco (PST)" else state.topic,
					edit_topic = if is_dm then nil else "edit-topic",
					starred = state.starred,
					star = "star",
					pins = if is_dm then 2 else 4,
					pins_open = state.panel == "pins",
					pins_msg = { panel = "pins" },
					threads_open = state.panel == "threads",
					threads_msg = { panel = "threads" },
					members = if is_dm then nil else MEMBERS,
					member_count = if is_dm then nil else 38,
					members_open = state.panel == "members",
					members_msg = if is_dm then nil else { panel = "members" },
					details_open = state.panel == "details",
					details_msg = { panel = "details" },
					call_active = state.in_huddle,
					call = "huddle",
					search = "search",
					actions = {
						icon_button { icon = "ellipsis-vertical", tooltip = "More actions", size = "small", msg = { panel = "more" } },
					},
				},
				state.editing_topic and ui.row {
					padding = "normal",
					gap = "small",
					align = "center",
					surface = "muted",
					ui.input {
						id = "channel-topic-input",
						value = state.draft_topic,
						placeholder = "Set a channel topic…",
						change = "topic-draft",
						submit = "save-topic",
						keys = { escape = "cancel-topic" },
						grow = true,
						focus = true,
					},
					ui.button { "Save", variant = "primary", small = true, msg = "save-topic" },
					ui.button { "Cancel", variant = "ghost", small = true, msg = "cancel-topic" },
				},
			},
		}
	end,
}
