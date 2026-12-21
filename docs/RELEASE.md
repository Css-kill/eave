# Release Checklist

This project can build, locally sign, package, and smoke-test a DMG without Apple credentials. External distribution still requires a Developer ID certificate and notarization credentials.

## Local Validation

```bash
swift test
./script/package_dmg.sh
./script/validate_distribution.sh
./script/smoke_install_from_dmg.sh
```

## Developer ID Release

1. Install a `Developer ID Application` certificate in the login keychain.
2. Store notary credentials:

```bash
xcrun notarytool store-credentials "<profile-name>"
```

3. Build, sign, notarize, and staple:

```bash
SIGN_IDENTITY="Developer ID Application: <Name> (<TEAMID>)" \
NOTARY_PROFILE="<profile-name>" \
VERSION=0.1.0 \
BUILD_NUMBER=1 \
./script/package_dmg.sh
```

4. Verify on the release machine:

```bash
./script/validate_distribution.sh
spctl -a -vv dist/Eave.app
spctl -a -t open --context context:primary-signature -vv dist/Eave.dmg
```

5. Verify on a clean macOS user account by opening the DMG, copying the app to `/Applications`, launching it, and enabling only the feature permissions the user invokes.

6. Generate the update feed only after the final DMG exists so the manifest can
   include its SHA-256 digest:

```bash
VERSION=0.1.0 \
DOWNLOAD_URL="https://github.com/Css-kill/eave/releases/download/v0.1.0/Eave.dmg" \
./script/create_release_manifest.sh
```

7. Upload both the DMG and `dist/release.json` as assets of the GitHub release.
   The app's built-in update feed resolves
   `https://github.com/Css-kill/eave/releases/latest/download/release.json`,
   so the manifest asset must keep the exact name `release.json`.

Version strings follow semantic versioning; prerelease suffixes such as
`0.1.0-beta.2` sort below the final `0.1.0`, so beta installs are offered the
stable build.

## Current Limitation

If `security find-identity -p codesigning -v` returns `0 valid identities found`, the release can only be ad-hoc signed locally. It is not ready for external distribution until a Developer ID identity is available.
