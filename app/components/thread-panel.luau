-- A right-hand thread pane: header ("Thread", channel subtitle, close ×),
-- parent message, "N replies" divider, scrolling reply list (`follow = true`),
-- optional "Also send to #channel" checkbox, and a composer/footer slot.

local checkbox = use "checkbox"
local icon_button = use "icon-button"
local message_row = use "message-row"
local typing_indicator = use "typing-indicator"

type Props = {
	title: string?,
	channel: string?,
	close: any,
	header_actions: { any }?,
	parent: any,
	reply_count: number?,
	also_send: boolean?,
	also_send_msg: any,
	also_send_label: string?,
	typing: any,
	composer: any,
	footer: any,
	width: number?,
	height: number?,
	to: string?,
	[number]: any,
}

local function positional(props: any): { any }
	local keys = {}
	for key, child in props do
		if type(key) == "number" and child then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	local list = table.create(#keys)
	for _, key in keys do
		table.insert(list, props[key])
	end
	return list
end

local function is_element(value: any): boolean
	return type(value) == "table" and type(value.type) == "string"
end

return component {
	title = "Thread Panel",
	category = "Messaging",
	icon = "panel-right",
	description = "A right-hand thread pane with header, channel subtitle, close button, parent message, reply count divider, scrolling reply list (`follow = true`), \"Also send to #channel\" checkbox, and composer slot.",
	when = "Open beside a channel feed (typically inside a right `ui.pane`) when the user clicks a `thread-summary` or replies in a thread. For the inline summary under the parent message use `thread-summary`.",
	props = {
		["title"] = "header title (default \"Thread\")",
		["channel"] = "channel subtitle beside the title (e.g. \"#design-systems\")",
		["close"] = "message sent by the close × button (omit to hide)",
		["header_actions"] = "extra elements placed in the header before the close button",
		["parent"] = "the parent message: a `message-row` element or a props table for `message-row`",
		["reply_count"] = "number shown in the \"N replies\" divider (defaults to the number of child replies)",
		["also_send"] = "checked state of the \"Also send to #channel\" checkbox",
		["also_send_msg"] = "message sent when toggling \"Also send to #channel\" (checkbox shows when this or `also_send` is set)",
		["also_send_label"] = "custom label for the checkbox (default \"Also send to <channel>\")",
		["typing"] = "optional `typing-indicator` element or list of typing names shown above the composer",
		["composer"] = "composer element placed in the footer",
		["footer"] = "footer element placed below `composer` (or used as the composer slot)",
		["width"] = "optional fixed width in pixels (leave unset to fill its pane)",
		["height"] = "optional fixed height in pixels (leave unset to grow)",
		["to"] = "mod to send messages to, if not the drawing one",
		["[children]"] = "reply elements (typically `message-row`s) rendered in the scrolling reply list",
	},
	styles = {
		[".thread-panel"] = {
			background = "background",
			border = "left",
			border_color = "border",
			gap = 0,
		},
		[".thread-panel-header"] = {
			padding = { 10, 12, 10, 14 },
			gap = 8,
			border = "bottom",
			border_color = "border",
		},
		[".thread-panel-title"] = { weight = "semibold" },
		[".thread-panel-channel"] = { size = "small", color = "muted-foreground" },
		[".thread-panel-body"] = { gap = 2, padding = { 8, 0 } },
		[".thread-panel-parent"] = { padding = { 0, 0, 4, 0 } },
		[".thread-panel-divider"] = { padding = { 6, 12 }, gap = 10 },
		[".thread-panel-divider-count"] = { size = "small", weight = "medium", color = "muted-foreground" },
		[".thread-panel-divider-line"] = { background = "border" },
		[".thread-panel-empty"] = { padding = { 16, 14 }, size = "small", color = "muted-foreground" },
		[".thread-panel-footer"] = {
			gap = 8,
			padding = { 8, 12, 12, 12 },
			border = "top",
			border_color = "border",
		},
	},
	example = {
		channel = "#design-systems",
		close = "close-thread",
		parent = {
			author = "Priya Shah",
			time = "2:14 PM",
			body = "Should we keep compact message timestamps visible on hover only, or subtly dimmed?",
		},
		also_send = false,
		also_send_msg = "toggle-also-send",
		height = 380,
		message_row {
			author = "Sam Lee",
			time = "2:16 PM",
			body = "Subtle in the gutter and brighter on hover reads well in dense channels.",
		},
		message_row {
			author = "Alex Kim",
			time = "2:18 PM",
			body = "Agreed — keeps the left column aligned without visual clutter.",
		},
	},
	usage = [[local thread_panel = use "thread-panel"
local message_row = use "message-row"
local composer = use "composer"

thread_panel {
	channel = "#engineering",
	close = "close-thread",
	parent = parent_message,
	also_send = state.also_send,
	also_send_msg = "toggle-also-send",
	composer = composer { id = "thread-reply", placeholder = "Reply…", value = state.draft, change = "draft", submit = "send", send = "send" },
	message_row { author = "Sam Lee", time = "2:16 PM", body = "Looks good!" },
}]],

	build = function(props: Props)
		local replies = positional(props)
		local count = if props.reply_count ~= nil then math.max(0, math.floor(props.reply_count)) else #replies
		local count_label = if count == 1 then "1 reply" else `{count} replies`

		local parent_el: any = false
		if props.parent ~= nil then
			local row: Element
			if is_element(props.parent) then
				row = props.parent
			else
				local parent_props = if props.to ~= nil and props.parent.to == nil
					then table.clone(props.parent)
					else props.parent
				if props.to ~= nil and parent_props.to == nil then
					parent_props.to = props.to
				end
				row = message_row(parent_props)
			end
			parent_el = ui.column { class = "thread-panel-parent", shrink = false, row }
		end

		local typing_el: any = false
		if props.typing ~= nil then
			if is_element(props.typing) then
				typing_el = props.typing
			elseif type(props.typing) == "table" then
				typing_el = typing_indicator { people = props.typing }
			end
		end

		local show_also = props.also_send_msg ~= nil or props.also_send ~= nil
		local also_label = props.also_send_label
			or (if props.channel then `Also send to {props.channel}` else "Also send to channel")

		local has_footer = typing_el ~= false or props.composer ~= nil or props.footer ~= nil or show_also

		local header_children: { any } = {
			ui.text { props.title or "Thread", class = "thread-panel-title" },
			props.channel ~= nil and ui.text { props.channel, class = "thread-panel-channel", truncate = true },
			ui.spacer(),
		}
		for _, action in props.header_actions or {} do
			table.insert(header_children, action)
		end
		if props.close ~= nil then
			table.insert(
				header_children,
				icon_button {
					icon = "close",
					tooltip = "Close thread",
					size = "small",
					msg = props.close,
					to = props.to,
				}
			)
		end

		return ui.column {
			class = "thread-panel",
			width = props.width,
			height = props.height,
			grow = props.height == nil,
			ui.row {
				class = "thread-panel-header",
				align = "center",
				shrink = false,
				table.unpack(header_children),
			},
			ui.column {
				class = "thread-panel-body",
				grow = true,
				scroll = true,
				follow = true,
				parent_el,
				ui.row {
					class = "thread-panel-divider",
					align = "center",
					shrink = false,
					ui.text { count_label, class = "thread-panel-divider-count" },
					ui.row { class = "thread-panel-divider-line", grow = true, height = 1 },
				},
				if #replies > 0
					then ui.column { gap = "none", shrink = false, table.unpack(replies) }
					else ui.text { "No replies yet. Start the thread below.", class = "thread-panel-empty" },
			},
			has_footer and ui.column {
				class = "thread-panel-footer",
				shrink = false,
				typing_el,
				props.composer or false,
				props.footer or false,
				show_also and checkbox {
					checked = props.also_send == true,
					label = also_label,
					msg = props.also_send_msg,
					to = if props.also_send_msg ~= nil then props.to else nil,
				},
			},
		}
	end,
}
