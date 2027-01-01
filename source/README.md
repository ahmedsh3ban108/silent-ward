# The Silent Ward, chapter one (Godot port)

A first-person horror chapter, ported from a three.js web build to Godot 4.8 and
shipped as a web build that plays on a phone.

## Open it

1. Install Godot 4.8 (standard build, no .NET).
2. Project > Import, choose `project/project.godot`, then open.
3. The two CC0 character files are not in this archive because of size. Drop them in:
   `project/assets/characters/Female.glb` and `project/assets/characters/UAL1_Standard.glb`
   (from the same release, see `LICENCES/QUATERNIUS-CC0.txt`). Godot imports them on
   first open.
4. Run with F5.

## Export the web build

The `Web` preset in `project/export_presets.cfg` writes to `build/web/index.html`.
Export Release from Project > Export, or headless:

```
godot --headless --path project --export-release "Web" build/web/index.html
```

Use absolute paths for `--path` and for the output, or the export silently does
nothing. Serve `build/web` over HTTP (it needs the COOP/COEP headers the preset
sets in `build/web/index.html`) and open it in a phone browser.

## How the level is built

Everything is text. `project/scenes/main.tscn` is generated, not hand-edited:

```
cd project/tools && python3 gen.py        # ward, chapter one
```

`project/scenes/hospital.tscn` comes from `tools/hospital.py`, still being built.

## Assets

Characters and animation: Quaternius, CC0, see `LICENCES/`.
Surfaces and props are generated in-engine from noise and simple meshes.
