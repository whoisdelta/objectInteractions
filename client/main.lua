local ObjectInteractions = {};

function ObjectInteractions.place(coords, model)
  return Placement.start(coords, model);
end

function ObjectInteractions.multiObject(setup)
  return Interaction.start(setup);
end

function ObjectInteractions.offsetFromHeading(baseCoords, heading, right, forward, up)
  return Utils.offsetFromHeading(baseCoords, heading, right, forward, up);
end

exports('place', ObjectInteractions.place);
exports('multiObject', ObjectInteractions.multiObject);
exports('offsetFromHeading', ObjectInteractions.offsetFromHeading); 

-- 

RegisterCommand('placeObject', function()
  local playerPed = PlayerPedId();
  local playerCoords = GetEntityCoords(playerPed);
  local forwardVector = GetEntityForwardVector(playerPed);
  local spawnPos = playerCoords + forwardVector * 3.0;

  local result = ObjectInteractions.place(spawnPos, `prop_beer_bottle`);

  if result and result.confirmed then
    print('ok')
  end
end);

RegisterCommand('placeScene', function()
  local playerPed = PlayerPedId();
  local playerCoords = GetEntityCoords(playerPed);
  local forwardVector = GetEntityForwardVector(playerPed);
  local tablePos = playerCoords + forwardVector * 2.0;
  local heading = GetEntityHeading(playerPed);

  local foundGround, groundZ = GetGroundZFor_3dCoord(tablePos.x, tablePos.y, playerCoords.z + 100.0, false);
  local tableCoords = vector3(tablePos.x, tablePos.y, foundGround and groundZ or playerCoords.z);

  local result = ObjectInteractions.multiObject({
    surface = {
      model = `prop_table_03b`,
      coords = tableCoords,
      rotation = vector3(0.0, 0.0, heading),
    },
    items = {
      {
        id = 'bucket',
        model = `prop_bucket_01a`,
        coords = tableCoords,
        rotation = vector3(0.0, 0.0, heading),
        locked = true,
      },
      {
        id = 'bottle',
        model = `prop_ld_flow_bottle`,
        coords = ObjectInteractions.offsetFromHeading(tableCoords, heading, 0.3, 0.2, 0.0),
        rotation = vector3(0.0, 0.0, heading),
      },
    },
  });

  if result and result.confirmed then
    print('ok')
  end
end);
