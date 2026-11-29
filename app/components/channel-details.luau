-- A right-hand channel or DM inspector pane with a close button and tabs
-- (About, Pinned, Files, Members — or custom tabs):
-- - About: channel name, Public/Private/DM badge, quick action row (Star,
--   notification level dropdown: All messages / Mentions only / Muted, Leave /
--   Archive), editable Topic and Description cards, and creator + date.
-- - Pinned: pinned message previews with avatar, timestamp, excerpt, Jump and
--   unpin × buttons.
-- - Files: shared files & media list using `file-card`, with type filter and
--   search box.
-- - Members: searchable member list with avatar, status dot, role badge, and
--   "Add people" button (or custom tab slot via `tab.content` / `props.content`).

local avatar = use "avatar"
local dropdown = use "dropdown"
local empty_state = use "empty-state"
local file_card = use "file-card"
local icon_button = use "icon-button"
local pill = use "pill"
local search_field = use "search-field"
local segmented = use "segmented"
local tabs = use "tabs"

type Tab = {
	id: string,
	label: string,
	icon: string?,
	badge: any,
	content: any,
}

type PinnedMessage = {
	id: any,
	author: string,
	avatar: string?,
	color: string?,
	time: string?,
	body: string,
	msg: any,
}

type SharedFile = {
	id: any,
	name: string,
	src: string?,
	detail: string?,
	kind: string?,
	author: string?,
	time: string?,
	msg: any,
}

type Member = {
	id: any,
	name: string,
	handle: string?,
	avatar: string?,
	color: string?,
	status: string?,
	role: string?,
	role_tone: string?,
	msg: any,
}

type Props = {
	id: string?,
	name: string,
	kind: string?,
	subtitle: string?,
	tab: string?,
	tabs: { Tab }?,
	tab_event: string?,
	close: any,
	topic: string?,
	description: string?,
	editing_topic: boolean?,
	topic_draft: string?,
	editing_description: boolean?,
	description_draft: string?,
	edit_topic: any,
	topic_change: any,
	topic_save: any,
	topic_cancel: any,
	edit_description: any,
	description_change: any,
	description_save: any,
	description_cancel: any,
	creator: string?,
	created: string?,
	starred: boolean?,
	star: any,
	notifications: string?,
	notifications_open: boolean?,
	notifications_toggle: any,
	notifications_dismiss: any,
	notifications_event: string?,
	leave: any,
	leave_label: string?,
	archive: any,
	pinned: { PinnedMessage }?,
	jump_pinned: string?,
	unpin: any,
	files: { SharedFile }?,
	file_query: string?,
	file_search: any,
	file_type: string?,
	file_type_event: string?,
	open_file: string?,
	members: { Member }?,
	member_query: string?,
	member_search: any,
	add_people: any,
	select_member: string?,
	content: any,
	width: number?,
	height: number?,
	grow: boolean?,
	to: string?,
}

local NOTIF_OPTIONS: { any } = {
	{ id = "all", label = "All messages", icon = "bell", detail = "Every new message" },
	{ id = "mentions", label = "Mentions only", icon = "at-sign", detail = "@mentions and replies" },
	{ id = "muted", label = "Muted", icon = "bell-off", detail = "No notifications" },
}

local NOTIF_LOOK: { [string]: { label: string, icon: string, next: string } } = {
	-- keep-sorted start
	all = { label = "All messages", icon = "bell", next = "mentions" },
	mentions = { label = "Mentions only", icon = "at-sign", next = "muted" },
	muted = { label = "Muted", icon = "bell-off", next = "all" },
	-- keep-sorted end
}

local FILE_TYPES: { any } = {
	{ id = "all", label = "All" },
	{ id = "image", label = "Images" },
	{ id = "document", label = "Docs" },
	{ id = "other", label = "Other" },
}

local function channel_meta(kind: string?): (string, string, string)
	if kind == "private" then
		return "lock", "Private", "warning"
	elseif kind == "dm" then
		return "message-square", "Direct", "accent"
	end
	return "hash", "Public", "neutral"
end

local function infer_file_kind(file: SharedFile): string
	if file.kind and file.kind ~= "" then
		return file.kind
	end
	local lower = string.lower(file.name)
	if
		string.match(lower, "%.png$")
		or string.match(lower, "%.jpe?g$")
		or string.match(lower, "%.gif$")
		or string.match(lower, "%.webp$")
		or string.match(lower, "%.svg$")
	then
		return "image"
	elseif
		string.match(lower, "%.pdf$")
		or string.match(lower, "%.md$")
		or string.match(lower, "%.txt$")
		or string.match(lower, "%.docx?$")
		or string.match(lower, "%.xlsx?$")
	then
		return "document"
	end
	return "other"
end

local function role_tone(member: Member): string
	if member.role_tone then
		return member.role_tone
	end
	local lower = string.lower(member.role or "")
	if lower == "owner" then
		return "accent"
	elseif lower == "admin" then
		return "warning"
	elseif lower == "bot" then
		return "success"
	end
	return "neutral"
end

local function contains_ci(haystack: string?, needle: string): boolean
	if needle == "" then
		return true
	end
	if not haystack or haystack == "" then
		return false
	end
	return string.find(string.lower(haystack), string.lower(needle), 1, true) ~= nil
end

local function build_about(props: Props): Element
	local prefix = props.id or "channel-details"
	local notif_id = props.notifications or "all"
	local notif = NOTIF_LOOK[notif_id] or NOTIF_LOOK.all
	local notif_event = props.notifications_event or "notifications"

	local notif_control: Element = if props.notifications_toggle ~= nil
		then dropdown {
			icon = notif.icon,
			value = notif.label,
			selected = notif_id,
			options = NOTIF_OPTIONS,
			open = props.notifications_open,
			toggle = props.notifications_toggle,
			dismiss = props.notifications_dismiss,
			event = notif_event,
			width = 230,
			to = props.to,
		}
		else ui.row {
			class = "channel-details-action",
			align = "center",
			shrink = false,
			msg = { [notif_event] = notif.next },
			to = props.to,
			tooltip = "Change notification level",
			ui.icon { name = notif.icon :: any, size = "small" },
			ui.text { notif.label },
		}

	local actions_row = ui.row {
		class = "channel-details-actions",
		align = "center",
		wrap = true,
		shrink = false,
		props.star ~= nil and ui.row {
			class = if props.starred
				then { "channel-details-action", "channel-details-starred" } :: any
				else "channel-details-action",
			align = "center",
			shrink = false,
			msg = props.star,
			to = props.to,
			tooltip = if props.starred then "Unstar channel" else "Star channel",
			ui.icon { name = (if props.starred then "star-fill" else "star") :: any, size = "small" },
			ui.text { if props.starred then "Starred" else "Star" },
		},
		notif_control,
	}

	-- Topic card
	local topic_card = ui.column {
		class = "channel-details-card",
		shrink = false,
		ui.row {
			align = "center",
			ui.text { "Topic", class = "channel-details-label" },
			ui.spacer(),
			props.edit_topic ~= nil and not props.editing_topic and ui.row {
				class = "channel-details-edit",
				align = "center",
				msg = props.edit_topic,
				to = props.to,
				ui.icon { name = "pencil", size = "small" },
				ui.text { "Edit" },
			},
		},
		if props.editing_topic
			then ui.column {
				gap = "small",
				ui.input {
					id = `{prefix}-topic`,
					value = if props.topic_draft ~= nil then props.topic_draft else (props.topic or ""),
					placeholder = "Add a channel topic…",
					change = props.topic_change,
					submit = props.topic_save,
					keys = { escape = props.topic_cancel },
					focus = true,
					grow = true,
					to = props.to,
				},
				ui.row {
					gap = "small",
					justify = "end",
					ui.button { "Cancel", small = true, variant = "ghost", msg = props.topic_cancel, to = props.to },
					ui.button { "Save", small = true, variant = "primary", msg = props.topic_save, to = props.to },
				},
			}
			else if props.topic and props.topic ~= ""
				then ui.text { props.topic, class = "channel-details-value", wrap = true }
				else ui.text { "No topic set", class = "channel-details-muted" },
	}

	-- Description card
	local desc_card = ui.column {
		class = "channel-details-card",
		shrink = false,
		ui.row {
			align = "center",
			ui.text { "Description", class = "channel-details-label" },
			ui.spacer(),
			props.edit_description ~= nil and not props.editing_description and ui.row {
				class = "channel-details-edit",
				align = "center",
				msg = props.edit_description,
				to = props.to,
				ui.icon { name = "pencil", size = "small" },
				ui.text { "Edit" },
			},
		},
		if props.editing_description
			then ui.column {
				gap = "small",
				ui.input {
					id = `{prefix}-description`,
					value = if props.description_draft ~= nil
						then props.description_draft
						else (props.description or ""),
					placeholder = "Describe what this channel is for…",
					multiline = true,
					rows = 3,
					change = props.description_change,
					submit = props.description_save,
					keys = { escape = props.description_cancel },
					focus = true,
					grow = true,
					to = props.to,
				},
				ui.row {
					gap = "small",
					justify = "end",
					ui.button {
						"Cancel",
						small = true,
						variant = "ghost",
						msg = props.description_cancel,
						to = props.to,
					},
					ui.button {
						"Save",
						small = true,
						variant = "primary",
						msg = props.description_save,
						to = props.to,
					},
				},
			}
			else if props.description and props.description ~= ""
				then ui.text { props.description, class = "channel-details-value", wrap = true }
				else ui.text { "No description yet", class = "channel-details-muted" },
	}

	-- Creator & created date card
	local creator_card: any = false
	if props.creator or props.created then
		creator_card = ui.column {
			class = "channel-details-card",
			shrink = false,
			ui.text { "Created by", class = "channel-details-label" },
			ui.row {
				align = "center",
				gap = "small",
				props.creator ~= nil and avatar {
					name = props.creator,
					size = "small",
					shape = "circle",
					letters = 2,
				},
				props.creator ~= nil and ui.text { props.creator, class = "channel-details-creator" },
				props.created ~= nil and ui.text {
					if props.creator ~= nil then `on {props.created}` else props.created,
					class = "channel-details-muted",
				},
			},
		}
	end

	-- Leave / Archive row
	local danger_row: any = false
	if props.leave ~= nil or props.archive ~= nil then
		danger_row = ui.row {
			class = "channel-details-danger-row",
			gap = "small",
			wrap = true,
			shrink = false,
			props.leave ~= nil and ui.button {
				props.leave_label or "Leave channel",
				icon = "log-out",
				small = true,
				variant = "danger",
				msg = props.leave,
				to = props.to,
			},
			props.archive ~= nil and ui.button {
				"Archive",
				icon = "archive",
				small = true,
				variant = "outline",
				msg = props.archive,
				to = props.to,
			},
		}
	end

	return ui.column {
		class = "channel-details-section",
		grow = true,
		scroll = true,
		actions_row,
		topic_card,
		desc_card,
		creator_card,
		danger_row,
	}
end

local function build_pinned(props: Props): Element
	local pinned: { PinnedMessage } = props.pinned or {}
	local jump_key = props.jump_pinned or "jump_pinned"
	local unpin_key = if props.unpin == nil then "unpin" else props.unpin

	if #pinned == 0 then
		return ui.column {
			grow = true,
			justify = "center",
			empty_state {
				icon = "pin",
				title = "No pinned messages",
				message = "Pin important messages so everyone in the channel can find them quickly.",
			},
		}
	end

	local cards: { Element } = {}
	for _, item in pinned do
		local jump_msg = if item.msg ~= nil then item.msg else { [jump_key] = item.id }
		cards[#cards + 1] = ui.column {
			class = "channel-details-card",
			shrink = false,
			ui.row {
				align = "center",
				gap = "small",
				avatar {
					name = item.author,
					src = item.avatar,
					color = item.color,
					size = "normal",
					shape = "circle",
					letters = 2,
				},
				ui.column {
					grow = true,
					gap = "none",
					ui.text { item.author, class = "channel-details-member-name", truncate = true },
					item.time ~= nil and ui.text { item.time, class = "channel-details-muted" },
				},
				ui.row {
					class = "channel-details-jump",
					align = "center",
					shrink = false,
					msg = jump_msg,
					to = props.to,
					tooltip = "Jump to message",
					ui.text { "Jump" },
					ui.icon { name = "arrow-up-right", size = "small" },
				},
				unpin_key ~= false and ui.row {
					class = "channel-details-unpin",
					shrink = false,
					tooltip = "Unpin message",
					msg = { [unpin_key :: string] = item.id },
					to = props.to,
					ui.icon { name = "close", size = "small" },
				},
			},
			ui.text { item.body, class = "channel-details-value", lines = 3 },
		}
	end

	return ui.column {
		class = "channel-details-section",
		grow = true,
		scroll = true,
		table.unpack(cards),
	}
end

local function build_files(props: Props): Element
	local prefix = props.id or "channel-details"
	local files: { SharedFile } = props.files or {}
	local file_type = props.file_type or "all"
	local file_query = props.file_query or ""
	local open_key = props.open_file or "open_file"

	local matched: { Element } = {}
	for _, file in files do
		local kind = infer_file_kind(file)
		if file_type ~= "all" and kind ~= file_type then
			continue
		end
		if
			file_query ~= ""
			and not contains_ci(file.name, file_query)
			and not contains_ci(file.detail, file_query)
			and not contains_ci(file.author, file_query)
		then
			continue
		end
		local parts = {}
		if file.detail and file.detail ~= "" then
			table.insert(parts, file.detail)
		end
		if file.author and file.author ~= "" then
			table.insert(parts, file.author)
		end
		if file.time and file.time ~= "" then
			table.insert(parts, file.time)
		end
		local detail_text = if #parts > 0 then table.concat(parts, " · ") else nil
		matched[#matched + 1] = file_card {
			name = file.name,
			src = file.src,
			detail = detail_text,
			layout = "row",
			msg = if file.msg ~= nil then file.msg else { [open_key] = file.id },
			to = props.to,
		}
	end

	local controls = ui.column {
		class = "channel-details-controls",
		shrink = false,
		props.file_search ~= nil and search_field {
			id = `{prefix}-file-search`,
			value = props.file_query,
			placeholder = "Filter shared files…",
			icon = true,
			grow = true,
			change = props.file_search,
			to = props.to,
		},
		segmented {
			selected = file_type,
			small = true,
			grow = true,
			event = props.file_type_event or "file_type",
			options = FILE_TYPES,
			to = props.to,
		},
	}

	local list: Element = if #matched == 0
		then ui.column {
			grow = true,
			justify = "center",
			empty_state {
				icon = "paperclip",
				title = "No matching files",
				message = if #files == 0
					then "Files and media shared in this channel will appear here."
					else "Try a different filter or search term.",
			},
		}
		else ui.column {
			class = "channel-details-section",
			grow = true,
			scroll = true,
			table.unpack(matched),
		}

	return ui.column {
		grow = true,
		gap = "none",
		controls,
		list,
	}
end

local function build_members(props: Props): Element
	local prefix = props.id or "channel-details"
	local members: { Member } = props.members or {}
	local query = props.member_query or ""
	local select_key = props.select_member or "member"

	local rows: { Element } = {}
	for _, member in members do
		if
			query ~= ""
			and not contains_ci(member.name, query)
			and not contains_ci(member.handle, query)
			and not contains_ci(member.role, query)
		then
			continue
		end
		rows[#rows + 1] = ui.row {
			class = "channel-details-member",
			align = "center",
			shrink = false,
			msg = if member.msg ~= nil then member.msg else { [select_key] = member.id },
			to = props.to,
			avatar {
				name = member.name,
				src = member.avatar,
				color = member.color,
				status = member.status,
				size = "normal",
				shape = "circle",
				letters = 2,
			},
			ui.column {
				grow = true,
				gap = "none",
				ui.text { member.name, class = "channel-details-member-name", truncate = true },
				member.handle ~= nil and ui.text { member.handle, class = "channel-details-muted", truncate = true },
			},
			member.role ~= nil and pill { label = member.role, tone = role_tone(member) },
		}
	end

	local controls = ui.row {
		class = "channel-details-controls",
		align = "center",
		gap = "small",
		shrink = false,
		props.member_search ~= nil and search_field {
			id = `{prefix}-member-search`,
			value = props.member_query,
			placeholder = "Find a member…",
			icon = true,
			grow = true,
			change = props.member_search,
			to = props.to,
		},
		props.add_people ~= nil and ui.button {
			"Add people",
			icon = "user-plus",
			small = true,
			variant = "primary",
			msg = props.add_people,
			to = props.to,
		},
	}

	local list: Element = if #rows == 0
		then ui.column {
			grow = true,
			justify = "center",
			empty_state {
				icon = "users",
				title = "No matching members",
				message = if #members == 0
					then "Invite teammates to collaborate in this channel."
					else "No members match your search.",
				action = if props.add_people ~= nil and #members == 0 then "Add people" else nil,
				msg = props.add_people,
				to = props.to,
			},
		}
		else ui.column {
			class = "channel-details-section",
			grow = true,
			scroll = true,
			table.unpack(rows),
		}

	return ui.column {
		grow = true,
		gap = "none",
		(props.member_search ~= nil or props.add_people ~= nil) and controls,
		list,
	}
end

local EXAMPLE_PINNED: { any } = {
	{
		id = "p1",
		author = "Maya Patel",
		time = "Nov 24 · 9:15 AM",
		body = "Deployment freeze starts Friday 5pm PT. Please tag @release-crew for hotfixes.",
	},
	{
		id = "p2",
		author = "Alex Kim",
		time = "Nov 18 · 2:40 PM",
		body = "Incident runbook and on-call escalation rotation updated for Q4.",
	},
}

local EXAMPLE_FILES: { any } = {
	{ id = "f1", name = "architecture-v3.pdf", detail = "PDF · 2.4 MB", author = "Alex Kim", time = "Yesterday" },
	{ id = "f2", name = "dashboard-preview.png", detail = "PNG · 840 KB", author = "Priya Shah", time = "2d ago" },
}

local EXAMPLE_MEMBERS: { any } = {
	{ id = "m1", name = "Maya Patel", handle = "@maya", status = "done", role = "Owner" },
	{ id = "m2", name = "Alex Kim", handle = "@alex", status = "working", role = "Admin" },
	{ id = "m3", name = "Priya Shah", handle = "@priya", status = "done" },
	{ id = "m4", name = "Release Bot", handle = "@release-bot", status = "idle", role = "Bot" },
}

return component {
	title = "Channel Details",
	category = "Containers",
	icon = "info",
	description = "A right-hand channel/DM inspector pane with close × and About, Pinned, Files, and Members tabs (or custom tabs).",
	when = "Inspecting a chat channel or direct message beside a conversation: topic, description, notification level, pinned messages, shared files, and member directory. For a generic sliding side drawer use `sheet`; for message search use `search-results`; for an activity inbox use `activity-feed`.",
	props = {
		["id"] = "instance prefix for internal input IDs (default \"channel-details\")",
		["name"] = "channel or DM name (e.g. \"engineering\" or \"Priya Shah\")",
		["kind"] = "\"public\" (default), \"private\", or \"dm\"",
		["subtitle"] = "optional muted line under the name",
		["tab"] = "selected tab id (default \"about\" or the first custom tab)",
		["tabs"] = "optional custom tab list: { id, label, icon?, badge?, content? }; defaults to About, Pinned, Files, Members",
		["tab_event"] = "key of the message a tab click sends, default \"tab\": { tab = id }",
		["close"] = "message sent by the header close ×; hidden when unset",
		["topic"] = "channel topic text",
		["description"] = "channel description text",
		["editing_topic"] = "show inline topic editor inside the Topic card",
		["topic_draft"] = "draft value while editing the topic",
		["editing_description"] = "show inline description editor inside the Description card",
		["description_draft"] = "draft value while editing the description",
		["edit_topic"] = "message sent by the Topic card's Edit button",
		["topic_change"] = "input change message for the topic editor",
		["topic_save"] = "Save button / Enter message for the topic editor",
		["topic_cancel"] = "Cancel button / Esc message for the topic editor",
		["edit_description"] = "message sent by the Description card's Edit button",
		["description_change"] = "input change message for the description editor",
		["description_save"] = "Save button / ⌘↩ message for the description editor",
		["description_cancel"] = "Cancel button / Esc message for the description editor",
		["creator"] = "creator's display name",
		["created"] = "creation date text (e.g. \"Mar 12, 2025\")",
		["starred"] = "whether the channel is starred",
		["star"] = "message sent by the Star action button",
		["notifications"] = "\"all\" (default), \"mentions\", or \"muted\"",
		["notifications_open"] = "open state for the notification level dropdown",
		["notifications_toggle"] = "toggle message for the notification level dropdown (omit to cycle levels on click)",
		["notifications_dismiss"] = "dismiss message for the notification level dropdown",
		["notifications_event"] = "key sent when notification level changes, default \"notifications\": { notifications = id }",
		["leave"] = "message sent by the Leave channel button",
		["leave_label"] = "custom label for the leave button (default \"Leave channel\")",
		["archive"] = "message sent by the Archive button",
		["pinned"] = "list of { id, author, avatar?, color?, time?, body, msg? }",
		["jump_pinned"] = "key sent by a pinned card's Jump button, default \"jump_pinned\": { jump_pinned = id }",
		["unpin"] = "key sent by a pinned card's unpin ×, default \"unpin\": { unpin = id }; false hides it",
		["files"] = "list of { id, name, src?, detail?, kind? (image | document | other), author?, time?, msg? }",
		["file_query"] = "current search query for the Files tab",
		["file_search"] = "change message for the Files tab search-field",
		["file_type"] = "active file type filter: \"all\" (default), \"image\", \"document\", or \"other\"",
		["file_type_event"] = "key sent when file type filter changes, default \"file_type\": { file_type = id }",
		["open_file"] = "key sent when clicking a file card, default \"open_file\": { open_file = id }",
		["members"] = "list of { id, name, handle?, avatar?, color?, status?, role?, role_tone?, msg? }",
		["member_query"] = "current search query for the Members tab",
		["member_search"] = "change message for the Members tab search-field",
		["add_people"] = "message sent by the \"Add people\" button",
		["select_member"] = "key sent when clicking a member row, default \"member\": { member = id }",
		["content"] = "optional element replacing the active tab body (for custom tab slots)",
		["width"] = "fixed width in pixels",
		["height"] = "fixed height in pixels",
		["grow"] = "fill available space",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".channel-details"] = {
			background = "background",
			border = "all",
			border_color = "border",
			radius = 10,
			gap = 0,
		},
		[".channel-details-header"] = {
			padding = { 12, 14 },
			gap = 10,
			border = "bottom",
			border_color = "border",
		},
		[".channel-details-icon"] = {
			background = "muted",
			color = "foreground",
			radius = 8,
		},
		[".channel-details-name"] = { weight = "semibold", size = "large" },
		[".channel-details-subtitle"] = { size = "small", color = "muted-foreground" },
		[".channel-details-tabs"] = { padding = { 0, 10 }, border = "bottom", border_color = "border" },
		[".channel-details-section"] = { padding = 12, gap = 10 },
		[".channel-details-controls"] = { padding = { 10, 12 }, gap = 8, border = "bottom", border_color = "border" },
		[".channel-details-actions"] = { gap = 8 },
		[".channel-details-action"] = {
			padding = { 5, 10 },
			gap = 6,
			radius = 7,
			border = "all",
			border_color = "border",
			background = "background",
			size = "small",
			weight = "medium",
		},
		[".channel-details-action:hover"] = { background = "list-hover" },
		[".channel-details-starred"] = { border_color = "warning/50", background = "warning/12", color = "warning" },
		[".channel-details-card"] = {
			padding = 12,
			gap = 6,
			radius = 8,
			border = "all",
			border_color = "border",
			background = "card",
		},
		[".channel-details-label"] = { size = "small", weight = "semibold", color = "muted-foreground" },
		[".channel-details-value"] = { size = "small", color = "foreground" },
		[".channel-details-muted"] = { size = "small", color = "muted-foreground" },
		[".channel-details-creator"] = { size = "small", weight = "medium" },
		[".channel-details-edit"] = {
			padding = { 2, 6 },
			gap = 4,
			radius = 5,
			size = "small",
			color = "muted-foreground",
		},
		[".channel-details-edit:hover"] = { background = "list-hover", color = "foreground" },
		[".channel-details-danger-row"] = { padding = { 4, 0, 0, 0 } },
		[".channel-details-jump"] = {
			padding = { 2, 7 },
			gap = 4,
			radius = 6,
			border = "all",
			border_color = "border",
			background = "background",
			size = "small",
			color = "muted-foreground",
		},
		[".channel-details-jump:hover"] = { background = "list-hover", color = "foreground" },
		[".channel-details-unpin"] = { padding = 3, radius = 5, color = "muted-foreground" },
		[".channel-details-unpin:hover"] = { background = "muted-foreground/15", color = "foreground" },
		[".channel-details-member"] = {
			padding = { 8, 10 },
			gap = 10,
			radius = 8,
			border = "all",
			border_color = "#00000000",
		},
		[".channel-details-member:hover"] = { background = "list-hover" },
		[".channel-details-member-name"] = { size = "small", weight = "medium" },
	},
	example = {
		name = "engineering",
		kind = "public",
		subtitle = "4 members",
		tab = "about",
		topic = "Core platform architecture, deploys, and incident reviews",
		description = "Main discussion channel for the platform engineering team. Use threads for deep dives.",
		creator = "Maya Patel",
		created = "Mar 12, 2025",
		starred = true,
		star = "star",
		notifications = "mentions",
		leave = "leave",
		archive = "archive",
		pinned = EXAMPLE_PINNED,
		files = EXAMPLE_FILES,
		members = EXAMPLE_MEMBERS,
		close = "close",
	},
	usage = [[local channel_details = use "channel-details"

channel_details {
	name = "engineering", kind = "public", tab = state.tab,
	topic = state.topic, description = state.description,
	creator = "Maya Patel", created = "Mar 12, 2025",
	starred = state.starred, star = "star",
	notifications = state.notifications,
	pinned = state.pinned, files = state.files, members = state.members,
	close = "close-details", grow = true,
}
-- update: msg.tab switches tab; msg.notifications changes alert level;
-- msg.unpin removes a pinned item; msg.jump_pinned jumps to it.]],

	build = function(props: Props)
		local icon_name, badge_label, badge_tone = channel_meta(props.kind)
		local pinned_count = #(props.pinned or {})
		local files_count = #(props.files or {})
		local members_count = #(props.members or {})

		local tab_defs: { Tab } = props.tabs
			or {
				{ id = "about", label = "About" },
				{ id = "pinned", label = "Pinned", badge = if pinned_count > 0 then pinned_count else nil },
				{ id = "files", label = "Files", badge = if files_count > 0 then files_count else nil },
				{ id = "members", label = "Members", badge = if members_count > 0 then members_count else nil },
			}

		local active_tab = tab_defs[1]
		for _, candidate in tab_defs do
			if candidate.id == props.tab then
				active_tab = candidate
				break
			end
		end
		local active_id = if active_tab then active_tab.id else "about"

		local tab_items: { any } = {}
		for _, entry in tab_defs do
			tab_items[#tab_items + 1] = {
				id = entry.id,
				label = entry.label,
				icon = entry.icon,
				badge = entry.badge,
				closable = false,
			}
		end

		local header = ui.row {
			class = "channel-details-header",
			align = "center",
			shrink = false,
			ui.row {
				class = "channel-details-icon",
				width = 30,
				height = 30,
				align = "center",
				justify = "center",
				shrink = false,
				ui.icon { name = icon_name :: any },
			},
			ui.column {
				grow = true,
				gap = "none",
				ui.row {
					align = "center",
					gap = "small",
					ui.text { props.name, class = "channel-details-name", truncate = true },
					pill { label = badge_label, tone = badge_tone },
				},
				props.subtitle ~= nil and ui.text { props.subtitle, class = "channel-details-subtitle", truncate = true },
			},
			props.close ~= nil and icon_button {
				icon = "close",
				tooltip = "Close",
				size = "small",
				msg = props.close,
				to = props.to,
			},
		}

		local tab_bar = ui.row {
			class = "channel-details-tabs",
			shrink = false,
			tabs {
				tabs = tab_items,
				selected = active_id,
				variant = "underline",
				in_bar = true,
				event = props.tab_event or "tab",
				to = props.to,
			},
		}

		local body: Element
		if props.content ~= nil then
			body = ui.column { grow = true, scroll = true, props.content }
		elseif active_tab ~= nil and active_tab.content ~= nil then
			body = ui.column { grow = true, scroll = true, active_tab.content }
		elseif active_id == "pinned" then
			body = build_pinned(props)
		elseif active_id == "files" then
			body = build_files(props)
		elseif active_id == "members" then
			body = build_members(props)
		else
			body = build_about(props)
		end

		return ui.column {
			class = "channel-details",
			width = props.width,
			height = props.height,
			grow = props.grow,
			header,
			tab_bar,
			body,
		}
	end,
}
