# Android fork

The maintained branch is `build/android-tile-preview`. It includes the Quick Settings tile from `android/quick-settings-tile`, the clipboard and file importer under `lib/feature/server/servers/`, and the Android build workflow. Keep the upstream tile PR independent.

Run `scripts/update-android-fork vX.Y.Z` from a full clone when a stable upstream release ships. The script starts at the published fork tip and merges the exact upstream release on a new local branch. Resolve any conflicts there, review the Android tile registration and the import button, then push the reviewed merge to the fork's build branch. GitHub Actions builds ARM64, verifies the signing fingerprint, package ID, embedded rules and tile declaration, and uploads the APK. Preserve the workflow file, GitHub signing secrets and application ID across updates so Android accepts upgrades.

Under Servers, **Paste JSON** imports the clipboard. The folder button imports a UTF-8 file containing the same JSON. Version 1 accepts an endpoint in the official SDK share format:

```json
{"version":1,"name":"My server","endpoint":"tt://?BASE64URL","routing":"ru-direct"}
```

The importer applies the bundled snapshot of Russian networks and the ru, su and рф domain suffixes as bypass rules, with VPN as the default. Refresh `assets/routing/ru.txt` when the address allocation list changes. The upstream gateway handles exit selection. Keep real profiles private because the endpoint contains credentials.
