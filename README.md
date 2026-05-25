# Untitled Map Game

Turn-based expedition sim built with Godot 4.5. Chart a procedural 16×8 map, dispatch teams to the frontier, and keep HQ supplied before morale or supplies collapse.

## Run locally

1. Open the project in Godot 4.5.1 (GL Compatibility).
2. Press Play, or run tests with `Scenes/TestRunner.tscn`.

## Build for release

Requires Godot 4.5.1 export templates installed.

```powershell
.\Build\ReleaseExport.ps1
```

Add `-Push` to upload to itch.io after export:

```powershell
.\Build\ReleaseExport.ps1 -Push
```

Outputs:

- Windows: `Builds/Windows/UntitledMapGame.exe`
- Web: `Builds/Web/index.html`

## itch.io

- Project: `jazhikho/untitled-map-game`
- Butler channels: `windows`, `html`

```powershell
butler push Builds/Windows jazhikho/untitled-map-game:windows
butler push Builds/Web jazhikho/untitled-map-game:html
```

## Controls

| Input | Action |
|--------|--------|
| Mouse | Select teams, dispatch, UI |
| 1–6 | Select team |
| Enter | End Day |
| Esc | Menu |

## Docs

- Design notes: `Docs/GDD.md`
- Asset credits: `Docs/Assets.md`
