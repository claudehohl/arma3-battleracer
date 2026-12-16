// ============================================================
// fn_attachVehEH.sqf – Attach Killed EH + empty-vehicle monitor
// Called again after each respawn.
// ============================================================
params ["_veh"];

// Marks the vehicle as handled, so GetInMan (fn_vehicleInit) does not attach twice
_veh setVariable ["br_ehAttached", true, true];

// ── Helper: spawn replacement vehicle, restore inventory, blink, protect ──
// Runs in its own thread (spawned). Boats spawn in place; land vehicles
// wait until the player is on the ground, then spawn 3m in front.
private _fnc_respawnVehicle = {
    params ["_type", "_isBoat"];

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
        _newVeh setVariable ["br_ehAttached", true, true];
        _newVeh setDir (getDir player);
        _newVeh allowDamage false;
    };

    if (!BR_Started) exitWith {};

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
