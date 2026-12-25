# Requires Level X

![In-Game Tooltip](https://i.imgur.com/X4jJ2V3.png)

In Patch 9.1, Blizzard removed the ability to see what level is required to equip or use an item in tooltips if your character meets the requirement.

This is problematic in many situations, for example if you're trying to figure out if your alt could use a BoE that you found, or when you want to craft some gear for someone who is not max level.

This addon simply adds that functionality back.

**Compatible with Retail 12.1.7.**

Releases can be downloaded from:

- [CurseForge](https://www.curseforge.com/wow/addons/requires-level-x)
- [Wago Addons](https://addons.wago.io/addons/requires-level-x)
- [WoWInterface](https://www.wowinterface.com/downloads/info26114-RequiresLevelX.html)
- [GitHub](https://github.com/glassleo/RequiresLevelX/releases)

## Options

Open the in-game Settings > AddOns > Requires Level X to configure the addon:

- **Enable Requires Level X** — toggle the addon.
- **Equippable Items Only** — enabled by default; turn this off to include consumables and other usable items.
- **Equipment Comparison** — include equipment comparison tooltips (enabled by default).
- **Required Level Color** — white (default), gold, green, or blue.
- **Tooltip Placement** — bottom (default) or near existing item details and requirements, with a bottom fallback.

Use the native Settings Defaults button to restore the original settings. Existing configuration is preserved on upgrade.

The addon does not replace level requirements already shown by the game. It uses full item hyperlinks when available, falling back to item GUIDs or IDs. If only a base item ID is available, a scaled variant's requirement may differ; uncached items are left untouched until data is available. Hidden scanning tooltips are filtered on a best-effort basis.

## Development

Run the mocked WoW API tests from the repository root:

```sh
lua5.1 tests/test.lua
```

Build an installable ZIP (Python 3):

```sh
python3 scripts/package.py
```

GitHub Actions runs syntax checks and tests on pushes and pull requests, uploads an installable ZIP artifact, and publishes the ZIP to a GitHub Release when a matching version tag (e.g. `12.1.7`) is pushed.

### In-game verification

- Inspect equipped and bag items, chat links, merchant and Auction House items, crafting outputs, and equipment comparisons.
- Check low-level and max-level characters, level-one items, consumables, and item variants.
- Verify both placements, each color, disabled settings, defaults, and persistence after reload.
- With other addons such as HealBot enabled, check that scanners no longer produce Lua errors.

### CurseForge publishing

The release pipeline automatically submits stable tagged GitHub releases to
[Requires Level X on CurseForge](https://www.curseforge.com/wow/addons/requires-level-x)
(project ID 503615), after the installable ZIP has been published on GitHub.

One-time setup: create an upload API token in the
[CurseForge author portal](https://authors.curseforge.com/#/api-tokens) and add it
as a repository Actions secret named `CURSEFORGE_API_TOKEN` under Settings >
Secrets and variables > Actions. Never commit or share the token.

For a release that already exists on GitHub, open Actions > Publish to
CurseForge > Run workflow, choose main, and enter its version (e.g. `12.1.7`).
Select **dry run** to check credentials and compatibility without submitting a
file. For the actual upload, leave dry run unchecked.

The workflow uses the release's exact ZIP and Markdown changelog, resolves game
version IDs using the embedded TOC, and submits as a stable release for
publication after CurseForge approval. It fails if the ZIP, stable release, or
compatibility metadata cannot be verified. No upload is attempted without a
token. Check the workflow's result and CurseForge's file list before retrying:
the upload API does not guarantee idempotency, and an ambiguous response may
have already created a file.
