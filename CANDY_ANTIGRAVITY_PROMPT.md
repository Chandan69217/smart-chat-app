# Candy Messenger: complete the app to WhatsApp-level features

## Your role
You are a senior Flutter and Node.js engineer working in this existing repository. Extend it. Do not rewrite it or start a new project.

## Current stack (keep it)
- **App:** Flutter (Dart ^3.11), Riverpod 3, go_router, socket_io_client, flutter_webrtc, shared_preferences. Code is organised as `lib/features/<feature>/{models,providers,screens,widgets,services}`.
- **Backend (`backend/`):** Node, Express 4, TypeScript, Prisma 6 on MySQL, Socket.IO, Zod, JWT.
- **Design:** follow `DESIGN.md` (Candy theme, light and dark, three accent colours, DM Sans).
- **Branding:** this is Candy Messenger. Match WhatsApp's behaviour, never its name, logo or assets.

Already built (UI and partly backend): onboarding, OTP login, contacts sync, 1:1 and group chats, 11 message types, reactions, replies, star, forward, polls, events, status, channels, 1:1 WebRTC calls, notifications and settings.

## Working rules
1. Before each phase, read the relevant code and write a short plan (files, schema changes, API and socket changes). Wait for my approval.
2. Do one phase at a time. Stop after each one.
3. Use Prisma migrations. Never reset or drop existing data.
4. Validate every endpoint and socket payload with Zod, and check authorisation on each.
5. Keep UI, providers and repositories separate. Split any file you touch that is over about 600 lines (for example `message_bubble.dart`, `chat_detail_screen.dart`, `call_manager.dart`).
6. No fake success states. If something needs credentials or a service I have not provided, build the interface, say what is missing, and show it as unavailable.
7. After each phase run `npx prisma generate`, `npx tsc --noEmit`, `flutter analyze` and `flutter test`. Add tests for new logic. Report what passed, what failed and what you could not run.
8. Never commit or print secrets. Add new variables to `.env.example`.

## Phase 0: fix what is broken (do this first)
Verify each finding in the code, then fix it.

**Real-time and media**
- `SocketService.joinThread` is never called, but the server sends `message:new` only to the thread room. Deliver chat events to each participant's `user:{id}` room, built per recipient (`isOutgoing`, saved contact name).
- The app has no listeners for `message:updated`, `message:deleted` or `message:reactions`. Add them.
- The app never sends `typing:start` or `typing:stop` and never shows `typing:update`. Wire it up.
- There is no upload endpoint. `mediaUrl` carries a path on the sender's device, so the recipient cannot open the file. Add authenticated multipart upload with type and size limits, a storage interface (local disk now, S3-compatible later), thumbnails, progress, retry, and a download cache. Apply it to chat media, voice notes, documents, avatars, group icons and status.

**Security**
- Message edit, reaction, star, poll vote, RSVP and forward do not properly check chat membership. Forward can copy any message by ID. Require that the user is a participant and that the message belongs to that thread.
- Any participant can delete anyone's message for everyone. Allow only the sender (or a group admin), and add a separate "delete for me".
- `DELETE /api/chats/:id` deletes the thread for all participants. Make it per user (clear or hide).
- `thread:join` and typing events accept any thread ID. Check membership.
- Call signalling relays to any user ID, and `callerName` and `callerAvatar` come from the client. Take identity from the database, check blocks, and tie SDP and ICE to a valid call session.
- `presence:update` and `profile:updated` are broadcast to everyone, ignoring privacy. Send only to permitted contacts.
- Blocking must stop messages and calls on the server, not only notifications.
- OTP: use `crypto.randomInt`, store a hash, limit attempts and resends per phone and IP. `DEV_RETURN_OTP` must default to false and be impossible in production.
- Remove the default JWT secret. Review `PATCH /auth/me` so a phone number cannot change without OTP.

**Correctness**
- Disappearing timer values differ (`24h` in chat flags, `24 hours` in settings) and nothing deletes expired messages. Unify and enforce on the server.
- "Link a Device" adds a hard-coded "Safari on iPad". Disable it until Phase 5.
- Remove the default chat lock PIN `1234`. Make the user set one and keep it in secure storage.

**Done when:** two physical devices can exchange text, media and reactions live without reopening the screen, and API tests prove that a non-member gets 403 on every chat route.

## Phase 1: core messaging
- Local database (Drift) as the source of truth for the UI, with offline queue, retry, and a client message ID so nothing is sent twice.
- Per-recipient receipts: sent, delivered, read (and played for voice notes), including group "message info". Respect the read-receipts setting.
- Cursor pagination for messages; incremental sync after reconnect.
- Server-side unread counts, mark as unread, drafts, search across chats, mentions, link previews.
- Edit and delete-for-everyone with time windows (configurable), pin, forward to several chats with a "Forwarded" label.
- Image and video compression, camera capture, album view, view-once media.

**Done when:** messages written offline arrive once, in order, after reconnect.

## Phase 2: push and background behaviour
- FCM for Android and APNs through FCM for iOS, replacing the placeholder in `notificationService.ts`. Register and refresh tokens per device.
- Grouped notifications, inline reply, mark as read, mute for 8 hours, 1 week or always, preview privacy.
- Full-screen incoming call when the app is closed (CallKit on iOS, full-screen intent on Android).
- Ask me for the Firebase project files; do not invent them.

## Phase 3: groups, communities, privacy
- Add, remove, leave, promote and demote admins, group description and icon, invite link and QR, admin-only messaging and editing, system messages for changes.
- Communities with an announcements group.
- Archive, locked chats with biometrics, block and report.
- Privacy controls for last seen, online, photo, about, status and who can add me to groups, all enforced by the server.
- Two-step verification PIN, app lock, account deletion, chat export, storage usage.

## Phase 4: calls, status, channels
- Add a TURN server (coturn) with short-lived credentials; the app currently has STUN only.
- Call history written by the server, busy and missed states, reconnect on network change, speaker and Bluetooth routing, picture in picture.
- Group voice and video calls through an SFU. Compare LiveKit and mediasoup and ask me to choose.
- Status: text, photo, video and voice, audience selection, viewer list, reply and react, 24-hour expiry job.
- Channels: create, admins, posts with media, follower reactions.

## Phase 5: linked devices and encryption
These change the architecture, so write a design document and get my approval before coding.
- QR device linking with a web client, per-device sessions, history sync and remote logout.
- End-to-end encryption using an established Signal Protocol library. Do not write your own cryptography. Cover multi-device keys, group keys, media encryption, safety numbers and encrypted backup. Explain the effect on server search, link previews and push previews.
- Do not describe the app as end-to-end encrypted until this is implemented and reviewed.

## Phase 6: release
- Real application ID (not `com.example.smart_chat`), HTTPS only (turn off cleartext traffic), release signing, production API URL through `--dart-define`.
- Socket.IO Redis adapter and persistent jobs, so calls and expiry survive restarts and more than one server.
- Database indexes, structured logging, crash reporting, backups, CI, and a deployment guide.

## Phase 7: more WhatsApp features
Check what exists before building. Extend partial features instead of duplicating them. All working rules apply. Build one group (A to E) at a time.

**A. Messaging**
- Video notes (short round video messages).
- Voice notes: lock to record, pause and resume, preview, 1x/1.5x/2x playback, background playback, transcripts on the device.
- Text formatting (bold, italic, strikethrough, code, lists, quotes).
- "Message yourself" chat, scheduled messages, reminders on a message, on-device or opt-in translation.
- Full video player and zoomable photo viewer; HD or standard quality choice; send documents without compression.
- Sticker packs, create a sticker from a photo, GIF search (ask me for the provider key).
- View who reacted; keep a disappearing message if the chat allows it.

**B. Organising and searching**
- Favourites and custom chat lists as filters.
- Search by date and by type (photos, links, documents) inside a chat.
- Per-chat theme, wallpaper, notification tone and media auto-save.
- Storage manager: largest chats and files, bulk delete.

**C. Groups and calls**
- Approve new members, member tags, control over sharing history with new members.
- Event reminders and group call scheduling.
- Call links that really open a call, screen sharing, raise hand and in-call reactions, silence unknown callers, low-data mode.

**D. Privacy and account**
- Usernames so people can chat without sharing a phone number.
- Message requests from unknown senders, report with recent messages, spam limits.
- Passkey login, change-number flow, request my account data.
- Encrypted backup and restore to Google Drive or iCloud (depends on Phase 5 keys).
- Multiple accounts on one phone.

**E. Platform**
- Share into the app from other apps, and share out.
- QR scanning to add a contact or join a group.
- Home screen widgets and app shortcuts.
- Languages (English and Hindi to start) and right-to-left layout.
- Accessibility: screen reader labels, text scaling, contrast.

## Out of scope unless I ask
Payments, business catalogue, AI assistant.

## Start now
Read the repository, confirm or correct each Phase 0 finding with file and line, and give me your Phase 0 plan. Do not change code yet.
