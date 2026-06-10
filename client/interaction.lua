Interaction = {};

local active = false;
local currentState;

local INTERACTION_CONTROLS <const> = {
  1, 2,
  24, 25,
  237, 238,
  34, 35, 234, 235,
  32, 33, 232, 233,
  191, 201,
  194, 202, 177,
  140,
  21, 22, 30, 31, 36,
  266, 267, 268, 269,
  195, 196,
};

local function disableInteractionControls()
  for controlIndex = 1, #INTERACTION_CONTROLS do
    DisableControlAction(0, INTERACTION_CONTROLS[controlIndex], true);
    DisableControlAction(2, INTERACTION_CONTROLS[controlIndex], true);
  end

  DisablePlayerFiring(PlayerId(), true);
end

local function isControlHeld(control)
  return IsDisabledControlPressed(0, control) or IsDisabledControlPressed(2, control);
end

local function isControlJustPressed(control)
  return IsDisabledControlJustPressed(0, control) or IsDisabledControlJustPressed(2, control);
end

local function isControlJustReleased(control)
  return IsDisabledControlJustReleased(0, control) or IsDisabledControlJustReleased(2, control);
end

local function isLeftMouseHeld()
  return isControlHeld(Config.Controls.leftClick) or isControlHeld(Config.Controls.altLeftClick);
end

local function isLeftMouseReleased()
  return isControlJustReleased(Config.Controls.leftClick) or isControlJustReleased(Config.Controls.altLeftClick);
end

local function getCursorPosition()
  return GetDisabledControlNormal(0, Config.Controls.cursorX),
         GetDisabledControlNormal(0, Config.Controls.cursorY);
end

local function applyItemOutline(item, isHovered, isDragged)
  local shouldOutline = isHovered or isDragged;
  SetEntityDrawOutline(item.handle, shouldOutline);
  if not shouldOutline then
    return;
  end

  local outlineColor = Config.Outline.defaultColor;
  if isDragged then
    outlineColor = Config.Outline.draggedColor;
  elseif item.locked then
    outlineColor = Config.Outline.lockedColor;
  elseif isHovered then
    outlineColor = Config.Outline.hoveredColor;
  end

  SetEntityDrawOutlineColor(outlineColor.r, outlineColor.g, outlineColor.b, outlineColor.a);
end

local function runPhysicsLoop(items, surfaceTopOffset, surface)
  for itemIndex = 1, #items do
    local item = items[itemIndex];
    if not item.physicsActive or item.isDragging or item.locked then
      goto continue;
    end

    Collision.enforceStackSupport(item.handle, items, surface.entity, surfaceTopOffset, item.handle);

    local velocity = GetEntityVelocity(item.handle);
    local speed = math.sqrt(velocity.x * velocity.x + velocity.y * velocity.y + velocity.z * velocity.z);

    if speed > Config.Physics.settledSpeedThreshold and speed < 1.0 then
      SetEntityVelocity(item.handle, velocity.x * 0.85, velocity.y * 0.85, velocity.z * 0.85);
      SetEntityAngularVelocity(item.handle, 0.0, 0.0, 0.0);
    end

    if Utils.isEntitySettled(item.handle) then
      item.settleFrames = item.settleFrames + 1;

      if item.settleFrames >= Config.Physics.settleFrames then
        Utils.snapItemToSupport(item.handle, items, surface.entity, surfaceTopOffset, item.handle);
        SetEntityVelocity(item.handle, 0.0, 0.0, 0.0);
        SetEntityAngularVelocity(item.handle, 0.0, 0.0, 0.0);
        FreezeEntityPosition(item.handle, true);
        SetEntityHasGravity(item.handle, false);
        item.physicsActive = false;
        item.settleFrames = 0;
      end
    else
      item.settleFrames = 0;
    end

    ::continue::
  end
end

local function applyRotationInput(activeItem, rotateDelta)
  if activeItem.locked then
    return;
  end

  local rotation = activeItem.rotation;

  if isControlHeld(Config.Controls.rotateLeft) then
    rotation = vector3(rotation.x, rotation.y, rotation.z - rotateDelta);
  end

  if isControlHeld(Config.Controls.rotateRight) then
    rotation = vector3(rotation.x, rotation.y, rotation.z + rotateDelta);
  end

  if isControlHeld(Config.Controls.pitchUp) then
    rotation = vector3(rotation.x + rotateDelta, rotation.y, rotation.z);
  end

  if isControlHeld(Config.Controls.pitchDown) then
    rotation = vector3(rotation.x - rotateDelta, rotation.y, rotation.z);
  end

  if rotation ~= activeItem.rotation then
    activeItem.rotation = rotation;
    SetEntityRotation(activeItem.handle, rotation.x, rotation.y, rotation.z, 2, true);
  end
end

function Interaction.start(setup)
  if active then
    return nil;
  end

  if not setup or not setup.surface or not setup.items then
    return nil;
  end

  local playerPed = PlayerPedId();
  local surfaceTopOffset = setup.surface.topOffset or 0.0;

  local surface = {
    coords = setup.surface.coords,
    entity = setup.surface.entity,
    topOffset = surfaceTopOffset,
  };

  if setup.surface.model and not surface.entity then
    local modelHash = Utils.requestModel(setup.surface.model);
    local rotation = setup.surface.rotation or vector3(0.0, 0.0, 0.0);
    surface.entity = CreateObject(modelHash, surface.coords.x, surface.coords.y, surface.coords.z, false, false, false);
    SetEntityRotation(surface.entity, rotation.x, rotation.y, rotation.z, 2, true);
    FreezeEntityPosition(surface.entity, true);
    SetEntityCollision(surface.entity, true, true);
    Utils.waitForEntityCollision(surface.entity, Config.Physics.collisionLoadTimeout);
  elseif surface.entity then
    Utils.waitForEntityCollision(surface.entity, Config.Physics.collisionLoadTimeout);
  end

  local items = {};

  for setupIndex = 1, #setup.items do
    local itemDef = setup.items[setupIndex];
    local modelHash = Utils.requestModel(itemDef.model);
    local rotation = itemDef.rotation or vector3(0.0, 0.0, 0.0);
    local spawnCoords = vector3(itemDef.coords.x, itemDef.coords.y, itemDef.coords.z);
    local itemHandle = CreateObject(modelHash, spawnCoords.x, spawnCoords.y, spawnCoords.z, false, false, false);
    if not itemHandle or not DoesEntityExist(itemHandle) then
      goto nextItem;
    end

    SetEntityLoadCollisionFlag(itemHandle, true, 1);
    SetEntityRecordsCollisions(itemHandle, true);
    SetEntityCollision(itemHandle, true, true);
    Utils.placeItemOnSurface(itemHandle, surface.entity, spawnCoords, rotation, surfaceTopOffset);

    if itemDef.zOffset and itemDef.zOffset ~= 0.0 then
      local placedCoords = GetEntityCoords(itemHandle);
      SetEntityCoords(itemHandle, placedCoords.x, placedCoords.y, placedCoords.z + itemDef.zOffset, false, false, false, false);
    end

    FreezeEntityPosition(itemHandle, true);
    SetEntityHasGravity(itemHandle, false);
    SetEntityDynamic(itemHandle, false);

    items[#items + 1] = {
      id = itemDef.id,
      handle = itemHandle,
      model = itemDef.model,
      locked = itemDef.locked or false,
      rotation = GetEntityRotation(itemHandle, 2),
      physicsActive = false,
      isDragging = false,
      settleFrames = 0,
    };

    ::nextItem::
  end

  if #items == 0 then
    if surface.entity then
      DeleteEntity(surface.entity);
    end

    return nil;
  end

  active = true;
  currentState = { surface = surface, items = items };

  local heading = GetEntityHeading(playerPed);
  local camPos = Utils.offsetFromHeading(setup.surface.coords, heading, 0.3, Config.Camera.distance, Config.Camera.height);
  local lookAt = setup.surface.coords + vector3(0.0, 0.0, 0.75);
  local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true);

  SetCamCoord(cam, camPos.x, camPos.y, camPos.z);
  PointCamAtCoord(cam, lookAt.x, lookAt.y, lookAt.z);
  SetCamFov(cam, Config.Camera.fov);
  SetCamActive(cam, true);
  RenderScriptCams(true, true, Config.Camera.transitionMs, true, false);

  SetEntityDrawOutlineShader(1);
  Collision.setupInteractionCollisions(items, surface.entity);

  for itemIndex = 1, #items do
    SetEntityNoCollisionEntity(items[itemIndex].handle, playerPed, true);
  end

  EnterCursorMode();

  local activeItem;
  local isDragging = false;
  local dragRayDepth = 0.0;
  local dragOffset = vector3(0.0, 0.0, 0.0);
  local confirmed;

  while active and confirmed == nil do
    Wait(0);

    disableInteractionControls();

    if isDragging and activeItem then
      if surface.entity then
        SetEntityNoCollisionEntity(activeItem.handle, surface.entity, true);
      end

      for itemIndex = 1, #items do
        if items[itemIndex].handle ~= activeItem.handle then
          SetEntityNoCollisionEntity(activeItem.handle, items[itemIndex].handle, true);
        end
      end
    end

    runPhysicsLoop(items, surfaceTopOffset, surface);

    local rotateDelta = Config.Rotation.stepDegrees * Config.Rotation.holdSpeed * GetFrameTime();
    if activeItem then
      applyRotationInput(activeItem, rotateDelta);
    end

    local cursorX, cursorY = getCursorPosition();
    local hoveredItem, hitCoords = Utils.pickHoveredItem(cam, items, cursorX, cursorY, playerPed);

    for itemIndex = 1, #items do
      local item = items[itemIndex];
      applyItemOutline(item, item == hoveredItem, isDragging and item == activeItem);
    end

    if not isDragging and hoveredItem and not hoveredItem.locked and isLeftMouseHeld() then
      activeItem = hoveredItem;
      Utils.grabItemForDrag(activeItem);

      local itemPos = GetEntityCoords(activeItem.handle);
      local grabPoint = hitCoords or itemPos;
      dragOffset = itemPos - grabPoint;
      dragRayDepth = Camera.getRayDepthToPoint(cam, cursorX, cursorY, itemPos);
      isDragging = true;
    elseif isDragging and activeItem and isLeftMouseHeld() then
      local clampedX = Utils.clamp(cursorX, 0.0, 1.0);
      local clampedY = Utils.clamp(cursorY, 0.0, 1.0);
      local cursorWorldPos = Camera.cursorToRayDepthPosition(cam, clampedX, clampedY, dragRayDepth);

      if cursorWorldPos then
        local fromPos = GetEntityCoords(activeItem.handle);
        local targetPos = Collision.resolveDragPosition(
          activeItem.handle, fromPos, cursorWorldPos + dragOffset, items, surface.entity, surfaceTopOffset
        );

        SetEntityCoords(activeItem.handle, targetPos.x, targetPos.y, targetPos.z, false, false, false, false);
        SetEntityRotation(activeItem.handle, activeItem.rotation.x, activeItem.rotation.y, activeItem.rotation.z, 2, true);

        if not Camera.isEntityOnScreen(activeItem.handle) then
          SetEntityCoords(activeItem.handle, fromPos.x, fromPos.y, fromPos.z, false, false, false, false);
        end
      end
    elseif isLeftMouseReleased() then
      if activeItem and isDragging then
        activeItem.rotation = GetEntityRotation(activeItem.handle, 2);
        Utils.releaseItemToPhysics(activeItem, surface.entity, surfaceTopOffset, items);
        activeItem.settleFrames = 0;
      end
      isDragging = false;
    end

    if hoveredItem and not isDragging then
      activeItem = hoveredItem;
    end

    if isControlJustPressed(Config.Controls.confirm) then
      confirmed = true;
    end

    if isControlJustPressed(Config.Controls.cancel) then
      confirmed = false;
    end
  end

  RenderScriptCams(false, true, Config.Camera.transitionMs, true, false);
  DestroyCam(cam, false);
  LeaveCursorMode();

  for itemIndex = 1, #items do
    local item = items[itemIndex];
    SetEntityDrawOutline(item.handle, false);

    if not confirmed then
      DeleteEntity(item.handle);
    elseif not item.locked then
      SetEntityVelocity(item.handle, 0.0, 0.0, 0.0);
      SetEntityAngularVelocity(item.handle, 0.0, 0.0, 0.0);
      FreezeEntityPosition(item.handle, false);
      SetEntityHasGravity(item.handle, true);
      SetEntityDynamic(item.handle, true);
    end
  end

  if surface.entity and not confirmed then
    DeleteEntity(surface.entity);
  end

  active = false;
  currentState = nil;

  return {
    confirmed = confirmed == true,
    items = items,
    surface = surface.entity,
  };
end
