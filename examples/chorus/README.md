# chorus

**Chorus**, a [Moonframe](../..) team-chat demo app blending the best of
Discord, Slack, and Microsoft Teams — built on all 8 `chat-ui-*` component
packs with an instant, interactive **Demo Mode** and a swappable backend
provider boundary.

## What's inside

- **Workspace Rail (`workspace-rail`):** Multi-workspace switcher (`Moonframe HQ`,
  `Open Source`), a collapsible workspace folder (`Side Projects`), `+` to create
  a demo workspace, and bottom shortcuts for Activity, Browse Channels, and Voice
  Stage.
- **Navigation & Presence (`channel-row`, `dm-row`, `voice-channel-item`,
  `huddle-bar`, `self-dock`, `status-editor`, `people-picker`):** Starred, public,
  private, announcement, and forum channels; live voice channels with nested
  speaking participants; 1-on-1 & group DMs with presence dots; a docked Huddle
  Bar; and a Self Dock with interactive Status Editor popover.
- **Rich Message Feed & Composer (`channel-header`, `date-divider`, `message-row`,
  `message-actions`, `reaction-bar`, `thread-summary`, `system-message`,
  `typing-indicator`, `jump-to-present`, `chat-composer`):** Markdown messages,
  inline editing, emoji reaction picker, `@`/`#`/`:`/`/` autocomplete (including
  `/poll`, `/shrug`, `/huddle`), attachments, and formatting toolbar.
- **Rich Media & Interactive Cards (`embed-card`, `poll-card`, `audio-clip`,
  `media-grid`, `mention-chip`):** Link/CI embeds, live-voting polls, scrubbable
  voice notes with speed control and expandable transcripts, adaptive media grids
  with click-to-reveal spoilers & lightbox, and clickable `@user`/`#channel` chips.
- **Drawers & Exploration (`thread-panel`, `member-list`, `profile-card`,
  `channel-details`, `activity-feed`, `search-results`, `channel-browser`):**
  Slide-in Threads, role-grouped Members with floating Profile Cards, Channel
  Details (`About`/`Pinned`/`Files`/`Members`), Activity Inbox, Global Search
  with filter tokens, and Channel Browser.
- **Voice Huddle & Call Stage (`call-stage`):** Spotlight & Grid layouts, live
  screen-share preview card, speaking rings, mute/camera/screen-share/hand-raise
  controls, and inline Call Chat & Participants side panels.
- **Demo Mode (`DEMO MODE · Live Sim ▾`):** Opens pre-populated right away, with
  one-click live event simulation (typing + incoming reply, `@mention` ping,
  team huddle), showcase view jumps, Demo Mode pause/resume, and full reset.

## Run it

```sh
moonframe app link examples/chorus   # from the repository
moonframe --profile chorus
just bundle-app chorus               # target/bundle/Chorus.app
```

## Swapping in a real chat backend next

All Luau UI mods read `app.chorus` and send commands to `provider:chorus`.
Demo state is persisted in `~/.local/share/moonframe/chorus/state.json` by
`providers/chorus/chorus.py` (seeded from `providers/chorus/seed.py`). To hook
up Matrix, Slack, Discord, or a custom WebSocket server later, replace only
`providers/chorus/` while keeping the same JSON contract.
