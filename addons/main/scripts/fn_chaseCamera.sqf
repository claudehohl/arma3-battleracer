// ============================================================
// fn_chaseCamera.sqf – Smooth Chase Camera (FPV-Drohnen-Stil)
// Spawned by fn_actionCameraLoop.sqf (chase mode).
// Camera: 18m behind, 4m above vehicle, vehicle in lower quarter of screen.
// Direction is smoothed (lerp) → cinematic cornering lag.
// Banking: camera banks in turns (turn rate → roll angle).
//
// Stop: uiNamespace setVariable ["br_chaseCamera_active", false]
// ============================================================
if (!hasInterface) exitWith {};

private _backDist      = 18;   // m behind the vehicle
private _upDist        = 4.7;  // m above the vehicle
private _aimUp         = 2;    // Aim point offset upward → vehicle in lower quarter
private _tau           = 1.2;  // Time constant for direction lag in seconds
private _bankScale     = 1.0;  // Banking strength (0=no banking, 1=strong)
private _bankTau       = 0.25; // Smoothing of the banking angle
private _transDuration = 4.0;  // Seconds for camera intro flight
private _outroDuration = 1.5;  // Seconds for camera outro flight

// Initial camera direction from current vehicle heading
private _veh    = vehicle player;
private _dirDeg = getDir _veh;
private _camDir = [sin _dirDeg, cos _dirDeg, 0];

// Start position: depends on previous camera view
private _vehPos       = getPosASL _veh;
private _prevView     = cameraView;
private _transFromPos = [_vehPos select 0, _vehPos select 1, (_vehPos select 2) + 1.5];   // First-person: 1m above vehicle center
if (_prevView == "EXTERNAL") then {
    // Third-person: start position approx. at 3rd-person camera (6m behind, 3m above)
    _transFromPos = [
        (_vehPos select 0) - (_camDir select 0) * 6,
        (_vehPos select 1) - (_camDir select 1) * 6,
        (_vehPos select 2) + 3
    ];
};

private _camObj = "Logic" createVehicleLocal [0,0,0];
_camObj setPosASL _transFromPos;

// Initial look direction: forward (vehicle heading)
_camObj setVectorDir [sin _dirDeg, cos _dirDeg, 0];

uiNamespace setVariable ["br_chasePrevCamView",   cameraView];
_camObj switchCamera "Internal";

uiNamespace setVariable ["br_chaseCamera_active",  true];
uiNamespace setVariable ["br_chaseOutro",          []];
uiNamespace setVariable ["br_chaseCamObj",         _camObj];
uiNamespace setVariable ["br_chaseDir",            _camDir];
uiNamespace setVariable ["br_chaseDirPrev",        _camDir];
uiNamespace setVariable ["br_chaseBank",           0];
uiNamespace setVariable ["br_chaseTau",            _tau];
uiNamespace setVariable ["br_chaseBack",           _backDist];
uiNamespace setVariable ["br_chaseUp",             _upDist];
uiNamespace setVariable ["br_chaseAim",            _aimUp];
uiNamespace setVariable ["br_chaseBankScale",      _bankScale];
uiNamespace setVariable ["br_chaseBankTau",        _bankTau];
uiNamespace setVariable ["br_chaseTransFrom",      _transFromPos];
uiNamespace setVariable ["br_chaseTransStart",     diag_tickTime];
uiNamespace setVariable ["br_chaseTransDuration",  _transDuration];
uiNamespace setVariable ["br_chaseOutroDuration",  _outroDuration];

addMissionEventHandler ["EachFrame", {
    private _camObj    = uiNamespace getVariable ["br_chaseCamObj", objNull];
    private _outroData = uiNamespace getVariable ["br_chaseOutro",  []];

    // Hard cleanup: race ended or interface gone (e.g. player disconnect / abort).
    // Without this the EH leaks until the next mission restart.
    if (isNull _camObj || !hasInterface || {isNull player}) exitWith {
        removeMissionEventHandler ["EachFrame", _thisEventHandler];
        if (!isNull _camObj) then { deleteVehicle _camObj; };
        uiNamespace setVariable ["br_chaseCamObj",        objNull];
        uiNamespace setVariable ["br_chaseOutro",         []];
        uiNamespace setVariable ["br_chaseCamera_active", false];
    };
    if (!BR_Started && count _outroData == 0) exitWith {
        removeMissionEventHandler ["EachFrame", _thisEventHandler];
        private _prevView = uiNamespace getVariable ["br_chasePrevCamView", "Internal"];
        vehicle player switchCamera _prevView;
        deleteVehicle _camObj;
        uiNamespace setVariable ["br_chaseCamObj",        objNull];
        uiNamespace setVariable ["br_chaseOutro",         []];
        uiNamespace setVariable ["br_chaseCamera_active", false];
    };

    // ── Outro phase: camera flies back to previous view ──
    if (count _outroData > 0) then {
        private _outroStart = _outroData select 0;
        private _outroFrom  = _outroData select 1;
        private _outroVel   = _outroData select 2;
        private _outroDur   = _outroData select 3;
        private _prevView   = _outroData select 4;
        private _lookFrom   = _outroData select 5;
        private _upFrom     = _outroData select 6;

        private _camDir  = uiNamespace getVariable ["br_chaseDir", [0,1,0]];
        private _veh     = vehicle player;
        private _vehPos  = getPosASL _veh;

        // Recalculate target position each frame from current vehicle position
        private _outroTo = [_vehPos select 0, _vehPos select 1, (_vehPos select 2) + 1];
        if (_prevView == "EXTERNAL") then {
            _outroTo = [
                (_vehPos select 0) - (_camDir select 0) * 6,
                (_vehPos select 1) - (_camDir select 1) * 6,
                (_vehPos select 2) + 3
            ];
        };

        private _tRaw = ((diag_tickTime - _outroStart) / _outroDur) min 1;
        // Cubic Hermite: start velocity from chase cam, target velocity = 0
        // p(t) = h00*p0 + h10*T*v0 + h01*p1   (v1=0 → h11 term drops out)
        private _t   = _tRaw;
        private _h00 = 2*_t*_t*_t - 3*_t*_t + 1;
        private _h10 = _t*_t*_t - 2*_t*_t + _t;
        private _h01 = -2*_t*_t*_t + 3*_t*_t;
        private _renderPos = [
            _h00 * (_outroFrom select 0) + _h10 * _outroDur * (_outroVel select 0) + _h01 * (_outroTo select 0),
            _h00 * (_outroFrom select 1) + _h10 * _outroDur * (_outroVel select 1) + _h01 * (_outroTo select 1),
            _h00 * (_outroFrom select 2) + _h10 * _outroDur * (_outroVel select 2) + _h01 * (_outroTo select 2)
        ];

        // SLERP look direction from frozen cinematic look → live vehicle forward.
        // Prevents pitch spike when _renderPos ≈ _outroTo at t→1.
        private _lookDir = [_lookFrom, vectorDir (vehicle player), _tRaw] call BattleRacer_fnc_slerp;
        // SLERP up vector from accumulated bank/tilt back to upright.
        private _outroUp = [_upFrom, _tRaw] call BattleRacer_fnc_slerpToWorldUp;
        _camObj setPosASL _renderPos;
        _camObj setVectorDirAndUp [_lookDir, _outroUp];

        if (_tRaw >= 1) then {
            removeMissionEventHandler ["EachFrame", _thisEventHandler];
            vehicle player switchCamera _prevView;
            deleteVehicle _camObj;
            uiNamespace setVariable ["br_chaseCamObj", objNull];
            uiNamespace setVariable ["br_chaseOutro",  []];
        };

    } else {
        // ── Deactivation detected → start outro ──
        if !(uiNamespace getVariable ["br_chaseCamera_active", false]) then {
            private _veh      = vehicle player;
            private _vehPos   = getPosASL _veh;
            private _camDir   = uiNamespace getVariable ["br_chaseDir",         [0,1,0]];
            private _prevView = uiNamespace getVariable ["br_chasePrevCamView",  "Internal"];
            private _outroDur = uiNamespace getVariable ["br_chaseOutroDuration", 1.5];
            uiNamespace setVariable ["br_chaseOutro", [
                diag_tickTime,
                getPosASL _camObj,
                uiNamespace getVariable ["br_chaseVel", [0,0,0]],
                _outroDur,
                _prevView,
                vectorDir _camObj,   // _lookFrom (index 5)
                vectorUp  _camObj    // _upFrom   (index 6): includes accumulated bank angle
            ]];

        } else {
            // ── Normal chase cam operation ──
            private _camDir     = uiNamespace getVariable ["br_chaseDir",        [0,1,0]];
            private _camDirPrev = uiNamespace getVariable ["br_chaseDirPrev",    [0,1,0]];
            private _camBank    = uiNamespace getVariable ["br_chaseBank",       0];
            private _tau        = uiNamespace getVariable ["br_chaseTau",        1.2];
            private _backDist   = uiNamespace getVariable ["br_chaseBack",       18];
            private _upDist     = uiNamespace getVariable ["br_chaseUp",         4];
            private _aimUp      = uiNamespace getVariable ["br_chaseAim",        2];
            private _bankScale  = uiNamespace getVariable ["br_chaseBankScale",  0.4];
            private _bankTau    = uiNamespace getVariable ["br_chaseBankTau",    0.15];

            private _dt        = diag_deltaTime max 0.001;
            private _alpha     = 1 - exp(-_dt / _tau);
            private _bankAlpha = 1 - exp(-_dt / _bankTau);

            private _veh    = vehicle player;
            private _dirDeg = getDir _veh;
            private _vehDir = [sin _dirDeg, cos _dirDeg, 0];

            // Lerp: _camDir pulls toward actual vehicle direction
            private _newX = (_camDir select 0) * (1 - _alpha) + (_vehDir select 0) * _alpha;
            private _newY = (_camDir select 1) * (1 - _alpha) + (_vehDir select 1) * _alpha;
            private _len  = sqrt(_newX * _newX + _newY * _newY);
            if (_len > 0.001) then {
                _camDir = [_newX / _len, _newY / _len, 0];
            };
            uiNamespace setVariable ["br_chaseDir", _camDir];

            // Banking: derive roll angle from turn rate.
            // _crossZ = Z component of cross product (prevDir × curDir).
            // Sign indicates turn direction (positive = turning left).
            private _crossZ     = (_camDirPrev select 0) * (_camDir select 1)
                                - (_camDirPrev select 1) * (_camDir select 0);
            // Angular velocity in rad/s; negated so left turn → right bank (like real aircraft).
            private _angVel     = _crossZ / _dt;
            private _bankTarget = ((-_angVel * _bankScale) max -0.8) min 0.8;
            _camBank = _camBank + (_bankTarget - _camBank) * _bankAlpha;
            uiNamespace setVariable ["br_chaseBank", _camBank];

            private _vehPos = getPosASL _veh;
            private _camX = (_vehPos select 0) - (_camDir select 0) * _backDist;
            private _camY = (_vehPos select 1) - (_camDir select 1) * _backDist;
            // Ground height ASL at camera position: AGLToASL with Z=0 gives terrain surface
            private _groundASL = AGLToASL [_camX, _camY, 0];
            private _terrainZ  = _groundASL select 2;
            private _camPos = [_camX, _camY, ((_vehPos select 2) + _upDist) max (_terrainZ + 4)];
            private _aimPos = [
                _vehPos select 0,
                _vehPos select 1,
                (_vehPos select 2) + _aimUp
            ];

            // Intro transition: camera flies from vehicle to chase position (ease-out)
            private _transFrom  = uiNamespace getVariable ["br_chaseTransFrom",    _camPos];
            private _transStart = uiNamespace getVariable ["br_chaseTransStart",   0];
            private _transDur   = uiNamespace getVariable ["br_chaseTransDuration", 0.5];
            private _transRaw   = ((diag_tickTime - _transStart) / _transDur) min 1;
            private _blend      = [_transRaw] call BattleRacer_fnc_easeOutQuad;
            private _renderPos  = [_transFrom, _camPos, _blend] call BattleRacer_fnc_lerpVec3;

            private _lookDir  = vectorNormalized (_aimPos vectorDiff _renderPos);
            private _right    = vectorNormalized (_lookDir vectorCrossProduct [0,0,1]);
            private _upBanked = vectorNormalized ([0,0,1] vectorAdd (_right vectorMultiply _camBank));

            _camObj setPosASL _renderPos;
            _camObj setVectorDirAndUp [_lookDir, _upBanked];

            // Track velocity for outro continuity
            private _prevRenderPos = uiNamespace getVariable ["br_chaseRenderPos", _renderPos];
            private _camVel = (_renderPos vectorDiff _prevRenderPos) vectorMultiply (1 / _dt);
            uiNamespace setVariable ["br_chaseRenderPos", _renderPos];
            uiNamespace setVariable ["br_chaseVel",       _camVel];
            uiNamespace setVariable ["br_chaseDirPrev",   _camDir];
        };
    };
}];

// Wait until stopped (externally via br_chaseCamera_active = false) or race ends
waitUntil { !BR_Started || !(uiNamespace getVariable ["br_chaseCamera_active", false]) };
uiNamespace setVariable ["br_chaseCamera_active", false];
// EH continues running for outro, cleans itself up after completion
