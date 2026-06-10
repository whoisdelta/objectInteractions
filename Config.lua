Config = Config or {}; 

Config.Camera = {
  distance = 1.8,
  height = 1.5,
  fov = 60.0,
  transitionMs = 500,
  screenMargin = 0.08,
};

Config.Rotation = {
  stepDegrees = 15.0,
  holdSpeed = 4.0,
};

Config.Physics = {
  settledSpeedThreshold = 0.15,
  settleFrames = 15,
  surfaceOffset = 0.03,
  collisionLoadTimeout = 3000,
};

Config.Collision = {
  radiusMultiplier = 0.42,
  combinedRadiusScale = 0.9,
  verticalStackThreshold = 0.25,
  horizontalOverlapScale = 0.55,
  horizontalTolerance = 0.88,
};

Config.Outline = {
  defaultColor = { r = 120, g = 200, b = 255, a = 255 },
  hoveredColor = { r = 100, g = 180, b = 255, a = 255 },
  draggedColor = { r = 80,  g = 220, b = 255, a = 255 },
  lockedColor  = { r = 255, g = 180, b = 80,  a = 255 },
};

Config.Controls = {
  rotateLeft   = 34,
  rotateRight  = 35,
  pitchUp      = 32,
  pitchDown    = 33,
  confirm      = 191,
  cancel       = 194,
  leftClick    = 24,
  altLeftClick = 237,
  cursorX      = 239,
  cursorY      = 240,
};
