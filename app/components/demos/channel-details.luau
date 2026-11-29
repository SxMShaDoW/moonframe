-- Channel Details inspector demo: switch between About, Pinned, Files, and
-- Members tabs, edit the topic or description inline, star or change the
-- notification level dropdown, unpin messages, filter files, and search members.

local channel_details = use "channel-details"

type PinnedItem = { id: string, author: string, time: string, body: string }
type SharedFile = { id: string, name: string, detail: string, kind: string, author: string, time: string }
type Member = { id: string, name: string, handle: string, status: string, role: string? }

local function sample_pinned(): { PinnedItem }
	return {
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
end

local SAMPLE_FILES: { SharedFile } = {
	{ id = "f1", name = "architecture-v3.pdf", detail = "PDF · 2.4 MB", kind = "document", author = "Alex Kim", time = "Yesterday" },
	{ id = "f2", name = "dashboard-preview.png", detail = "PNG · 840 KB", kind = "image", author = "Priya Shah", time = "2d ago" },
	{ id = "f3", name = "rollout-notes.md", detail = "Markdown · 14 KB", kind = "document", author = "Maya Patel", time = "3d ago" },
	{ id = "f4", name = "trace-bundle.tar.gz", detail = "Archive · 12 MB", kind = "other", author = "Sam Lee", time = "Nov 20" },
}

local SAMPLE_MEMBERS: { Member } = {
	{ id = "m1", name = "Maya Patel", handle = "@maya", status = "done", role = "Owner" },
	{ id = "m2", name = "Alex Kim", handle = "@alex", status = "working", role = "Admin" },
	{ id = "m3", name = "Priya Shah", handle = "@priya", status = "done" },
	{ id = "m4", name = "Sam Lee", handle = "@sam", status = "idle" },
	{ id = "m5", name = "Release Bot", handle = "@release-bot", status = "done", role = "Bot" },
}

type State = {
	tab: string,
	kind: string,
	topic: string,
	description: string,
	editing_topic: boolean,
	topic_draft: string,
	editing_description: boolean,
	description_draft: string,
	starred: boolean,
	notifications: string,
	notifications_open: boolean,
	pinned: { PinnedItem },
	file_query: string,
	file_type: string,
	member_query: string,
	status: string?,
}

return mod<<State>> {
	init = function(previous)
		return previous or {
			tab = "about",
			kind = "public",
			topic = "Core platform architecture, deploys, and incident reviews",
			description = "Main discussion channel for the platform engineering team. Use threads for deep dives.",
			editing_topic = false,
			topic_draft = "",
			editing_description = false,
			description_draft = "",
			starred = true,
			notifications = "mentions",
			notifications_open = false,
			pinned = sample_pinned(),
			file_query = "",
			file_type = "all",
			member_query = "",
			status = nil,
		}
	end,

	update = function(state, msg)
		local action = if type(msg) == "table" then msg.msg else msg
		if action == "star" then
			state.starred = not state.starred
		elseif action == "toggle-kind" then
			state.kind = if state.kind == "public" then "private" else "public"
		elseif action == "toggle-notif" then
			state.notifications_open = not state.notifications_open
		elseif action == "close-notif" then
			state.notifications_open = false
		elseif action == "edit-topic" then
			state.editing_topic = true
			state.topic_draft = state.topic
		elseif action == "save-topic" then
			if type(msg) == "table" and msg.value ~= nil then
				state.topic_draft = msg.value
			end
			state.topic = state.topic_draft
			state.editing_topic = false
			state.status = "Saved channel topic"
		elseif action == "cancel-topic" then
			state.editing_topic = false
		elseif action == "edit-desc" then
			state.editing_description = true
			state.description_draft = state.description
		elseif action == "save-desc" then
			if type(msg) == "table" and msg.value ~= nil then
				state.description_draft = msg.value
			end
			state.description = state.description_draft
			state.editing_description = false
			state.status = "Saved channel description"
		elseif action == "cancel-desc" then
			state.editing_description = false
		elseif action == "add-people" then
			state.status = "Opened Add people dialog"
		elseif action == "leave" then
			state.status = "Requested leave channel"
		elseif action == "archive" then
			state.status = "Requested archive channel"
		elseif action == "close" then
			state.status = "Close inspector clicked"
		elseif type(msg) == "table" then
			if msg.tab then
				state.tab = msg.tab
			elseif msg.notifications then
				state.notifications = msg.notifications
				state.notifications_open = false
			elseif msg.msg == "topic-change" then
				state.topic_draft = msg.value or ""
			elseif msg.msg == "desc-change" then
				state.description_draft = msg.value or ""
			elseif msg.msg == "file-search" then
				state.file_query = msg.value or ""
			elseif msg.file_type then
				state.file_type = msg.file_type
			elseif msg.msg == "member-search" then
				state.member_query = msg.value or ""
			elseif msg.unpin then
				for index, item in state.pinned do
					if item.id == msg.unpin then
						table.remove(state.pinned, index)
						state.status = `Unpinned message {item.id}`
						break
					end
				end
			elseif msg.jump_pinned then
				state.status = `Jumped to pinned message {msg.jump_pinned}`
			elseif msg.open_file then
				state.status = `Opened file {msg.open_file}`
			elseif msg.member then
				state.status = `Selected member {msg.member}`
			end
		end
	end,

	view = function(state)
		return ui.column {
			gap = "small",
			ui.row {
				align = "center",
				gap = "small",
				ui.button {
					if state.kind == "public" then "Switch to Private" else "Switch to Public",
					small = true,
					variant = "outline",
					msg = "toggle-kind",
				},
				state.status ~= nil and ui.text { state.status, size = "small", tone = "muted", truncate = true },
			},
			channel_details {
				name = "engineering",
				kind = state.kind,
				subtitle = `{#SAMPLE_MEMBERS} members`,
				tab = state.tab,
				close = "close",
				topic = state.topic,
				description = state.description,
				editing_topic = state.editing_topic,
				topic_draft = state.topic_draft,
				edit_topic = "edit-topic",
				topic_change = "topic-change",
				topic_save = "save-topic",
				topic_cancel = "cancel-topic",
				editing_description = state.editing_description,
				description_draft = state.description_draft,
				edit_description = "edit-desc",
				description_change = "desc-change",
				description_save = "save-desc",
				description_cancel = "cancel-desc",
				creator = "Maya Patel",
				created = "Mar 12, 2025",
				starred = state.starred,
				star = "star",
				notifications = state.notifications,
				notifications_open = state.notifications_open,
				notifications_toggle = "toggle-notif",
				notifications_dismiss = "close-notif",
				leave = "leave",
				archive = "archive",
				pinned = state.pinned,
				files = SAMPLE_FILES,
				file_query = state.file_query,
				file_search = "file-search",
				file_type = state.file_type,
				members = SAMPLE_MEMBERS,
				member_query = state.member_query,
				member_search = "member-search",
				add_people = "add-people",
				width = 400,
				height = 500,
			},
		}
	end,
}
