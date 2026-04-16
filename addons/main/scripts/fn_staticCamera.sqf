// ============================================================
// fn_staticCamera.sqf – Static Action Camera
// Spawned by fn_actionCameraLoop.sqf (static mode).
// Camera at module position, rotates toward vehicle.
// Hard cut on activation (no intro), smooth SLERP outro
// on deactivation.
//
// Expects: _this select 0 = Action Camera module (camera position)
// Stop: uiNamespace setVariable ["br_staticCamera_active", false]
// ============================================================
if (!hasInterface) exitWith {};

private _module     = _this select 0;
private _dollyEnd   = if (count _this > 1) then { _this select 1 } else { objNull };
private _dollySpeed = if (count _this > 2) then { _this select 2 } else { 0 };
private _camPos = getPosASL _module;

private _camObj = "Logic" createVehicleLocal [0,0,0];
_camObj setPosASL _camPos;

// Initial look direction: toward vehicle
private _toVeh = (getPosASL vehicle player) vectorDiff _camPos;
if (vectorMagnitude _toVeh > 0.1) then {
    _camObj setVectorDirAndUp [vectorNormalized _toVeh, [0,0,1]];
};

private _dollyActive = !isNull _dollyEnd && _dollySpeed > 0;
private _dollyEndASL = if (_dollyActive) then { getPosASL _dollyEnd } else { _camPos };
private _dollyDist   = if (_dollyActive) then { vectorMagnitude (_dollyEndASL vectorDiff _camPos) } else { 0 };

uiNamespace setVariable ["br_staticCamUp",        [0,0,1]];
uiNamespace setVariable ["br_staticCamObj",       _camObj];
uiNamespace setVariable ["br_staticPrevCamView",  cameraView];
uiNamespace setVariable ["br_staticCamera_active", true];
uiNamespace setVariable ["br_staticOutro",        []];
uiNamespace setVariable ["br_dollyActive",        _dollyActive];
uiNamespace setVariable ["br_dollyStartASL",      _camPos];
uiNamespace setVariable ["br_dollyEndASL",        _dollyEndASL];
uiNamespace setVariable ["br_dollySpeed",         _dollySpeed];
uiNamespace setVariable ["br_dollyDist",          _dollyDist];
uiNamespace setVariable ["br_dollyStartTime",     diag_tickTime];

_camObj switchCamera "Internal";

addMissionEventHandler ["EachFrame", {
    private _camObj    = uiNamespace getVariable ["br_staticCamObj", objNull];
    private _outroData = uiNamespace getVariable ["br_staticOutro",  []];

    // Hard cleanup: race ended or interface gone (e.g. player disconnect / abort).
    // Without this the EH leaks until the next mission restart.
    if (isNull _camObj || !hasInterface || {isNull player}) exitWith {
        removeMissionEventHandler ["EachFrame", _thisEventHandler];
        if (!isNull _camObj) then { deleteVehicle _camObj; };
        uiNamespace setVariable ["br_staticCamObj",        objNull];
        uiNamespace setVariable ["br_staticOutro",         []];
        uiNamespace setVariable ["br_staticCamera_active", false];
    };
    if (!BR_Started && count _outroData == 0) exitWith {
        removeMissionEventHandler ["EachFrame", _thisEventHandler];
        private _prevView = uiNamespace getVariable ["br_staticPrevCamView", "Internal"];
        vehicle player switchCamera _prevView;
        deleteVehicle _camObj;
        uiNamespace setVariable ["br_staticCamObj",        objNull];
        uiNamespace setVariable ["br_staticOutro",         []];
        uiNamespace setVariable ["br_staticCamera_active", false];
    };

    // ── Outro phase: camera flies back to vehicle ──
    if (count _outroData > 0) then {
        private _outroStart = _outroData select 0;
        private _outroFrom  = _outroData select 1;
        private _lookFrom   = _outroData select 2;
        private _upFrom     = _outroData select 3;
        private _outroDur   = _outroData select 4;
        private _prevView   = _outroData select 5;

        private _veh    = vehicle player;
        private _vehPos = getPosASL _veh;
        private _dirDeg = getDir _veh;
        private _camDir = [sin _dirDeg, cos _dirDeg, 0];

        // Recalculate target position each frame: vehicle keeps moving
        private _outroTo = [_vehPos select 0, _vehPos select 1, (_vehPos select 2) + 1];
        if (_prevView == "EXTERNAL") then {
            _outroTo = [
                (_vehPos select 0) - (_camDir select 0) * 6,
                (_vehPos select 1) - (_camDir select 1) * 6,
                (_vehPos select 2) + 3
            ];
        };

        private _tRaw      = ((diag_tickTime - _outroStart) / _outroDur) min 1;
        private _blend     = [_tRaw] call BattleRacer_fnc_easeInQuad;
        private _renderPos = [_outroFrom, _outroTo, _blend] call BattleRacer_fnc_lerpVec3;

        // SLERP look direction from frozen cinematic look → live vehicle forward.
        // Spherical interpolation gives constant angular velocity and prevents
        // pitch spike when _renderPos ≈ _aimPos at t→1.
        private _lookDir = [_lookFrom, vectorDir (vehicle player), _tRaw] call BattleRacer_fnc_slerp;
        // SLERP up vector from accumulated tilt back to upright.
        private _outroUp = [_upFrom, _tRaw] call BattleRacer_fnc_slerpToWorldUp;

        _camObj setPosASL _renderPos;
        _camObj setVectorDirAndUp [_lookDir, _outroUp];

        if (_tRaw >= 1) then {
            removeMissionEventHandler ["EachFrame", _thisEventHandler];
            vehicle player switchCamera _prevView;
            deleteVehicle _camObj;
            uiNamespace setVariable ["br_staticCamObj", objNull];
            uiNamespace setVariable ["br_staticOutro",  []];
        };

    } else {
        // ── Deactivation detected → start outro ──
        if !(uiNamespace getVariable ["br_staticCamera_active", false]) then {
            private _prevView = uiNamespace getVariable ["br_staticPrevCamView", "Internal"];
            uiNamespace setVariable ["br_staticOutro", [
                diag_tickTime,
                getPosASL _camObj,
                vectorDir _camObj,
                uiNamespace getVariable ["br_staticCamUp", [0,0,1]],
                2,
                _prevView
            ]];
        } else {
            // ── Normal tracking: camera rotates toward vehicle ──

            // Dolly: move camera along A→B (ease-out quadratic, stops at endpoint)
            if (uiNamespace getVariable ["br_dollyActive", false]) then {
                private _currentPos = getPosASL _camObj;
                private _startASL  = uiNamespace getVariable ["br_dollyStartASL",  _currentPos];
                private _endASL    = uiNamespace getVariable ["br_dollyEndASL",    _currentPos];
                private _spd       = uiNamespace getVariable ["br_dollySpeed",     0];
                private _dist      = uiNamespace getVariable ["br_dollyDist",      0];
                private _startTime = uiNamespace getVariable ["br_dollyStartTime", diag_tickTime];
                if (_dist > 0.01) then {
                    private _t      = ((_spd * (diag_tickTime - _startTime)) / _dist) min 1;
                    private _tEased = [_t] call BattleRacer_fnc_easeOutQuad;
                    _camObj setPosASL ([_startASL, _endASL, _tEased] call BattleRacer_fnc_lerpVec3);
                };
            };

            private _dir = (getPosASL vehicle player) vectorDiff (getPosASL _camObj);
            if (vectorMagnitude _dir > 0.1) then {
                private _newDir = vectorNormalized _dir;
                // Project previous up vector onto new look plane →
                // minimal rotation: camera starts upright but can rotate freely
                private _prevUp = uiNamespace getVariable ["br_staticCamUp", [0,0,1]];
                private _dot    = _prevUp vectorDotProduct _newDir;
                private _projUp = _prevUp vectorDiff (_newDir vectorMultiply _dot);
                private _newUp  = if (vectorMagnitude _projUp > 0.001) then { vectorNormalized _projUp } else { [0,0,1] };
                uiNamespace setVariable ["br_staticCamUp", _newUp];
                _camObj setVectorDirAndUp [_newDir, _newUp];
            };
        };
    };
}];

// Wait until stopped (externally via br_staticCamera_active = false) or race ends
waitUntil { !BR_Started || !(uiNamespace getVariable ["br_staticCamera_active", false]) };
uiNamespace setVariable ["br_staticCamera_active", false];
// EH continues running for outro, cleans itself up after completion
