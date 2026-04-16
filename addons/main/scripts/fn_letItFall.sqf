// BattleRacer_fnc_letItFall
// Makes an object fall over (ease-in animation, pivot at model origin).
//
// Parameters: [_obj, _from_lap, _duration, _fallDir]
//   _obj      - Object to topple
//   _from_lap - From which lap the trigger fires (default: 1 = always)
//   _duration - Animation duration in seconds (default: 6)
//   _fallDir  - Fall direction relative to object heading in degrees (default: 0 = forward)
//               0=forward, 90=right, 180=backward, 270=left
//
// Usage (from trigger, server-local):
//   { [_x, 2, 6, 0] spawn BattleRacer_fnc_letItFall; } forEach synchronizedObjects thisTrigger;

params ["_obj", ["_from_lap", 1], ["_duration", 6], ["_fallDir", 0]];

// Lap check: only on the server (has the authoritative leaderboard)
if (isServer) then {
    if (count BR_Leaderboard == 0 || (BR_Leaderboard select 0 select 1) < _from_lap) exitWith {};

    // Send animation to all client machines
    {
        if !(local _x) then {
            [_obj, _from_lap, _duration, _fallDir] remoteExec ["BattleRacer_fnc_letItFall", _x];
        };
    } forEach allPlayers;
} else {
    // On client: no lap check needed, server already verified
};

// Local animation
private _type  = typeOf _obj;
private _dir   = getDir _obj;
private _pos   = getPosASL _obj;

// Fall direction: heading stays fixed, tilt direction via pitch+bank combination.
//   0°  → pitch -90, bank   0  (forward)
//   90° → pitch   0, bank -90  (right)
// 180°  → pitch +90, bank   0  (backward)
// 270°  → pitch   0, bank +90  (left)
private _pitchTarget = -cos(_fallDir) * 90;
private _bankTarget  = -sin(_fallDir) * 90;

// Pivot offset: shift the rotation axis from model origin to the leading bottom edge
// so the object stays on the ground. _r = bounding-box half-extent in fall direction.
// At rotation angle φ: newPos = pos + r*(1−cos φ)*fallDirVec + [0,0, r*sin φ]
// At φ=90° the front edge stays at ground level and the object lies flat above ground.
private _bb       = boundingBoxReal _obj;
private _bbMin    = _bb select 0;
private _bbMax    = _bb select 1;
private _fdx      = sin _fallDir;   // fall dir X in model space
private _fdy      = cos _fallDir;   // fall dir Y in model space
private _extX     = if (_fdx >= 0) then { _bbMax select 0 } else { -(_bbMin select 0) };
private _extY     = if (_fdy >= 0) then { _bbMax select 1 } else { -(_bbMin select 1) };
private _r        = _extX * abs(_fdx) + _extY * abs(_fdy);
private _wfx      = sin (_dir + _fallDir);  // world East component of fall direction
private _wfy      = cos (_dir + _fallDir);  // world North component of fall direction

_obj hideObjectGlobal true;
private _clone = createSimpleObject [_type, ASLToAGL _pos, true];
_clone setPosASL _pos;
_clone setDir _dir;

// Register animation in shared list (avoids per-animation sleep loops competing in the scheduler)
if (isNil "BR_FallAnimations") then { BR_FallAnimations = []; };
BR_FallAnimations pushBack [_clone, time, _duration, _pos, _dir, _pitchTarget, _bankTarget, _r, _wfx, _wfy];

// Start shared EachFrame handler (once for all simultaneous fall animations)
if (isNil "BR_FallEhId") then {
    BR_FallEhId = addMissionEventHandler ["EachFrame", {
        private _done = [];
        {
            _x params ["_clone","_startTime","_duration","_pos","_dir","_pitchTarget","_bankTarget","_r","_wfx","_wfy"];
            private _elapsed = time - _startTime;
            if (_elapsed >= _duration) then {
                // φ = 90°: 1−cos(90)=1, sin(90)=1
                private _finalPos = [
                    (_pos select 0) + _r * _wfx,
                    (_pos select 1) + _r * _wfy,
                    (_pos select 2) + _r
                ];
                _clone setPosASL _finalPos;
                _clone setDir _dir;
                [_clone, _pitchTarget, _bankTarget] call BIS_fnc_setPitchBank;
                _done pushBack _x;
            } else {
                private _f   = (_elapsed / _duration) ^ 2;
                private _phi = 90 * _f;  // rotation angle 0→90°
                private _newPos = [
                    (_pos select 0) + _r * (1 - cos _phi) * _wfx,
                    (_pos select 1) + _r * (1 - cos _phi) * _wfy,
                    (_pos select 2) + _r * sin _phi
                ];
                _clone setPosASL _newPos;
                _clone setDir _dir;
                [_clone, _pitchTarget * _f, _bankTarget * _f] call BIS_fnc_setPitchBank;
            };
        } forEach BR_FallAnimations;
        BR_FallAnimations = BR_FallAnimations - _done;
        if (BR_FallAnimations isEqualTo []) then {
            removeMissionEventHandler ["EachFrame", _thisEventHandler];
            BR_FallEhId = nil;
        };
    }];
};
