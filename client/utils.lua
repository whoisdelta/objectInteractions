Camera = {};

function Camera.getScreenRay(cam, screenX, screenY)
  local camPos = GetCamCoord(cam);
  local camRot = GetCamRot(cam, 2);
  local fov = GetCamFov(cam);
  local aspect = GetScreenAspectRatio(false);
  local pitch = math.rad(camRot.x);
  local yaw = math.rad(camRot.z);
  local tFov = math.tan(math.rad(fov * 0.5));
  local ndcX = (screenX - 0.5) * 2.0 * aspect;
  local ndcY = -(screenY - 0.5) * 2.0;
  local fwdX = -math.sin(yaw) * math.abs(math.cos(pitch));
  local fwdY = math.cos(yaw) * math.abs(math.cos(pitch));
  local fwdZ = math.sin(pitch);
  local rtX = math.cos(yaw);
  local rtY = math.sin(yaw);
  local upX = rtY * fwdZ;
  local upY = -rtX * fwdZ;
  local upZ = rtX * fwdY - rtY * fwdX;
  local rdx = fwdX + rtX * ndcX * tFov + upX * ndcY * tFov;
  local rdy = fwdY + rtY * ndcX * tFov + upY * ndcY * tFov;
  local rdz = fwdZ + upZ * ndcY * tFov;
  local rayLength = math.sqrt(rdx * rdx + rdy * rdy + rdz * rdz);

  if rayLength > 0.0 then
    rdx, rdy, rdz = rdx / rayLength, rdy / rayLength, rdz / rayLength;
  end

  return camPos, vector3(rdx, rdy, rdz);
end

function Camera.cursorToRayDepthPosition(cam, screenX, screenY, rayDepth)
  local origin, direction = Camera.getScreenRay(cam, screenX, screenY);
  return origin + (direction * rayDepth);
end

function Camera.getRayDepthToPoint(cam, screenX, screenY, worldPoint)
  local origin, direction = Camera.getScreenRay(cam, screenX, screenY);
  return (worldPoint.x - origin.x) * direction.x
    + (worldPoint.y - origin.y) * direction.y
    + (worldPoint.z - origin.z) * direction.z;
end

function Camera.isEntityOnScreen(entity)
  local position = GetEntityCoords(entity);
  local onScreen, screenX, screenY = GetScreenCoordFromWorldCoord(position.x, position.y, position.z);
  if not onScreen then
    return false;
  end

  local margin = Config.Camera.screenMargin;
  return screenX >= margin and screenX <= 1.0 - margin
    and screenY >= margin and screenY <= 1.0 - margin;
end

Utils = {};

function Utils.requestModel(modelHash)
  if type(modelHash) == 'string' then
    modelHash = GetHashKey(modelHash);
  end

  if not HasModelLoaded(modelHash) then
    RequestModel(modelHash);
    while not HasModelLoaded(modelHash) do
      Wait(0);
    end
  end

  return modelHash;
end

function Utils.offsetFromHeading(baseCoords, heading, right, forward, up)
  local rad = math.rad(heading);
  local cosH = math.cos(rad);
  local sinH = math.sin(rad);

  return vector3(
    baseCoords.x + right * cosH - forward * sinH,
    baseCoords.y + right * sinH + forward * cosH,
    baseCoords.z + up
  );
end

function Utils.isEntitySettled(entity)
  if not DoesEntityExist(entity) then
    return false;
  end

  if IsEntityPositionFrozen(entity) then
    return true;
  end

  local velocity = GetEntityVelocity(entity);
  local speed = math.sqrt(velocity.x * velocity.x + velocity.y * velocity.y + velocity.z * velocity.z);

  return speed < Config.Physics.settledSpeedThreshold;
end

function Utils.ensureControl(entity)
  if not NetworkHasControlOfEntity(entity) then
    NetworkRequestControlOfEntity(entity);
  end
end

function Utils.waitForEntityCollision(entity, timeoutMs)
  if not entity or not DoesEntityExist(entity) then
    return;
  end

  local deadline = GetGameTimer() + (timeoutMs or 3000);
  while not HasCollisionLoadedAroundEntity(entity) and GetGameTimer() < deadline do
    Wait(0);
  end
end

function Utils.getSurfaceTopZ(surfaceEntity, topOffset)
  local entityPos = GetEntityCoords(surfaceEntity);
  local _, maxDim = GetModelDimensions(GetEntityModel(surfaceEntity));
  return entityPos.z + maxDim.z + (topOffset or 0.0);
end

function Utils.findSurfaceZAt(surfaceEntity, worldX, worldY, topOffset)
  if not surfaceEntity or not DoesEntityExist(surfaceEntity) then
    return 0.0;
  end

  local entityPos = GetEntityCoords(surfaceEntity);
  local minDim, maxDim = GetModelDimensions(GetEntityModel(surfaceEntity));
  local probeTopZ = entityPos.z + maxDim.z + 1.5;
  local probeBottomZ = entityPos.z + minDim.z - 0.5;
  local shapeTest = StartExpensiveSynchronousShapeTestLosProbe(
    worldX, worldY, probeTopZ,
    worldX, worldY, probeBottomZ,
    511, PlayerPedId(), 4
  );
  local _, hit, hitCoords, _, hitEntity = GetShapeTestResult(shapeTest);

  if hit == 1 and hitEntity == surfaceEntity then
    return hitCoords.z + (topOffset or 0.0);
  end

  return Utils.getSurfaceTopZ(surfaceEntity, topOffset);
end

function Utils.placeItemOnSurface(itemHandle, surfaceEntity, position, rotation, topOffset)
  if not itemHandle or not DoesEntityExist(itemHandle) then
    return;
  end

  local minDim = GetModelDimensions(GetEntityModel(itemHandle));
  local surfaceZ = surfaceEntity and DoesEntityExist(surfaceEntity)
    and Utils.findSurfaceZAt(surfaceEntity, position.x, position.y, topOffset)
    or position.z + (topOffset or 0.0);
  local pivotZ = surfaceZ - minDim.z + Config.Physics.surfaceOffset;

  SetEntityCoords(itemHandle, position.x, position.y, pivotZ, false, false, false, false);

  if rotation then
    SetEntityRotation(itemHandle, rotation.x, rotation.y, rotation.z, 2, true);
  end
end

function Utils.getMinPivotZOnSurface(itemHandle, surfaceEntity, worldX, worldY, topOffset)
  local minDim = GetModelDimensions(GetEntityModel(itemHandle));
  local surfaceZ = Utils.findSurfaceZAt(surfaceEntity, worldX, worldY, topOffset);
  return surfaceZ - minDim.z + Config.Physics.surfaceOffset;
end

function Utils.clamp(value, minVal, maxVal)
  return math.max(minVal, math.min(maxVal, value));
end

function Utils.getItemPickRadius(itemHandle)
  local minDim, maxDim = GetModelDimensions(GetEntityModel(itemHandle));
  return math.max(maxDim.x - minDim.x, maxDim.y - minDim.y, maxDim.z - minDim.z) * 0.55;
end

function Utils.pickHoveredItem(cam, itemList, cursorX, cursorY, playerPed)
  local origin, direction = Camera.getScreenRay(cam, cursorX, cursorY);
  local rayEnd = origin + (direction * 100.0);
  local shapeTest = StartExpensiveSynchronousShapeTestLosProbe(
    origin.x, origin.y, origin.z,
    rayEnd.x, rayEnd.y, rayEnd.z,
    511, playerPed, 4
  );
  local _, hit, hitCoords, _, hitEntity = GetShapeTestResult(shapeTest);

  if hit == 1 then
    for itemIndex = 1, #itemList do
      if itemList[itemIndex].handle == hitEntity then
        return itemList[itemIndex], hitCoords;
      end
    end
  end

  local bestItem, bestHit, bestScore = nil, nil, math.huge;

  for itemIndex = 1, #itemList do
    local item = itemList[itemIndex];
    local itemPos = GetEntityCoords(item.handle);
    local onScreen, sx, sy = GetScreenCoordFromWorldCoord(itemPos.x, itemPos.y, itemPos.z);
    if not onScreen then
      goto continue;
    end

    local screenDist = math.sqrt((sx - cursorX) * (sx - cursorX) + (sy - cursorY) * (sy - cursorY));
    local pickRadius = Utils.getItemPickRadius(item.handle);
    local toItem = itemPos - origin;
    local projection = toItem.x * direction.x + toItem.y * direction.y + toItem.z * direction.z;

    if projection > 0.0 and screenDist < 0.12 then
      local closestOnRay = origin + (direction * projection);
      local distToRay = #(itemPos - closestOnRay);

      if distToRay <= pickRadius then
        local score = screenDist + (distToRay / pickRadius) * 0.05;
        if score < bestScore then
          bestScore = score;
          bestItem = item;
          bestHit = closestOnRay;
        end
      end
    end

    ::continue::
  end

  return bestItem, bestHit;
end

function Utils.grabItemForDrag(item)
  local itemHandle = item.handle;
  Utils.ensureControl(itemHandle);
  SetEntityVelocity(itemHandle, 0.0, 0.0, 0.0);
  SetEntityAngularVelocity(itemHandle, 0.0, 0.0, 0.0);
  SetEntityHasGravity(itemHandle, false);
  SetEntityDynamic(itemHandle, false);
  FreezeEntityPosition(itemHandle, true);
  item.physicsActive = false;
  item.isDragging = true;
end

function Utils.snapItemToSupport(itemHandle, itemList, surfaceEntity, topOffset, skipHandle)
  if not itemHandle or not DoesEntityExist(itemHandle) then
    return;
  end

  local itemCoords = GetEntityCoords(itemHandle);
  local supportZ = Collision.getMinPivotZOnSupport(
    itemHandle, itemCoords, itemList, surfaceEntity, topOffset, skipHandle
  );
  SetEntityCoords(itemHandle, itemCoords.x, itemCoords.y, supportZ, false, false, false, false);
end

function Utils.releaseItemToPhysics(item, surfaceEntity, topOffset, itemList)
  if item.locked then
    return;
  end

  local itemHandle = item.handle;
  Utils.ensureControl(itemHandle);
  SetEntityVelocity(itemHandle, 0.0, 0.0, 0.0);
  SetEntityAngularVelocity(itemHandle, 0.0, 0.0, 0.0);

  if surfaceEntity and DoesEntityExist(surfaceEntity) then
    SetEntityNoCollisionEntity(itemHandle, surfaceEntity, false);
  end

  if itemList then
    for itemIndex = 1, #itemList do
      if itemList[itemIndex].handle ~= itemHandle then
        SetEntityNoCollisionEntity(itemHandle, itemList[itemIndex].handle, false);
      end
    end
  end

  local itemCoords = GetEntityCoords(itemHandle);
  local minSupportZ = Collision.getMinPivotZOnSupport(
    itemHandle, itemCoords, itemList, surfaceEntity, topOffset, itemHandle
  );
  local heightAboveSupport = itemCoords.z - minSupportZ;

  if heightAboveSupport < 0.15 then
    Utils.snapItemToSupport(itemHandle, itemList, surfaceEntity, topOffset, itemHandle);
    FreezeEntityPosition(itemHandle, true);
    SetEntityHasGravity(itemHandle, false);
    SetEntityDynamic(itemHandle, false);
    item.physicsActive = false;
    item.isDragging = false;
    return;
  end

  if itemCoords.z < minSupportZ - 0.05 then
    SetEntityCoords(itemHandle, itemCoords.x, itemCoords.y, minSupportZ, false, false, false, false);
  end

  FreezeEntityPosition(itemHandle, false);
  SetEntityHasGravity(itemHandle, true);
  SetEntityDynamic(itemHandle, true);
  SetEntityCollision(itemHandle, true, true);
  ActivatePhysics(itemHandle);
  item.physicsActive = true;
  item.isDragging = false;
end

Collision = {};

function Collision.setupInteractionCollisions(itemList, surfaceEntity)
  for itemIndex = 1, #itemList do
    local itemHandle = itemList[itemIndex].handle;
    SetEntityLoadCollisionFlag(itemHandle, true, 1);
    SetEntityRecordsCollisions(itemHandle, true);
    SetEntityCollision(itemHandle, true, true);
  end

  if surfaceEntity and DoesEntityExist(surfaceEntity) then
    SetEntityLoadCollisionFlag(surfaceEntity, true, 1);
    SetEntityCollision(surfaceEntity, true, true);
  end
end

function Collision.overlapsItemHorizontally(itemHandle, targetPos, otherHandle, otherPos)
  local otherMin, otherMax = GetModelDimensions(GetEntityModel(otherHandle));
  local itemMin, itemMax = GetModelDimensions(GetEntityModel(itemHandle));
  local tolerance = Config.Collision.horizontalTolerance;
  local otherHalfX = (otherMax.x - otherMin.x) * 0.5 * tolerance;
  local otherHalfY = (otherMax.y - otherMin.y) * 0.5 * tolerance;
  local itemHalfX = (itemMax.x - itemMin.x) * 0.45;
  local itemHalfY = (itemMax.y - itemMin.y) * 0.45;
  local deltaX = math.abs(targetPos.x - otherPos.x);
  local deltaY = math.abs(targetPos.y - otherPos.y);

  return deltaX < (otherHalfX + itemHalfX) and deltaY < (otherHalfY + itemHalfY);
end

function Collision.getItemTopZ(otherHandle, otherPos)
  local _, maxDim = GetModelDimensions(GetEntityModel(otherHandle));
  return otherPos.z + maxDim.z;
end

function Collision.getPositionAboveItem(itemHandle, targetPos, otherHandle, otherPos)
  local itemMin = GetModelDimensions(GetEntityModel(itemHandle));
  local topZ = Collision.getItemTopZ(otherHandle, otherPos) + Config.Physics.surfaceOffset;
  local pivotZ = topZ - itemMin.z;

  return vector3(targetPos.x, targetPos.y, pivotZ);
end

function Collision.getMinPivotZOnSupport(itemHandle, position, itemList, surfaceEntity, topOffset, skipHandle)
  local minZ = position.z;

  if surfaceEntity and DoesEntityExist(surfaceEntity) then
    minZ = Utils.getMinPivotZOnSurface(itemHandle, surfaceEntity, position.x, position.y, topOffset);
  end

  if not itemList then
    return minZ;
  end

  for itemIndex = 1, #itemList do
    local otherHandle = itemList[itemIndex].handle;
    if otherHandle == itemHandle or otherHandle == skipHandle then
      goto continue;
    end

    if not DoesEntityExist(otherHandle) then
      goto continue;
    end

    local otherPos = GetEntityCoords(otherHandle);

    if Collision.overlapsItemHorizontally(itemHandle, position, otherHandle, otherPos) then
      local abovePos = Collision.getPositionAboveItem(itemHandle, position, otherHandle, otherPos);
      minZ = math.max(minZ, abovePos.z);
    end

    ::continue::
  end

  return minZ;
end

function Collision.enforceStackSupport(itemHandle, itemList, surfaceEntity, topOffset, skipHandle)
  if not itemHandle or not DoesEntityExist(itemHandle) then
    return false;
  end

  local itemCoords = GetEntityCoords(itemHandle);
  local minSupportZ = Collision.getMinPivotZOnSupport(
    itemHandle, itemCoords, itemList, surfaceEntity, topOffset, skipHandle
  );
  if itemCoords.z >= minSupportZ - 0.1 then
    return false;
  end

  SetEntityCoords(itemHandle, itemCoords.x, itemCoords.y, minSupportZ, false, false, false, false);
  local velocity = GetEntityVelocity(itemHandle);
  SetEntityVelocity(itemHandle, velocity.x * 0.5, velocity.y * 0.5, math.max(velocity.z, 0.0));

  return true;
end

function Collision.resolveDragPosition(itemHandle, fromPos, targetPos, itemList, surfaceEntity, topOffset)
  local minSupportZ = Collision.getMinPivotZOnSupport(
    itemHandle, targetPos, itemList, surfaceEntity, topOffset, itemHandle
  );

  if targetPos.z < minSupportZ then
    return vector3(targetPos.x, targetPos.y, minSupportZ);
  end

  return targetPos;
end
