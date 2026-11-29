-- Interactive team chat composer: reply or edit messages, toggle markdown
-- formatting, trigger @mentions (with @here/@channel), #channels, :emoji and
-- /commands, manage file attachments, pick emoji, dictate, or schedule sends.

local avatar = use "avatar"
local chat_composer = use "chat-composer"
local dictation = use "dictation"

type Message = {
	id: string,
	author: string,
	time: string,
	text: string,
	reply_to: string?,
	edited: boolean?,
	scheduled: string?,
	files: number?,
}

type Attachment = {
	id: string,
	name: string,
	src: string?,
	detail: string?,
	progress: number?,
}

type State = {
	text: string,
	caret: number,
	highlighted: number,
	ac_dismissed: boolean,
	formatting: boolean,
	emoji_open: boolean,
	emoji_query: string,
	emoji_recent: { string },
	send_menu_open: boolean,
	reply_to: { author: string, preview: string }?,
	editing_id: string?,
	lock_mode: string,
	attachments: { Attachment },
	next_id: number,
	messages: { Message },
	status_note: string?,
}

local PEOPLE = {
	{ id = "sarah", name = "Sarah Chen", detail = "Design Lead", status = "done" },
	{ id = "sam", name = "Sam Okafor", detail = "Staff Engineer", status = "working" },
	{ id = "priya", name = "Priya Patel", detail = "Product Manager", status = "idle" },
	{ id = "marcus", name = "Marcus Lee", detail = "Infrastructure", status = "done" },
	{ id = "lena", name = "Lena Fischer", detail = "QA & Release", status = "blocked" },
}

local CHANNELS = {
	{ id = "general", name = "general", detail = "Company announcements" },
	{ id = "product-launch", name = "product-launch", detail = "Q3 launch war room" },
	{ id = "design-crit", name = "design-crit", detail = "Daily design feedback" },
	{ id = "eng-platform", name = "eng-platform", detail = "Core runtime & APIs" },
	{ id = "incidents", name = "incidents", detail = "On-call triage", private = true },
}

local SHORTCODES = {
	{ code = "rocket", emoji = "🚀", label = "launch ship" },
	{ code = "fire", emoji = "🔥", label = "hot lit" },
	{ code = "tada", emoji = "🎉", label = "party celebrate" },
	{ code = "thumbsup", emoji = "👍", label = "approve yes +1" },
	{ code = "heart", emoji = "❤️", label = "love" },
	{ code = "eyes", emoji = "👀", label = "review looking" },
	{ code = "sparkles", emoji = "✨", label = "polish magic" },
	{ code = "check", emoji = "✅", label = "done shipped" },
	{ code = "bug", emoji = "🐛", label = "issue defect" },
	{ code = "wave", emoji = "👋", label = "hello hi" },
}

local COMMANDS = {
	{ id = "poll", name = "poll", detail = "Start a quick team poll", icon = "chart-column" },
	{ id = "remind", name = "remind", detail = "Schedule a channel reminder", icon = "clock" },
	{ id = "shrug", name = "shrug", detail = "Insert ¯\\_(ツ)_/¯", icon = "sparkles", insert = "¯\\_(ツ)_/¯ " },
	{ id = "status", name = "status", detail = "Update your availability status", icon = "sparkles" },
}

local SEND_OPTIONS: { any } = {
	{ heading = "Schedule send" },
	{ id = "1h", label = "In 1 hour", icon = "clock", detail = "10:30 AM" },
	{ id = "tomorrow", label = "Tomorrow morning", icon = "calendar", detail = "9:00 AM" },
	"separator",
	{ id = "silent", label = "Send silently", icon = "bell-off", detail = "No push alert" },
}

local SAMPLE_FILES: { Attachment } = {
	{ id = "spec", name = "api-contract.md", detail = "Markdown · 14 KB" },
	{ id = "trace", name = "latency-trace.json", detail = "JSON · 420 KB" },
	{ id = "slides", name = "launch-checklist.pdf", detail = "PDF · 1.8 MB" },
}

local function basename(path: string): string
	return string.match(path, "([^/\\]+)$") or path
end

local function submit_draft(state: State, scheduled: string?)
	local text = state.text
	if string.match(text, "%S") == nil and #state.attachments == 0 then
		return
	end
	if state.editing_id then
		for _, item in state.messages do
			if item.id == state.editing_id then
				item.text = text
				item.edited = true
				break
			end
		end
		state.editing_id = nil
		state.status_note = "Saved edited message"
	else
		state.next_id += 1
		table.insert(state.messages, {
			id = `m{state.next_id}`,
			author = "You",
			time = if scheduled then scheduled else "Just now",
			text = if text ~= "" then text else "(Attachment only)",
			reply_to = if state.reply_to then state.reply_to.author else nil,
			scheduled = scheduled,
			files = if #state.attachments > 0 then #state.attachments else nil,
		})
		state.reply_to = nil
		state.status_note = if scheduled then `Scheduled ({scheduled})` else nil
	end
	state.text = ""
	state.caret = 0
	state.attachments = {}
	state.send_menu_open = false
	state.emoji_open = false
	state.ac_dismissed = false
end

return mod<<State>> {
	styles = {
		[".cc-demo-msg"] = { padding = { 6, 8 }, radius = 8, gap = 8 },
		[".cc-demo-msg:hover"] = { background = "list-hover" },
		[".cc-demo-meta"] = { size = "small", color = "muted-foreground" },
		[".cc-demo-author"] = { size = "small", weight = "semibold" },
		[".cc-demo-quote"] = { size = "small", color = "accent" },
		[".cc-demo-status"] = { size = "small", color = "muted-foreground" },
	},

	init = function(previous)
		if previous then
			return previous
		end
		local initial = "On it! Sharing the **Q3 rollout** slides with @Sam and #product-launch now."
		return {
			text = initial,
			caret = #initial,
			highlighted = 1,
			ac_dismissed = false,
			formatting = true,
			emoji_open = false,
			emoji_query = "",
			emoji_recent = { "🚀", "👍", "🎉", "🔥", "👀" },
			send_menu_open = false,
			reply_to = {
				author = "Sarah Chen",
				preview = "Can we share the updated rollout timeline before standup?",
			},
			editing_id = nil,
			lock_mode = "open",
			attachments = {
				{ id = "deck", name = "q3-rollout.pdf", detail = "PDF · 2.1 MB" },
				{ id = "mock", name = "hero-mockup.png", progress = 0.65 },
			},
			next_id = 2,
			messages = {
				{
					id = "m1",
					author = "Sarah Chen",
					time = "9:14 AM",
					text = "Can we share the updated rollout timeline before standup?",
				},
				{
					id = "m2",
					author = "Sam Okafor",
					time = "9:18 AM",
					text = "Benchmarks on #eng-platform are green — ready whenever you are.",
				},
			},
			status_note = nil,
		}
	end,

	update = function(state, msg)
		if typeof(msg) ~= "table" then
			if msg == "toggle-format" then
				state.formatting = not state.formatting
			elseif msg == "toggle-emoji" then
				state.emoji_open = not state.emoji_open
				state.emoji_query = ""
				state.send_menu_open = false
				if state.emoji_open then
					state.ac_dismissed = true
				end
			elseif msg == "dismiss-emoji" then
				state.emoji_open = false
			elseif msg == "toggle-send-menu" then
				state.send_menu_open = not state.send_menu_open
				state.emoji_open = false
			elseif msg == "dismiss-send-menu" then
				state.send_menu_open = false
			elseif msg == "dismiss-ac" then
				state.ac_dismissed = true
			elseif msg == "cancel-reply" then
				state.reply_to = nil
			elseif msg == "cancel-edit" then
				state.editing_id = nil
				state.text = ""
				state.caret = 0
			elseif msg == "attach" then
				state.next_id += 1
				local sample = SAMPLE_FILES[(state.next_id % #SAMPLE_FILES) + 1]
				table.insert(state.attachments, {
					id = `f{state.next_id}`,
					name = sample.name,
					detail = sample.detail,
				})
			elseif msg == "advance-upload" then
				for _, file in state.attachments do
					if file.progress then
						file.progress += 0.35
						if file.progress >= 1 then
							file.progress = nil
							file.detail = "PNG · 840 KB"
						end
					end
				end
			elseif msg == "cycle-lock" then
				if state.lock_mode == "open" then
					state.lock_mode = "slow"
				elseif state.lock_mode == "slow" then
					state.lock_mode = "readonly"
				else
					state.lock_mode = "open"
				end
			elseif msg == "send" then
				submit_draft(state, nil)
			end
			return
		end

		if msg.msg == "type" then
			state.text = msg.value or ""
			state.caret = msg.caret or #state.text
			state.highlighted = 1
			state.ac_dismissed = false
		elseif msg.msg == "send" then
			submit_draft(state, nil)
		elseif msg.msg == "paste" then
			local image_path = if msg.image and msg.image.path then tostring(msg.image.path) else nil
			if image_path then
				state.next_id += 1
				table.insert(state.attachments, {
					id = `img{state.next_id}`,
					name = basename(image_path),
					src = image_path,
					detail = `{msg.image.width}×{msg.image.height}`,
				})
			end
			for _, path in msg.files or {} do
				local path_str = tostring(path)
				if path_str ~= image_path then
					state.next_id += 1
					table.insert(state.attachments, {
						id = `p{state.next_id}`,
						name = basename(path_str),
						detail = "Pasted file",
					})
				end
			end
		elseif msg.msg == "dictated" and msg.value and msg.value ~= "" then
			local insert = if state.text == "" then msg.value else " " .. msg.value
			return state, { { to = "app:edit", msg = { field = "demo-composer", insert = insert, back = 0 } } }
		elseif msg.autocomplete == "up" or msg.autocomplete == "down" then
			if type(msg.index) == "number" then
				state.highlighted = msg.index
			elseif msg.autocomplete == "up" then
				state.highlighted = math.max(1, state.highlighted - 1)
			else
				state.highlighted += 1
			end
		elseif msg.autocomplete == "choose" then
			state.highlighted = 1
			if msg.trigger == "/" and msg.item and msg.item ~= "shrug" then
				state.status_note = `Ran /{msg.item}`
			end
			return state, { { to = "app:edit", msg = msg.edit } }
		elseif msg.emoji then
			state.emoji_open = false
			local at = table.find(state.emoji_recent, msg.emoji)
			if at then
				table.remove(state.emoji_recent, at)
			end
			table.insert(state.emoji_recent, 1, msg.emoji)
			return state, { { to = "app:edit", msg = { field = "demo-composer", insert = msg.emoji, back = 0 } } }
		elseif msg.emoji_search ~= nil and msg.value ~= nil then
			state.emoji_query = msg.value
		elseif msg.remove_file then
			for index, file in state.attachments do
				if file.id == msg.remove_file then
					table.remove(state.attachments, index)
					break
				end
			end
		elseif msg.reply then
			for _, item in state.messages do
				if item.id == msg.reply then
					state.editing_id = nil
					state.reply_to = { author = item.author, preview = item.text }
					break
				end
			end
		elseif msg.edit then
			for _, item in state.messages do
				if item.id == msg.edit then
					state.reply_to = nil
					state.editing_id = item.id
					state.text = item.text
					state.caret = #item.text
					break
				end
			end
		elseif msg.trigger then
			state.ac_dismissed = false
			state.highlighted = 1
			state.emoji_open = false
			state.send_menu_open = false
			if msg.trigger == "/" then
				state.text = "/"
				state.caret = 1
			else
				local prefix = if state.text == "" or string.match(string.sub(state.text, -1), "%s") then "" else " "
				state.text = state.text .. prefix .. msg.trigger
				state.caret = #state.text
			end
		elseif msg.schedule then
			local labels: { [string]: string } = {
				["1h"] = "Scheduled · 10:30 AM",
				tomorrow = "Scheduled · Tomorrow 9:00 AM",
				silent = "Sent silently",
			}
			submit_draft(state, labels[msg.schedule] or "Scheduled")
		end
	end,

	view = function(state)
		local feed: { Element } = {}
		local start_at = math.max(1, #state.messages - 3)
		for index = start_at, #state.messages do
			local item = state.messages[index]
			table.insert(feed, ui.row {
				class = "cc-demo-msg",
				align = "start",
				avatar { name = item.author, size = "normal", shape = "circle", letters = 2 },
				ui.column {
					grow = true,
					style = { gap = 2 },
					ui.row {
						align = "center",
						gap = "small",
						ui.text { item.author, class = "cc-demo-author" },
						ui.text { item.time, class = "cc-demo-meta" },
						item.edited and ui.text { "(edited)", class = "cc-demo-meta" },
						item.files and ui.badge { `{item.files} file{if item.files == 1 then "" else "s"}`, tone = "muted" },
						ui.spacer(),
						ui.button { icon = "reply", variant = "ghost", small = true, tooltip = "Reply", msg = { reply = item.id } },
						ui.button { icon = "pencil", variant = "ghost", small = true, tooltip = "Edit", msg = { edit = item.id } },
					},
					item.reply_to and ui.text { `↪ Replying to @{item.reply_to}`, class = "cc-demo-quote" },
					ui.text { item.text, wrap = true },
				},
			})
		end

		local uploading = false
		for _, file in state.attachments do
			if file.progress ~= nil then
				uploading = true
				break
			end
		end

		local disabled = state.lock_mode ~= "open"
		local reason: string? = nil
		local reason_icon: string? = nil
		if state.lock_mode == "slow" then
			reason = "Slow mode is enabled — you can send another message in 12s"
			reason_icon = "timer"
		elseif state.lock_mode == "readonly" then
			reason = "This channel is read-only for guests"
			reason_icon = "lock"
		end

		local lock_label = if state.lock_mode == "open"
			then "Mode: Active"
			elseif state.lock_mode == "slow" then "Mode: Slow-mode"
			else "Mode: Read-only"

		return ui.column {
			gap = "normal",
			width = 620,
			ui.column { gap = "small", table.unpack(feed) },
			chat_composer {
				id = "demo-composer",
				value = state.text,
				caret = state.caret,
				placeholder = "Message #product-launch… type @, #, :, or /",
				change = "type",
				submit = "send",
				send = "send",
				paste = "paste",
				reply_to = state.reply_to and {
					author = state.reply_to.author,
					preview = state.reply_to.preview,
					cancel = "cancel-reply",
				} or nil,
				editing = state.editing_id and {
					label = "Editing message",
					cancel = "cancel-edit",
				} or nil,
				disabled = disabled,
				reason = reason,
				reason_icon = reason_icon,
				formatting = state.formatting,
				toggle_formatting = "toggle-format",
				people = PEOPLE,
				channels = CHANNELS,
				emoji = SHORTCODES,
				commands = COMMANDS,
				highlighted = state.highlighted,
				dismiss = "dismiss-ac",
				dismissed = state.ac_dismissed,
				attachments = state.attachments,
				remove_attachment = "remove_file",
				attach = "attach",
				emoji_open = state.emoji_open,
				toggle_emoji = "toggle-emoji",
				dismiss_emoji = "dismiss-emoji",
				emoji_recent = state.emoji_recent,
				emoji_query = state.emoji_query,
				emoji_search = { emoji_search = true },
				actions = {
					dictation {
						id = "chat-demo",
						text = "dictated",
						speech = { available = true, state = "idle", level = 0, seconds = 0 },
					},
				},
				hint = if state.lock_mode == "open" then "⌘↩ to send" else "Paused",
				max_length = 500,
				send_menu = {
					open = state.send_menu_open,
					toggle = "toggle-send-menu",
					dismiss = "dismiss-send-menu",
					options = SEND_OPTIONS,
					event = "schedule",
				},
			},
			ui.row {
				gap = "small",
				align = "center",
				wrap = true,
				ui.button { lock_label, small = true, variant = "outline", msg = "cycle-lock" },
				uploading and ui.button { "Advance upload", small = true, variant = "outline", msg = "advance-upload" },
				ui.button { "Try @", small = true, variant = "ghost", msg = { trigger = "@" } },
				ui.button { "Try #", small = true, variant = "ghost", msg = { trigger = "#" } },
				ui.button { "Try :", small = true, variant = "ghost", msg = { trigger = ":" } },
				ui.button { "Try /", small = true, variant = "ghost", msg = { trigger = "/" } },
				ui.spacer(),
				state.status_note and ui.text { state.status_note, class = "cc-demo-status" },
			},
		}
	end,
}
