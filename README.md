# Mailora

A native iOS email client for Gmail, built with SwiftUI.

Mailora is an independent third-party client and is not affiliated with or endorsed by Google.

## Current scope
- Google OAuth 2.0 authorization with PKCE
- Gmail inbox listing and message detail
- Compose and send email
- Refresh-token storage in iOS Keychain
- Native SwiftUI interface with light/dark appearance support

## Requirements
- Xcode 16 or later
- iOS 17 or later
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
GitHub Actions can package an unsigned IPA artifact. It must be signed with a compatible certificate/profile before installation.

## Privacy
Mailora talks directly to Google OAuth and Gmail API endpoints. Access tokens stay in memory; refresh tokens are stored in iOS Keychain. This project has no third-party mail backend.
