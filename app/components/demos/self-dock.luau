-- Bottom-left current-user account strip: click the avatar/name area to open
-- `status-editor` in a popover, toggle mic mute or headphones deafen, or open
-- user settings.
local self_dock = use "self-dock"
local status_editor = use "status-editor"

type State = {
	status: string,
	emoji: string,
	status_text: string,
	expires: string,
	editor_open: boolean,
	emoji_open: boolean,
	emoji_query: string,
	muted: boolean,
	deafened: boolean,
	note: string,
}

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				status = "online",
				emoji = "🎧",
				status_text = "Focus mode",
				expires = "1h",
				editor_open = false,
				emoji_open = false,
				emoji_query = "",
				muted = false,
				deafened = false,
				note = "Click your name to edit status, or toggle mute / deafen",
			}
	end,

	update = function(state, msg)
		if msg == "toggle-status" then
			state.editor_open = not state.editor_open
			state.emoji_open = false
		elseif msg == "close-status" then
			state.editor_open = false
			state.emoji_open = false
		elseif msg == "toggle-emoji" then
			state.emoji_open = not state.emoji_open
			state.emoji_query = ""
		elseif msg == "close-emoji" then
			state.emoji_open = false
		elseif msg == "toggle-mute" then
			state.muted = not state.muted
			state.note = if state.muted then "Microphone muted" else "Microphone unmuted"
		elseif msg == "toggle-deafen" then
			state.deafened = not state.deafened
			if state.deafened then
				state.muted = true
			end
			state.note = if state.deafened then "Audio deafened" else "Audio undeafened"
		elseif msg == "settings" then
			state.note = "Opened user settings"
		elseif msg == "clear-status" then
			state.emoji = ""
			state.status_text = ""
			state.expires = "never"
			state.note = "Cleared custom status"
		elseif msg == "save-status" then
			state.editor_open = false
			state.emoji_open = false
			state.note = `Status saved ({state.status})`
		elseif type(msg) == "table" then
			if msg.presence then
				state.status = msg.presence
			elseif msg.emoji then
				state.emoji = msg.emoji
				state.emoji_open = false
			elseif msg.preset then
				state.emoji = msg.preset.emoji or ""
				state.status_text = msg.preset.text or ""
				if msg.preset.expires then
					state.expires = msg.preset.expires
				end
			elseif msg.expires then
				state.expires = msg.expires
			elseif msg.msg == "edit-text" then
				state.status_text = msg.value or ""
			elseif msg.msg == "emoji-search" then
				state.emoji_query = msg.value or ""
			end
		end
	end,

	view = function(state)
		return ui.column {
			gap = "normal",
			width = 280,
			ui.text { state.note, size = "small", tone = "muted" },
			ui.popover {
				class = "status-editor-popover",
				open = state.editor_open,
				dismiss = "close-status",
				side = "bottom",
				align = "start",
				gap = 6,
				width = 320,
				content = status_editor {
					status = state.status,
					emoji = state.emoji,
					text = state.status_text,
					expires = state.expires,
					text_change = "edit-text",
					emoji_open = state.emoji_open,
					emoji_toggle = "toggle-emoji",
					emoji_dismiss = "close-emoji",
					emoji_query = state.emoji_query,
					emoji_search = "emoji-search",
					clear = "clear-status",
					save = "save-status",
				},
				self_dock {
					name = "Alex Rivera",
					handle = "@arivera",
					status = state.status,
					emoji = state.emoji,
					status_text = state.status_text,
					status_active = state.editor_open,
					status_msg = "toggle-status",
					muted = state.muted,
					mute_msg = "toggle-mute",
					deafened = state.deafened,
					deafen_msg = "toggle-deafen",
					settings_msg = "settings",
					width = 280,
				},
			},
		}
	end,
}
