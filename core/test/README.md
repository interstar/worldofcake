# Haxe Test Descriptors

These HXML files are test entrypoints for the World of Cake Haxe code.

Run them from the repository root, for example:

```bash
haxe apps/kdiagram/test/test-kdiagram-headless.hxml
haxe apps/kdiagram/test/test-kdiagram-native.hxml
```

The paths inside the HXML files intentionally remain relative to the repository root (`core/haxe`, `apps/<app>/haxe`, `build/...`). Haxe accepts forward slashes on Windows and Linux, so the same descriptor paths work from PowerShell, CMD, and Bash when invoked from the repo root.

The `apps/<app>/openfl/project.xml` files are OpenFL/Lime application descriptors, not headless test descriptors. They live beside each app under `apps/<app>/openfl/` and use repo-root-relative paths back to `core/haxe` and `apps/<app>/haxe`.
