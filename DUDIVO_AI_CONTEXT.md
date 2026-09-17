# DUDIVO AI HANDOFF CONTEXT

## Mission
DUDIVO is an existing Flutter social voice application. Continue the existing project; do NOT restart or redesign it from scratch. The current source code is the primary authority.

## Development environment
The owner develops on Android using Termux, with limited coding knowledge and no laptop. Prefer one consolidated, paste-ready Python patch for substantial changes. Avoid unnecessary manual editing. GitHub Actions is preferred for APK/release builds.

After Dart changes: format changed files, then run `flutter analyze`. A phase/change is considered clean only when the output is exactly `No issues found!`.

## Technical baseline
- Flutter/Dart: 3.48.x / Dart 3.12.x range
- Gradle wrapper: 8.9.x
- Android Gradle Plugin: 8.7.3
- Android API 36 / Android 16
- arm64-v8a
- Package/application id: com.dudivo.app
- Firebase baseline: firebase_core 4.13.0, firebase_auth 6.5.7, firebase_database 12.4.7
- Google authentication has previously worked in a release APK.
- Do not casually upgrade locked Firebase dependencies.

## Product
DUDIVO is voice-first social networking with:
- Home/feed posts and comments
- optional voice notes
- 1-to-1 voice calls using WebRTC
- Circles/voice rooms
- random and optional interest-based matching
- friends and private/locked DMs
- DUDIE assistant/account
- Coins, gifts/compliments and Premium
- DUDIVO Spotlight / Promote
- profile and visitors
- notifications
- reporting, blocking, moderation and enforcement

DUDIVO must have its own branding, UX and implementation. General category inspiration is acceptable, but do not copy another app's proprietary UI, assets, wording or branding.

## Navigation
Global shell has Home, Chats, Calls, Pulse and Profile. Do not add a second bottom navigation bar inside Home.

## Important product constraints
- No Follow/Following system.
- No forced interest selection every time matching is used.
- Voice-note creation for feed posts/comments is Premium-only; listening remains available to normal users.
- Do not publicly label voice notes as Premium merely because creation required Premium.
- Promote uses DUDIVO Coins and is not inherently Premium-only.
- Join should appear for eligible promoted Circle/topic experiences, not every feed post.
- Talk should only appear where the target user's DM is open/public.

## Feed
Users can create feed posts with text and optional voice note. Comments support text and voice notes, replies, deletion where allowed, and comment restrictions. Existing feed action menus include:
Other user's post: Copy post link, Copy user profile link, Copy text, Promote, Mute post, Mute user, Not interested, Report post, Block user.
Own post: Edit Post, Delete post, Promote, Copy post link, Copy user profile link, Copy text, Mute post, Set comment restriction.

## Profile
Profile has already been redesigned. Preserve Profile Studio behavior. DUDIVO Code is not part of the visible profile UI. Profile pictures are a core feature and should be displayed consistently across profile, feed, comments and DMs.

## DMs
Private/locked DMs can require a coin-funded gift/compliment/request before normal chatting is available. Receiver can accept or ignore. DUDIE is the DUDIVO-branded assistant/account.

## Voice / Circles
Existing WebRTC and Firebase signaling architecture must be preserved. Known service concepts include VoiceCallService, CallSignalingService, CallSignal, CircleVoiceService, VoiceRoomService and FirebaseVoiceRoomService. Inspect exact APIs before modifying them.

## Safety
Preserve SafetyService/BlockService/reporting/moderation architecture. Do not weaken privacy or moderation behavior while changing social UI.

## Monetization
Coins are virtual currency and can be purchased with real money and spent on gifts/compliments/Promote. Premium includes profile customization and other product-defined benefits. Visitors are a Premium-related feature with special moderator/team privacy behavior.

## Current known work area
Recent development has focused on Home/feed menus, Circles, WebRTC Circle voice, profile redesign and feed integration. Important remaining/likely issues include identity consistency, profile-picture persistence/display, profile navigation from user content, and richer DM/profile interactions. Inspect the actual code in this package before changing these.

## Key source areas
- lib/core/data/app_repository.dart
- lib/core/models/user_profile.dart
- lib/core/models/account.dart
- lib/core/models/person.dart
- lib/core/models/community_topic.dart
- lib/core/models/community_comment.dart
- lib/features/home/home_page.dart
- lib/features/profile/profile_page.dart
- lib/features/community/community_topic_page.dart
- lib/features/rooms/
- lib/core/services/

## Engineering rules
1. Inspect the current implementation first.
2. Preserve working architecture.
3. Do not invent APIs.
4. Make compatible changes.
5. Back up important files before destructive edits.
6. Format changed Dart files.
7. Run flutter analyze.
8. Do not call a phase complete until `No issues found!` is achieved.
9. If an analyzer error appears, fix the root cause before proceeding.
10. Never expose or commit signing keys, passwords, private keys, service-account credentials or other secrets.

## Handoff package notes
This package intentionally excludes .git, build/.dart_tool caches, machine-local properties, signing credentials and old backup/patch copies. That keeps the package useful to an AI without exposing secrets or confusing duplicate source versions.

The five most recently modified feed files in this handoff were overlaid from the later feed-menu work so the package reflects the newer feed implementation available in the supplied source set.

## First action for a new AI
Read this file, then inspect the source tree and relevant documentation. Treat the actual current source as authoritative and continue DUDIVO from there.
