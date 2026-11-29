-- A Slack/Discord/Teams-style left-aligned message row (not a chat bubble, not
-- a bordered card). Supports full and compact/grouped modes, role-coloured
-- author names, badges, timestamps with tooltips, edited/pinned/bookmarked/
-- mentioned states, reply references, markdown or plain bodies, inline edit
-- mode, delivery/read status, and composes `reaction-bar`, `thread-summary`,
-- and `message-actions`.

local avatar = use "avatar"
local avatar_stack = use "avatar-stack"
local chat_markdown = use "chat-markdown"
local message_actions = use "message-actions"
local reaction_bar = use "reaction-bar"
local thread_summary = use "thread-summary"

type ReplyTo = {
	author: string,
	text: string,
	msg: any,
}

type ThreadInfo = {
	participants: { any }?,
	count: number,
	last_reply: string?,
	unread: boolean?,
	most: number?,
	msg: any,
}

type Props = {
	id: string?,
	author: string,
	avatar: string?,
	avatar_color: string?,
	avatar_shape: string?,
	color: string?,
	badge: string?,
	badge_tone: string?,
	author_msg: any,
	time: string?,
	short_time: string?,
	time_tooltip: string?,
	body: string?,
	markdown: boolean?,
	streaming: boolean?,
	link: any,
	tooltips: { [string]: string }?,
	compact: boolean?,
	edited: (boolean | string)?,
	pinned: (boolean | string)?,
	bookmarked: boolean?,
	mentioned: boolean?,
	reply_to: ReplyTo?,
	editing: boolean?,
	edit_value: string?,
	edit_change: any,
	edit_save: any,
	edit_cancel: any,
	status: string?,
	retry: any,
	seen_by: { any }?,
	reactions: { any }?,
	react: string?,
	add_reaction: any,
	picker: any,
	picker_open: boolean?,
	picker_dismiss: any,
	thread: ThreadInfo?,
	actions: any,
	hovered: boolean?,
	selected: boolean?,
	pointer: any,
	hover: boolean?,
	context: any,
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

local function normalize_people(list: { any }?): { any }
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

local function is_element(value: any): boolean
	return type(value) == "table" and type(value.type) == "string"
end

return component {
	title = "Message Row",
	category = "Messaging",
	icon = "message-square",
	description = "A Slack/Discord/Teams-style left-aligned message row with full/compact grouping, reply header, markdown body, inline editing, delivery status, reactions, thread summary, and floating actions.",
	when = "Messages in a channel, direct message feed, or `thread-panel`. Use `compact = true` for consecutive messages from the same author so they collapse into one visual group. For an AI assistant turn with bubbles use `chat-message`; for a PR review card use `comment-card`.",
	props = {
		["id"] = "stable message id (used for inline edit input id)",
		["author"] = "sender's display name",
		["avatar"] = "image path for the avatar (falls back to initials)",
		["avatar_color"] = "custom background colour for the initial avatar",
		["avatar_shape"] = "\"square\" (default, rounded) or \"circle\"",
		["color"] = "optional role colour for the author's name",
		["badge"] = "optional role/bot/guest tag beside the name (e.g. \"APP\", \"BOT\", \"GUEST\")",
		["badge_tone"] = "badge tint: \"accent\" (default for BOT/APP), \"muted\", \"success\", \"warning\", or \"danger\"",
		["author_msg"] = "message sent when clicking the author's name or avatar",
		["time"] = "formatted timestamp (e.g. \"2:14 PM\")",
		["short_time"] = "compact gutter timestamp override (defaults to `time`)",
		["time_tooltip"] = "full timestamp shown on hover",
		["body"] = "message text (rendered with `chat-markdown` unless `markdown = false`)",
		["markdown"] = "render `body` with `chat-markdown` (default true); set `false` for plain text",
		["streaming"] = "pass `cursor = true` to `chat-markdown` while the message streams",
		["link"] = "message sent when a markdown link is clicked",
		["tooltips"] = "map of link URLs to hover tooltips for `chat-markdown`",
		["compact"] = "collapse avatar and header for consecutive messages from the same author, aligning body to the same column with a subtle gutter timestamp",
		["edited"] = "`true` or a tooltip string (e.g. \"Edited at 2:19 PM\") to show the `(edited)` marker",
		["pinned"] = "`true` or a label string (e.g. \"Pinned by Alex\") to show the pinned indicator",
		["bookmarked"] = "show the saved/bookmarked indicator",
		["mentioned"] = "apply the mention highlight tint and left accent bar (`@you` / `@here`)",
		["reply_to"] = "optional reference header `{ author, text, msg? }` above the message",
		["editing"] = "replace the body with an inline multiline edit box",
		["edit_value"] = "current text in the inline editor (defaults to `body`)",
		["edit_change"] = "message sent on each edit in inline edit mode",
		["edit_save"] = "message sent by Save or ⌘↩ in inline edit mode",
		["edit_cancel"] = "message sent by Cancel or Escape in inline edit mode",
		["status"] = "delivery state: \"sending\" | \"sent\" | \"failed\"",
		["retry"] = "message sent by the Retry action when `status = \"failed\"`",
		["seen_by"] = "list of `{ name, src? }` (or names) rendered as a read-receipt `avatar-stack`",
		["reactions"] = "reaction list passed to `reaction-bar`",
		["react"] = "event key for `reaction-bar` clicks (default \"react\")",
		["add_reaction"] = "add-reaction message passed to `reaction-bar`",
		["picker"] = "optional `emoji-picker` element (or `true`) for `reaction-bar`",
		["picker_open"] = "whether the `reaction-bar` picker popover is open",
		["picker_dismiss"] = "dismiss message for the `reaction-bar` picker popover",
		["thread"] = "thread info `{ participants?, count, last_reply?, unread?, most?, msg? }` rendered with `thread-summary`",
		["actions"] = "a `message-actions` element or a props table for `message-actions`, floated at the top right",
		["hovered"] = "when `true`, highlights the row and reveals the gutter time and actions; when `false`, hides floating actions",
		["selected"] = "mark the row selected (e.g. jump target or active search hit)",
		["pointer"] = "pointer message on the row (combine with `hover = true` to track hover)",
		["hover"] = "send hover/leave events with `pointer`",
		["context"] = "message sent on right-click",
		["to"] = "mod to send messages to, if not the drawing one",
		["[children]"] = "embeds, attachments, code cards, or media grids under the body",
	},
	styles = {
		[".message-row"] = {
			padding = { 6, 12 },
			gap = 4,
			border = "left",
			border_color = "#00000000",
		},
		[".message-row-compact"] = { padding = { 2, 12 } },
		[".message-row:hover"] = { background = "list-hover" },
		[".message-row-hovered"] = { background = "list-hover" },
		[".message-row:selected"] = { background = "accent/10", border_color = "accent" },
		[".message-row-mentioned"] = { background = "warning/10", border_color = "warning" },
		[".message-row-mentioned:hover"] = { background = "warning/14" },
		[".message-row-pinned"] = { background = "warning/6" },
		[".message-row-meta-bar"] = { gap = 8, padding = { 0, 0, 2, 48 } },
		[".message-row-meta-tag"] = { gap = 4, color = "muted-foreground" },
		[".message-row-meta-pin"] = { color = "warning" },
		[".message-row-meta-bookmark"] = { color = "accent" },
		[".message-row-meta-text"] = { size = "small", color = "muted-foreground" },
		[".message-row-reply"] = { gap = 6, padding = { 0, 0, 2, 18 }, color = "muted-foreground" },
		[".message-row-reply:hover"] = { color = "foreground" },
		[".message-row-reply-author"] = { size = "small", weight = "semibold", color = "foreground" },
		[".message-row-reply-text"] = { size = "small", color = "muted-foreground" },
		[".message-row-main"] = { gap = 12 },
		[".message-row-gutter-time"] = { padding = { 2, 2, 0, 0 }, opacity = 0.45, color = "muted-foreground" },
		[".message-row-gutter-time:hover"] = { opacity = 1 },
		[".message-row-gutter-time-hidden"] = { opacity = 0 },
		[".message-row-gutter-time-visible"] = { opacity = 0.85 },
		[".message-row-compact-time"] = { font_size = 11, color = "muted-foreground" },
		[".message-row-content"] = { gap = 4 },
		[".message-row-header"] = { gap = 6 },
		[".message-row-author"] = { weight = "semibold", color = "foreground" },
		[".message-row-author-clickable:hover"] = { color = "accent" },
		[".message-row-badge"] = {
			radius = 4,
			padding = { 1, 5 },
			background = "secondary",
			color = "muted-foreground",
		},
		[".message-row-badge-accent"] = { background = "accent/15", color = "accent" },
		[".message-row-badge-success"] = { background = "success/15", color = "success" },
		[".message-row-badge-warning"] = { background = "warning/18", color = "warning" },
		[".message-row-badge-danger"] = { background = "danger/15", color = "danger" },
		[".message-row-badge-text"] = { font_size = 10, weight = "bold", case = "upper" },
		[".message-row-time"] = { size = "small", color = "muted-foreground" },
		[".message-row-edited"] = { size = "small", color = "muted-foreground/80" },
		[".message-row-body"] = { gap = 4 },
		[".message-row-body-sending"] = { opacity = 0.65 },
		[".message-row-text"] = { color = "foreground" },
		[".message-row-attachments"] = { gap = 6, padding = { 2, 0, 0, 0 } },
		[".message-row-edit"] = { gap = 6, padding = { 2, 0 } },
		[".message-row-edit-hint"] = { size = "small", color = "muted-foreground" },
		[".message-row-status"] = { gap = 6, padding = { 2, 0, 0, 0 } },
		[".message-row-status-sending"] = { size = "small", color = "muted-foreground" },
		[".message-row-status-sent"] = { color = "muted-foreground" },
		[".message-row-status-failed"] = { size = "small", color = "danger", weight = "medium" },
		[".message-row-retry"] = { gap = 4, padding = { 1, 6 }, radius = 6, background = "danger/12", color = "danger" },
		[".message-row-retry:hover"] = { background = "danger/20" },
		[".message-row-retry-text"] = { size = "small", weight = "medium", color = "danger" },
		[".message-row-seen"] = { gap = 6, padding = { 2, 0, 0, 0 } },
		[".message-row-seen-label"] = { size = "small", color = "muted-foreground" },
		[".message-row-reactions"] = { padding = { 2, 0, 0, 0 } },
		[".message-row-thread"] = { padding = { 2, 0, 0, 0 } },
	},
	example = {
		author = "Priya Shah",
		color = "#8b7cf6",
		badge = "maintainer",
		time = "2:14 PM",
		time_tooltip = "Today at 2:14:08 PM",
		body = "Shipped the **message feed** polish — reactions and threads line up on the same left column now.",
		reactions = { { emoji = "👍", count = 4, mine = true }, { emoji = "🚀", count = 2 } },
		thread = {
			participants = { { name = "Sam Lee" }, { name = "Alex Kim" } },
			count = 4,
			last_reply = "Last reply 2m ago",
			unread = true,
			msg = "open-thread",
		},
	},
	usage = [[local message_row = use "message-row"

message_row {
	author = "Priya Shah",
	time = "2:14 PM",
	body = "Shipped the **message feed** polish.",
	reactions = { { emoji = "👍", count = 3, mine = true } },
	thread = { participants = { "Sam", "Alex" }, count = 4, last_reply = "2m ago", msg = "open-thread" },
}
message_row { author = "Priya Shah", compact = true, time = "2:15 PM", body = "Follow-up message grouped underneath." }]],

	build = function(props: Props)
		local compact = props.compact == true
		local children = positional(props)

		local row_class = { "message-row" }
		if compact then
			table.insert(row_class, "message-row-compact")
		end
		if props.mentioned then
			table.insert(row_class, "message-row-mentioned")
		elseif props.pinned then
			table.insert(row_class, "message-row-pinned")
		end
		if props.hovered == true then
			table.insert(row_class, "message-row-hovered")
		end

		-- Top meta indicators: pinned and/or bookmarked.
		local meta_tags: { Element } = {}
		if props.pinned then
			local pin_label = if type(props.pinned) == "string" then props.pinned else "Pinned"
			table.insert(meta_tags, ui.row {
				class = "message-row-meta-tag",
				align = "center",
				hug = true,
				ui.icon { name = "pin", size = "small", class = "message-row-meta-pin" },
				ui.text { pin_label, class = "message-row-meta-text" },
			})
		end
		if props.bookmarked then
			table.insert(meta_tags, ui.row {
				class = "message-row-meta-tag",
				align = "center",
				hug = true,
				ui.icon { name = "bookmark", size = "small", class = "message-row-meta-bookmark" },
				ui.text { "Saved for later", class = "message-row-meta-text" },
			})
		end
		local meta_bar = #meta_tags > 0 and ui.row {
			class = "message-row-meta-bar",
			align = "center",
			table.unpack(meta_tags),
		}

		-- Optional reply reference header above the message.
		local reply_bar = props.reply_to ~= nil and ui.row {
			class = "message-row-reply",
			align = "center",
			msg = props.reply_to.msg,
			to = if props.reply_to.msg ~= nil then props.to else nil,
			ui.icon { name = "reply", size = "small" },
			ui.text { `@{props.reply_to.author}`, class = "message-row-reply-author" },
			ui.text { props.reply_to.text, class = "message-row-reply-text", truncate = true },
		}

		-- Left gutter: avatar in full mode, subtle timestamp in compact mode.
		local gutter: Element
		if compact then
			local time_class = { "message-row-gutter-time" }
			if props.hovered == true then
				table.insert(time_class, "message-row-gutter-time-visible")
			elseif props.hovered == false then
				table.insert(time_class, "message-row-gutter-time-hidden")
			end
			local gutter_time = props.short_time or props.time or ""
			gutter = ui.row {
				class = time_class,
				width = 36,
				justify = "end",
				align = "center",
				shrink = false,
				tooltip = props.time_tooltip or (if gutter_time ~= "" then gutter_time else nil),
				ui.text { gutter_time, class = "message-row-compact-time", truncate = true },
			}
		else
			gutter = ui.row {
				width = 36,
				justify = "center",
				align = "start",
				shrink = false,
				msg = props.author_msg,
				to = if props.author_msg ~= nil then props.to else nil,
				avatar {
					name = props.author,
					src = props.avatar,
					color = props.avatar_color,
					shape = props.avatar_shape or "square",
					size = "large",
				},
			}
		end

		-- Author header (full mode only).
		local header: any = false
		if not compact then
			local badge_el: any = false
			if props.badge and props.badge ~= "" then
				local upper = string.upper(props.badge)
				local tone = props.badge_tone
				if tone == nil and (upper == "BOT" or upper == "APP") then
					tone = "accent"
				end
				local badge_class = { "message-row-badge" }
				if tone and tone ~= "muted" and tone ~= "normal" then
					table.insert(badge_class, `message-row-badge-{tone}`)
				end
				badge_el = ui.row {
					class = badge_class,
					align = "center",
					hug = true,
					shrink = false,
					ui.text { props.badge, class = "message-row-badge-text" },
				}
			end

			local author_class = if props.author_msg ~= nil
				then { "message-row-author", "message-row-author-clickable" }
				else "message-row-author"
			local edited_tip = if type(props.edited) == "string" then props.edited else "Edited"

			header = ui.row {
				class = "message-row-header",
				align = "center",
				wrap = true,
				ui.row {
					hug = true,
					msg = props.author_msg,
					to = if props.author_msg ~= nil then props.to else nil,
					ui.text {
						props.author,
						class = author_class,
						style = if props.color then { color = props.color } else nil,
					},
				},
				badge_el,
				props.time ~= nil and ui.text {
					props.time,
					class = "message-row-time",
					tooltip = props.time_tooltip,
				},
				props.edited and ui.text { "(edited)", class = "message-row-edited", tooltip = edited_tip },
				props.status == "sent" and ui.icon {
					name = "check",
					size = "small",
					class = "message-row-status-sent",
					tooltip = "Sent",
				},
			}
		end

		-- Body: inline edit mode, markdown, or plain text.
		local body_el: any = false
		if props.editing then
			local edit_keys: { [string]: any }? = if props.edit_cancel ~= nil
				then { escape = props.edit_cancel }
				else nil
			local input_to = if props.edit_change ~= nil or props.edit_save ~= nil or props.edit_cancel ~= nil
				then props.to
				else nil
			body_el = ui.column {
				class = "message-row-edit",
				ui.input {
					id = "message-edit-" .. (props.id or "active"),
					value = if props.edit_value ~= nil then props.edit_value else (props.body or ""),
					multiline = true,
					rows = 2,
					max_rows = 8,
					focus = true,
					change = props.edit_change,
					submit = props.edit_save,
					keys = edit_keys,
					to = input_to,
				},
				ui.row {
					align = "center",
					gap = "small",
					ui.text { "Esc to cancel · ⌘↵ to save", class = "message-row-edit-hint" },
					ui.spacer(),
					ui.button {
						"Cancel",
						variant = "ghost",
						small = true,
						msg = props.edit_cancel,
						to = if props.edit_cancel ~= nil then props.to else nil,
					},
					ui.button {
						"Save",
						variant = "primary",
						small = true,
						msg = props.edit_save,
						to = if props.edit_save ~= nil then props.to else nil,
					},
				},
			}
		elseif props.body and props.body ~= "" then
			local body_class = if props.status == "sending"
				then { "message-row-body", "message-row-body-sending" }
				else "message-row-body"
			local rendered: Element
			if props.markdown == false then
				local paragraphs: { Element } = {}
				for _, paragraph in string.split(props.body, "\n\n") do
					if paragraph ~= "" then
						table.insert(paragraphs, ui.text { paragraph, class = "message-row-text", wrap = true })
					end
				end
				rendered = ui.column { gap = "small", table.unpack(paragraphs) }
			else
				rendered = chat_markdown {
					text = props.body,
					cursor = props.streaming,
					link = props.link,
					to = props.to,
					tooltips = props.tooltips,
				}
			end
			body_el = ui.column {
				class = body_class,
				rendered,
				compact and props.edited and ui.text {
					"(edited)",
					class = "message-row-edited",
					tooltip = if type(props.edited) == "string" then props.edited else "Edited",
				},
			}
		end

		-- Delivery status (sending / failed) and read receipts (`seen_by`).
		local status_el: any = false
		if props.status == "sending" then
			status_el = ui.row {
				class = "message-row-status",
				align = "center",
				ui.icon { name = "loader-circle", spin = true, size = "small", class = "message-row-status-sending" },
				ui.text { "Sending…", class = "message-row-status-sending" },
			}
		elseif props.status == "failed" then
			status_el = ui.row {
				class = "message-row-status",
				align = "center",
				ui.icon { name = "circle-alert", size = "small", class = "message-row-status-failed" },
				ui.text { "Failed to send", class = "message-row-status-failed" },
				props.retry ~= nil and ui.row {
					class = "message-row-retry",
					align = "center",
					hug = true,
					msg = props.retry,
					to = props.to,
					ui.icon { name = "refresh-cw", size = "small" },
					ui.text { "Retry", class = "message-row-retry-text" },
				},
			}
		end

		local seen_people = normalize_people(props.seen_by)
		local seen_el = #seen_people > 0 and ui.row {
			class = "message-row-seen",
			align = "center",
			ui.text { "Seen by", class = "message-row-seen-label" },
			avatar_stack { people = seen_people, most = 4, size = "small" },
		}

		-- Composed reaction bar.
		local has_reactions = (props.reactions ~= nil and #props.reactions > 0) or props.add_reaction ~= nil
		local reactions_el = has_reactions and ui.row {
			class = "message-row-reactions",
			reaction_bar {
				reactions = props.reactions,
				react = props.react,
				add_reaction = props.add_reaction,
				picker = props.picker,
				picker_open = props.picker_open,
				dismiss = props.picker_dismiss,
				to = props.to,
			},
		}

		-- Composed thread summary.
		local thread_el: any = false
		if props.thread and (props.thread.count or 0) > 0 then
			thread_el = ui.row {
				class = "message-row-thread",
				thread_summary {
					participants = props.thread.participants,
					count = props.thread.count,
					last_reply = props.thread.last_reply,
					unread = props.thread.unread,
					most = props.thread.most,
					msg = props.thread.msg,
					to = props.to,
				},
			}
		end

		-- Optional floating `message-actions` pill (shown unless `hovered == false` or editing).
		local actions_el: any = false
		if props.actions ~= nil and not props.editing and props.hovered ~= false then
			local bar: Element
			if is_element(props.actions) then
				bar = props.actions
			else
				local action_props = if props.to and props.actions.to == nil
					then table.clone(props.actions)
					else props.actions
				if props.to and action_props.to == nil then
					action_props.to = props.to
				end
				bar = message_actions(action_props)
			end
			actions_el = ui.row {
				float = { top = 2, right = 10 },
				hug = true,
				bar,
			}
		end

		local root_to = if props.pointer ~= nil or props.context ~= nil then props.to else nil

		return ui.column {
			class = row_class,
			shrink = false,
			selected = props.selected == true,
			pointer = props.pointer,
			hover = props.hover,
			context = props.context,
			to = root_to,
			meta_bar,
			reply_bar,
			ui.row {
				class = "message-row-main",
				align = "start",
				gutter,
				ui.column {
					class = "message-row-content",
					grow = true,
					header,
					body_el,
					#children > 0 and ui.column {
						class = "message-row-attachments",
						table.unpack(children),
					},
					status_el,
					reactions_el,
					thread_el,
					seen_el,
				},
			},
			actions_el,
		}
	end,
}
