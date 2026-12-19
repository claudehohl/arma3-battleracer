// ============================================================
// fn_vehicleInit.sqf – Engine lock, vehicle respawn, map markers
// ============================================================
if (!hasInterface) exitWith {};

// Lock engine until race start (aircraft keep their fuel to avoid crashing)
if (BR_LockVehiclesBeforeStart) then {
    [] spawn {
        // Ski carriers count as on foot: never lock them
        waitUntil { sleep 0.5; ([player] call BattleRacer_fnc_raceVehicle) != player || { !isNil "BR_Started" && {BR_Started} } };
        private _veh = [player] call BattleRacer_fnc_raceVehicle;
        if (_veh == player) exitWith {};
        private _isAir = _veh isKindOf "Air";
        while { isNil "BR_Started" || !BR_Started } do {
            if (!_isAir) then {
                _veh setFuel 0;
                _veh engineOn false;
            };
            sleep 0.5;
        };
        if (!_isAir) then { _veh setFuel 1; };
        _veh engineOn true;
    };
};

// Wait for race start
waitUntil { !isNil "BR_Started" && BR_Started };

player setVariable ["br_lapStartTime", serverTime, false];

// Refill magazines to race-start stock (option in BattleRacer Config)
if (BR_AmmoRefill) then { [] call BattleRacer_fnc_ammoRefill; };

// Red smoke behind the hunted racer, powder-snow dust behind the others (options in BattleRacer Config)
if (BR_SmokeHunted || BR_SmokeDust) then { [] spawn BattleRacer_fnc_racerSmoke; };

private _raceVeh = [player] call BattleRacer_fnc_raceVehicle;
if (_raceVeh != player) then {
    // Save starting inventory for respawn
    player setVariable ["br_startItemCargo",     getItemCargo _raceVeh];
    player setVariable ["br_startWeaponCargo",   getWeaponCargo _raceVeh];
    player setVariable ["br_startMagazineCargo", getMagazineCargo _raceVeh];
    player setVariable ["br_startBackpackCargo", getBackpackCargo _raceVeh];

    [_raceVeh] call BattleRacer_fnc_attachVehEH;
};

// Vehicles taken during the race (e.g. skis first, snowmobiles from the middle
// station on) get the same explode/respawn logic as the start vehicle.
player addEventHandler ["GetInMan", {
    params ["_unit", "_role", "_veh"];
    if (!BR_Started || _role != "driver") exitWith {};
    if (BR_OnFootCarrierTypes findIf { _veh isKindOf _x } >= 0) exitWith {};
    if (_veh getVariable ["br_ehAttached", false]) exitWith {};

    // A respawn restores this vehicle's cargo, not the start vehicle's
    player setVariable ["br_startItemCargo",     getItemCargo _veh];
    player setVariable ["br_startWeaponCargo",   getWeaponCargo _veh];
    player setVariable ["br_startMagazineCargo", getMagazineCargo _veh];
    player setVariable ["br_startBackpackCargo", getBackpackCargo _veh];

    [_veh] call BattleRacer_fnc_attachVehEH;
}];

// Player markers on the map
[] spawn {
    private _markers = [];
    {
        private _p     = _x;
        private _mName = format ["br_player_map_%1", _forEachIndex];
        createMarkerLocal [_mName, getPos (vehicle _p)];
        _mName setMarkerTypeLocal  "mil_dot";
        _mName setMarkerColorLocal (["ColorBlue", "ColorGreen"] select (_p == player));
        _mName setMarkerTextLocal  (name _p);
        _mName setMarkerSizeLocal  [0.6, 0.6];
        _markers pushBack [_p, _mName];
    } forEach allPlayers;

    while { BR_Started } do {
        { (_x select 1) setMarkerPosLocal (getPos (vehicle (_x select 0))); } forEach _markers;
        sleep 1;
    };

    { (_x select 1) setMarkerAlpha 0; } forEach _markers;
};
