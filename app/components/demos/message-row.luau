-- Left-aligned Slack/Discord-style message rows: full + compact grouped mode,
-- reply header, mention tint, inline editing, delivery/retry state, reactions,
-- thread summary, and floating actions.
local emoji_picker = use "emoji-picker"
local message_row = use "message-row"

type Reaction = { emoji: string, others: number, mine: boolean }

type State = {
	body: string,
	editing: boolean,
	draft: string,
	edited: boolean,
	pinned: boolean,
	bookmarked: boolean,
	picking: boolean,
	query: string,
	reactions: { Reaction },
	failed: boolean,
	note: string,
}

local function shown(list: { Reaction }): { any }
	local out = {}
	for _, item in list do
		local count = item.others + (if item.mine then 1 else 0)
		if count > 0 then
			table.insert(out, { emoji = item.emoji, count = count, mine = item.mine })
		end
	end
	return out
end

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				body = "Shipped the **message feed** polish — reactions and threads line up on the same left column now.",
				editing = false,
				draft = "",
				edited = false,
				pinned = true,
				bookmarked = false,
				picking = false,
				query = "",
				reactions = {
					{ emoji = "👍", others = 3, mine = true },
					{ emoji = "🚀", others = 2, mine = false },
				},
				failed = true,
				note = "Hover a message, click Edit, toggle reactions, or Retry the failed message.",
			}
	end,

	update = function(state, msg)
		local is_save = msg == "edit-save" or (type(msg) == "table" and msg.msg == "edit-save")
		local is_cancel = msg == "edit-cancel" or (type(msg) == "table" and msg.msg == "edit-cancel")
		if msg == "edit" then
			state.editing = true
			state.draft = state.body
		elseif is_cancel then
			state.editing = false
		elseif is_save then
			local next_body = if type(msg) == "table" and msg.value ~= nil then msg.value else state.draft
			if string.match(next_body, "%S") then
				state.body = next_body
				state.edited = true
			end
			state.editing = false
			state.note = "Saved message edit"
		elseif type(msg) == "table" and msg.edit_change then
			state.draft = msg.value or ""
		elseif msg == "pin" then
			state.pinned = not state.pinned
		elseif msg == "bookmark" then
			state.bookmarked = not state.bookmarked
		elseif msg == "toggle-picker" then
			state.picking = not state.picking
			state.query = ""
		elseif type(msg) == "table" and msg.search then
			state.query = msg.value or ""
		elseif type(msg) == "table" and (msg.react or msg.pick) then
			local emoji = msg.react or msg.pick
			local found: Reaction? = nil
			for _, item in state.reactions do
				if item.emoji == emoji then
					found = item
					break
				end
			end
			if found == nil then
				table.insert(state.reactions, { emoji = emoji, others = 0, mine = true })
			elseif msg.pick then
				found.mine = true
			else
				found.mine = not found.mine
			end
			state.picking = false
		elseif msg == "retry" then
			state.failed = false
			state.note = "Retried failed message — delivered"
		elseif msg == "open-thread" then
			state.note = "Opened thread (4 replies)"
		elseif msg == "jump-reply" then
			state.note = "Jumped to referenced message"
		end
	end,

	view = function(state)
		return ui.column {
			gap = "none",
			message_row {
				id = "m1",
				author = "Priya Shah",
				color = "#8b7cf6",
				badge = "maintainer",
				time = "2:14 PM",
				time_tooltip = "Today at 2:14:08 PM",
				body = state.body,
				editing = state.editing,
				edit_value = state.draft,
				edit_change = { edit_change = true },
				edit_save = "edit-save",
				edit_cancel = "edit-cancel",
				edited = if state.edited then "Edited just now" else false,
				pinned = if state.pinned then "Pinned by Alex" else false,
				bookmarked = state.bookmarked,
				reactions = shown(state.reactions),
				add_reaction = "toggle-picker",
				picker_open = state.picking,
				picker = emoji_picker {
					recent = { "👍", "🚀", "🎉", "❤️", "👀" },
					query = state.query,
					search = { search = true },
					cancel = "toggle-picker",
					focus = true,
				},
				thread = {
					participants = { { name = "Sam Lee" }, { name = "Alex Kim" }, { name = "Mia Chen" } },
					count = 4,
					last_reply = "Last reply 2m ago",
					unread = true,
					msg = "open-thread",
				},
				actions = {
					quick_reactions = { "👍", "👀", "🚀" },
					reply = "open-thread",
					bookmark = "bookmark",
					bookmarked = state.bookmarked,
					pin = "pin",
					pinned = state.pinned,
					edit = "edit",
				},
			},
			message_row {
				id = "m2",
				author = "Priya Shah",
				compact = true,
				time = "2:15 PM",
				short_time = "2:15",
				body = "Consecutive message grouped underneath with aligned body and gutter timestamp.",
			},
			message_row {
				id = "m3",
				author = "Sam Lee",
				badge = "BOT",
				time = "2:17 PM",
				mentioned = true,
				reply_to = {
					author = "Priya Shah",
					text = "Shipped the message feed polish — reactions and threads line up…",
					msg = "jump-reply",
				},
				body = "@you Ready for dark-mode review in `#design-systems`.",
				seen_by = { { name = "Priya Shah" }, { name = "Alex Kim" } },
			},
			message_row {
				id = "m4",
				author = "You",
				time = "2:19 PM",
				markdown = false,
				body = "Uploading the dark-mode captures now.",
				status = if state.failed then "failed" else "sent",
				retry = "retry",
			},
			ui.row {
				padding = "small",
				ui.text { state.note, tone = "muted", size = "small" },
			},
		}
	end,
}
