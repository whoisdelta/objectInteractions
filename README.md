# Object Interactions

Have you ever seen a script showcase or youtube video with interactive object placement (like the Schedule 1 inspired drug scripts) and wondered how tf they manipulate world objects without NUI or some fancy library? It s simpler than you think, using the native cursor control you can do it easy asf. This resource is a standalone example that s easy to use and understand. It's a starting point for your own ideas, the only limit is your imagination. 

## Features

- Drag and drop objects with physics
- Object rotation
- Surface snapping
- Object stacking with collision detection
- Fully standalone

## Usage

### Single Object Placement

```lua
local result = exports.objectInteractions:place(coords, modelHash);

if result and result.confirmed then
  local handle = result.handle;
  local position = result.position;
  local rotation = result.rotation;
end
```

### Multi Object Interaction

```lua
local result = exports.objectInteractions:multiObject({
  surface = {
    model = `prop_table_03b`,
    coords = vector3(x, y, z),
    rotation = vector3(0.0, 0.0, heading),
  },
  items = {
    {
      id = 'bottle',
      model = `prop_ld_flow_bottle`,
      coords = vector3(x, y, z),
      rotation = vector3(0.0, 0.0, heading),
      locked = false, -- optional: the prop is locked and it cannot be moved
      zOffset = 0.0,  -- optional: height adjustment
    },
  },
});

if result and result.confirmed then
  for _, item in pairs(result.items) do
    print(item.id, item.handle);
  end
end
```

## Controls

- **Mouse** - Move cursor
- **Left Click** - Pick up / Drag object
- **A/D** - Rotate left/right
- **W/S** - Pitch up/down
- **Enter** - Confirm placement
- **Backspace** - Cancel  

## Test Commands

```lua
/placeObject  -- Place a single beer bottle
/placeScene   -- Place a table with bucket and bottle
```

## Configuration

Edit `Config.lua` to customize camera, physics, and controls:

```lua
Config.Camera.distance = 1.8;  -- Camera distance
Config.Camera.fov = 60.0;      -- Fov
``` 

/placeObject: https://streamable.com/ua990z  
/placeScene: https://streamable.com/mxbb4y
