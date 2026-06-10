Placement = {};

local active = false;
local currentEntity;

function Placement.start(spawnCoords, model)
  if active then
    return nil;
  end

  local playerPed = PlayerPedId();
  local modelHash = Utils.requestModel(model);

  currentEntity = CreateObject(modelHash, spawnCoords.x, spawnCoords.y, spawnCoords.z, false, false, false);
  if not DoesEntityExist(currentEntity) then
    SetModelAsNoLongerNeeded(modelHash);
    return nil;
  end

  active = true;
  FreezeEntityPosition(currentEntity, true);
  SetEntityHasGravity(currentEntity, false);
  NetworkRequestControlOfEntity(currentEntity);

  local camAngle = GetEntityHeading(playerPed) + 180.0;
  local rad = math.rad(camAngle);
  local entityPos = GetEntityCoords(currentEntity);
  local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true);

  SetCamCoord(
    cam,
    entityPos.x - math.sin(rad) * Config.Camera.distance,
    entityPos.y + math.cos(rad) * Config.Camera.distance,
    entityPos.z
  );
  PointCamAtCoord(cam, entityPos.x, entityPos.y, entityPos.z);
  SetCamFov(cam, Config.Camera.fov);
  SetCamActive(cam, true);
  RenderScriptCams(true, true, Config.Camera.transitionMs, true, false);
  EnterCursorMode();

  local rotation = GetEntityRotation(currentEntity, 2);
  local isDragging = false;
  local dragDepth = 0.0;
  local confirmed;

  while active and not confirmed do
    Wait(0);

    DisableAllControlActions(0);
    EnableControlAction(0, 1, true);
    EnableControlAction(0, 2, true);

    local cursorX = GetDisabledControlNormal(0, Config.Controls.cursorX);
    local cursorY = GetDisabledControlNormal(0, Config.Controls.cursorY);
    local rotateDelta = Config.Rotation.stepDegrees * Config.Rotation.holdSpeed * GetFrameTime();

    if IsDisabledControlPressed(0, Config.Controls.rotateLeft) then
      rotation = vector3(rotation.x, rotation.y, rotation.z - rotateDelta);
      SetEntityRotation(currentEntity, rotation.x, rotation.y, rotation.z, 2, true);
    end

    if IsDisabledControlPressed(0, Config.Controls.rotateRight) then
      rotation = vector3(rotation.x, rotation.y, rotation.z + rotateDelta);
      SetEntityRotation(currentEntity, rotation.x, rotation.y, rotation.z, 2, true);
    end

    if IsDisabledControlPressed(0, Config.Controls.pitchUp) then
      rotation = vector3(rotation.x + rotateDelta, rotation.y, rotation.z);
      SetEntityRotation(currentEntity, rotation.x, rotation.y, rotation.z, 2, true);
    end

    if IsDisabledControlPressed(0, Config.Controls.pitchDown) then
      rotation = vector3(rotation.x - rotateDelta, rotation.y, rotation.z);
      SetEntityRotation(currentEntity, rotation.x, rotation.y, rotation.z, 2, true);
    end

    if not isDragging and IsDisabledControlPressed(0, Config.Controls.leftClick) then
      local objectPos = GetEntityCoords(currentEntity);
      dragDepth = Camera.getRayDepthToPoint(cam, cursorX, cursorY, objectPos);
      isDragging = true;
    elseif isDragging and IsDisabledControlPressed(0, Config.Controls.leftClick) then
      local newPos = Camera.cursorToRayDepthPosition(cam, cursorX, cursorY, dragDepth);
      if newPos then
        SetEntityCoords(currentEntity, newPos.x, newPos.y, newPos.z, false, false, false, false);
        SetEntityRotation(currentEntity, rotation.x, rotation.y, rotation.z, 2, true);
      end
    elseif IsDisabledControlJustReleased(0, Config.Controls.leftClick) then
      isDragging = false;
    end

    if IsDisabledControlJustPressed(0, Config.Controls.confirm) then
      confirmed = true;
    end

    if IsDisabledControlJustPressed(0, Config.Controls.cancel) then
      confirmed = false;
    end
  end

  RenderScriptCams(false, true, Config.Camera.transitionMs, true, false);
  DestroyCam(cam, false);
  LeaveCursorMode();

  SetEntityHasGravity(currentEntity, true);
  FreezeEntityPosition(currentEntity, false);

  local finalPos = GetEntityCoords(currentEntity);
  local finalRot = GetEntityRotation(currentEntity, 2);

  SetModelAsNoLongerNeeded(modelHash);
  active = false;

  if not confirmed then
    DeleteEntity(currentEntity);
    currentEntity = nil;
  end

  return {
    handle = currentEntity,
    position = finalPos,
    rotation = finalRot,
    confirmed = confirmed or false,
  };
end
