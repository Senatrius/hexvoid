# Models

Everything on both maps starts as a simple shape built in code (`map/models/`, `map/world/`).
**A model in this folder with the right name replaces it.** Nothing has to be set anywhere.

    assets/models/buildings/hut.glb
    assets/models/props/barrels.glb
    assets/models/walls/stone_wall.glb

## Making one

1. **Get the simple shape to start from.** This writes all of them as `.glb`, with the right folders and names:
   `godot --headless -s res://tools/models/export_shapes.gd -- C:/some/folder`
   Keep that folder outside the project, or every shape would count as a finished model.
2. **Change or replace it in Blender** and export it as `.glb` into the same folder and name in here. Materials and textures come along.
3. **Look at it:** open `tools/models/model_viewer.tscn` and press F6. It shows every model in the light of the game, next to a person and two huts.
4. **Check them all:** `godot --headless -s res://tools/models/check_models.gd` finds wrong names, models that are too large and missing colours. With `-- missing` at the end it lists what still has a simple shape.

Besides `.glb`, scenes (`.tscn`) and single meshes (`.res`, `.tres`) work too. Use a scene to give a model a material made in Godot.

## Names

| Folder | Names |
|---|---|
| `buildings` | The id of the building: `hut`, `forge`, `camp`, ... |
| `land` | `ground`, `mountain`, `forest`, `forest_cold`, `grain_field`, `rocks`, `sands`, roads, bridges, channels, ... |
| `props` | The small things around buildings: `barrels`, `tree`, `cart`, ... |
| `walls`, `places`, `landmarks` | Town walls, what can be found and who walks around, landmarks |
| `projects`, `wonders`, `megaprojects` | Their ids |
| `world`, `delves` | What is only on the map of the world: towns, wagons, outposts, ways down |

- **Several looks:** `hut_1.glb`, `hut_2.glb` and so on. Buildings, props, mountains, forests, fields, rocks and sands use all of them, the rest only the first.
- **The storehouse grows:** `storehouse`, `storehouse_size_1`, `storehouse_size_2`, `storehouse_size_3`. One without a model looks like the one before.
- **Things around a building** stay when it gets a model. Call it `hut_tile.glb` if yours covers the whole hex and brings its own.

## Size

- A hex is 1 unit (1 m in Blender) from its middle to a corner: 2 from corner to corner, about 1.73 from side to side. The corners point away from the player and towards them.
- The middle of the hex is at (0, 0, 0), the top of the ground is at height 0.
- The front faces the player: +Z in Godot, which is -Y in Blender.
- Roads, bridges and walls reach from the middle of the hex, or stand at its edge, on the side towards the player. They are turned for the other sides.
- Projects, wonders and megaprojects cover several hexes. The simple shapes show which.
- Fields and forests grow from flat to full height, so model them fully grown. Projects rise as they are built.

## Colours

- Some things get a colour on the map: the ground its soil, a forest its climate, a person their clothes. That colour is multiplied with every material whose name ends in `_tint`, and its texture. Keep those light or white. Other materials stay as they are.
- The simple shapes from step 1 have these names where it matters.

## Good to know

- Animations, bones, lights and scripts are left out. Hidden meshes too.
- Everything of one kind is drawn in one go for each mesh and material, so a few materials per model are better than many.
- Forests are on hundreds of hexes. The simple one has about 900 triangles for the whole hex.
- `land/water`, `land/trail` and `land/shade` have special materials in `map/models/`. To replace one, make a scene and give it that material, or the water no longer moves.
