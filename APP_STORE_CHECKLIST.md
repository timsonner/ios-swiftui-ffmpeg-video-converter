# App Store checklist

## Identity

- **Bundle ID:** `com.timsonner.VideoConverter`
- **Display name:** Video Converter
- **Category:** Photo & Video or Utilities

## Privacy

- **Data collection:** None (declare Data Not Collected in App Store Connect)
- **Processing:** On-device only. No uploads.
- **Manifest:** `PrivacyInfo.xcprivacy` (no tracking, UserDefaults CA92.1, file timestamps C617.1)
- **Photos:** `NSPhotoLibraryUsageDescription` and `NSPhotoLibraryAddUsageDescription` in `Info.plist`

## Encryption

- `ITSAppUsesNonExemptEncryption` = false in `Info.plist`

## Signing

- `VideoConverter.entitlements` is an empty plist ready for capabilities you add later
- Wire signing in xtool or Xcode export as you do for other personal apps

## Assets

- `Resources/AppIcon.png` (1024x1024)
- `Sources/VideoConverter/Resources/BrandMark.png`

## Device testing

- Physical iPhone behavior: **UNVERIFIED** until Tim runs `xtool dev` and exercises convert, share, and save flows