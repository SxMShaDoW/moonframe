-- A rich team chat composer: optional reply or edit banner above, toggleable
-- markdown formatting toolbar, auto-growing multiline input with paste and
-- disabled/read-only notice, multi-trigger autocomplete popover above the box
-- (`@` mentions with `@here`/`@channel`, `#` channels, `:` emoji shortcodes,
-- `/` slash commands), attachment strip built with `file-card`, and a bottom
-- action bar with attach, formatting toggle, emoji picker popover, `@` insert,
-- custom actions slot, hint/character count, and send + schedule-send controls.

local avatar = use "avatar"
local emoji_picker = use "emoji-picker"
local file_card = use "file-card"
local menu = use "menu"

type ReplyContext = { author: string, preview: string?, cancel: any }
type EditContext = { label: string?, cancel: any }
type Person = { id: string?, name: string, detail: string?, src: string?, status: string?, icon: string?, insert: string? }
type Channel = { id: string?, name: string, detail: string?, private: boolean?, insert: string? }
type EmojiEntry = { code: string, emoji: string, label: string?, insert: string? }
type CommandEntry = { id: string, name: string, detail: string?, icon: string?, insert: string? }
type Attachment = { id: string?, name: string, src: string?, detail: string?, progress: number?, remove: any, msg: any }
type SendMenu = { open: boolean?, toggle: any, dismiss: any, options: { any }, event: string?, width: number? }

type Props = {
	id: string?,
	value: string?,
	caret: number?,
	placeholder: string?,
	change: any,
	select: any,
	submit: any,
	send: any,
	blur: any,
	paste: any,
	rows: number?,
	max_rows: number?,
	focus: boolean?,
	disabled: boolean?,
	reason: string?,
	reason_icon: string?,
	reply_to: ReplyContext?,
	editing: EditContext?,
	formatting: boolean?,
	toggle_formatting: any,
	tools: { string }?,
	format: string?,
	people: { Person }?,
	broadcasts: boolean?,
	channels: { Channel }?,
	emoji: { EmojiEntry }?,
	commands: { CommandEntry }?,
	highlighted: number?,
	event: string?,
	dismiss: any,
	dismissed: boolean?,
	most: number?,
	popover_width: number?,
	attachments: { Attachment }?,
	attachment_layout: string?,
	remove_attachment: any,
	attach: any,
	mention: any,
	emoji_open: boolean?,
	toggle_emoji: any,
	dismiss_emoji: any,
	emoji_event: string?,
	emoji_recent: { string }?,
	emoji_query: string?,
	emoji_search: any,
	actions: { any }?,
	hint: string?,
	max_length: number?,
	show_count: boolean?,
	schedule: any,
	send_menu: SendMenu?,
	to: string?,
}

type FormatTool = { icon: string, tooltip: string, wrap: { string }?, lines: string? }
type Candidate = {
	kind: string,
	id: string?,
	label: string,
	detail: string?,
	src: string?,
	status: string?,
	icon: string?,
	glyph: string?,
	insert: string,
}

local FORMAT_TOOLS: { [string]: FormatTool } = {
	bold = { icon = "bold", tooltip = "Bold", wrap = { "**", "**" } },
	italic = { icon = "italic", tooltip = "Italic", wrap = { "_", "_" } },
	strike = { icon = "strikethrough", tooltip = "Strikethrough", wrap = { "~~", "~~" } },
	code = { icon = "code", tooltip = "Inline code", wrap = { "`", "`" } },
	code_block = { icon = "square-terminal", tooltip = "Code block", wrap = { "```\n", "\n```" } },
	quote = { icon = "text-quote", tooltip = "Blockquote", lines = "> " },
	bullets = { icon = "list", tooltip = "Bulleted list", lines = "- " },
	numbers = { icon = "list-ordered", tooltip = "Ordered list", lines = "1. " },
	link = { icon = "link", tooltip = "Link", wrap = { "[", "](https://)" } },
}

local DEFAULT_TOOLS: { string } = {
	"bold", "italic", "strike", "|", "code", "code_block", "quote", "|", "bullets", "numbers", "|", "link",
}

local BROADCASTS: { Person } = {
	{ name = "here", detail = "Notify active members in this channel", icon = "users", insert = "@here " },
	{ name = "channel", detail = "Notify everyone in this channel", icon = "bell", insert = "@channel " },
}

local EXAMPLE_PEOPLE: { Person } = {
	{ id = "sarah", name = "Sarah Chen", detail = "Design", status = "done" },
	{ id = "sam", name = "Sam Okafor", detail = "Engineering", status = "working" },
	{ id = "priya", name = "Priya Patel", detail = "Product", status = "idle" },
}

local EXAMPLE_CHANNELS: { Channel } = {
	{ id = "general", name = "general", detail = "Company announcements" },
	{ id = "launch", name = "product-launch", detail = "Q3 release coordination" },
	{ id = "incidents", name = "incidents", detail = "On-call triage", private = true },
}

local EXAMPLE_EMOJI: { EmojiEntry } = {
	{ code = "rocket", emoji = "🚀", label = "launch ship" },
	{ code = "fire", emoji = "🔥", label = "lit hot" },
	{ code = "tada", emoji = "🎉", label = "celebrate party" },
}

local EXAMPLE_COMMANDS: { CommandEntry } = {
	{ id = "poll", name = "poll", detail = "Create a quick team poll", icon = "chart-column" },
	{ id = "remind", name = "remind", detail = "Set a reminder for yourself or the channel", icon = "clock" },
	{ id = "shrug", name = "shrug", detail = "Append ¯\\_(ツ)_/¯", icon = "sparkles", insert = "¯\\_(ツ)_/¯ " },
}

-- Find the active trigger (`@`, `#`, `:`, `/`) just before `caret`, or `""`.
local function active_trigger(before: string, props: Props): (string, string)
	if props.people ~= nil or props.broadcasts == true then
		local at: any, query: any = (string.match :: any)(before, "()@([%w%.%-_]*)$")
		if at and (at == 1 or string.match(string.sub(before, at - 1, at - 1), "%s") ~= nil) then
			return "@", tostring(query)
		end
	end
	if props.channels ~= nil then
		local at: any, query: any = (string.match :: any)(before, "()#([%w%.%-_]*)$")
		if at and (at == 1 or string.match(string.sub(before, at - 1, at - 1), "%s") ~= nil) then
			return "#", tostring(query)
		end
	end
	if props.emoji ~= nil then
		local at: any, query: any = (string.match :: any)(before, "():([%w_%+%-]*)$")
		if at and (at == 1 or string.match(string.sub(before, at - 1, at - 1), "%s") ~= nil) then
			return ":", tostring(query)
		end
	end
	if props.commands ~= nil then
		local at: any, query: any = (string.match :: any)(before, "()/([%w%-_]*)$")
		if at and (at == 1 or string.match(string.sub(before, 1, at - 1), "^%s*$") ~= nil) then
			return "/", tostring(query)
		end
	end
	return "", ""
end

local function matches_words(text: string, wanted: string): boolean
	if wanted == "" then
		return true
	end
	local lower = string.lower(text)
	if string.sub(lower, 1, #wanted) == wanted then
		return true
	end
	return string.find(lower, " " .. wanted, 1, true) ~= nil
		or string.find(lower, "-" .. wanted, 1, true) ~= nil
		or string.find(lower, "_" .. wanted, 1, true) ~= nil
end

local function collect_candidates(trigger: string, query: string, props: Props, most: number): (string, { Candidate })
	local wanted = string.lower(query)
	local found: { Candidate } = {}

	if trigger == "@" then
		local seen: { [string]: boolean } = {}
		local list: { Person } = {}
		for _, person in props.people or {} do
			seen[string.lower(person.name)] = true
			table.insert(list, person)
		end
		if props.broadcasts ~= false then
			for _, broadcast in BROADCASTS do
				if not seen[broadcast.name] then
					table.insert(list, broadcast)
				end
			end
		end
		for _, person in list do
			local hit = matches_words(person.name, wanted) or (person.id ~= nil and matches_words(person.id, wanted))
			if hit then
				table.insert(found, {
					kind = "@",
					id = person.id,
					label = person.name,
					detail = person.detail,
					src = person.src,
					status = person.status,
					icon = person.icon,
					insert = person.insert or `@{person.name} `,
				})
				if #found >= most then
					break
				end
			end
		end
		return "People", found
	elseif trigger == "#" then
		for _, channel in props.channels or {} do
			local hit = matches_words(channel.name, wanted)
				or (channel.id ~= nil and matches_words(channel.id, wanted))
			if hit then
				table.insert(found, {
					kind = "#",
					id = channel.id,
					label = channel.name,
					detail = channel.detail,
					icon = if channel.private then "lock" else "hash",
					insert = channel.insert or `#{channel.name} `,
				})
				if #found >= most then
					break
				end
			end
		end
		return "Channels", found
	elseif trigger == ":" then
		local secondary: { Candidate } = {}
		for _, entry in props.emoji or {} do
			local code = string.lower(entry.code)
			local label = string.lower(entry.label or "")
			local prefix = wanted == "" or string.sub(code, 1, #wanted) == wanted
			local partial = not prefix
				and (
					string.find(code, wanted, 1, true) ~= nil
					or (label ~= "" and matches_words(label, wanted))
				)
			if prefix or partial then
				local candidate: Candidate = {
					kind = ":",
					label = `:{entry.code}:`,
					detail = entry.label,
					glyph = entry.emoji,
					insert = entry.insert or `{entry.emoji} `,
				}
				if prefix then
					table.insert(found, candidate)
					if #found >= most then
						break
					end
				else
					table.insert(secondary, candidate)
				end
			end
		end
		for _, candidate in secondary do
			if #found >= most then
				break
			end
			table.insert(found, candidate)
		end
		return "Emoji", found
	end

	-- Slash commands.
	for _, cmd in props.commands or {} do
		local clean = if string.sub(cmd.name, 1, 1) == "/" then string.sub(cmd.name, 2) else cmd.name
		local hit = matches_words(clean, wanted) or matches_words(cmd.id, wanted)
		if hit then
			table.insert(found, {
				kind = "/",
				id = cmd.id,
				label = `/{clean}`,
				detail = cmd.detail,
				icon = cmd.icon or "terminal",
				insert = cmd.insert or "",
			})
			if #found >= most then
				break
			end
		end
	end
	return "Commands", found
end

local function tool_button(
	icon: string,
	tooltip: string,
	msg: any,
	active: boolean,
	disabled: boolean,
	to: string?
): Element
	local class: { string } = { "chat-composer-tool" }
	if disabled then
		table.insert(class, "chat-composer-tool-disabled")
	end
	return ui.row {
		class = class,
		width = 26,
		height = 26,
		shrink = false,
		align = "center",
		justify = "center",
		selected = active and not disabled,
		tooltip = tooltip,
		msg = if disabled then nil else msg,
		to = if disabled then nil else to,
		ui.icon { name = icon :: any, size = "small" },
	}
end

local function context_banner(
	kind: string,
	icon: string,
	title: string,
	preview: string?,
	cancel: any,
	to: string?
): Element
	return ui.row {
		class = { "chat-composer-context", `chat-composer-context-{kind}` },
		align = "center",
		gap = "small",
		ui.icon { name = icon :: any, size = "small", class = `chat-composer-context-icon-{kind}` },
		ui.row { shrink = false, ui.text { title, class = "chat-composer-context-title" } },
		if preview and preview ~= ""
			then ui.row { grow = true, ui.text { preview, class = "chat-composer-context-preview", truncate = true } }
			else ui.spacer(),
		cancel ~= nil and ui.row {
			class = "chat-composer-context-cancel",
			width = 20,
			height = 20,
			shrink = false,
			align = "center",
			justify = "center",
			tooltip = "Cancel",
			msg = cancel,
			to = to,
			ui.icon { name = "close", size = "small" },
		},
	}
end

local function remove_msg(file: Attachment, fallback: any): any
	if file.remove ~= nil then
		return file.remove
	end
	if fallback == nil or file.id == nil then
		return nil
	end
	if type(fallback) == "string" then
		return { [fallback] = file.id }
	end
	return fallback
end

local function char_count(text: string): number
	local count = utf8.len(text)
	return if count then count else #text
end

local function build_format_bar(id: string, props: Props, disabled: boolean): Element?
	if not props.formatting then
		return nil
	end
	local buttons: { Element } = {}
	local tool_names: { string } = props.tools or DEFAULT_TOOLS
	for _, name in tool_names do
		if name == "|" then
			table.insert(buttons, ui.row { class = "chat-composer-divider", width = 1, height = 16, shrink = false })
			continue
		end
		local tool = FORMAT_TOOLS[name]
		if not tool then
			continue
		end
		local edit: Data = if tool.wrap then { field = id, wrap = tool.wrap } else { field = id, lines = tool.lines }
		local msg: Data = if props.format then { [props.format] = name, edit = edit } else edit
		local to_target: string? = if props.format then props.to else "app:edit"
		table.insert(buttons, tool_button(tool.icon, tool.tooltip, msg, false, disabled, to_target))
	end
	return ui.row { class = "chat-composer-format", align = "center", wrap = true, table.unpack(buttons) }
end

local function build_send_control(props: Props, can_send: boolean): Element
	local send_msg = if props.send ~= nil then props.send else props.submit
	local send_icon = if props.editing then "check" else "send"
	local send_tip = if props.editing then "Save changes (⌘↩)" else "Send (⌘↩)"

	if props.send_menu or props.schedule ~= nil then
		local group_class: any = if can_send
			then "chat-composer-send-group"
			else { "chat-composer-send-group", "chat-composer-send-group-disabled" }
		local sep_class = if can_send then "chat-composer-send-sep" else "chat-composer-send-sep-disabled"
		local more_trigger: Element
		if props.send_menu then
			local sm = props.send_menu
			more_trigger = ui.popover {
				class = "chat-composer-send-popover",
				open = sm.open == true and can_send,
				dismiss = sm.dismiss or sm.toggle,
				side = "top",
				align = "end",
				gap = 6,
				width = sm.width or 220,
				to = props.to,
				content = menu { items = sm.options, event = sm.event or "schedule", to = props.to },
				ui.row {
					class = "chat-composer-send-more",
					height = 28,
					align = "center",
					justify = "center",
					shrink = false,
					tooltip = "Schedule send",
					msg = if can_send then sm.toggle else nil,
					to = if can_send then props.to else nil,
					ui.icon { name = "chevron-down", size = "small" },
				},
			}
		else
			more_trigger = ui.row {
				class = "chat-composer-send-more",
				height = 28,
				align = "center",
				justify = "center",
				shrink = false,
				tooltip = "Schedule send",
				msg = if can_send then props.schedule else nil,
				to = if can_send then props.to else nil,
				ui.icon { name = "chevron-down", size = "small" },
			}
		end

		return ui.row {
			class = group_class,
			height = 28,
			align = "center",
			shrink = false,
			ui.row {
				class = "chat-composer-send-main",
				height = 28,
				align = "center",
				justify = "center",
				shrink = false,
				tooltip = send_tip,
				msg = if can_send then send_msg else nil,
				to = if can_send then props.to else nil,
				ui.icon { name = send_icon :: any, size = "small" },
			},
			ui.row { class = sep_class, width = 1, height = 16, shrink = false },
			more_trigger,
		}
	end

	local send_class: any = if can_send
		then "chat-composer-send"
		else { "chat-composer-send", "chat-composer-send-disabled" }
	return ui.row {
		class = send_class,
		height = 28,
		align = "center",
		justify = "center",
		shrink = false,
		tooltip = send_tip,
		msg = if can_send then send_msg else nil,
		to = if can_send then props.to else nil,
		ui.icon { name = send_icon :: any, size = "small" },
	}
end

return component<<Props>> {
	title = "Chat Composer",
	category = "Forms",
	icon = "messages-square",
	description = "A rich team chat composer with reply/edit context banners, toggleable markdown formatting toolbar, multi-trigger autocomplete (@mentions, #channels, :emoji, /commands), attachment strip, emoji picker, and send/schedule controls.",
	when = "The bottom of a team channel, group chat or thread (Slack, Discord, Teams style). For a simple 1-on-1 or agent prompt box use `composer`; for a standalone mention box use `mention-field`; for long-form descriptions use `text-editor`.",
	props = {
		["id"] = "the input's id; formatting and autocomplete edits target it through `app:edit` (default \"chat-composer\")",
		["value"] = "the draft text, kept from `change` (`msg.value`)",
		["caret"] = "byte offset of the caret, kept from `change`/`select` (`msg.caret`), used to detect autocomplete triggers",
		["placeholder"] = "grey text while empty (default \"Message…\")",
		["change"] = "sent on each edit with `value` and `caret`",
		["select"] = "sent on caret/selection movement (defaults to `change` so triggers follow cursor moves)",
		["submit"] = "sent on ⌘/Ctrl-Enter while autocomplete is closed and sending is allowed",
		["send"] = "message the Send button sends (falls back to `submit` when unset); disabled when empty and no attachments",
		["blur"] = "sent with `value` when the field loses focus",
		["paste"] = "sent with `files` (and `image` for pictures) when files or screenshots are pasted into the field",
		["rows"] = "initial visible lines of the multiline input (default 2)",
		["max_rows"] = "maximum lines the input grows to before scrolling (default 8)",
		["focus"] = "take keyboard focus when it appears",
		["disabled"] = "disable editing, formatting, attachments and sending (read-only channel, slow-mode, offline)",
		["reason"] = "muted notice shown inside the composer when `disabled` is true (e.g. \"Slow mode · wait 10s\")",
		["reason_icon"] = "icon for the `reason` notice (default \"lock\")",
		["reply_to"] = "reply banner above the input: `{ author, preview?, cancel }`",
		["editing"] = "edit banner above the input: `{ label?, cancel }` (default label \"Editing message\")",
		["formatting"] = "show the markdown formatting toolbar above the input",
		["toggle_formatting"] = "message the `Aa` button in the bottom bar sends to toggle `formatting`; button hidden without it",
		["tools"] = "formatting buttons in order: bold, italic, strike, code, code_block, quote, bullets, numbers, link, and \"|\" for a divider",
		["format"] = "optional message key for formatting buttons (`{ [format] = tool, edit = EditMsg }` to `to`); when unset, buttons send directly to `app:edit`",
		["people"] = "`@` mention candidates: `{ { id?, name, detail?, src?, status?, icon?, insert? } }` (also offers `@here` and `@channel` unless `broadcasts = false`)",
		["broadcasts"] = "include `@here` and `@channel` in `@` completions (default true when `people` is given)",
		["channels"] = "`#` channel candidates: `{ { id?, name, detail?, private?, insert? } }`",
		["emoji"] = "`:` emoji shortcode candidates: `{ { code, emoji, label?, insert? } }`",
		["commands"] = "`/` slash command candidates: `{ { id, name, detail?, icon?, insert? } }` (triggered at the start of the draft)",
		["highlighted"] = "1-based index of the keyboard-highlighted autocomplete row (default 1)",
		["event"] = "message key for autocomplete keyboard navigation and picks (default \"autocomplete\"): `{ [event] = \"up\" | \"down\", index, count }` (bounded 1..count) or `{ [event] = \"choose\", trigger, item?, edit }`",
		["dismiss"] = "sent on Escape or click outside the autocomplete popover",
		["dismissed"] = "keep the autocomplete popover closed until the next edit",
		["most"] = "maximum autocomplete rows shown (default 6)",
		["popover_width"] = "autocomplete popover width in pixels (default 320)",
		["attachments"] = "queued files/images rendered above the action bar with `file-card`: `{ { id?, name, src?, detail?, progress?, remove?, msg? } }`",
		["attachment_layout"] = "\"row\" (default, compact horizontal cards) or \"tile\" (thumbnail tiles)",
		["remove_attachment"] = "fallback remove message for attachments with an `id` (a string sends `{ [remove_attachment] = id }`)",
		["attach"] = "message the paperclip button sends; hidden without it",
		["mention"] = "message the `@` button sends; when unset and `people` is provided, clicking `@` inserts `@` directly via `app:edit`",
		["emoji_open"] = "open state of the emoji picker popover anchored to the smile button",
		["toggle_emoji"] = "message the emoji picker button sends; hidden without it",
		["dismiss_emoji"] = "message sent when closing the emoji picker popover (defaults to `toggle_emoji`)",
		["emoji_event"] = "message key the emoji picker sends on pick (default \"emoji\")",
		["emoji_recent"] = "frequently used emoji passed to `emoji-picker`",
		["emoji_query"] = "search query passed to `emoji-picker`",
		["emoji_search"] = "search message passed to `emoji-picker`",
		["actions"] = "extra elements placed on the left side of the bottom bar (e.g. `dictation`)",
		["hint"] = "short muted hint on the right before Send (e.g. slow-mode countdown or shortcut)",
		["max_length"] = "optional character limit; shows `count/max_length` and warns or blocks sending past the limit",
		["show_count"] = "show the character count even without `max_length`",
		["schedule"] = "simple message for a split chevron button beside Send (e.g. open a schedule dialog)",
		["send_menu"] = "built-in secondary send menu popover beside Send: `{ open?, toggle, dismiss, options, event?, width? }`",
		["to"] = "mod messages go to, if not the drawing one",
	},
	styles = {
		[".chat-composer"] = { background = "background", border = true, border_color = "border", radius = 12, shadow = "0 2px 8px #0000000d", gap = 0 },
		[".chat-composer-disabled"] = { background = "secondary/50" },
		[".chat-composer-context"] = { padding = { 6, 10 }, background = "secondary", border = "bottom", border_color = "border/70", radius = { 11, 11, 0, 0 } },
		[".chat-composer-context-edit"] = { background = "warning/10" },
		[".chat-composer-context-icon-reply"] = { color = "accent" },
		[".chat-composer-context-icon-edit"] = { color = "warning" },
		[".chat-composer-context-title"] = { size = "small", weight = "medium" },
		[".chat-composer-context-preview"] = { size = "small", color = "muted-foreground" },
		[".chat-composer-context-cancel"] = { radius = 999, color = "muted-foreground" },
		[".chat-composer-context-cancel:hover"] = { background = "list-hover", color = "foreground" },
		[".chat-composer-reason"] = { padding = { 6, 12 }, background = "muted-foreground/8", border = "bottom", border_color = "border/60", color = "muted-foreground", size = "small" },
		[".chat-composer-format"] = { padding = { 4, 8 }, gap = 2, border = "bottom", border_color = "border/70" },
		[".chat-composer-divider"] = { background = "border", margin = { 0, 4 } },
		[".chat-composer-input"] = { background = "#00000000", border = "none", shadow = "none", padding = { 8, 12 } },
		[".chat-composer-attachments"] = { padding = { 2, 10, 8, 10 }, gap = 8 },
		[".chat-composer-bar"] = { padding = { 5, 8 }, gap = 4, border = "top", border_color = "border/60" },
		[".chat-composer-tool"] = { radius = 6, color = "muted-foreground" },
		[".chat-composer-tool:hover"] = { background = "list-hover", color = "foreground" },
		[".chat-composer-tool:selected"] = { background = "accent/15", color = "accent" },
		[".chat-composer-tool-disabled"] = { opacity = 0.4 },
		[".chat-composer-hint"] = { size = "small", color = "muted-foreground", padding = { 0, 4 } },
		[".chat-composer-count"] = { size = "small", color = "muted-foreground", padding = { 0, 4 } },
		[".chat-composer-count-warn"] = { size = "small", color = "warning", weight = "medium", padding = { 0, 4 } },
		[".chat-composer-count-over"] = { size = "small", color = "danger", weight = "semibold", padding = { 0, 4 } },
		[".chat-composer-send"] = { background = "accent", color = "accent-foreground", radius = 7, padding = { 0, 10 }, gap = 6 },
		[".chat-composer-send:hover"] = { opacity = 0.9 },
		[".chat-composer-send-disabled"] = { background = "secondary", color = "muted-foreground", opacity = 0.55 },
		[".chat-composer-send-group"] = { background = "accent", color = "accent-foreground", radius = 7, gap = 0 },
		[".chat-composer-send-group-disabled"] = { background = "secondary", color = "muted-foreground", opacity = 0.55 },
		[".chat-composer-send-main"] = { padding = { 0, 9 }, radius = { 7, 0, 0, 7 }, gap = 5 },
		[".chat-composer-send-main:hover"] = { background = "#00000018" },
		[".chat-composer-send-sep"] = { background = "accent-foreground/25" },
		[".chat-composer-send-sep-disabled"] = { background = "border" },
		[".chat-composer-send-more"] = { padding = { 0, 6 }, radius = { 0, 7, 7, 0 } },
		[".chat-composer-send-more:hover"] = { background = "#00000018" },
		[".chat-composer-send-popover"] = { padding = 0, radius = 10 },
		[".chat-composer-popover"] = { padding = 4, radius = 10 },
		[".chat-composer-popover-head"] = { size = "small", weight = "medium", color = "muted-foreground", padding = { 4, 8, 2, 8 } },
		[".chat-composer-popover-row"] = { padding = { 5, 8 }, radius = 6, gap = 8 },
		[".chat-composer-popover-row:hover"] = { background = "list-hover" },
		[".chat-composer-popover-row:selected"] = { background = "accent/12" },
		[".chat-composer-popover-badge"] = { radius = 6, background = "secondary", color = "muted-foreground" },
		[".chat-composer-popover-name"] = { weight = "medium" },
		[".chat-composer-popover-code"] = { font = "mono", size = "small", weight = "medium" },
		[".chat-composer-popover-emoji"] = { size = "large" },
		[".chat-composer-popover-detail"] = { size = "small", color = "muted-foreground" },
	},
	example = {
		id = "chat-example",
		value = "Sharing the **Q3 rollout** slides with @Sam and #product-launch.",
		reply_to = {
			author = "Sarah Chen",
			preview = "Can we post the updated rollout timeline before standup?",
			cancel = "cancel-reply",
		},
		formatting = true,
		toggle_formatting = "toggle-formatting",
		attach = "attach",
		toggle_emoji = "toggle-emoji",
		people = EXAMPLE_PEOPLE,
		channels = EXAMPLE_CHANNELS,
		emoji = EXAMPLE_EMOJI,
		commands = EXAMPLE_COMMANDS,
		attachments = {
			{ id = "deck", name = "q3-rollout.pdf", detail = "PDF · 2.1 MB" },
			{ id = "mock", name = "hero-mockup.png", progress = 0.65 },
		},
		remove_attachment = "remove",
		hint = "⌘↩ to send",
		max_length = 500,
		send = "send",
		schedule = "schedule",
	},
	usage = [[local chat_composer = use "chat-composer"

chat_composer {
	id = "channel-msg", value = state.text, caret = state.caret,
	change = "type", submit = "send", send = "send", paste = "paste",
	reply_to = state.reply_to, formatting = state.formatting,
	toggle_formatting = "toggle-format", people = MEMBERS, channels = CHANNELS,
	emoji = SHORTCODES, commands = COMMANDS, highlighted = state.highlighted,
	dismiss = "dismiss-ac", dismissed = state.ac_dismissed,
	attachments = state.attachments, remove_attachment = "remove_file",
	attach = "attach", emoji_open = state.emoji_open, toggle_emoji = "toggle-emoji",
	max_length = 2000, placeholder = "Message #product-launch…",
}
-- update: msg.msg == "type" updates state.text, state.caret, state.highlighted = 1;
-- msg.autocomplete == "up"/"down" sets state.highlighted = msg.index;
-- "choose" forwards msg.edit to `app:edit`: return state, { { to = "app:edit", msg = msg.edit } }]],

	build = function(props: Props)
		local id = props.id or "chat-composer"
		local value = props.value or ""
		local disabled = props.disabled == true
		local caret = math.clamp(props.caret or #value, 0, #value)
		local attachments: { Attachment } = props.attachments or {}
		local has_text = string.match(value, "%S") ~= nil
		local has_attachments = #attachments > 0
		local length = char_count(value)
		local over_limit = props.max_length ~= nil and length > props.max_length
		local can_send = not disabled and not over_limit and (has_text or has_attachments)

		local trigger_str = ""
		local query_str = ""
		if not disabled and not props.dismissed then
			trigger_str, query_str = active_trigger(string.sub(value, 1, caret), props)
		end
		local heading = ""
		local found: { Candidate } = {}
		if trigger_str ~= "" then
			heading, found = collect_candidates(trigger_str, query_str, props, props.most or 6)
		end

		local event = props.event or "autocomplete"
		local highlighted = math.clamp(props.highlighted or 1, 1, math.max(#found, 1))
		local ac_open = #found > 0

		local function make_edit(candidate: Candidate): Data
			local expected = trigger_str .. query_str
			return { field = id, insert = candidate.insert, back = #expected, at = caret, expect = expected }
		end

		local function make_choose(candidate: Candidate): Data
			return { [event] = "choose", trigger = trigger_str, item = candidate.id, edit = make_edit(candidate) }
		end

		local ac_rows: { Element } = {}
		for index, candidate in found do
			local lead: Element
			if candidate.kind == ":" and candidate.glyph then
				lead = ui.row { shrink = false, ui.text { candidate.glyph, class = "chat-composer-popover-emoji" } }
			elseif candidate.kind == "@" and not candidate.icon then
				lead = avatar {
					name = candidate.label,
					src = candidate.src,
					status = candidate.status,
					size = "small",
					shape = "circle",
					letters = 2,
				}
			else
				lead = ui.row {
					class = "chat-composer-popover-badge",
					width = 20,
					height = 20,
					shrink = false,
					align = "center",
					justify = "center",
					ui.icon { name = (candidate.icon or "hash") :: any, size = "small" },
				}
			end

			local direct_edit = candidate.id == nil and candidate.kind ~= "/"
			table.insert(ac_rows, ui.row {
				class = "chat-composer-popover-row",
				selected = index == highlighted,
				align = "center",
				msg = if direct_edit then make_edit(candidate) else make_choose(candidate),
				to = if direct_edit then "app:edit" else props.to,
				lead,
				ui.row {
					shrink = false,
					ui.text {
						candidate.label,
						class = if candidate.kind == ":" then "chat-composer-popover-code" else "chat-composer-popover-name",
					},
				},
				candidate.detail and ui.row {
					grow = true,
					ui.text { candidate.detail, class = "chat-composer-popover-detail", truncate = true },
				},
			})
		end

		local input_keys: { [string]: any }? = nil
		if ac_open then
			local picked = make_choose(found[highlighted])
			input_keys = {
				up = { [event] = "up", index = math.max(1, highlighted - 1), count = #found },
				down = { [event] = "down", index = math.min(#found, highlighted + 1), count = #found },
				enter = picked,
				tab = picked,
				escape = props.dismiss,
			}
		end

		local reply_banner: Element? = nil
		if props.reply_to then
			local author = props.reply_to.author
			local handle = if string.sub(author, 1, 1) == "@" then author else "@" .. author
			reply_banner = context_banner("reply", "reply", `Replying to {handle}`, props.reply_to.preview, props.reply_to.cancel, props.to)
		end

		local edit_banner: Element? = nil
		if props.editing then
			edit_banner = context_banner("edit", "pencil", props.editing.label or "Editing message", nil, props.editing.cancel, props.to)
		end

		local reason_banner: Element? = nil
		if disabled and props.reason and props.reason ~= "" then
			reason_banner = ui.row {
				class = "chat-composer-reason",
				align = "center",
				gap = "small",
				ui.icon { name = (props.reason_icon or "lock") :: any, size = "small" },
				ui.row { grow = true, ui.text { props.reason, truncate = true } },
			}
		end

		local attachment_strip: Element? = nil
		if has_attachments then
			local tile = props.attachment_layout == "tile"
			local cards: { Element } = {}
			for index, file in attachments do
				cards[index] = file_card {
					name = file.name,
					src = file.src,
					detail = file.detail,
					progress = file.progress,
					layout = if tile then "tile" else "row",
					width = if tile then 136 else 208,
					remove = if disabled then nil else remove_msg(file, props.remove_attachment),
					msg = file.msg,
					to = props.to,
				}
			end
			attachment_strip = ui.row { class = "chat-composer-attachments", align = "start", wrap = true, table.unpack(cards) }
		end

		local left_tools: { any } = {}
		if props.attach ~= nil then
			table.insert(left_tools, tool_button("paperclip", "Attach file", props.attach, false, disabled, props.to))
		end
		if props.toggle_formatting ~= nil then
			local tip = if props.formatting then "Hide formatting" else "Show formatting"
			table.insert(left_tools, tool_button("a-large-small", tip, props.toggle_formatting, props.formatting == true, disabled, props.to))
		end
		if props.toggle_emoji ~= nil or props.emoji_open ~= nil then
			local dismiss_emoji = props.dismiss_emoji or props.toggle_emoji
			table.insert(left_tools, ui.popover {
				class = "emoji-picker-popover",
				open = props.emoji_open == true and not disabled,
				dismiss = dismiss_emoji,
				side = "top",
				align = "start",
				gap = 6,
				to = props.to,
				content = emoji_picker {
					id = `{id}-emoji-search`,
					recent = props.emoji_recent,
					query = props.emoji_query,
					search = props.emoji_search,
					event = props.emoji_event or "emoji",
					cancel = dismiss_emoji,
					focus = true,
					to = props.to,
				},
				tool_button("smile-plus", "Emoji", props.toggle_emoji, props.emoji_open == true, disabled, props.to),
			})
		end
		if props.mention ~= nil or props.people ~= nil then
			local prev = if caret > 0 then string.sub(value, caret, caret) else ""
			local need_space = prev ~= "" and string.match(prev, "%s") == nil
			local mention_msg: Data = if props.mention ~= nil
				then props.mention
				else { field = id, insert = if need_space then " @" else "@", back = 0 }
			local mention_to: string? = if props.mention ~= nil then props.to else "app:edit"
			table.insert(left_tools, tool_button("at-sign", "Mention someone", mention_msg, false, disabled, mention_to))
		end
		local extra_actions: { any } = props.actions or {}
		if #extra_actions > 0 then
			if #left_tools > 0 then
				table.insert(left_tools, ui.row { class = "chat-composer-divider", width = 1, height = 16, shrink = false })
			end
			for _, action in extra_actions do
				table.insert(left_tools, action)
			end
		end

		local count_el: Element? = nil
		if props.max_length ~= nil then
			local count_class = "chat-composer-count"
			if over_limit then
				count_class = "chat-composer-count-over"
			elseif length >= math.floor(props.max_length * 0.9) then
				count_class = "chat-composer-count-warn"
			end
			count_el = ui.row { shrink = false, ui.text { `{length}/{props.max_length}`, class = count_class } }
		elseif props.show_count and length > 0 then
			count_el = ui.row { shrink = false, ui.text { tostring(length), class = "chat-composer-count" } }
		end

		local composer_class: any = if disabled then { "chat-composer", "chat-composer-disabled" } else "chat-composer"
		local card = ui.column {
			class = composer_class,
			grow = true,
			reply_banner,
			edit_banner,
			reason_banner,
			build_format_bar(id, props, disabled),
			ui.input {
				id = id,
				class = "chat-composer-input",
				value = props.value,
				placeholder = props.placeholder or "Message…",
				change = props.change,
				select = if props.select ~= nil then props.select else props.change,
				submit = if ac_open or not can_send then nil else props.submit,
				blur = props.blur,
				paste = props.paste,
				keys = input_keys,
				multiline = true,
				rows = props.rows or 2,
				max_rows = props.max_rows or 8,
				disabled = disabled,
				focus = props.focus,
				grow = true,
				to = props.to,
			},
			attachment_strip,
			ui.row {
				class = "chat-composer-bar",
				align = "center",
				ui.row { align = "center", gap = "small", table.unpack(left_tools) },
				ui.spacer(),
				props.hint and props.hint ~= "" and ui.row {
					shrink = false,
					ui.text { props.hint, class = "chat-composer-hint" },
				},
				count_el,
				build_send_control(props, can_send),
			},
		}

		return ui.popover {
			class = "chat-composer-popover",
			open = ac_open,
			dismiss = props.dismiss,
			anchor_clicks = true,
			side = "top",
			align = "start",
			gap = 6,
			width = props.popover_width or 320,
			to = props.to,
			content = ui.column {
				gap = "none",
				heading ~= "" and ui.text { heading, class = "chat-composer-popover-head" },
				table.unpack(ac_rows),
			},
			card,
		}
	end,
}
