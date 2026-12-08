# NestCoop

Online co-op mod for **IRON NEST: Heavy Turret Simulator** (Unity 6, IL2CPP) built on **MelonLoader**. Several players
crew one Iron Nest: buttons, wheels, levers, reload, turret, missions, combat and player avatars are synced, with the
host's game as the source of truth.

Player-facing instructions: [packaging/README.md](packaging/README.md). Change history: [packaging/CHANGELOG.md](packaging/CHANGELOG.md).
Everything learned about the game's internals (class names, object paths, test results): [docs/game-map.md](docs/game-map.md).

## Layout
| Path | What |
|---|---|
| `NestCoop/` | The mod (MelonMod, .NET 6). |
| `NestCoop/Transport/` | `ITransport` + LiteNetLib (localhost testing) and Steam P2P (direct calls into the game's steam_api64.dll). |
| `NestCoop/Menu/` | Co-op menu: logic (`CoopMenu`) behind `IMenuView`; game-style clipboard view and an IMGUI fallback. |
| `tools/FakePeer/` | Console "second player" for testing — the game refuses to run twice on one PC. |
| `tools/AsmScan/` | Dumps types/members/enums from the IL2CPP proxy assemblies (`dump/`, gitignored). |
| `packaging/` | Thunderstore/r2modman package files (manifest template, README, CHANGELOG, icon). |

## Building
Requirements: .NET SDK 6+, the game, and an r2modman profile with MelonLoader 0.7.3 launched once (that generates
the IL2CPP proxy assemblies the project references).

```bash
dotnet build NestCoop.sln
```
The build copies `NestCoop.dll` into the r2modman profile's `Mods/` and `LiteNetLib.dll` into `UserLibs/`.
Paths default to `B:\SteamLibrary\…` and the `Default` profile; override them in `Directory.Build.props.user`
(gitignored) with `GamePath` / `ProfilePath`.

Release package (`dist/TDWolff-NestCoop-<version>.zip`, importable in r2modman):
```bash
dotnet build NestCoop -c Release -t:Package
```

## Releasing
1. Bump `Version` in `NestCoop/Mod.cs` (semantic versioning; below 1.0 = pre-release) and add a `## <version>` section
   to `packaging/CHANGELOG.md`. Commit and push `main`.
2. Check, then prepare the release (package, SHA-256, notes, annotated tag `v<version>`):
   ```bash
   powershell -ExecutionPolicy Bypass -File tools/release.ps1 -DryRun
   ```
   ```bash
   powershell -ExecutionPolicy Bypass -File tools/release.ps1 -Publish
   ```
   `-Publish` pushes the tag and creates the GitHub Release (zip + `.sha256` attached, pre-release while below 1.0)
   with the GitHub CLI; it needs `gh` installed and `gh auth login` done once, and checks that before tagging.
3. Without `gh`: run with `-Push` instead and publish on github.com: Releases → Draft a new release → pick the tag →
   paste `dist/release-notes-<version>.md` → attach the zip and `.sha256` → tick pre-release while below 1.0.
   A tag that's pushed but not yet published can be published later with `-PublishOnly`.

The script refuses to run on a dirty tree, off `main`, with unpushed commits, without a changelog section, or if the
tag already exists. The game's IL2CPP proxy assemblies can't (and mustn't) be on GitHub, so local builds use your
r2modman profile and CI uses a private reference pack (below). Never move a published tag — release a new version instead.

Branches: `dev` is where work happens; `main` only gets released versions (fast-forwarded from `dev`), and the release
script only runs on `main`.

## Signed builds (CI)
`.github/workflows/build.yml` builds the package in GitHub Actions when a `v*` tag is pushed (or by hand from the
Actions tab) and, once the SignPath project is approved, sends `Mods/NestCoop.dll` to SignPath for signing
(`.signpath/artifact-configuration.xml`). The signed package is the `NestCoop-signed` artifact of the run.

The build needs the game's proxy assemblies, which come from a **private** repo:
1. `powershell -ExecutionPolicy Bypass -File tools/make-refs.ps1` → `dist/nestcoop-refs.zip` (exactly the DLLs the
   csproj references, from your r2modman profile) and its SHA-256. Rebuild it when the game updates.
2. Upload it to the private repo as the asset `nestcoop-refs.zip` of a release tagged `refs`.
3. In this repo's settings: secret `REFS_TOKEN` (fine-grained token, read-only *Contents* on the private repo),
   variables `REFS_REPO` (owner/name) and `REFS_SHA256`.
4. After SignPath approval: secret `SIGNPATH_API_TOKEN`, variables `SIGNPATH_ORGANIZATION_ID`, `SIGNPATH_PROJECT_SLUG`,
   `SIGNPATH_SIGNING_POLICY_SLUG`, `SIGNPATH_ARTIFACT_CONFIGURATION_SLUG`. Until `SIGNPATH_PROJECT_SLUG` is set the
   workflow only builds.

## Testing without a second copy
Host in-game (Home, or the ` menu with Network: Localhost), then:
```bash
dotnet run --project tools/FakePeer
```
FakePeer can press buttons, turn wheels, walk around as an avatar and fake host-only messages (which must be ignored).

## Rules this project follows
- Every game class/method name comes from the dump or in-game recon; anything unverified is marked.
- Every Harmony patch logs its first hit (with `DebugLog = true`) so inlined/never-called targets are obvious.
- The host is authoritative; guests send intents and apply the host's state.

## Code signing policy
> **Status:** being set up — releases are not signed yet. This section is the policy that will apply once they are.

Free code signing provided by [SignPath.io](https://about.signpath.io), certificate by [SignPath Foundation](https://signpath.org).

Only `NestCoop.dll`, built by GitHub Actions from this repository's source (`.github/workflows/build.yml`), is signed.
Third-party libraries in the package (LiteNetLib) are not signed by this project.

Team roles (all with multi-factor authentication on GitHub and SignPath):
- Committers and reviewers: [TDWolff](https://github.com/TDWolff)
- Approvers: [TDWolff](https://github.com/TDWolff)

### Privacy
This program will not transfer any information to other networked systems unless specifically requested by the user
or the person installing or operating it. When you host or join a co-op session, NestCoop exchanges game state with the
other players in that session (through Steam's peer-to-peer networking, or directly on your own PC for localhost
testing): your NestCoop and game versions, your player name, your position and view direction, and what you do in the game. While you host over Steam,
your Steam status shows that your game can be joined, so friends can join you. Nothing else is sent anywhere, and
NestCoop has no servers of its own.

## License
MIT — see [LICENSE](LICENSE). Versions up to and including 0.9.12 were released under CC0 1.0 (public domain), and those copies stay that way;
from the next version on, NestCoop is MIT-licensed. No code was taken from other IRON NEST mods.
