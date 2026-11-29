-- Interactive floating message toolbar: quick reactions, emoji picker popover,
-- reply, forward, toggleable bookmark and pin, edit, delete, and more menu.
local emoji_picker = use "emoji-picker"
local message_actions = use "message-actions"

type State = {
	bookmarked: boolean,
	pinned: boolean,
	picker_open: boolean,
	more_open: boolean,
	query: string,
	last: string,
}

local MORE_ITEMS: { any } = {
	{ id = "copy-link", label = "Copy link", icon = "link" },
	{ id = "mark-unread", label = "Mark unread", icon = "mail" },
	{ id = "remind", label = "Remind me about this", icon = "clock" },
	"separator",
	{ id = "report", label = "Report message", icon = "flag", danger = true },
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				bookmarked = false,
				pinned = false,
				picker_open = false,
				more_open = false,
				query = "",
				last = "Click any action on the floating toolbar.",
			}
	end,

	update = function(state, msg)
		if msg == "toggle-picker" then
			state.picker_open = not state.picker_open
			state.more_open = false
			state.query = ""
		elseif msg == "toggle-more" then
			state.more_open = not state.more_open
			state.picker_open = false
		elseif msg == "bookmark" then
			state.bookmarked = not state.bookmarked
			state.last = if state.bookmarked then "Saved message for later" else "Removed bookmark"
		elseif msg == "pin" then
			state.pinned = not state.pinned
			state.last = if state.pinned then "Pinned message to channel" else "Unpinned message"
		elseif msg == "reply" then
			state.last = "Opened thread reply"
		elseif msg == "forward" then
			state.last = "Opened forward dialog"
		elseif msg == "edit" then
			state.last = "Entered inline edit mode"
		elseif msg == "delete" then
			state.last = "Delete requested"
		elseif type(msg) == "table" and msg.search then
			state.query = msg.value or ""
		elseif type(msg) == "table" and (msg.react or msg.pick) then
			local emoji = msg.react or msg.pick
			state.last = `Reacted with {emoji}`
			state.picker_open = false
		elseif type(msg) == "table" and msg.action then
			state.last = `Menu action: {msg.action}`
			state.more_open = false
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			ui.row {
				align = "center",
				message_actions {
					quick_reactions = { "👍", "👀", "🚀" },
					add_reaction = "toggle-picker",
					picker_open = state.picker_open,
					picker = emoji_picker {
						recent = { "👍", "🎉", "❤️", "🚀", "👀" },
						query = state.query,
						search = { search = true },
						cancel = "toggle-picker",
						focus = true,
					},
					reply = "reply",
					forward = "forward",
					bookmark = "bookmark",
					bookmarked = state.bookmarked,
					pin = "pin",
					pinned = state.pinned,
					edit = "edit",
					delete = "delete",
					more = "toggle-more",
					more_open = state.more_open,
					more_items = MORE_ITEMS,
				},
			},
			ui.text { state.last, tone = "muted", size = "small" },
		}
	end,
}
