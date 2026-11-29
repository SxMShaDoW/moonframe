-- Status editor for setting presence, custom emoji (via `emoji-picker` or
-- quick preset chips), custom status text and expiration, with Clear / Save.
local presence_dot = use "presence-dot"
local status_editor = use "status-editor"

type State = {
	status: string,
	emoji: string,
	text: string,
	expires: string,
	emoji_open: boolean,
	emoji_query: string,
	saved_summary: string,
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				status = "online",
				emoji = "🎧",
				text = "Deep work",
				expires = "1h",
				emoji_open = false,
				emoji_query = "",
				saved_summary = "Pick a presence, choose an emoji or preset, and Save",
			}
	end,

	update = function(state, msg)
		local action = if type(msg) == "table" then msg.msg else msg
		if action == "toggle-emoji" then
			state.emoji_open = not state.emoji_open
			state.emoji_query = ""
		elseif action == "close-emoji" then
			state.emoji_open = false
		elseif action == "clear" then
			state.emoji = ""
			state.text = ""
			state.expires = "never"
			state.saved_summary = "Cleared custom status"
		elseif action == "save" then
			if type(msg) == "table" and msg.value ~= nil then
				state.text = msg.value
			end
			state.emoji_open = false
			local detail = if state.text ~= "" then ` — {state.emoji} {state.text}` else ""
			state.saved_summary = `Saved: {state.status}{detail} (clears: {state.expires})`
		elseif type(msg) == "table" then
			if msg.presence then
				state.status = msg.presence
			elseif msg.emoji then
				state.emoji = msg.emoji
				state.emoji_open = false
			elseif msg.preset then
				state.emoji = msg.preset.emoji or ""
				state.text = msg.preset.text or ""
				if msg.preset.expires then
					state.expires = msg.preset.expires
				end
			elseif msg.expires then
				state.expires = msg.expires
			elseif action == "edit-text" then
				state.text = msg.value or ""
			elseif action == "emoji-search" then
				state.emoji_query = msg.value or ""
			end
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			ui.row {
				gap = "normal",
				align = "center",
				presence_dot {
					status = state.status,
					chip = true,
					emoji = if state.emoji ~= "" then state.emoji else nil,
					text = if state.text ~= "" then state.text else nil,
				},
				ui.text { state.saved_summary, size = "small", tone = "muted", truncate = true },
			},
			status_editor {
				status = state.status,
				emoji = state.emoji,
				text = state.text,
				expires = state.expires,
				text_change = "edit-text",
				emoji_open = state.emoji_open,
				emoji_toggle = "toggle-emoji",
				emoji_dismiss = "close-emoji",
				emoji_query = state.emoji_query,
				emoji_search = "emoji-search",
				clear = "clear",
				save = "save",
			},
		}
	end,
}
