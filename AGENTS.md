# DUDIVO AI DEVELOPMENT RULES

## Role

DUDIVO is a production Flutter application. The primary architecture and roadmap are controlled by the DUDIVO Lead AI and project owner.

External coding agents are specialists. They must not independently redesign the architecture or roadmap.

## Mandatory rules

1. Read this file before modifying the project.
2. Read ARCHITECTURE.md before structural changes.
3. Read ROADMAP.md before implementing a feature.
4. Read DESIGN.md before UI changes.
5. Read SECURITY.md before authentication, Firebase, moderation, privacy, payments, premium, or safety changes.
6. Preserve existing working functionality.
7. Do not rewrite large services when a targeted change is sufficient.
8. Do not modify unrelated files.
9. Do not change Flutter, Dart, Firebase, Gradle, AGP, Kotlin, or other dependency versions unless explicitly approved.
10. Do not replace an existing service/model architecture merely because another implementation is easier.
11. Never create duplicate models, enums, services, methods, or classes.
12. Before changing a service, inspect its existing public API and callers.
13. Use the existing Firebase architecture.
14. Treat Firebase data structures as compatibility-sensitive.
15. Do not introduce fake/demo users into production discovery.
16. Do not reintroduce deprecated FriendRequestService architecture where EchoRequestService is the canonical request system.
17. Do not silently change terminology approved for DUDIVO.
18. For Circle features, preserve Circle Gravity and the Visitor → Familiar → Regular → Member progression.
19. Circle membership and temporary live participation are separate concepts.
20. Call Mod is session-only and is not permanent Circle Team membership.
21. Founder access must ultimately be backend-trusted and must not rely only on a client-side bypass.
22. Never expose sensitive moderation information to ordinary users.
23. Run flutter analyze after Dart changes.
24. Do not claim a task is complete until verification succeeds.
25. If an implementation creates unexpected analyzer errors, stop and diagnose the root cause instead of stacking patches.
26. Do not overwrite another agent's unfinished work.
27. Keep changes focused on the requested task.
28. Prefer one coherent implementation over many speculative helper files.
29. Update CHANGELOG.md after meaningful architectural or feature changes.
30. If uncertain about architecture, do not guess. Record the uncertainty and ask the DUDIVO Lead AI.

## Verification

For Dart changes:

    flutter analyze

The task is not considered complete when analyzer errors remain.

For release-related changes, use the GitHub Actions release pipeline rather than relying on a resource-constrained Android/Termux local build.

## Agent hierarchy

DUDIVO Lead AI:
- architecture
- roadmap
- feature planning
- cross-system decisions
- final review

OpenCode:
- focused implementation specialist

Gemini CLI:
- independent technical reviewer/debugger

Google Stitch:
- UI/UX and visual design specialist

No specialist may independently redefine DUDIVO architecture.
