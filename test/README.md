# Tests

Run everything the way CI does:

```bash
tool/check.sh            # lint → types → unit (+coverage gate) → build
tool/check.sh unit       # just the tests + coverage
flutter test test/features/home_test.dart   # one file
```

| Stage | What it checks |
| --- | --- |
| Lint | `flutter analyze --fatal-warnings` (flutter_lints rules) |
| Types | analyzer errors only |
| Unit | every test below, `--coverage`; `tool/coverage.dart` fails if any `lib/` file is untested, a file is under 10 %, or the total is under 70 % |
| Build | `flutter build apk --debug` (uses `env/prod.json` when present) |

## Layout (mirrors `lib/`)

- `core/utils`, `core/api`, `core/state`, `core/storage` — pure logic, every endpoint's URL/method/body/auth, providers, cookies.
- `core/theme/theme_test.dart` — the "CSS": colours checked against the website's `hsl()` variables and Tailwind palette, WCAG contrast, typography, `ThemeData`.
- `core/widgets/**`, `features/**` — widget tests: each component renders, reacts to taps, navigates, and calls the API correctly.
- `app_router_test.dart` — every route opens its page; the sign-in gate; `BmpApp` boots.
- `svg_assets_test.dart` — every bundled SVG parses.

## Helpers (`test/helpers`)

- `harness.dart` — `setUpHarness()` / `resetHarness()`, `pumpApp()` (router shell), `pumpWidget()`, `pumpFrames()`, `scrollThrough()`, `unmount()`, `textAnywhere()`. Fakes secure storage, url_launcher (`launcher.launched`), package_info, network images, and loads Roboto under the Google Fonts names so layout/overflow checks use real glyph widths.
- `fake_api.dart` — `FakeApi.on(pattern, body)` answers BMP_BE calls; `FakeApi.where(pattern)` returns what the app sent.
- `fixtures.dart` — locations, languages, categories, a pooja, a user.

Tests marked `skip: true` document real bugs found while writing them (see the comment above each); remove the skip once fixed.
