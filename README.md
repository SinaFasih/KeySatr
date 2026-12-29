# KeySatr 1.0

KeySatr is a Persian and English iPhone keyboard with a dedicated number row, adjustable keys, and offline dictation.

## Build

1. Run `sh fetch-tinyasr.sh` from the repository root. It retrieves and verifies the three exact TinyASR assets used in KeySatr 1.0.
2. Open `NumberRow.xcodeproj` in Xcode and build the NumberRow scheme.
3. For physical-device signing, select your development team in both targets. Set matching app and extension bundle identifiers and configure the same shared Keychain group in both Dictation.entitlements files and DictationHandoff.swift.

The Swift sources and the WebAssembly integration correspond to KeySatr 1.0 (build 2). Release signing credentials are configured locally.

## Source and licenses

The KeySatr source is provided under the GNU General Public License version 3. See [LICENSE](LICENSE). Third-party files retain their own notices and terms:

- [TinyASR source at the revision used in KeySatr](https://github.com/dkaraush/tinyasr/tree/8bdecc4d2bdd3eb53f3c7961372f8b102ea86dd0), including the WebAssembly build script at `web/build.sh`.
- [TinyASR license](NumberRowApp/TinyASR/LICENSE) and [App Store additional permission](NumberRowApp/TinyASR/LICENSE-EXCEPTION.md).
- [Lexicon notices](KeyboardExtension/Lexicons/NOTICE.txt) and [license terms](KeyboardExtension/Lexicons/LICENSE.txt).

[Privacy policy](docs/privacy.md) · [Support](docs/support.md)
