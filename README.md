# Wacrawl GUI

Native SwiftUI macOS frontend for [`wacrawl`](https://github.com/steipete/wacrawl).

## Run

```sh
swift run
```

## Build release

```sh
swift build -c release
./scripts/bundle.sh   # produces Wacrawl.app
```

## Requires

- macOS 14+
- Swift 5.10 (CommandLineTools is enough — no Xcode.app needed)
- `wacrawl` on PATH (or set the binary path in the app's Settings tab)

## License

MIT — see [`LICENSE`](LICENSE).
