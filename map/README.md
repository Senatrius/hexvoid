# The map

`map_view.tscn` shows the world. It only reads the game.

- **Light and background:** the nodes `Sun`, `FillLight` and `Environment` in `map_view.tscn`.
- **Colours of the land, roads and markers:** `map_style.tres`.
- **One kind of thing per layer:** `layers/`. A layer is drawn again when something it shows changes.
- **Simple shapes built in code:** `models/` and `world/`, until there are real ones.
- **Real models:** `assets/models/`. One with the right name replaces the simple shape. Its `README.md` says how.

## Good to know

- Forests and mountains are turned a little from hex to hex. Mountains get up to 1.8 times taller within a range.
- What is drawn where is decided by the layers, what it looks like by `ModelLibrary`. `ModelNames` knows what everything is called.

**Climates**
- `Climate Looks` in `map_style.tres` says how each climate changes the light, plants and water. The light follows the middle of the view. Everything multiplies the light in `map_view.tscn`, and temperate land has no look of its own, so tune the light there first.
