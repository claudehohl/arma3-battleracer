// ============================================================
// fn_attachVehEH.sqf – Attach Killed EH + empty-vehicle monitor
// Called again after each respawn.
// ============================================================
params ["_veh"];

// Marks the vehicle as handled, so GetInMan (fn_vehicleInit) does not attach twice
_veh setVariable ["br_ehAttached", true, true];

// ── Helper: spawn replacement vehicle, restore inventory, blink, protect ──
// Runs in its own thread (spawned). Boats spawn in place; land vehicles
// wait until the player is on the ground, then spawn on the road nearest to
// the spot 3m in front (or 3m in front when no road is within 30m).
private _fnc_respawnVehicle = {
    params ["_type", "_isBoat"];

    // Finds a spawn spot on a road near the player, as close as possible to
    // the spot 3m in view direction. Looking over a guard rail or out of a
    // gallery thus gives the road beside or behind the player.
    // Returns [posASL, dir] or [] when no road lies within 30m.
    private _fnc_roadSpawnPos = {
        private _pPos = getPosASL player;
        private _eye  = eyeDirection player;
        private _mag  = vectorMagnitude [_eye select 0, _eye select 1, 0];
        private _view = if (_mag > 0.01) then {
            [(_eye select 0) / _mag, (_eye select 1) / _mag, 0]
        } else {
            [sin (getDir player), cos (getDir player), 0]
        };
        private _want = _pPos vectorAdd (_view vectorMultiply 3);

        // Sample each road centre line every metre. Shift sideways towards the
        // wanted spot, but keep the car body on the road. Keep 5m from the
        // player, so the car does not land on them.
        private _cands = [];   // [dist to wanted spot, posASL, road dir, isBridge]
        {
            (getRoadInfo _x) params ["", "_width", "_isPed", "", "", "", "_beg", "_end", "_isBridge"];
            if (_isPed || isNil "_beg" || isNil "_end") then { continue };
            private _seg = _end vectorDiff _beg;
            private _len = vectorMagnitude [_seg select 0, _seg select 1, 0];
            if (_len < 0.5) then { continue };
            private _u    = [(_seg select 0) / _len, (_seg select 1) / _len, 0];
            private _n    = [-(_u select 1), _u select 0, 0];
            private _half = 0 max (_width / 2 - 1.5);
            for "_k" from 0 to (floor _len) do {
                private _s   = _beg vectorAdd (_seg vectorMultiply (_k / _len));
                private _lat = (((_want vectorDiff _s) vectorDotProduct _n) min _half) max (-_half);
                private _q   = _s vectorAdd (_n vectorMultiply _lat);
                if ((_q distance2D _pPos) >= 5) then {
                    _cands pushBack [_q distance2D _want, _q, _u, _isBridge isEqualTo true];
                };
            };
        } forEach (player nearRoads 30);

        if (_cands isEqualTo []) exitWith { [] };
        _cands sort true;

        // Take the best spot with no other vehicle or person within 4m
        private _pick = _cands select 0;
        {
            private _near = (ASLToAGL (_x select 1)) nearEntities [["LandVehicle", "Man"], 4];
            if ((_near - [player]) isEqualTo []) exitWith { _pick = _x };
        } forEach (_cands select [0, 40]);
        _pick params ["", "_q", "_u", "_isBridge"];

        // Height: terrain, or the bridge deck. The downward ray starts 3m
        // above the road, so a gallery roof does not catch it.
        private _z = getTerrainHeightASL _q;
        if (_isBridge) then {
            private _hits = lineIntersectsSurfaces [
                _q vectorAdd [0, 0, 3], _q vectorAdd [0, 0, -5],
                player, objNull, true, 1, "GEOM", "FIRE"
            ];
            if (_hits isNotEqualTo []) then { _z = ((_hits select 0) select 0) select 2 };
        };

        // Heading: the road direction closer to the view direction. Looking
        // across the road (guard rail case): towards the next gate.
        private _ref = _view;
        if (abs (_u vectorDotProduct _view) < 0.3) then {
            private _idx = player getVariable ["br_currentGate", 0];
            if (!isNil "BR_Gates" && { _idx < count BR_Gates }) then {
                _ref = (getPosASL (BR_Gates select _idx)) vectorDiff _q;
            };
        };
        if ((_u vectorDotProduct _ref) < 0) then { _u = _u vectorMultiply -1 };

        [[_q select 0, _q select 1, _z], (_u select 0) atan2 (_u select 1)]
    };

    private _newVeh = objNull;

    if (_isBoat) then {
        player allowDamage false;
        private _pos = getPos player;
        _newVeh = createVehicle [_type, _pos, [], 0, "NONE"];
        _newVeh setVariable ["br_ehAttached", true, true];
        _newVeh setDir (getDir player);
        _newVeh allowDamage false;
        player moveInDriver _newVeh;
    } else {
        private _tOut = time + 60;
        waitUntil { sleep 2; (getPosATL player select 2) < 2 || time > _tOut };

        private _spot = call _fnc_roadSpawnPos;
        if (_spot isNotEqualTo []) then {
            // CAN_COLLIDE: "NONE" searches a free spot and may push the car
            // out of a gallery or off a bridge
            _spot params ["_posASL", "_dir"];
            _newVeh = createVehicle [_type, ASLToATL _posASL, [], 0, "CAN_COLLIDE"];
            _newVeh setDir _dir;
            _newVeh setPosASL (_posASL vectorAdd [0, 0, 0.3]);
        } else {
            // No road nearby: 3m in view direction
            private _eyeDir = eyeDirection player;
            private _dx = _eyeDir select 0;
            private _dy = _eyeDir select 1;
            private _mag = sqrt(_dx*_dx + _dy*_dy);
            private _pos = if (_mag > 0.01) then {
                [(getPos player select 0) + (_dx/_mag) * 3,
                 (getPos player select 1) + (_dy/_mag) * 3,
                 getPos player select 2]
            } else {
                player modelToWorld [0, 3, 0]
            };
            _newVeh = createVehicle [_type, _pos, [], 0, "NONE"];
            _newVeh setDir (getDir player);
        };
        _newVeh setVariable ["br_ehAttached", true, true];
        _newVeh allowDamage false;
    };

    if (!BR_Started) exitWith {};

    // Gate arrow and distance point to the new car until the player gets in
    // (fn_drawGateArrow), at most 60s
    if (!_isBoat) then {
        player setVariable ["br_respawnTarget", [_newVeh, time + 60]];
    };

    // Signal airlift system about the new vehicle
    player setVariable ["br_airlift_newVeh", _newVeh, true];

    // Restore starting inventory
    private _ic = player getVariable ["br_startItemCargo",     [[],[]]];
    private _wc = player getVariable ["br_startWeaponCargo",   [[],[]]];
    private _mc = player getVariable ["br_startMagazineCargo", [[],[]]];
    private _bc = player getVariable ["br_startBackpackCargo", [[],[]]];

    clearItemCargoGlobal     _newVeh;
    clearWeaponCargoGlobal   _newVeh;
    clearMagazineCargoGlobal _newVeh;
    clearBackpackCargoGlobal _newVeh;

    { _newVeh addItemCargoGlobal     [(_ic select 0) select _forEachIndex, _x]; } forEach (_ic select 1);
    { _newVeh addWeaponCargoGlobal   [(_wc select 0) select _forEachIndex, _x]; } forEach (_wc select 1);
    { _newVeh addMagazineCargoGlobal [(_mc select 0) select _forEachIndex, _x]; } forEach (_mc select 1);
    { _newVeh addBackpackCargoGlobal [(_bc select 0) select _forEachIndex, _x]; } forEach (_bc select 1);

    // Blink like in Super Mario (visual feedback for the protection window).
    // One message to all machines; each one blinks the vehicle locally.
    [_newVeh] remoteExec ["BattleRacer_fnc_blinkUnit", 0];

    _newVeh allowDamage false;
    _newVeh setVariable ["br_protected", true, true];
    [_newVeh] spawn {
        sleep BR_GraceTime;
        (_this select 0) allowDamage true;
        (_this select 0) setVariable ["br_protected", false, true];
    };

    // Attach EHs + new monitor to the new vehicle
    [_newVeh] call BattleRacer_fnc_attachVehEH;
};

_veh setVariable ["br_respawnFnc", _fnc_respawnVehicle];

_veh addEventHandler ["Killed", {
    params ["_veh"];
    if (!BR_Started) exitWith {};
    // Mark so the monitor thread knows not to also respawn
    _veh setVariable ["br_killed", true];
    playSound "BR_respawn";
    private _type   = typeOf _veh;
    private _isBoat = _veh isKindOf "Ship";
    private _fnc    = _veh getVariable ["br_respawnFnc", {}];
    [_veh, _type, _isBoat, _fnc] spawn {
        params ["_veh", "_type", "_isBoat", "_fnc"];
        sleep 1;
        deleteVehicle _veh;
        [_type, _isBoat] call _fnc;
    };
}];

// Single monitor thread per vehicle:
// Wait for someone to get in, then wait until everyone is out or the vehicle
// can no longer move (e.g. engine shot) → explode + respawn.
[_veh, typeOf _veh, _veh isKindOf "Ship", _fnc_respawnVehicle] spawn {
    params ["_v", "_type", "_isBoat", "_fnc"];

    // Phase 1: wait until at least one player is inside
    waitUntil { sleep 0.5; crew _v isNotEqualTo [] || !alive _v || !BR_Started };
    if (!alive _v || !BR_Started) exitWith {};

    // Phase 2: wait until vehicle is empty again or disabled
    // (3 s grace, so a short glitch does not blow it up)
    waitUntil {
        sleep 0.5;
        if (alive _v && BR_Started && { crew _v isNotEqualTo [] } && { !canMove _v }) then {
            sleep 3;
        };
        crew _v isEqualTo [] || !alive _v || !BR_Started || !canMove _v
    };
    if (!alive _v || !BR_Started) exitWith {};

    // If Killed EH already handled this vehicle, don't double-respawn
    if (_v getVariable ["br_killed", false]) exitWith {};

    // Explode + respawn
    playSound "BR_respawn";
    _v removeAllEventHandlers "Killed";
    _v allowDamage true;
    sleep 0.1;
    _v setDamage 1;
    sleep 1;
    deleteVehicle _v;

    [_type, _isBoat] call _fnc;
};
