# Mailora

A native iOS email client for Gmail, built with SwiftUI and a Liquid Glass interface.

Mailora is an independent third-party client and is not affiliated with or endorsed by Google.

## Current scope
- Google OAuth 2.0 authorization with PKCE
- Gmail inbox listing (concurrent metadata loading, unread indicators) and message detail (full body loaded on open, HTML fallback)
- Compose and send email (non-ASCII subjects are RFC 2047 encoded)
- Refresh-token storage in iOS Keychain, with de-duplicated token refresh
- Liquid Glass design: native `glassEffect` on iOS 26, material-based fallback on iOS 17+
- Light/dark appearance and Reduce Motion support

## Project layout

    Sources/Mailora
    ├── App/            App entry point and root router
    ├── Core/
    │   ├── Auth/       OAuth session, Keychain storage
    │   └── Network/    Gmail API client, Base64URL helpers
    ├── Models/         Gmail API models
    ├── DesignSystem/   Theme colours, Liquid Glass modifiers, aurora background
    └── Features/       Welcome, Inbox, Message, Compose

## Liquid Glass
Surfaces use the `liquidGlass(in:tint:interactive:)` modifier in `DesignSystem/LiquidGlass.swift`.
When built with Xcode 26 (Swift 6.2+) and run on iOS 26 it renders the system glass material. With older toolchains or systems it falls back to a blurred material with a specular edge highlight, so the project still builds with Xcode 16.

## Requirements
- Xcode 16 or later (Xcode 26 for native Liquid Glass)
- iOS 17 or later (iOS 26 for native Liquid Glass)
- Google Cloud project with Gmail API enabled
- OAuth 2.0 client ID of type iOS

## Configure Google OAuth
1. Enable Gmail API in Google Cloud Console.
2. Configure the OAuth consent screen and add your Google account as a test user.
3. Create an OAuth client ID with application type iOS.
4. Copy Config/Secrets.example.xcconfig to Config/Secrets.xcconfig.
5. Set GOOGLE_CLIENT_ID and GOOGLE_REVERSED_CLIENT_ID in that file.
6. Never commit real credentials or signing certificates.

## Generate and build
Install XcodeGen, copy the example xcconfig, set the OAuth values, then run:

    xcodegen generate
    xcodebuild -project Mailora.xcodeproj -scheme Mailora -destination 'generic/platform=iOS Simulator' build

## IPA
GitHub Actions builds on every push and pull request to main and packages an unsigned IPA artifact. It must be signed with a compatible certificate/profile before installation.

## Privacy
Mailora talks directly to Google OAuth and Gmail API endpoints. Access tokens stay in memory; refresh tokens are stored in iOS Keychain. This project has no third-party mail backend.
