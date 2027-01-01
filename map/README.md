# The map

`map_view.tscn` shows the world. It only reads the game.

- **Light and background:** the nodes `Sun`, `FillLight` and `Environment` in `map_view.tscn`.
- **Colours of the land, roads and markers:** `map_style.tres`.
- **One kind of thing per layer:** `layers/`. A layer is drawn again when something it shows changes.
- **Simple shapes built in code:** `models/`, until there are real ones.

## Replacing a shape with your own model

1. Make the model, for example in Blender, and export it as `.glb` into the project. A scene made in Godot works too.
2. Put it into the slot:
   - Buildings, fields, forests, landmarks, great projects, wonders and megaprojects: `Map Model` in their own file in `data/`.
   - Ground, water and mountains: under `Models` in `map_style.tres`.

Nothing else is needed, and everything without a model keeps its simple shape.

**Size**
- A hex is 1 unit from its middle to a corner, so 2 from corner to corner and about 1.73 from side to side. The corners point away from the player and towards them.
- The middle of the hex is at (0, 0, 0). The top of the ground is at y = 0.
- The front of a building faces +Z, towards the player.
- A great project is drawn once, around the hex the player picked.

**What happens to it**
- The small things around a building (`models/yard_models.gd`) only go with the simple shapes. Your own model brings its own.
- All meshes in the scene are used, with their materials. Animations, lights and scripts are not.
- Fields and forests are stretched upwards as they grow, so model them fully grown.
- Forests and mountains are turned a little from hex to hex. Mountains get up to 1.8 times taller within a range.
- The ground and water get their colour from `map_style.tres` if their material has "Use as Albedo" on under Vertex Color. Otherwise they keep their own.

**Climates**
- `Climate Looks` in `map_style.tres` says how each climate changes the light, plants and water. The light follows the middle of the view. Everything multiplies the light in `map_view.tscn`, and temperate land has no look of its own, so tune the light there first.
