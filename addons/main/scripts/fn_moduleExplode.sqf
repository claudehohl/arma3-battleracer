// ============================================================
// fn_moduleExplode.sqf – Eden module: explode synchronized objects
// Sync: trigger (activation zone) + objects to destroy
// ============================================================
if (!isServer) exitWith {};

params ["_module"];

private _fromLap = _module getVariable ["BR_EX_FromLap", 1];
private _delay   = _module getVariable ["BR_EX_Delay",   0];

// Classify synchronized objects: trigger vs targets
private _trigger = objNull;
private _targets = [];
{
    if (_x isKindOf "EmptyDetector") then {
        _trigger = _x;
    } else {
        _targets pushBack _x;
    };
} forEach synchronizedObjects _module;

if (isNull _trigger) exitWith {
    diag_log "[BattleRacer] ExplodeModule: no trigger synchronized – skipping";
};
if (_targets isEqualTo []) exitWith {
    diag_log "[BattleRacer] ExplodeModule: no target objects synchronized – skipping";
};

// Wait for race start
waitUntil { sleep 1; !isNil "BR_Started" && {BR_Started} };

// Wait for any player to cross the trigger zone (segment-based, handles fast movement)
private _prevPositions = allPlayers apply { [_x, getPos _x] };
private _triggered = false;
while { !_triggered } do {
    sleep 0.5;
    {
        _x params ["_unit", "_prevPos"];
        private _curPos = getPos _unit;
        if ([_prevPos, _curPos, _trigger] call BattleRacer_fnc_segmentInArea) then {
            private _unitLapIdx = BR_Leaderboard findIf { (_x select 0) isEqualTo _unit };
            if (_unitLapIdx >= 0 && { (BR_Leaderboard select _unitLapIdx select 1) >= _fromLap }) then {
                _triggered = true;
            };
        };
        _x set [1, _curPos];
    } forEach _prevPositions;
};

// Negative delay = reverse order
if (_delay < 0) then { reverse _targets; _delay = abs _delay; };

// Explode all targets
{
    if (alive _x) then { _x setDamage 1; };
    if (_delay > 0 && _forEachIndex < count _targets - 1) then { sleep _delay; };
} forEach _targets;
