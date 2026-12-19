// ============================================================
// fn_completeLap.sqf – Complete a lap
// ============================================================
if (!hasInterface) exitWith {};

private _currentLap = player getVariable ["br_currentLap", 1];
private _totalLaps  = BR_TotalLaps;
private _lapStart   = player getVariable ["br_lapStartTime", BR_StartTime];
private _lapTime    = serverTime - _lapStart;

private _bestLap   = player getVariable ["br_bestLapTime", -1];
private _isNewBest = (_bestLap < 0 || _lapTime < _bestLap);

if (_isNewBest) then {
    player setVariable ["br_bestLapTime", _lapTime, false];
    [] call BattleRacer_fnc_showNewBestLap;
};

player setVariable ["br_lapStartTime", serverTime, false];

if (_currentLap >= _totalLaps) then {
    private _args = [player, _currentLap, count BR_Gates - 1, _lapTime, true];
    if (isServer) then {
        _args call BattleRacer_fnc_submitProgress;
    } else {
        _args remoteExec ["BattleRacer_fnc_submitProgress", 2];
    };

    BR_Started = false;
    [] call BattleRacer_fnc_stopGateArrow;
    playSound "BR_fanfare";

    // Camera: orbit around the finish gate
    private _finGate     = BR_Gates select -1;
    private _approachDir = if (count BR_Gates > 1) then {
        (getPos (BR_Gates select -2)) getDir (getPos _finGate)
    } else { getDir _finGate };
    private _gp = getPos _finGate;
    [_gp, _approachDir] spawn {
        params ["_gp", "_startAngle"];
        private _radius  = 40;
        private _height  = 15;
        private _speed   = 25;   // Grad pro Sekunde
        private _fov     = 0.7;
        private _tgt     = [_gp select 0, _gp select 1, (_gp select 2) + 10];
        private _angle   = _startAngle + 180; // Start opposite to approach direction

        private _startPos = [
            (_gp select 0) + sin(_angle) * _radius,
            (_gp select 1) + cos(_angle) * _radius,
            (_gp select 2) + _height
        ];
        private _cam = "camera" camCreate _startPos;
        _cam camSetTarget _tgt;
        _cam camSetFov _fov;
        _cam cameraEffect ["INTERNAL", "BACK"];
        _cam camCommit 0;

        private _tStart = time;
        private _dialogEverShown = false;
        while { !_dialogEverShown || !isNull (findDisplay 9002) } do {
            if (!isNull (findDisplay 9002)) then { _dialogEverShown = true; };
            _angle = _startAngle + 180 + ((time - _tStart) * _speed);
            private _newPos = [
                (_gp select 0) + sin(_angle) * _radius,
                (_gp select 1) + cos(_angle) * _radius,
                (_gp select 2) + _height
            ];
            _cam camSetPos _newPos;
            _cam camSetTarget _tgt;
            _cam camCommit 0.1;
            sleep 0.1;
        };

        _cam cameraEffect ["TERMINATE", "BACK"];
        camDestroy _cam;

        // Start spectator mode
        ["Initialize", [player]] call BIS_fnc_EGSpectator;
    };

    // GBU-12 explosion at the last gate
    private _lastGate = BR_Gates select -1;
    private _explPos  = getPos _lastGate;
    _explPos set [2, (_explPos select 2) + 2];
    if (isServer) then {
        [_explPos] call BattleRacer_fnc_finishGateExplosion;
    } else {
        [_explPos] remoteExec ["BattleRacer_fnc_finishGateExplosion", 2];
    };

    // explode on last gate!
    private _veh = [player] call BattleRacer_fnc_raceVehicle;   // never blow up a ski carrier
    if (_veh != player) then {
        player setVariable ["br_finishVeh", _veh, false];
        [_veh] spawn {
            sleep 0.3;
            (_this select 0) allowDamage true;
            (_this select 0) setDamage 1;
        };
    };

} else {
    private _newLap = _currentLap + 1;
    player setVariable ["br_currentLap", _newLap, false];
    player setVariable ["br_currentGate", 0, false];

    private _args = [player, _newLap, 0, _lapTime, false];
    if (isServer) then {
        _args call BattleRacer_fnc_submitProgress;
    } else {
        _args remoteExec ["BattleRacer_fnc_submitProgress", 2];
    };

    [_newLap, _lapTime] call BattleRacer_fnc_showLapBanner;
};
