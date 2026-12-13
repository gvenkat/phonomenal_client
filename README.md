# Phonomenal Client

A Ruby client library for the Phonomenal API by Voiz Works. Provides a clean interface for managing campaigns, sessions, members, calls, leads, SIP configurations, voice messages, and reference data (languages/voices).

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'phonomenal_client'
```

Then run:

```
bundle install
```

## Quick Start

The client operates in one of two contexts: campaign or account. You must choose one when initializing.

```ruby
# Campaign context
client = Phonomenal::Client.for_campaign("your_campaign_key")

# Account context
client = Phonomenal::Client.for_account("your_account_key")
```

## Authentication

All requests are authenticated via request headers:

- Campaign context: `X-Phonomenal-Campaign-Key`
- Account context: `X-Phonomenal-Account-Key`

## Configuration

### Base URL

The default base URL is `https://phonomenal.voizworks.com`. You can override it:

```ruby
client = Phonomenal::Client.for_campaign("key", base_url: "https://staging.example.com")
```

### Block Syntax

Both factory methods have a `with_*` variant that yields the client to a block:

```ruby
Phonomenal::Client.with_campaign("key") do |client|
  client.sessions.list
end

Phonomenal::Client.with_account("key") do |client|
  client.campaigns.list
end
```

### Request bodies and root keys

Most resources are thin wrappers around Rails controllers that call `params.require(:some_key)`,
so the hash you pass to `create`/`update` must be wrapped under that key — the client does **not**
add it for you. `leads` is the one exception: its `create`/`update` methods wrap the hash in `lead:`
internally, so you pass the fields directly. Each section below shows the exact shape expected.

## Campaign Context

Use `Phonomenal::Client.for_campaign` to operate within a specific campaign.

### Campaign

```ruby
# Show campaign details
client.campaign.show

# Update campaign (body must be wrapped in `campaign:`)
client.campaign.update({ campaign: { name: "New Name" } })

# Clear all webhooks
client.campaign.clear_webhooks
```

`campaign` update accepts any of the following keys (all optional):

| Key | Type | Notes |
|---|---|---|
| `name` | string | |
| `campaign_type` | string | one of `outbound`, `inbound`, `blended`, `streaming`, `predictive`, `automated_calling` |
| `retry_count` | integer | 0–8 |
| `dial_member_into_conference` | boolean | |
| `streaming_url` | string | must be a valid `ws://`/`wss://` URL |
| `outbound_start_url` | string | |
| `outbound_connect_url` | string | |
| `outbound_disconnect_url` | string | |
| `outbound_disposed_url` | string | |
| `outbound_end_url` | string | |
| `inbound_start_url` | string | |
| `inbound_connect_url` | string | |
| `inbound_disconnect_url` | string | |
| `inbound_disposed_url` | string | |
| `inbound_end_url` | string | |
| `leg_1_connect_url` | string | |
| `leg_1_failed_url` | string | |
| `leg_2_connect_url` | string | |
| `leg_2_failed_url` | string | |
| `member_conference_join_url` | string | |
| `member_conference_leave_url` | string | |
| `member_status_webhook_url` | string | |
| `allow_inbound` | boolean | |
| `route_inbound_to_number` | string | `+91XXXXXXXXXX` format |
| `play_ivr_menu` | boolean | |
| `ivr_welcome_message` | string | |
| `voice_message_requires_input` | boolean | whether the automated voice message waits for a DTMF response |
| `user_inputs` | string | digit-to-disposition mapping, one per line: `1 = Confirm` |
| `pacing_ratio` | decimal | 1–5 |
| `predictive_max_retries` | integer | 1–100 |
| `paused` | boolean | |
| `use_sticky_agents` | boolean | |
| `use_fresh_rnr_ratio` | boolean | |
| `fresh_lead_priority` | decimal | 0.0–1.0 |
| `agent_handoff_enabled` | boolean | streaming campaigns: the AI may hand calls to agents |
| `agent_handoff_queue_enabled` | boolean | with nobody free, the lead waits with hold music |
| `agent_handoff_queue_size` | integer | 1–100: leads waiting at once |
| `agent_handoff_max_wait_seconds` | integer | 10–1800 |
| `agent_handoff_ring_seconds` | integer | 5–60: how long an agent's phone rings |
| `agent_handoff_hold_audio_id` | integer | an audio file of the campaign; blank for default music on hold |
| `agent_handoff_unavailable_message` | string | what a lead hears when nobody can take the call |

`client.campaign.show` and `client.campaign.update` both target `/api/v1/campaign` under the
campaign key currently in use.

### Handing AI calls to agents

A `streaming` campaign with `agent_handoff_enabled` lets its AI hand live calls to the campaign's
agents, with an optional queue and hold music (see Phonomenal's `docs/API.md`, "Handing AI calls
to agents").

```ruby
client.campaign.update({ campaign: { agent_handoff_enabled: true, agent_handoff_queue_enabled: true,
                                     agent_handoff_queue_size: 5, agent_handoff_max_wait_seconds: 120 } })

# What the AI can promise the lead right now
client.campaign.agent_handoff.json["agent_handoff"]
# => { "status" => "queue", "free_agents" => 0, "waiting" => 2, "queue_size" => 5, ... }

# A call's transfers and handoffs
client.calls.transfers(call_id).json["transfers"]
```

### Sessions

```ruby
# List active sessions
client.sessions.list

# Create/reuse a session for a member (top-level fields, no root key)
client.sessions.create({ username: "1001", password: "secret" })
# or, using an extension explicitly:
client.sessions.create({ extension: "1001", password: "secret" })

# Delete (end) a session
client.sessions.destroy(session_id)

# Session actions
client.sessions.start_break(session_id)
client.sessions.end_break(session_id)
client.sessions.switch_to_manual(session_id)
client.sessions.switch_to_auto(session_id)

# Dispose the member's current call
client.sessions.dispose_call(session_id, {
  disposition: "sale",
  sub_disposition: "confirmed",
  follow_up_at: "2026-04-01T10:00:00Z" # optional
})
```

`create` looks up the member by `username`/`extension` + `password` and returns their existing
active session if one is already open, otherwise creates a new one.

> **Note:** `client.sessions.update(session_id, { ... })` exists on the client but the server's
> `SessionsController#update` does not currently look up or modify the session — it's a no-op.
> Don't rely on it to change session state.

### Members

```ruby
client.members.list
client.members.show(member_id)
client.members.create({ member: { full_name: "Agent Name", email: "agent@example.com", phone: "1234567890", password: "secret", member_group_id: 3 } })
client.members.update(member_id, { member: { full_name: "New Name" } })
client.members.activate(member_id)
client.members.deactivate(member_id)
```

`member` accepts `full_name`, `email`, `phone`, `password`, `member_group_id`. `extension` is
assigned automatically and cannot be set.

### SIP Configurations

```ruby
client.sip_configs.list
client.sip_configs.show(sip_config_id)
client.sip_configs.create({ sip_config: { host: "sip.example.com", username: "user", password: "pass", did: "1234567890", use_did_as_user: false, dial_prefix: "0" } })
client.sip_configs.update(sip_config_id, { sip_config: { host: "sip2.example.com" } })
client.sip_configs.destroy(sip_config_id)
client.sip_configs.activate(sip_config_id)
client.sip_configs.deactivate(sip_config_id)

# Borrow a free global DID and turn it into a SIP config for this campaign.
# Note the explicit `nil` — `borrow` is a collection action, not a member action,
# so the first positional argument (normally an id) must be left blank.
client.sip_configs.borrow
client.sip_configs.borrow(nil, { did: "0791234567" }) # borrow a specific DID
```

`sip_config` accepts `host`, `username`, `password`, `did`, `use_did_as_user`, `dial_prefix`.
`update` is rejected with an error if the SIP config was borrowed from the global DID pool.

### Global DIDs

```ruby
client.global_dids.list
client.global_dids.list(start_with: "079")
client.global_dids.list(end_with: "99")
```

Lists free (unborrowed, non-retired) DIDs. Both filters are optional and can be combined.

### Member Groups

```ruby
client.member_groups.list
client.member_groups.show(group_id)
client.member_groups.create({ member_group: { label: "Team A", digit: 1 } })
client.member_groups.update(group_id, { member_group: { label: "Team B" } })
client.member_groups.destroy(group_id)
```

`member_group` accepts `label` (unique per campaign) and `digit` (the IVR keypad digit routed to
this group, unique per campaign).

> **Note:** as currently implemented server-side, `MemberGroupsController#create` saves the
> record against the campaign's *members* association instead of its *member_groups* association,
> so `create` will error against a real server. `update`/`destroy`/`index`/`show` are unaffected.

### Blacklist Phones

```ruby
client.black_list_phones.list
client.black_list_phones.show(id)
client.black_list_phones.create({ black_list_phone: { phone: "1234567890", reason: "Repeated complaints" } })
client.black_list_phones.update(id, { black_list_phone: { reason: "Updated reason" } })
client.black_list_phones.destroy(id)
```

`black_list_phone` accepts `phone` (unique per campaign) and `reason`.

### Holidays

```ruby
client.holidays.list
client.holidays.show(holiday_id)
client.holidays.create({ holiday: { year: 2026, holiday_date: "2026-01-01", reason: "New Year" } })
client.holidays.update(holiday_id, { holiday: { reason: "Updated reason" } })
client.holidays.destroy(holiday_id)
```

`holiday` accepts `year`, `holiday_date` (unique per campaign), `reason`.

### Inbound Schedule Entries

```ruby
client.inbound_schedule_entries.list
client.inbound_schedule_entries.show(entry_id)
client.inbound_schedule_entries.create({ inbound_schedule_entry: { day: "monday", start_hour: 9, start_minutes: 0, end_hour: 18, end_minutes: 0, is_holiday: false } })
client.inbound_schedule_entries.update(entry_id, { inbound_schedule_entry: { end_hour: 20 } })
client.inbound_schedule_entries.destroy(entry_id)
```

`inbound_schedule_entry` accepts:

| Key | Type | Notes |
|---|---|---|
| `day` | string | one of `global`, `sunday`, `monday`, `tuesday`, `wednesday`, `thursday`, `friday`, `saturday`; unique per campaign |
| `start_hour` | integer | |
| `start_minutes` | integer | |
| `end_hour` | integer | |
| `end_minutes` | integer | |
| `is_holiday` | boolean | marks this entry as covering holiday hours |

### Voice Messages

Per-language automated voice messages for a campaign (`is_default` marks the fallback message
used when a lead's language doesn't match any configured message; setting it unsets any other
default for the same campaign).

```ruby
client.voice_messages.list
client.voice_messages.create({ voice_message: { language_name: "en", message_text: "Hello, this is a reminder.", is_default: true } })
client.voice_messages.update(voice_message_id, { voice_message: { message_text: "Updated message." } })
```

`voice_message` accepts:

| Key | Type | Notes |
|---|---|---|
| `language_name` | string | ISO 639-1 code (see [Languages](#languages)), required |
| `message_text` | string | required; supports `{{full_name}}` and `{{custom_data['EMI']}}` personalization tokens, with defaults for blank values: `{{ full_name \| default: "there" }}` |
| `is_default` | boolean | |
| `voice_id` | string | a voice `id` from [Voices](#voices); blank picks a female Indian voice for the language |

Saving a message generates its audio in the background — the message itself, or a sample read
with the default values when it's personalized. Each message reports `audio_status`
(`pending`, `generating`, `ready`, `failed`), `audio_error`, `audio_duration_seconds` and
`audio_generated_at`, and the campaign's `voice_message_webhook_url` (see Campaign) is POSTed
when generation finishes:

```json
{ "event": "voice_message.audio_generated", "campaign_token": "...", "voice_message": { "id": 1, "audio_status": "ready", "...": "..." } }
```

The audio itself:

```ruby
audio = client.voice_messages.audio(voice_message_id)          # the generated audio (404 until ready)
audio = client.voice_messages.preview(voice_message_id, lead: { full_name: "Asha", custom_data: { "EMI" => "Rs. 500" } })

audio.success?      # => true
audio.content_type  # => "audio/wav"
audio.body          # => the WAV's bytes
audio.text          # => "Hi Asha, your EMI of Rs. 500 is due" (previews)
```

The campaign's own voice message (what calls fall back to without a matching or
default voice message) has audio too. Its state is in `client.campaign.show`'s
`voice_message_audio`, and the webhook gets `event: "campaign.voice_message_audio_generated"`.

```ruby
audio = client.campaign.voice_message_audio                       # 404 until ready
audio = client.campaign.voice_message_preview(lead: { full_name: "Asha" })
```

> **Note:** the client also exposes `client.voice_messages.show(id)` and
> `client.voice_messages.destroy(id)`, but the server currently only routes
> `index`/`create`/`update` for this resource — `show` and `destroy` will 404.

### IVR menus

The campaign's IVR goes three levels deep: main menu > sub menu > sub sub menu. A
digit routes to a member tag or group, or opens a deeper menu. In a sub menu callers
press `*` for the previous menu and `0` for the main menu (on the main menu, `0`
repeats it). Digits the main menu already gives member groups and tags are listed
in `taken_digits`.

```ruby
client.campaign.ivr.json["ivr"]   # play_ivr_menu, welcome_message, taken_digits, options, menus

client.campaign.update_ivr(
  play_ivr_menu: true,
  welcome_message: "Welcome to Acme.",
  options: [{ digit: 2, member_tag_id: 7 }],
  menus: [
    { digit: 3, label: "Support", message: "Support.",
      options: [{ digit: 1, member_tag_id: 8 }],
      menus: [{ digit: 2, label: "Billing", options: [{ digit: 1, member_group_id: 4 }] }] }
  ]
)
# Replaces the whole tree; nothing changes if any part is invalid (422, "errors")
```

### Calls

```ruby
# Create a call
client.calls.create({
  to: "1234567890",
  from: "0987654321",        # only used when there's no session context
  start_url: "https://example.com/start",
  connect_url: "https://example.com/connect",
  disconnect_url: "https://example.com/disconnect",
  end_url: "https://example.com/end",
  timeout: 30,
  custom_id: "external-ref-123"
})

# Create a call within a specific session (dials the member's softphone/conference instead)
client.calls.create({ to: "1234567890" }, session_id: 42)
```

All body fields are optional except `to`. When `session_id` is passed, the call is placed to the
member's extension (or into the conference, if the campaign has
`dial_member_into_conference` set) rather than to `from`.

### Leads

```ruby
# List leads (supports pagination and filtering)
client.leads.list
client.leads.list(filter: "blocked")   # one of: blocked, follow_up, bumped

# Create and update (fields are passed directly; the client wraps them in `lead:` for you)
client.leads.create({ full_name: "Jane Doe", phone: "1234567890", custom_unique_reference: "ext-1", email: "jane@example.com", custom_data: { plan: "gold" } })
client.leads.update(lead_id, { full_name: "Jane Smith" })

# State changes
client.leads.block(lead_id)
client.leads.restore(lead_id)          # `unblock` is an alias of this
client.leads.unbump(lead_id)
client.leads.unset_follow_up(lead_id)

# Prioritise a lead in the dialling queue
client.leads.bump(lead_id)                                        # due immediately
client.leads.bump(lead_id, bump_at: "2026-04-01T10:00:00Z")       # due at that time

# Assignment and scheduling
client.leads.assign(lead_id, "agent@example.com")
client.leads.unassign(lead_id)
client.leads.unassign_all("agent@example.com")   # clears that agent's whole book
client.leads.set_follow_up(lead_id, "2026-04-01T10:00:00Z")
```

`unassign_all` is a collection call: it takes an agent's email rather than a lead id and
clears `member` on every lead that agent currently holds. It returns a count instead of a
lead, and 404s if no member in the campaign has that email:

```ruby
response = client.leads.unassign_all("agent@example.com")
response.success?                 # => true
response.body["unassigned_count"] # => 37, or 0 if they held nothing
```

Reach for it when an agent leaves or moves queue. Deactivating a member already releases
their leads; this clears them without deactivating. On a campaign using sticky agents the
released leads become unowned and return to the pool every free agent can draw from.

`bump_at` is when the lead becomes *due* for priority rather than a record of when the bump
was made, so a future time schedules the bump instead of applying it now. Omit it to bump
from the current time.

`lead` accepts `custom_unique_reference`, `full_name`, `email`, `phone`, `member_email`,
`follow_up_at`, `custom_data` (a free-form hash).

> **Changed in 0.6.0:** `unblock` and `set_follow_up` used to POST to `/leads/:id/unblock`
> and `/leads/:id/set_follow_up`, neither of which is a route on the server, so both always
> 404'd. They now reach `restore` and `follow_up` respectively. `reset` has been removed —
> the server has never had a `reset` route.
>
> The server also exposes bulk endpoints (`POST /leads/bulk/create`, `PATCH /leads/bulk/update`,
> `DELETE /leads/bulk/remove`) that the client does not currently wrap.

## Account Context

Use `Phonomenal::Client.for_account` to manage resources at the account level.

### Campaigns

```ruby
client.campaigns.list
client.campaigns.show(campaign_id)
client.campaigns.create({ campaign: { name: "New Campaign", campaign_type: "outbound" } })
client.campaigns.update(campaign_id, { campaign: { name: "Updated Name" } })
client.campaigns.destroy(campaign_id)
```

`campaign` accepts the same fields as [Campaign](#campaign) above, plus `name` and
`campaign_type` are required on `create`.

> The server also supports `POST /campaigns/:id/activate` and `.../deactivate`, but the client
> doesn't currently expose `activate`/`deactivate` for the account-level `campaigns` resource
> (unlike `members` and `sip_configs`, which do).

### Languages

```ruby
client.languages.list
```

Read-only reference list of all supported languages (no parameters). Each entry has:

| Key | Notes |
|---|---|
| `iso_639_1` | 2-letter code, e.g. `"en"` — this is the value to use for `language_name` on voice messages |
| `iso_639_2` | 3-letter code |
| `name` | English name, e.g. `"English"` |
| `native_name` | Name in the language itself |
| `family` | Language family, e.g. `"Indo-European"` |
| `label` | Same as `name`; kept for display convenience |

### Voices

```ruby
client.voices.list
```

Read-only reference list of available text-to-speech voices (no parameters). Each entry has:

| Key | Notes |
|---|---|
| `id` | Opaque identifier (`locale:gender:name`) usable wherever a voice id is expected |
| `name` | Voice name, e.g. `"Neerja"` |
| `gender` | `"Male"` or `"Female"` |
| `locale` | e.g. `"en-IN"` |
| `short_name` | Azure short name, e.g. `"en-IN-NeerjaNeural"` |
| `label` | Human-readable summary, e.g. `"Neerja (Female, en-IN)"` |

## Response Object

All API calls return a `Phonomenal::Response` object.

```ruby
response = client.sessions.list

# Access parsed JSON body
response.json

# Check if request succeeded (HTTP 200 and success: true in body)
response.success?

# Access the underlying HTTParty response for anything else (status code, headers, etc.)
response.http_response
response.http_response.code
response.http_response.headers
```

> **Note:** `Phonomenal::Response` attempts to delegate unknown methods (like `.code` or
> `.headers` called directly on the response) to `http_response` via `method_missing`, but the
> method is currently misspelled (`method_messing`), so that delegation never fires. Call
> `.http_response.code` / `.http_response.headers` explicitly, as shown above, rather than
> `.code` / `.headers` directly on the response.

## Error Handling

```ruby
begin
  client = Phonomenal::Client.new(campaign_key: "a", account_key: "b")
rescue ArgumentError => e
  puts e.message  # "Provide either campaign_key or account_key, not both"
end

response = client.leads.create({ ... })
unless response.success?
  puts "Request failed: #{response.json}"
end
```

## Requirements

- Ruby >= 3.0.0
- [httparty](https://github.com/jnunemaker/httparty)

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
