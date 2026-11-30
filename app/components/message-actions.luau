-- A floating action pill/toolbar for a chat message: quick reaction emojis,
-- add reaction (with optional `emoji-picker` popover), reply in thread,
-- forward, bookmark, pin, edit, delete, and a more-actions `menu` popover.

local menu = use "menu"

type Props = {
	quick_reactions: { string }?,
	react: string?,
	add_reaction: any,
	picker: any,
	picker_open: boolean?,
	picker_dismiss: any,
	reply: any,
	forward: any,
	bookmark: any,
	bookmarked: boolean?,
	pin: any,
	pinned: boolean?,
	edit: any,
	delete: any,
	more: any,
	more_items: { any }?,
	more_open: boolean?,
	more_dismiss: any,
	more_event: string?,
	extra: { any }?,
	to: string?,
}

local DEFAULT_QUICK: { string } = { "👍", "👀", "🚀" }

local function action_button(icon: string, tooltip: string, msg: any, to: string?, active: boolean?, danger: boolean?): Element
	local class = { "message-actions-btn" }
	if danger then
		table.insert(class, "message-actions-btn-danger")
	end
	return ui.row {
		class = class,
		width = 26,
		height = 26,
		align = "center",
		justify = "center",
		shrink = false,
		selected = active == true,
		tooltip = tooltip,
		msg = msg,
		to = to,
		ui.icon { name = icon :: any, size = "small" },
	}
end

return component {
	title = "Message Actions",
	category = "Messaging",
	icon = "ellipsis",
	description = "A floating action toolbar for a message: quick emoji reactions, add reaction, reply in thread, forward, bookmark, pin, edit, delete, and a more menu.",
	when = "Floated over a hovered or selected `message-row` (composed automatically via `message-row`'s `actions` prop, or placed standalone). For formatting selected text use `selection-toolbar`; for a standalone reaction list use `reaction-bar`.",
	props = {
		["quick_reactions"] = "list of quick-react emoji (default `{ \"👍\", \"👀\", \"🚀\" }`; pass `{}` to hide)",
		["react"] = "message key a quick reaction sends its emoji under (default \"react\": `{ react = \"👍\" }`)",
		["add_reaction"] = "message for the add-reaction button (`smile-plus`); omit to hide",
		["picker"] = "optional `emoji-picker` element opened in a popover on the add-reaction button",
		["picker_open"] = "show the emoji picker popover",
		["picker_dismiss"] = "dismiss message for the emoji picker popover (default `add_reaction`)",
		["reply"] = "message for the reply-in-thread button (`message-square`)",
		["forward"] = "message for the forward button (`share`)",
		["bookmark"] = "message for the bookmark button (`bookmark`)",
		["bookmarked"] = "highlight the bookmark button as active",
		["pin"] = "message for the pin button (`pin`)",
		["pinned"] = "highlight the pin button as active",
		["edit"] = "message for the edit button (`pencil`)",
		["delete"] = "message for the delete button (`trash-2`, danger style)",
		["more"] = "message for the more-actions button (`ellipsis`)",
		["more_items"] = "`menu` items shown in a popover on the more button while `more_open` is true",
		["more_open"] = "show the more-actions popover",
		["more_dismiss"] = "dismiss message for the more-actions popover (default `more`)",
		["more_event"] = "event key for `menu` picks (default \"action\")",
		["extra"] = "additional custom action elements inserted before the more button",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".message-actions"] = {
			gap = 2,
			padding = { 2, 4 },
			radius = 8,
			background = "card",
			border = "all",
			border_color = "border",
			shadow = "small",
		},
		[".message-actions-emoji"] = { radius = 6 },
		[".message-actions-emoji:hover"] = { background = "list-hover" },
		[".message-actions-emoji-text"] = { size = "small" },
		[".message-actions-sep"] = { background = "border", margin = { 0, 2 } },
		[".message-actions-btn"] = { radius = 6, color = "muted-foreground" },
		[".message-actions-btn:hover"] = { background = "list-hover", color = "foreground" },
		[".message-actions-btn:selected"] = { background = "accent/12", color = "accent" },
		[".message-actions-btn-danger"] = { color = "muted-foreground" },
		[".message-actions-btn-danger:hover"] = { background = "danger/12", color = "danger" },
		[".message-actions-menu"] = { padding = 0, radius = 10 },
	},
	example = {
		add_reaction = "add-reaction",
		reply = "reply",
		forward = "forward",
		bookmark = "bookmark",
		pin = "pin",
		edit = "edit",
		delete = "delete",
		more = "more",
	},
	usage = [[local message_actions = use "message-actions"

message_actions {
	quick_reactions = { "👍", "👀", "🚀" },
	add_reaction = "add-reaction",
	reply = { reply = id },
	bookmark = { bookmark = id },
	bookmarked = msg.bookmarked,
	edit = { edit = id },
	delete = { delete = id },
	more = "toggle-more",
	more_open = state.more_open,
	more_items = { { id = "copy-link", label = "Copy link", icon = "link" } },
}]],

	build = function(props: Props)
		local quick = if props.quick_reactions ~= nil then props.quick_reactions else DEFAULT_QUICK
		local react_key = props.react or "react"
		local emoji_buttons: { Element } = {}
		for _, emoji in quick do
			table.insert(emoji_buttons, ui.row {
				class = "message-actions-emoji",
				width = 26,
				height = 26,
				align = "center",
				justify = "center",
				shrink = false,
				tooltip = `React with {emoji}`,
				msg = { [react_key] = emoji },
				to = props.to,
				ui.text { emoji, class = "message-actions-emoji-text" },
			})
		end

		local tools: { Element } = {}
		if props.add_reaction ~= nil then
			local add_btn = action_button("smile-plus", "Add reaction", props.add_reaction, props.to, props.picker_open, false)
			if props.picker then
				add_btn = ui.popover {
					class = "emoji-picker-popover",
					open = props.picker_open == true,
					dismiss = if props.picker_dismiss ~= nil then props.picker_dismiss else props.add_reaction,
					to = props.to,
					side = "bottom",
					align = "end",
					gap = 4,
					content = props.picker,
					add_btn,
				}
			end
			table.insert(tools, add_btn)
		end
		if props.reply ~= nil then
			table.insert(tools, action_button("message-square", "Reply in thread", props.reply, props.to, false, false))
		end
		if props.forward ~= nil then
			table.insert(tools, action_button("share", "Forward message", props.forward, props.to, false, false))
		end
		if props.bookmark ~= nil then
			table.insert(
				tools,
				action_button(
					"bookmark",
					if props.bookmarked then "Remove bookmark" else "Save for later",
					props.bookmark,
					props.to,
					props.bookmarked,
					false
				)
			)
		end
		if props.pin ~= nil then
			table.insert(
				tools,
				action_button(
					"pin",
					if props.pinned then "Unpin message" else "Pin message",
					props.pin,
					props.to,
					props.pinned,
					false
				)
			)
		end
		if props.edit ~= nil then
			table.insert(tools, action_button("pencil", "Edit message", props.edit, props.to, false, false))
		end
		if props.delete ~= nil then
			table.insert(tools, action_button("trash-2", "Delete message", props.delete, props.to, false, true))
		end
		for _, item in props.extra or {} do
			table.insert(tools, item)
		end
		if props.more ~= nil then
			local more_btn = action_button("ellipsis", "More actions", props.more, props.to, props.more_open, false)
			if props.more_items and #props.more_items > 0 then
				more_btn = ui.popover {
					class = "message-actions-menu",
					open = props.more_open == true,
					dismiss = if props.more_dismiss ~= nil then props.more_dismiss else props.more,
					to = props.to,
					side = "bottom",
					align = "end",
					gap = 4,
					width = 190,
					content = menu {
						items = props.more_items,
						event = props.more_event or "action",
						to = props.to,
					},
					more_btn,
				}
			end
			table.insert(tools, more_btn)
		end

		local children: { Element } = {}
		for _, btn in emoji_buttons do
			table.insert(children, btn)
		end
		if #emoji_buttons > 0 and #tools > 0 then
			table.insert(children, ui.row { class = "message-actions-sep", width = 1, height = 16, shrink = false })
		end
		for _, tool in tools do
			table.insert(children, tool)
		end

		return ui.row {
			class = "message-actions",
			align = "center",
			hug = true,
			shrink = false,
			table.unpack(children),
		}
	end,
}
