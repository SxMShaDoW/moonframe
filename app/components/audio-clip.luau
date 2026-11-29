-- Inline voice message / audio clip player card: play/pause button,
-- interactive bar waveform (`peaks` array of 0..1 floats rendered as vertical
-- bars colored up to `progress`, clickable and scrubbable via `pointer` +
-- `range`), elapsed / total duration display, playback speed cycle button
-- (`1x`, `1.5x`, `2x`), and optional expandable transcript preview.

type Props = {
	peaks: { number }?,
	progress: number?,
	duration: number?,
	elapsed: number?,
	playing: boolean?,
	speed: number?,
	speeds: { number }?,
	transcript: string?,
	transcript_open: boolean?,
	label: string?,
	toggle: any,
	seek: any,
	speed_msg: any,
	transcript_msg: any,
	width: number?,
	to: string?,
}

local DEFAULT_PEAKS: { number } = {
	0.22, 0.45, 0.68, 0.52, 0.85, 0.92, 0.64, 0.38,
	0.74, 0.88, 0.55, 0.40, 0.30, 0.62, 0.95, 0.78,
	0.66, 0.48, 0.82, 0.90, 0.72, 0.50, 0.34, 0.58,
	0.76, 0.60, 0.42, 0.28, 0.54, 0.70, 0.46, 0.24,
}

local DEFAULT_SPEEDS: { number } = { 1, 1.5, 2 }

local WAVE_HEIGHT = 30

local function format_time(seconds: number): string
	local whole = math.max(0, math.floor(seconds + 0.5))
	local mins = math.floor(whole / 60)
	local secs = whole % 60
	return string.format("%d:%02d", mins, secs)
end

local function format_speed(speed: number): string
	if speed == math.floor(speed) then
		return `{math.floor(speed)}x`
	end
	return `{speed}x`
end

local function next_speed(current: number, speeds: { number }): number
	if #speeds == 0 then
		return 1
	end
	for index, candidate in speeds do
		if math.abs(candidate - current) < 0.01 then
			return speeds[index % #speeds + 1]
		end
	end
	return speeds[1]
end

local function speed_message(base: any, upcoming: number): any
	if base == nil then
		return nil
	end
	if type(base) == "table" then
		local out: { [any]: any } = {}
		for key, value in base do
			out[key] = value
		end
		if out.speed == nil then
			out.speed = upcoming
		end
		return out
	end
	return base
end

return component {
	title = "Audio Clip",
	category = "Data",
	icon = "headphones",
	description = "Inline voice message and audio clip player with a scrubbable bar waveform, play/pause, elapsed/total duration, speed cycle, and optional transcript.",
	when = "Voice notes, recorded clips, or inline audio attachments inside a chat stream. For live recording input levels use `audio-meter`; for image channel scopes use `waveform`.",
	props = {
		["peaks"] = "list of 0..1 amplitude floats rendered as vertical waveform bars",
		["progress"] = "playback position from 0 to 1 (default 0)",
		["duration"] = "total clip length in seconds (default 0)",
		["elapsed"] = "explicit elapsed seconds (derived from `progress * duration` when omitted)",
		["playing"] = "true shows the pause icon; false shows play",
		["speed"] = "current playback speed multiplier (default 1)",
		["speeds"] = "list of speeds to cycle through (default { 1, 1.5, 2 })",
		["transcript"] = "optional transcript text; shows a transcript toggle chip when set",
		["transcript_open"] = "show the transcript preview box under the player",
		["label"] = "optional short title or voice-note label above the waveform",
		["toggle"] = "message sent when play/pause is clicked",
		["seek"] = "pointer message sent when clicking or scrubbing the waveform (receives `value` 0..1 and `phase` via `range`)",
		["speed_msg"] = "message sent when the speed chip is clicked (tables receive the next `speed` value)",
		["transcript_msg"] = "message sent when the transcript toggle is clicked",
		["width"] = "card width in pixels (default 340)",
		["to"] = "mod to send messages to, if not the drawing one",
	},
	styles = {
		[".audio-clip"] = {
			background = "background",
			border = "all",
			border_color = "border",
			radius = 12,
			padding = { 10, 12 },
			gap = 8,
		},
		[".audio-clip-play"] = {
			background = "accent",
			color = "accent-foreground",
			radius = 999,
		},
		[".audio-clip-play:hover"] = { opacity = 0.9 },
		[".audio-clip-label"] = { size = "small", weight = "medium", color = "foreground" },
		[".audio-clip-wave"] = { padding = { 2, 0 } },
		[".audio-clip-bar"] = { background = "muted-foreground/30", radius = 999 },
		[".audio-clip-bar-played"] = { background = "accent", radius = 999 },
		[".audio-clip-time"] = { size = "small", font = "mono", color = "muted-foreground" },
		[".audio-clip-speed"] = {
			radius = 999,
			padding = { 2, 7 },
			background = "secondary",
			color = "foreground",
			border = "all",
			border_color = "border",
		},
		[".audio-clip-speed:hover"] = { border_color = "muted-foreground/45" },
		[".audio-clip-speed-text"] = { size = "small", font = "mono", weight = "medium" },
		[".audio-clip-transcript-btn"] = {
			radius = 6,
			padding = { 1, 6 },
			gap = 4,
			color = "muted-foreground",
		},
		[".audio-clip-transcript-btn:hover"] = { background = "list-hover", color = "foreground" },
		[".audio-clip-transcript-btn:selected"] = { background = "accent/12", color = "accent" },
		[".audio-clip-transcript-label"] = { size = "small", weight = "medium" },
		[".audio-clip-transcript"] = {
			background = "secondary",
			radius = 8,
			padding = { 8, 10 },
			border = "all",
			border_color = "border",
		},
		[".audio-clip-transcript-text"] = { size = "small", color = "foreground" },
	},
	example = {
		playing = false,
		progress = 0.42,
		duration = 74,
		speed = 1.5,
		transcript = "Hey team, I just pushed the embed card updates. Take a look at the responsive 3-image layout when you get a minute.",
		transcript_open = true,
		toggle = "toggle",
		seek = "seek",
		speed_msg = "speed",
		transcript_msg = "transcript",
	},
	usage = [[local audio_clip = use "audio-clip"

audio_clip {
	peaks = clip.peaks,
	progress = state.progress,
	duration = clip.duration,
	playing = state.playing,
	speed = state.speed,
	transcript = clip.transcript,
	transcript_open = state.show_transcript,
	toggle = "toggle-play",
	seek = "seek-audio",
	speed_msg = { action = "set-speed" },
	transcript_msg = "toggle-transcript",
}]],

	build = function(props: Props)
		local width = props.width or 340
		local peaks = if props.peaks and #props.peaks > 0 then props.peaks else DEFAULT_PEAKS
		local progress = math.clamp(props.progress or 0, 0, 1)
		local duration = math.max(0, props.duration or 0)
		local elapsed = if props.elapsed ~= nil then math.max(0, props.elapsed) else progress * duration
		local speed = props.speed or 1
		local speeds = if props.speeds and #props.speeds > 0 then props.speeds else DEFAULT_SPEEDS
		local upcoming_speed = next_speed(speed, speeds)

		-- Build vertical waveform bars colored up to `progress`.
		local count = #peaks
		local bar_gap = if count > 40 then 1 else 2
		local bars: { Element } = {}
		for index, raw_peak in peaks do
			local peak = math.clamp(raw_peak, 0.08, 1)
			local bar_h = math.max(4, math.floor(peak * WAVE_HEIGHT + 0.5))
			local played = progress > 0 and ((index - 0.5) / count <= progress)
			bars[index] = ui.row {
				class = if played then "audio-clip-bar-played" else "audio-clip-bar",
				grow = true,
				height = bar_h,
			}
		end

		local scrubbable = props.seek ~= nil
		local waveform_track = ui.row {
			class = "audio-clip-wave",
			grow = true,
			height = WAVE_HEIGHT + 4,
			align = "center",
			style = { gap = bar_gap },
			pointer = if scrubbable then props.seek else nil,
			range = if scrubbable then { min = 0, max = 1, value = progress } else nil,
			cursor = if scrubbable then "pointer" else nil,
			to = if scrubbable then props.to else nil,
			table.unpack(bars),
		}

		local play_btn = ui.row {
			class = "audio-clip-play",
			width = 36,
			height = 36,
			shrink = false,
			align = "center",
			justify = "center",
			msg = props.toggle,
			to = props.to,
			tooltip = if props.playing then "Pause" else "Play",
			cursor = if props.toggle ~= nil then "pointer" else nil,
			ui.icon { name = if props.playing then "pause" else "play", size = "normal" },
		}

		local speed_btn = ui.row {
			class = "audio-clip-speed",
			hug = true,
			shrink = false,
			align = "center",
			justify = "center",
			msg = speed_message(props.speed_msg, upcoming_speed),
			to = props.to,
			tooltip = `Playback speed ({format_speed(upcoming_speed)} next)`,
			cursor = if props.speed_msg ~= nil then "pointer" else nil,
			ui.text { format_speed(speed), class = "audio-clip-speed-text" },
		}

		local transcript_toggle = if props.transcript ~= nil
			then ui.row {
				class = "audio-clip-transcript-btn",
				align = "center",
				hug = true,
				selected = props.transcript_open == true,
				msg = props.transcript_msg,
				to = props.to,
				cursor = if props.transcript_msg ~= nil then "pointer" else nil,
				ui.icon { name = "file-text", size = "small" },
				ui.text { "Transcript", class = "audio-clip-transcript-label" },
				ui.icon { name = if props.transcript_open then "chevron-up" else "chevron-down", size = "small" },
			}
			else nil

		return ui.column {
			class = "audio-clip",
			width = width,
			hug = true,
			shrink = false,
			props.label and ui.text { props.label, class = "audio-clip-label", truncate = true },
			ui.row {
				align = "center",
				gap = "normal",
				play_btn,
				ui.column {
					grow = true,
					gap = "none",
					waveform_track,
					ui.row {
						align = "center",
						gap = "small",
						ui.text { `{format_time(elapsed)} / {format_time(duration)}`, class = "audio-clip-time" },
						ui.spacer(),
						transcript_toggle,
					},
				},
				speed_btn,
			},
			(props.transcript ~= nil and props.transcript_open == true) and ui.column {
				class = "audio-clip-transcript",
				ui.text { props.transcript, class = "audio-clip-transcript-text", wrap = true },
			},
		}
	end,
}
