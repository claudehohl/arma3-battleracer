// ============================================================
// fn_moduleHeliAirlift.sqf – Heli Airlift
// Sync: Helipad (Pickup) + JumpTarget (Dropoff) + Helicopter
//
// State machine (server-side, one instance per module):
//   IDLE     → wait for a player vehicle to settle on the pad
//   PICKUP   → descend, HOOK the vehicle (or abort on timeout)
//   TRANSIT  → climb + fly to dropoff, watch for cargo loss
//   REPICKUP → wait for respawned vehicle, fly to it, re-hook
//   DROPOFF  → wait for free dropoff slot, release cargo
//   RETURN   → fly back to hover position
// ============================================================
if (!isServer) exitWith {};

params ["_module"];

// ── 1. Parse synchronized objects ─────────────────────────
private _synced     = synchronizedObjects _module;
private _heli       = objNull;
private _helipad    = objNull;
private _jumptarget = objNull;

{
    private _type = toLower typeOf _x;
    if (_x isKindOf "Air")        then { _heli       = _x; };
    if ("helipad"    in _type)    then { _helipad    = _x; };
    if ("jumptarget" in _type)    then { _jumptarget = _x; };
} forEach _synced;

if (isNull _heli || isNull _helipad || isNull _jumptarget) exitWith {
    diag_log format ["[BattleRacer][HeliAirlift] ERROR: Heli=%1, Helipad=%2, JumpTarget=%3 – sync all three!",
        !isNull _heli, !isNull _helipad, !isNull _jumptarget];
};

// ── 2. Module attributes ───────────────────────────────────
private _hoverHeightPickup  = _module getVariable ["BR_HA_HoverHeightPickup",  200];
private _hoverHeightDropoff = _module getVariable ["BR_HA_HoverHeightDropoff", 100];

// ── 3. Pre-calculate waypoint positions ────────────────────
private _hoverPos       = (getPos _helipad)    vectorAdd [0, 0, _hoverHeightPickup];
private _dropoffHighPos = (getPos _jumptarget) vectorAdd [0, 0, _hoverHeightDropoff];

// ── 3b. Register helipad globally for spacing logic ────────
if (isNil "BR_HeliAirlift_Helipads") then { BR_HeliAirlift_Helipads = []; };
BR_HeliAirlift_Helipads pushBack _helipad;

// ── 4. Locks ───────────────────────────────────────────────
_module setVariable ["br_hdz_busy", false];
if (isNil { _jumptarget getVariable "br_dropoff_busy" }) then {
    _jumptarget setVariable ["br_dropoff_busy", false];
};
if (isNil { _jumptarget getVariable "br_last_depart_time" }) then {
    _jumptarget setVariable ["br_last_depart_time", -999];
};

// ── 5. Map markers ─────────────────────────────────────────
private _pickupMarker = format ["br_heli_pickup_%1", hashValue _helipad];
createMarker [_pickupMarker, getPos _helipad];
_pickupMarker setMarkerTypeLocal "b_air";
_pickupMarker setMarkerColorLocal "ColorBlue";
_pickupMarker setMarkerTextLocal "PICKUP";
_pickupMarker setMarkerSize [0.6, 0.6];

private _dropoffMarker = format ["br_heli_dropoff_%1", hashValue _jumptarget];
if (getMarkerType _dropoffMarker == "") then {
    createMarker [_dropoffMarker, getPos _jumptarget];
    _dropoffMarker setMarkerTypeLocal "mil_flag";
    _dropoffMarker setMarkerColorLocal "ColorRed";
    _dropoffMarker setMarkerTextLocal "DROPOFF";
    _dropoffMarker setMarkerSize [0.6, 0.6];
};

// ── 6. State-machine driver ────────────────────────────────
[_module, _heli, _helipad, _jumptarget, _hoverPos, _dropoffHighPos, _hoverHeightPickup, _hoverHeightDropoff] spawn {
    params ["_module", "_heli", "_helipad", "_jumptarget", "_hoverPos",
            "_dropoffHighPos", "_hoverHeightPickup", "_hoverHeightDropoff"];

    // ── Tunables (all in one place) ────────────────────────
    private _PICKUP_TIMEOUT    = 100; // s, abort hook attempt
    private _DEPART_LOCK       = 15;  // s, min spacing between any two helis leaving the dropoff
    private _CARGO_LOSS_RANGE  = 300; // m, beyond this dropping cargo means re-pickup, not normal release
    private _FLARE_INTERVAL    = 38;  // s, debounce on red dropoff flare
    private _FLARE_REFRESH     = 40;  // s, re-spawn red flare during long waits
    private _REPICKUP_TIMEOUT  = 90;  // s, max wait for respawn system to publish a new vehicle
    private _BOARD_TIMEOUT     = 30;  // s, max wait for player to enter the new vehicle
    private _HELI_SPACING      = 80;  // m, minimum 2D distance between hover positions
    private _PAD_DETECT_RADIUS = 5;   // m, distance vehicle→helipad to count as "on pad"
    private _PAD_CONFIRM_TIME  = 4;   // s, vehicle must stay on pad for this long
    private _ARRIVAL_RADIUS    = 100; // m, "MOVE waypoint reached" threshold

    private _grp = group _heli;

    // ── Helper: clear waypoints + add new one ──
    private _fnc_setWaypoint = {
        params ["_grp", "_pos", "_type"];
        while {waypoints _grp isNotEqualTo []} do { deleteWaypoint [_grp, 0]; };
        private _wp = _grp addWaypoint [_pos, 0];
        _wp setWaypointType _type;
        _wp setWaypointBehaviour "CARELESS";
        _wp setWaypointCombatMode "BLUE";
        _grp setCurrentWaypoint _wp;
        _wp
    };

    // ── Helper: set waypoint + wait until arrived ──
    private _fnc_flyToAndWait = {
        params ["_grp", "_heli", "_pos", "_type", "_arrivalR"];
        [_grp, _pos, _type] call _fnc_setWaypoint;
        waitUntil { sleep 1; !alive _heli || (_heli distance2D _pos) < _arrivalR };
    };

    // ── Helper: spawn illumination flare at position ──
    private _fnc_spawnFlare = {
        params ["_pos", "_color"];
        private _flareClass = switch (toUpper _color) do {
            case "GREEN": { "F_40mm_Green_Illumination" };
            case "RED":   { "F_40mm_Red_Illumination" };
            default       { "F_40mm_White_Illumination" };
        };
        private _flare = createVehicle [_flareClass, _pos, [], 0, "NONE"];
        _flare setPos _pos;
        _flare setVelocity [wind select 0, wind select 1, 30];
        _flare
    };

    // ── Helper: pad status (visualised on clients) ──
    private _fnc_setPadStatus = {
        params ["_pad", "_busy"];
        _pad setVariable ["br_hdz_busy_visual", _busy, true];
    };

    // ── Helper: re-pickup sequence ──
    // Waits for the respawn system to publish the new vehicle on the player,
    // then makes the heli fly to it and re-hook. Returns the new vehicle (or
    // objNull if the sequence had to be aborted).
    private _fnc_repickup = {
        params ["_player", "_heli", "_grp", "_REPICKUP_TIMEOUT", "_BOARD_TIMEOUT", "_fnc_spawnFlare", "_fnc_setWaypoint"];

        private _timeout = time + _REPICKUP_TIMEOUT;
        private _newVeh  = objNull;
        waitUntil {
            sleep 2;
            if (!isNull _player && alive _player) then {
                _newVeh = _player getVariable ["br_airlift_newVeh", objNull];
            };
            !alive _heli || !BR_Started || time > _timeout ||
            (!isNull _newVeh && alive _newVeh)
        };

        if (isNull _newVeh || !alive _newVeh || !alive _heli || !BR_Started) exitWith {
            diag_log "[BattleRacer][HeliAirlift] Re-pickup aborted (timeout/disconnect).";
            objNull
        };

        _player setVariable ["br_airlift_newVeh", objNull, true];

        // Wait for player to actually be in the new vehicle
        private _tBoard = time + _BOARD_TIMEOUT;
        waitUntil {
            sleep 1;
            !alive _heli || !BR_Started || time > _tBoard ||
            (driver _newVeh == _player)
        };

        if (!alive _heli || !BR_Started) exitWith { objNull };

        private _pickupPos = getPos _newVeh;
        [_pickupPos vectorAdd [0, 0, 66], "GREEN"] call _fnc_spawnFlare;

        private _wpRepickup = [_grp, _pickupPos, "HOOK"] call _fnc_setWaypoint;

        // Refresh waypoint every 10s so the heli follows the moving vehicle
        private _lastWpUpdate = time;
        waitUntil {
            sleep 1;
            if (time - _lastWpUpdate >= 10 && alive _newVeh) then {
                _lastWpUpdate = time;
                _wpRepickup setWaypointPosition [getPos _newVeh, 0];
            };
            !alive _heli || !isNull (getSlingLoad _heli)
        };

        if (isNull (getSlingLoad _heli) && alive _heli) then {
            _heli setSlingLoad _newVeh;
        };

        _newVeh
    };

    // ── Setup: hunter-immunity, AI behaviour, engine ──
    _heli setVariable ["br_noHunter", true];

    // Wait one frame so all sibling modules have registered their helipads
    sleep 0.1;

    // Offset hover position so hovering helis don't pile up vertically
    {
        if (_x != _helipad) then {
            private _otherPos = getPos _x;
            private _dist = _hoverPos distance2D _otherPos;
            if (_dist < _HELI_SPACING) then {
                private _dir = if (_dist < 0.1) then {
                    random 360
                } else {
                    _otherPos getDir _hoverPos
                };
                _hoverPos = _otherPos vectorAdd [
                    sin(_dir) * _HELI_SPACING,
                    cos(_dir) * _HELI_SPACING,
                    _hoverPos select 2
                ];
            };
        };
    } forEach BR_HeliAirlift_Helipads;

    // Helipad visibility: spotlight + arrow animation (client-side, local simpleObjects)
    [getPos _helipad, _helipad] remoteExec ["BattleRacer_fnc_markHelipad", 0, true];

    _heli allowDamage false;
    _grp setBehaviour "CARELESS";
    _grp setCombatMode "BLUE";
    _heli engineOn true;
    _heli flyInHeight _hoverHeightPickup;

    // Initial flight to hover position
    [_grp, _heli, _hoverPos, "MOVE", _ARRIVAL_RADIUS] call _fnc_flyToAndWait;

    // ── State machine ──────────────────────────────────────
    private _state         = "IDLE";
    private _veh           = objNull; // currently transported vehicle
    private _player        = objNull; // its driver (needed for re-pickup)
    private _lastFlare     = 0;
    private _dropFlarePos  = (getPos _jumptarget) vectorAdd [0, 0, 66];

    // Inline drop-flare spawner (closes over locals)
    private _fnc_spawnDropFlare = {
        if (time - (_jumptarget getVariable ["br_flare_red_time", -999]) >= _FLARE_INTERVAL) then {
            _jumptarget setVariable ["br_flare_red_time", time];
            [_dropFlarePos, "RED"] call _fnc_spawnFlare;
        };
    };

    while { alive _heli } do {
        switch (_state) do {

            // ── IDLE: wait for a player vehicle on the pad ──
            case "IDLE": {
                sleep 2;
                if (_module getVariable ["br_hdz_busy", false]) then { /* nothing */ } else {
                    private _candidate = objNull;
                    {
                        private _v = vehicle _x;
                        if (_v != _x && _v isKindOf "LandVehicle" && (_v distance2D _helipad) < _PAD_DETECT_RADIUS) exitWith {
                            _candidate = _v;
                        };
                    } forEach allPlayers;

                    if (!isNull _candidate) then {
                        // Confirm: vehicle must stay on pad
                        sleep _PAD_CONFIRM_TIME;
                        private _stillThere = false;
                        {
                            private _v2 = vehicle _x;
                            if (_v2 == _candidate && (_v2 distance2D _helipad) < _PAD_DETECT_RADIUS) exitWith { _stillThere = true; };
                        } forEach allPlayers;

                        if (_stillThere) then {
                            _module setVariable ["br_hdz_busy", true];
                            [_helipad, true] call _fnc_setPadStatus;
                            _veh    = _candidate;
                            _player = driver _veh;
                            // Protect leader from hunters while being airlifted
                            _player setVariable ["br_airlift_protected", serverTime, true];
                            _state  = "PICKUP";
                        };
                    };
                };
            };

            // ── PICKUP: descend + HOOK ──
            case "PICKUP": {
                [(getPos _helipad) vectorAdd [0, 0, 66], "GREEN"] call _fnc_spawnFlare;

                // Drop to half pickup altitude first to clear other hovering helis
                _heli flyInHeight (_hoverHeightPickup / 2);
                [_grp, getPos _helipad, "HOOK"] call _fnc_setWaypoint;

                private _deadline = time + _PICKUP_TIMEOUT;
                waitUntil {
                    sleep 1;
                    !alive _heli || !isNull (getSlingLoad _heli) || time > _deadline
                };

                if (!alive _heli) exitWith { _state = "RETURN"; };

                if (isNull (getSlingLoad _heli) && time > _deadline) then {
                    diag_log "[BattleRacer][HeliAirlift] Pickup timeout. Aborting.";
                    _state = "RETURN";
                } else {
                    // HOOK didn't always succeed → force the attachment
                    if (isNull (getSlingLoad _heli)) then { _heli setSlingLoad _veh; };
                    _state = "TRANSIT";
                };
            };

            // ── TRANSIT: climb + fly to dropoff ──
            case "TRANSIT": {
                // Wait until any other heli has cleared the depart-lock window
                waitUntil {
                    sleep 1;
                    !alive _heli || !BR_Started ||
                    (time - (_jumptarget getVariable ["br_last_depart_time", -999])) >= _DEPART_LOCK
                };
                if (!alive _heli || !BR_Started) exitWith { _state = "RETURN"; };
                _jumptarget setVariable ["br_last_depart_time", time];

                call _fnc_spawnDropFlare;
                _lastFlare = time;

                _heli flyInHeight _hoverHeightDropoff;
                [_grp, _dropoffHighPos, "MOVE"] call _fnc_setWaypoint;

                waitUntil {
                    sleep 2;
                    if (time - _lastFlare >= _FLARE_REFRESH) then {
                        call _fnc_spawnDropFlare;
                        _lastFlare = time;
                    };
                    !alive _heli || isNull (getSlingLoad _heli) ||
                    (_heli distance2D _dropoffHighPos) < _ARRIVAL_RADIUS
                };

                if (!alive _heli) exitWith { _state = "RETURN"; };

                // Cargo lost far from dropoff → re-pickup, otherwise normal dropoff
                if (isNull (getSlingLoad _heli) && (_heli distance2D _jumptarget) > _CARGO_LOSS_RANGE) then {
                    _state = "REPICKUP";
                } else {
                    _state = "DROPOFF";
                };
            };

            // ── REPICKUP: wait for replacement vehicle, hook it ──
            case "REPICKUP": {
                private _newVeh = [_player, _heli, _grp, _REPICKUP_TIMEOUT, _BOARD_TIMEOUT, _fnc_spawnFlare, _fnc_setWaypoint] call _fnc_repickup;
                if (isNull _newVeh || !alive _heli || !BR_Started) then {
                    _state = "RETURN";
                } else {
                    _veh   = _newVeh;
                    _state = "TRANSIT";
                };
            };

            // ── DROPOFF: wait for free slot, release ──
            case "DROPOFF": {
                waitUntil {
                    sleep 2;
                    if (time - _lastFlare >= _FLARE_REFRESH) then {
                        call _fnc_spawnDropFlare;
                        _lastFlare = time;
                    };
                    !alive _heli || !(_jumptarget getVariable ["br_dropoff_busy", false])
                };
                if (!alive _heli) exitWith { _state = "RETURN"; };

                _jumptarget setVariable ["br_dropoff_busy", true];
                [_grp, getPos _jumptarget, "UNHOOK"] call _fnc_setWaypoint;

                waitUntil {
                    sleep 1;
                    if (time - _lastFlare >= _FLARE_REFRESH) then {
                        call _fnc_spawnDropFlare;
                        _lastFlare = time;
                    };
                    !alive _heli || isNull (getSlingLoad _heli)
                };

                if (!alive _heli) exitWith {
                    _jumptarget setVariable ["br_dropoff_busy", false];
                    _state = "RETURN";
                };

                // Cargo lost during descent far from dropoff → re-pickup
                if (isNull (getSlingLoad _heli) && (_heli distance2D _jumptarget) > _CARGO_LOSS_RANGE) then {
                    _jumptarget setVariable ["br_dropoff_busy", false];
                    _state = "REPICKUP";
                } else {
                    if (!isNull (getSlingLoad _heli)) then { _heli setSlingLoad objNull; };
                    _player setVariable ["br_airlift_protected", nil, true];
                    _jumptarget setVariable ["br_dropoff_busy", false];
                    _state = "RETURN";
                };
            };

            // ── RETURN: fly back to hover position, release pad ──
            case "RETURN": {
                _heli flyInHeight _hoverHeightPickup;
                [_grp, _heli, _hoverPos, "MOVE", _ARRIVAL_RADIUS] call _fnc_flyToAndWait;
                _module setVariable ["br_hdz_busy", false];
                [_helipad, false] call _fnc_setPadStatus;
                // Safety net: clear protection in case DROPOFF didn't
                if (!isNull _player) then {
                    _player setVariable ["br_airlift_protected", nil, true];
                };
                _veh    = objNull;
                _player = objNull;
                _state  = "IDLE";
            };
        };
    };
};
