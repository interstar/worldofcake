# Core tests

These are core's own tests; they use no app (`haxe/test/QuietSequencer.hx` stands in for one). Each app's tests are in `apps/<app>/test/`, and the test runners (`rebuild_all_linux.sh`, `build-headless.ps1`) run core's and every included app's. `haxe/test/RealTimeCheck.hx` is the shared real-time check the apps' `test-<app>-realtime.hxml` use.

Run them from the repository root, for example:

```bash
haxe apps/kdiagram/test/test-kdiagram-headless.hxml
haxe apps/kdiagram/test/test-kdiagram-native.hxml
```

The paths inside the HXML files intentionally remain relative to the repository root (`core/haxe`, `apps/<app>/haxe`, `build/...`). Haxe accepts forward slashes on Windows and Linux, so the same descriptor paths work from PowerShell, CMD, and Bash when invoked from the repo root.

The `apps/<app>/openfl/project.xml` files are OpenFL/Lime application descriptors, not headless test descriptors. They live beside each app under `apps/<app>/openfl/` and use repo-root-relative paths back to `core/haxe` and `apps/<app>/haxe`.
