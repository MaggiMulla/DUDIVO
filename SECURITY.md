# DUDIVO SECURITY & SAFETY RULES

## Authentication

- Never bypass Firebase authentication.
- Never create fake anonymous production identities.
- Never expose credentials.
- Never commit key.properties.
- Never commit keystores.
- Never commit API keys or private tokens.

## Firebase

Treat Firebase paths and security rules as production-sensitive.

Before changing a Firebase data structure:
1. inspect current readers,
2. inspect current writers,
3. inspect related models/services,
4. consider existing installed clients.

## Profiles

Do not expose private profile information merely because it exists in Firebase.

## Visitors

Visitor visibility must respect the configured privacy rules and premium access rules.

## Blocking

Blocking should prevent the appropriate social interaction in both relevant directions where the product rules require it.

## Reporting

Reports should not expose reporter identity unnecessarily.

## Circle moderation

Session-only Call Mods must not receive permanent administrative authority.

Owner/Admin moderation data must not be exposed to ordinary Circle members.

Moderation logs have retention rules and must not become an uncontrolled permanent data store.

## Founder

Founder status must ultimately be trusted by backend-controlled data.

Never create a client-only condition that grants permanent privileged access.

## Release

Never commit:
- signing passwords
- keystore files
- key.properties
- private API keys
- Firebase private credentials

The release signing secrets remain GitHub Secrets.
