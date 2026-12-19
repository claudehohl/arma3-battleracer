// ============================================================
// fn_racerSmoke.sqf – Smoke behind moving racers (client only)
// Red smoke marks the hunted racer (BR_SmokeHunted), white powder-snow
// dust follows all other racers (BR_SmokeDust). Every client makes the
// particles for all racers itself: no network traffic.
// Started from fn_vehicleInit after race start.
// ============================================================
if (!hasInterface) exitWith {};

private _minSpeed   = 3;     // m/s: slower racers make no smoke
private _dustRange  = 1500;  // m: no dust behind racers farther from the camera
private _emitHeight = 0.15;  // m: source height above the ground (feet / bottom of the vehicle)

private _setKind = {
    params ["_src", "_kind"];
    if (_kind == "red") then {
        // Dense trail that stays where it was made: visible from far away
        _src setParticleParams [
            ["\A3\data_f\ParticleEffects\Universal\Universal", 16, 7, 48, 1], "", "Billboard",
            1, 8,                           // timer period, lifetime
            [0, 0, 0], [0, 0, 0],           // position, velocity
            0, 1.275, 1, 0.015,             // rotation, weight, volume (as heavy as air: does not rise), rubbing (low: little wind drift)
            [0.3, 3, 3.5],                  // size over lifetime: starts small, grows
            [[0.9, 0.1, 0.08, 0.8], [0.8, 0.15, 0.1, 0.5], [0.7, 0.2, 0.15, 0]],
            [0.125], 1, 0.3, "", "", ""
        ];
        _src setParticleRandom [2, [0.3, 0.3, 0.1], [0.4, 0.4, 0.1], 1, 0.1, [0.05, 0.05, 0.05, 0.1], 0, 0, 360];
    } else {
        // Powder snow: short-lived, near the ground
        _src setParticleParams [
            ["\A3\data_f\ParticleEffects\Universal\Universal", 16, 7, 48, 1], "", "Billboard",
            1, 2.5,
            [0, 0, 0], [0, 0, 0],
            0, 1.275, 1, 0.02,
            [0.3, 2, 4],
            [[1, 1, 1, 0.45], [0.95, 0.97, 1, 0.25], [1, 1, 1, 0]],
            [0.125], 1, 0.5, "", "", ""
        ];
        // No vertical spread of the start position: no particle starts in the ground
        _src setParticleRandom [0.5, [0.5, 0.5, 0], [0.6, 0.6, 0.1], 1, 0.1, [0, 0, 0, 0.1], 0, 0, 360];
    };
};

// Per racer: [racer, source, anchor, kind, lastVeh, lastPosASL, lastTime]
private _states = [];

while { true } do {
    private _racers = allPlayers - entities "HeadlessClient_F";
    private _camPos = AGLToASL (positionCameraToWorld [0, 0, 0]);
    private _now    = diag_tickTime;

    // Racers who left the mission
    { if !((_x select 0) in _racers) then { deleteVehicle (_x select 1); }; } forEach _states;
    _states = _states select { (_x select 0) in _racers };

    {
        private _p   = _x;
        private _veh = vehicle _p;
        private _pos = getPosASL _veh;

        private _i = _states findIf { (_x select 0) isEqualTo _p };
        if (_i < 0) then { _i = _states pushBack [_p, objNull, objNull, "", _veh, _pos, _now]; };
        (_states select _i) params ["", "_src", "_anchor", "_oldKind", "_lastVeh", "_lastPos", "_lastTime"];

        // Speed from the position change: also works for skiers the ski mod moves
        private _dt    = _now - _lastTime;
        // (if/then, not "[a, b] select": that evaluates both, and _dt is 0 on the first pass)
        private _speed = if (_dt > 0 && { _veh isEqualTo _lastVeh }) then { (_pos vectorDistance _lastPos) / _dt } else { 0 };

        // Hunted: flag from BattleRacer_fnc_setVehProtection, not during grace time
        private _target = [_p] call BattleRacer_fnc_raceVehicle;
        private _hunted = _target getVariable ["br_hunted", false] && { !(_target getVariable ["br_protected", false]) };

        private _kind = switch (true) do {
            case (!alive _p || _speed < _minSpeed): { "" };
            case (BR_SmokeHunted && _hunted): { "red" };
            case (BR_SmokeDust && { _camPos vectorDistance _pos < _dustRange }): { "white" };
            default { "" };
        };

        if (_kind == "") then {
            deleteVehicle _src;
            _src = objNull;
            _anchor = objNull;
        } else {
            // New source when the racer changes vehicle (respawn, ski carrier, on foot)
            if (isNull _src || { _anchor isNotEqualTo _veh }) then {
                deleteVehicle _src;
                _src = "#particlesource" createVehicleLocal (ASLToAGL _pos);
                // Emit just above the ground (_emitHeight)
                private _off = if (BR_OnFootCarrierTypes findIf { _veh isKindOf _x } >= 0) then {
                    // Ski carrier hangs above the skier: emit at his feet
                    [0, 0, _emitHeight - (missionNamespace getVariable ["RIP_SKI_carUp", 2])]
                } else {
                    // Rear bottom of the vehicle (or the feet of a unit on foot)
                    private _bb = boundingBoxReal _veh;
                    [0, (_bb select 0 select 1) * 0.8, (_bb select 0 select 2) + _emitHeight]
                };
                _src attachTo [_veh, _off];
                _anchor  = _veh;
                _oldKind = "";
            };
            if (_kind != _oldKind) then { [_src, _kind] call _setKind; };
            // Faster racers stir up more snow
            _src setDropInterval ([linearConversion [_minSpeed, 20, _speed, 0.12, 0.015, true], 0.03] select (_kind == "red"));
        };

        _states set [_i, [_p, _src, _anchor, _kind, _veh, _pos, _now]];
    } forEach _racers;

    sleep 0.5;
};
