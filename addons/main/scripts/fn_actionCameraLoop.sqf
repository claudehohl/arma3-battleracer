// ============================================================
// fn_actionCameraLoop.sqf – Action Camera Zones (Orchestrator)
// Spawned after race start from fn_hudInit.sqf (client only).
//
// Eden setup:
//   1. Place "Action Camera" module
//      - Static: module = camera position (on roof, tower, etc.)
//      - Chase:  module position is ignored, camera follows from behind
//   2. Place a standard trigger (= camera zone)
//   3. Draw sync arrow from trigger → to module
//   4. Module attributes: Camera Mode, From Lap, To Lap
//   5. Trigger: Type=None, Activation=Repeatedly, Condition=true
// ============================================================
if (!hasInterface) exitWith {};

private _staticCamActive = false;
private _chaseCamActive  = false;
private _dispEhId        = -1;
private _suppressed      = false;   // Scroll wheel: no re-activation until zone is left
private _prevPos         = getPos (vehicle player);

// Cache modules + triggers once (they never change at runtime)
private _acZones = [];
{
    private _module  = _x;
    private _synced  = (synchronizedObjects _module) select { _x isKindOf "EmptyDetector" };
    if (_synced isEqualTo []) then {
        systemChat "[BattleRacer] Action Camera: no trigger synced — module ignored (sync trigger → module in Eden)";
    };
    private _trigger = if (_synced isEqualTo []) then { objNull } else { _synced select 0 };
    if (!isNull _trigger) then {
        private _tPos  = getPos _trigger;
        private _tArea = triggerArea _trigger;
        private _radius = (_tArea select 0) max (_tArea select 1);
        _acZones pushBack [_module, _trigger, _tPos, _radius];
    };
} forEach (allMissionObjects "BattleRacer_ActionCamera");

while { BR_Started } do {
    private _targetModule = objNull;
    private _curPos = getPos (vehicle player);

    // Check all Action Camera modules
    {
        _x params ["_module", "_trigger", "_tPos", "_radius"];

        // Skip expensive segmentInArea if player is far from the trigger
        if (_curPos distance2D _tPos <= _radius + 50
            && {[_prevPos, _curPos, _trigger] call BattleRacer_fnc_segmentInArea}) then {
            private _fromLap = _module getVariable ["BR_AC_fromLap", 0];
            private _toLap   = _module getVariable ["BR_AC_toLap",   0];
            private _lap     = player getVariable ["br_currentLap", 1];
            private _lapOk   = _lap >= _fromLap && (_toLap == 0 || _lap <= _toLap);
            if (_lapOk) then { _targetModule = _module; };
        };
    } forEach _acZones;

    // Scroll wheel → stop camera immediately (player needs action menu)
    private _inZone = !isNull _targetModule;
    if (uiNamespace getVariable ["br_acForceStop", false]) then {
        uiNamespace setVariable ["br_acForceStop", false];
        _targetModule = objNull;
        _suppressed = true;
    };

    // Suppressed: no re-activation until vehicle has left the zone
    // _inZone comes from BEFORE the force-stop check, so the reset doesn't fire immediately
    if (_suppressed) then {
        if (!_inZone) then {
            _suppressed = false;
        } else {
            _targetModule = objNull;
        };
    };

    private _isActive = _staticCamActive || _chaseCamActive;

    // Activate camera (vehicle enters zone)
    // Guard: do not re-activate while an outro animation is still playing.
    // Both camera scripts set br_chaseOutro/br_staticOutro to a non-empty array for the
    // duration of their outro, and clear it when done.  The EachFrame runs at ~60 Hz so
    // by the time this 0.1 s loop wakes up the variable is guaranteed to be populated.
    private _anyOutro = (count (uiNamespace getVariable ["br_chaseOutro",  []])) > 0
                     || (count (uiNamespace getVariable ["br_staticOutro", []])) > 0;
    if (!isNull _targetModule && !_isActive && !_anyOutro) then {
        private _mode = _targetModule getVariable ["BR_AC_mode", 0];

        uiNamespace setVariable ["br_acForceStop", false];
        _dispEhId = (findDisplay 46) displayAddEventHandler ["MouseZChanged", {
            uiNamespace setVariable ["br_acForceStop", true];
        }];

        if (_mode == 0) then {
            private _syncedObjs = synchronizedObjects _targetModule select { !(_x isKindOf "EmptyDetector") };
            private _dollyEnd   = if (_syncedObjs isNotEqualTo []) then { _syncedObjs select 0 } else { objNull };
            private _dollySpeed = _targetModule getVariable ["BR_AC_dollySpeed", 5];
            [_targetModule, _dollyEnd, _dollySpeed] spawn BattleRacer_fnc_staticCamera;
            _staticCamActive = true;
        } else {
            [] spawn BattleRacer_fnc_chaseCamera;
            _chaseCamActive = true;
        };
    };

    // Deactivate camera (vehicle leaves zone)
    if (isNull _targetModule && _isActive) then {
        if (_dispEhId >= 0) then {
            (findDisplay 46) displayRemoveEventHandler ["MouseZChanged", _dispEhId];
            _dispEhId = -1;
        };
        if (_staticCamActive) then {
            uiNamespace setVariable ["br_staticCamera_active", false];
            _staticCamActive = false;
        };
        if (_chaseCamActive) then {
            uiNamespace setVariable ["br_chaseCamera_active", false];
            _chaseCamActive = false;
        };
    };

    _prevPos = _curPos;
    sleep 0.1;
};

// Cleanup at race end
if (_dispEhId >= 0) then {
    (findDisplay 46) displayRemoveEventHandler ["MouseZChanged", _dispEhId];
};
if (_staticCamActive) then {
    uiNamespace setVariable ["br_staticCamera_active", false];
};
if (_chaseCamActive) then {
    uiNamespace setVariable ["br_chaseCamera_active", false];
};
