// ============================================================
// fn_vehicleInit.sqf – Engine lock, vehicle respawn, map markers
// ============================================================
if (!hasInterface) exitWith {};

// Lock engine until race start (aircraft keep their fuel to avoid crashing)
if (BR_LockVehiclesBeforeStart) then {
    [] spawn {
        waitUntil { !isNull objectParent player };
        private _isAir = (vehicle player) isKindOf "Air";
        while { isNil "BR_Started" || !BR_Started } do {
            if (!_isAir) then {
                (vehicle player) setFuel 0;
                (vehicle player) engineOn false;
            };
            sleep 0.5;
        };
        if (!_isAir) then { (vehicle player) setFuel 1; };
        (vehicle player) engineOn true;
    };
};

// Wait for race start
waitUntil { !isNil "BR_Started" && BR_Started };

player setVariable ["br_lapStartTime", serverTime, false];

// Refill magazines to race-start stock (option in BattleRacer Config)
if (BR_AmmoRefill) then { [] call BattleRacer_fnc_ammoRefill; };

private _raceVeh = vehicle player;
if (_raceVeh != player) then {
    // Save starting inventory for respawn
    player setVariable ["br_startItemCargo",     getItemCargo _raceVeh];
    player setVariable ["br_startWeaponCargo",   getWeaponCargo _raceVeh];
    player setVariable ["br_startMagazineCargo", getMagazineCargo _raceVeh];
    player setVariable ["br_startBackpackCargo", getBackpackCargo _raceVeh];

    [_raceVeh] call BattleRacer_fnc_attachVehEH;
};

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
