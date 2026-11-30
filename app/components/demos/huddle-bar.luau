-- A sidebar footer huddle dock: toggle mute, deafen, screen share and camera,
-- switch signal quality or simulate reconnecting, or disconnect and rejoin.
local huddle_bar = use "huddle-bar"

type State = {
	connected: boolean,
	status: "connected" | "reconnecting",
	quality: "good" | "fair" | "poor",
	muted: boolean,
	deafened: boolean,
	sharing: boolean,
	video: boolean,
	speaking_rings: boolean,
	note: string,
}

local QUALITIES: { "good" | "fair" | "poor" } = { "good", "fair", "poor" }
local LATENCIES: { [string]: number } = { good = 24, fair = 118, poor = 340 }

return mod<<State>> {
	init = function(previous)
		return previous
			or {
				connected = true,
				status = "connected",
				quality = "good",
				muted = false,
				deafened = false,
				sharing = true,
				video = false,
				speaking_rings = true,
				note = "Hover the signal bars to inspect latency.",
			}
	end,

	update = function(state, msg)
		if msg == "mute" then
			state.muted = not state.muted
			state.note = if state.muted then "Microphone muted." else "Microphone live."
		elseif msg == "deafen" then
			state.deafened = not state.deafened
			if state.deafened then
				state.muted = true
			end
			state.note = if state.deafened then "Audio deafened." else "Audio undeafened."
		elseif msg == "share" then
			state.sharing = not state.sharing
			state.note = if state.sharing then "Sharing screen." else "Stopped screen share."
		elseif msg == "video" then
			state.video = not state.video
			state.note = if state.video then "Camera enabled." else "Camera disabled."
		elseif msg == "expand" then
			state.note = "Expanded to full call stage."
		elseif msg == "leave" then
			state.connected = false
			state.note = "Disconnected from Design Critique."
		elseif msg == "rejoin" then
			state.connected = true
			state.status = "connected"
			state.note = "Rejoined Design Critique."
		elseif msg == "toggle-status" then
			state.status = if state.status == "connected" then "reconnecting" else "connected"
			state.note = if state.status == "reconnecting" then "Simulating network drop…" else "Connection restored."
		elseif msg == "cycle-quality" then
			local next_index = 1
			for index, q in QUALITIES do
				if q == state.quality then
					next_index = index % #QUALITIES + 1
					break
				end
			end
			state.quality = QUALITIES[next_index]
			state.status = "connected"
			state.note = `Signal quality: {state.quality} ({LATENCIES[state.quality]} ms).`
		elseif msg == "toggle-avatars" then
			state.speaking_rings = not state.speaking_rings
		end
	end,

	view = function(state)
		local participants: { any } = if state.speaking_rings
			then {
				{ name = "Maya Lin", speaking = true },
				{ name = "Noah Brooks", speaking = false },
				{ name = "Priya Patel", speaking = false },
				{ name = "Sam Rivera", speaking = false },
			}
			else {
				{ name = "Maya Lin" },
				{ name = "Noah Brooks" },
				{ name = "Priya Patel" },
				{ name = "Sam Rivera" },
			}

		return ui.column {
			gap = "normal",
			ui.row {
				gap = "small",
				align = "center",
				ui.button {
					`Quality: {state.quality}`,
					icon = "wifi",
					small = true,
					variant = "outline",
					msg = "cycle-quality",
				},
				ui.button {
					if state.status == "connected" then "Simulate drop" else "Restore",
					icon = "wifi-off",
					small = true,
					variant = "outline",
					msg = "toggle-status",
				},
				ui.button {
					if state.speaking_rings then "Speaking rings" else "Avatar stack",
					icon = "users",
					small = true,
					variant = "ghost",
					msg = "toggle-avatars",
				},
			},
			if state.connected
				then ui.column {
					width = 276,
					huddle_bar {
						channel = "Design Critique",
						status = state.status,
						quality = state.quality,
						latency = LATENCIES[state.quality],
						duration = "14:32",
						participants = participants,
						muted = state.muted,
						deafened = state.deafened,
						sharing = state.sharing,
						video = state.video,
						mute_msg = "mute",
						deafen_msg = "deafen",
						share_msg = "share",
						video_msg = "video",
						expand_msg = "expand",
						leave_msg = "leave",
					},
				}
				else ui.row {
					align = "center",
					gap = "normal",
					ui.text { "Not in a huddle.", tone = "muted", size = "small" },
					ui.button { "Rejoin Huddle", icon = "headphones", small = true, variant = "primary", msg = "rejoin" },
				},
			ui.text { state.note, tone = "muted", size = "small" },
		}
	end,
}
