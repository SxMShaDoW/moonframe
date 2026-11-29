-- Popover or dialog content for setting one's own chat presence (Online, Away,
-- Do Not Disturb, Invisible), entering a custom status emoji (integrated with
-- `emoji-picker` and quick preset chips) + status text, picking an expiration
-- (30 minutes, 1 hour, Today, Don't clear), and Clear / Save actions.

local emoji_picker = use "emoji-picker"
local presence_dot = use "presence-dot"

type Preset = {
	emoji: string,
	text: string,
	expires: string?,
}

type Props = {
	status: string?,
	emoji: string?,
	text: string?,
	expires: string?,
	presence_event: string?,
	text_id: string?,
	text_placeholder: string?,
	text_change: any,
	emoji_open: boolean?,
	emoji_toggle: any,
	emoji_dismiss: any,
	emoji_event: string?,
	emoji_query: string?,
	emoji_search: any,
	recent_emoji: { string }?,
	presets: { Preset }?,
	preset_event: string?,
	expires_event: string?,
	clear: any,
	save: any,
	cancel: any,
	save_label: string?,
	clear_label: string?,
	width: number?,
	to: string?,
}

local PRESENCES = {
	{ id = "online", label = "Online", hint = "Available to chat" },
	{ id = "away", label = "Away", hint = "Stepped away briefly" },
	{ id = "dnd", label = "Do Not Disturb", hint = "Mute notifications" },
	{ id = "invisible", label = "Invisible", hint = "Appear offline" },
}

local EXPIRATIONS = {
	{ id = "30m", label = "30 minutes" },
	{ id = "1h", label = "1 hour" },
	{ id = "today", label = "Today" },
	{ id = "never", label = "Don't clear" },
}

local DEFAULT_PRESETS: { Preset } = {
	{ emoji = "📅", text = "In a meeting", expires = "1h" },
	{ emoji = "🎧", text = "Focus time", expires = "1h" },
	{ emoji = "☕", text = "On a break", expires = "30m" },
	{ emoji = "🌴", text = "Out of office", expires = "today" },
}

return component {
	title = "Status Editor",
	category = "Overlays",
	icon = "smile-plus",
	description = "Popover or dialog content for setting chat presence (Online, Away, Do Not Disturb, Invisible), custom status emoji + text with integrated emoji-picker and quick presets, expiration, and Clear / Save.",
	when = "Open inside a `ui.popover` (with `class = \"status-editor-popover\"`) from `self-dock` or inside a `dialog` so users can update their availability and custom status.",
	props = {
		["status"] = "selected presence: online | away | dnd | invisible (default \"online\")",
		["emoji"] = "current custom status emoji",
		["text"] = "current custom status text",
		["expires"] = "selected expiration id: \"30m\" | \"1h\" | \"today\" | \"never\" (default \"never\")",
		["presence_event"] = "message key sent when picking a presence (default \"presence\": `{ presence = id }`)",
		["text_id"] = "input id for the custom status field (default \"status-editor-text\")",
		["text_placeholder"] = "placeholder for the custom status input (default \"What's your status?\")",
		["text_change"] = "message sent as the status text changes, with `value`",
		["emoji_open"] = "true while the integrated `emoji-picker` popover is open",
		["emoji_toggle"] = "message sent when clicking the emoji button to toggle the picker",
		["emoji_dismiss"] = "message sent on Escape or clicking outside the emoji picker",
		["emoji_event"] = "message key sent when an emoji is picked (default \"emoji\": `{ emoji = \"🎯\" }`)",
		["emoji_query"] = "search text inside the emoji picker",
		["emoji_search"] = "message sent when searching inside the emoji picker",
		["recent_emoji"] = "recent emoji shown at the top of the picker",
		["presets"] = "quick preset chips `{ { emoji, text, expires? } }`; pass `{}` to hide",
		["preset_event"] = "message key sent when clicking a preset chip (default \"preset\")",
		["expires_event"] = "message key sent when picking an expiration (default \"expires\": `{ expires = id }`)",
		["clear"] = "message sent by the Clear button",
		["save"] = "message sent by the Save button and Enter in the status field",
		["cancel"] = "optional message sent by a Cancel button",
		["save_label"] = "label on the save button (default \"Save\")",
		["clear_label"] = "label on the clear button (default \"Clear\")",
		["width"] = "editor width in pixels (default 320)",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".status-editor"] = {
			background = "card",
			padding = 14,
			gap = 12,
			radius = 12,
		},
		[".status-editor-popover"] = {
			padding = 0,
			radius = 12,
		},
		[".status-editor-heading"] = {
			size = "small",
			weight = "semibold",
			color = "muted-foreground",
		},
		[".status-editor-presence"] = {
			padding = { 6, 8 },
			radius = 8,
			gap = 8,
		},
		[".status-editor-presence:hover"] = {
			background = "list-hover",
		},
		[".status-editor-presence:selected"] = {
			background = "accent/12",
		},
		[".status-editor-presence-label"] = {
			weight = "medium",
			size = "small",
		},
		[".status-editor-presence-hint"] = {
			size = "small",
			color = "muted-foreground",
		},
		[".status-editor-check"] = {
			color = "accent",
			size = "small",
		},
		[".status-editor-emoji-btn"] = {
			width = 32,
			height = 32,
			radius = 8,
			border = "all",
			border_color = "border",
			background = "background",
			color = "muted-foreground",
		},
		[".status-editor-emoji-btn:hover"] = {
			background = "list-hover",
			color = "foreground",
		},
		[".status-editor-preset"] = {
			padding = { 3, 8 },
			radius = 999,
			gap = 5,
			border = "all",
			border_color = "border",
			background = "background",
		},
		[".status-editor-preset:hover"] = {
			background = "list-hover",
		},
		[".status-editor-preset:selected"] = {
			background = "accent/12",
			border_color = "accent/50",
		},
		[".status-editor-expire"] = {
			padding = { 4, 8 },
			radius = 6,
			border = "all",
			border_color = "border",
			background = "background",
			color = "muted-foreground",
			size = "small",
		},
		[".status-editor-expire:hover"] = {
			background = "list-hover",
			color = "foreground",
		},
		[".status-editor-expire:selected"] = {
			background = "accent/15",
			border_color = "accent/50",
			color = "accent",
			weight = "medium",
		},
		[".status-editor-footer"] = {
			padding = { 10, 0, 0, 0 },
			border = "top",
			border_color = "border",
			gap = 8,
		},
	},
	example = {
		status = "online",
		emoji = "🎧",
		text = "Deep work",
		expires = "1h",
		text_change = "edit-text",
		emoji_toggle = "toggle-emoji",
		clear = "clear",
		save = "save",
	},
	usage = [[local status_editor = use "status-editor"

status_editor {
	status = state.status, emoji = state.emoji, text = state.text,
	expires = state.expires,
	text_change = "edit-text",
	emoji_open = state.emoji_open, emoji_toggle = "toggle-emoji",
	emoji_dismiss = "close-emoji", emoji_query = state.emoji_query,
	emoji_search = "emoji-search",
	clear = "clear-status", save = "save-status",
}]],

	build = function(props: Props)
		local current_status = props.status or "online"
		local current_expires = props.expires or "never"
		local presence_event = props.presence_event or "presence"
		local preset_event = props.preset_event or "preset"
		local expires_event = props.expires_event or "expires"
		local emoji_event = props.emoji_event or "emoji"
		local has_emoji = props.emoji ~= nil and props.emoji ~= ""
		local has_custom = has_emoji or (props.text ~= nil and props.text ~= "")

		local presence_rows: { Element } = {}
		for _, item in PRESENCES do
			local active = current_status == item.id
			table.insert(
				presence_rows,
				ui.row {
					class = "status-editor-presence",
					align = "center",
					selected = active,
					msg = { [presence_event] = item.id },
					to = props.to,
					presence_dot { status = item.id, size = "small" },
					ui.column {
						grow = true,
						gap = "none",
						ui.text { item.label, class = "status-editor-presence-label" },
						ui.text { item.hint, class = "status-editor-presence-hint" },
					},
					active and ui.icon { name = "check", class = "status-editor-check" },
				}
			)
		end

		local emoji_trigger = ui.row {
			class = "status-editor-emoji-btn",
			width = 32,
			height = 32,
			shrink = false,
			align = "center",
			justify = "center",
			msg = props.emoji_toggle,
			to = props.to,
			tooltip = "Choose status emoji",
			if has_emoji
				then ui.text { props.emoji :: string }
				else ui.icon { name = "smile-plus", size = "small" },
		}

		local emoji_control: Element = emoji_trigger
		if props.emoji_toggle ~= nil or props.emoji_open ~= nil then
			emoji_control = ui.popover {
				class = "emoji-picker-popover",
				open = props.emoji_open == true,
				dismiss = props.emoji_dismiss,
				side = "bottom",
				align = "start",
				gap = 6,
				to = props.to,
				content = emoji_picker {
					recent = props.recent_emoji or { "🎧", "📅", "☕", "🌴", "🚀", "🔥", "💡", "🎯" },
					event = emoji_event,
					query = props.emoji_query,
					search = props.emoji_search,
					cancel = props.emoji_dismiss,
					focus = true,
					to = props.to,
				},
				emoji_trigger,
			}
		end

		local presets = if props.presets ~= nil then props.presets else DEFAULT_PRESETS
		local preset_chips: { Element } = {}
		for _, preset in presets do
			local matched = props.emoji == preset.emoji and props.text == preset.text
			table.insert(
				preset_chips,
				ui.row {
					class = "status-editor-preset",
					hug = true,
					shrink = false,
					align = "center",
					selected = matched,
					msg = { [preset_event] = { emoji = preset.emoji, text = preset.text, expires = preset.expires } },
					to = props.to,
					ui.text { preset.emoji, size = "small" },
					ui.text { preset.text, size = "small" },
				}
			)
		end

		local expire_chips: { Element } = {}
		for _, option in EXPIRATIONS do
			local active = current_expires == option.id
			table.insert(
				expire_chips,
				ui.row {
					class = "status-editor-expire",
					hug = true,
					shrink = false,
					align = "center",
					selected = active,
					msg = { [expires_event] = option.id },
					to = props.to,
					ui.text { option.label, size = "small" },
				}
			)
		end

		return ui.column {
			class = "status-editor",
			width = props.width or 320,
			ui.column {
				gap = "small",
				ui.text { "PRESENCE", class = "status-editor-heading" },
				ui.column { gap = "none", table.unpack(presence_rows) },
			},
			ui.column {
				gap = "small",
				ui.text { "CUSTOM STATUS", class = "status-editor-heading" },
				ui.row {
					gap = "small",
					align = "center",
					emoji_control,
					ui.input {
						id = props.text_id or "status-editor-text",
						value = props.text,
						placeholder = props.text_placeholder or "What's your status?",
						change = props.text_change,
						submit = props.save,
						grow = true,
						to = props.to,
					},
				},
				#preset_chips > 0 and ui.row {
					gap = "small",
					wrap = true,
					table.unpack(preset_chips),
				},
			},
			ui.column {
				gap = "small",
				ui.text { "CLEAR AFTER", class = "status-editor-heading" },
				ui.row {
					gap = "small",
					wrap = true,
					table.unpack(expire_chips),
				},
			},
			ui.row {
				class = "status-editor-footer",
				align = "center",
				props.clear ~= nil and ui.button {
					props.clear_label or "Clear",
					variant = "ghost",
					small = true,
					disabled = not has_custom,
					msg = props.clear,
					to = props.to,
				},
				ui.spacer(),
				props.cancel ~= nil and ui.button {
					"Cancel",
					variant = "ghost",
					small = true,
					msg = props.cancel,
					to = props.to,
				},
				props.save ~= nil and ui.button {
					props.save_label or "Save",
					variant = "primary",
					small = true,
					msg = props.save,
					to = props.to,
				},
			},
		}
	end,
}
