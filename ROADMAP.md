# DUDIVO ROADMAP

## AI ownership

The DUDIVO Lead AI controls the authoritative roadmap.

Specialist agents must not independently reorder or redefine phases.

## Major product phases

### Phase 1 — Core App Foundation
- App structure
- Navigation
- Profiles
- Discovery
- Matching
- Basic UI
- Local data foundation

### Phase 2 — Accounts & Identity
- Firebase Authentication
- Google
- Apple
- Email
- Phone
- Profile identity
- DUDIVO Code
- Account foundation

### Phase 3 — 1-to-1 Voice Calling
- WebRTC
- Firebase signaling
- Call requests
- Call lifecycle
- Voice-call UI
- Cross-device call foundation

### Phase 4 — Friends & Messaging
- Echo/friend relationship layer
- Friend requests
- Friends
- Conversations
- Messaging
- Blocking
- Reporting
- Safety basics

### Phase 5 — Voice Rooms / Circles & Safety
- Voice rooms
- Circles
- Circle Gravity
- Persistent membership
- Circle Story
- Participants
- Panel/listener roles
- Speak requests
- Chat/reactions
- Call Mod
- Owner/Admin moderation
- Bans/revokes
- Appeals
- Safety/privacy foundation

### Phase 6 — Pulse / Social Activity
- Pulse
- Echo Request → Pulse integration
- Persistent Visitors
- Visitor privacy
- Social activity
- Compliments
- Gifts/Pulse integration

### Phase 7 — Settings / Premium / Founder
- Settings
- Privacy
- Notifications
- Premium
- Premium badges
- Founder identity
- Founder tools
- Coins/gifts
- Monetization foundation

## Current development principle

Do not start a new feature merely because it sounds useful.

First verify:
1. whether it already exists,
2. whether it is already wired,
3. whether it is analyzer-clean,
4. whether it is actually required by the roadmap.

## Completion rule

A batch is complete only after:

- implementation is complete,
- existing functionality remains intact,
- flutter analyze reports no issues,
- required integration testing is performed,
- changes are committed.

## Release baseline

A known-good signed release APK exists.

Google login has been verified working on the installed release APK.

Do not disturb the known-good release configuration without a specific reason.
