// ============================================================
// fn_serverInit.sqf – Server: Initialize race
// ============================================================
//
// Naming Convention (project-wide):
//   BR_*    = Race state, broadcast via publicVariable.
//             (BR_Started, BR_Leaderboard, BR_Gates, BR_TotalLaps, …)
//   br_*    = Client-local state. Two storage scopes:
//             a) uiNamespace getVariable "br_..."  – HUD controls and
//                camera state (br_ctrl_*, br_chase*, br_static*,
//                br_dolly*, br_acForce*).
//             b) player setVariable ["br_...", …]  – per-player race
//                progress (br_currentLap, br_currentGate, br_killed,
//                br_protected, br_startItemCargo, br_finishVeh, …).
//   BattleRacer_fnc_* = Functions (CfgFunctions or call compile).
//
// Server-only state lives in missionNamespace as BR_* and is pushed via
// publicVariable; clients should never write BR_* directly.
// ============================================================
if (!isServer) exitWith {};

BR_Started        = false;
BR_StartTime      = 0;
BR_Results        = [];
BR_FinishedCount  = 0;

BR_Leaderboard = [];
{ BR_Leaderboard pushBack [_x, 1, 0, -1, 0]; } forEach allPlayers;

BR_ReadyPlayers      = [];
BR_CountdownStarting = false;

publicVariable "BR_Leaderboard";
publicVariable "BR_Started";
publicVariable "BR_StartTime";
publicVariable "BR_ReadyPlayers";

// --- Clean up start grid ---
// Vehicles with at least one real player inside are protected
private _safeVehs = allPlayers select { !isNull objectParent _x } apply { vehicle _x };

// 1) Remove non-player units from playable slots
// playableUnits is MP-only (empty in SP), switchableUnits is the SP equivalent
private _units = if (isMultiplayer) then { playableUnits } else { switchableUnits };
{
    if !(isPlayer _x) then {
        private _veh = vehicle _x;
        if (_veh isNotEqualTo _x && {!(_veh in _safeVehs)}) then {
            deleteVehicle _veh;
        };
        deleteVehicle _x;
    };
} forEach _units;

// 2) Remove orphaned vehicles near start grid (AI disabled → empty vehicles)
private _playerVehs = allPlayers select { !isNull objectParent _x } apply { vehicle _x };
if (_playerVehs isNotEqualTo []) then {
    private _center = [0,0,0];
    { _center = _center vectorAdd (getPosATL _x); } forEach _playerVehs;
    _center = _center vectorMultiply (1 / count _playerVehs);

    private _radius = 30;
    { _radius = _radius max ((getPosATL _x distance2D _center) + 30); } forEach _playerVehs;

    {
        deleteVehicle _x;
    } forEach (vehicles select {
        crew _x isEqualTo []
        && {_x isKindOf "LandVehicle" || _x isKindOf "Air" || _x isKindOf "Ship"}
        && {getPosATL _x distance2D _center < _radius}
    });
};

BattleRacer_fnc_playerReady = {
    if (!isServer) exitWith {};
    params ["_player"];
    if (_player in BR_ReadyPlayers) exitWith {};

    BR_ReadyPlayers pushBack _player;
    publicVariable "BR_ReadyPlayers";

    private _total = count allPlayers;

    if (!BR_CountdownStarting && count BR_ReadyPlayers >= _total) then {
        BR_CountdownStarting = true;
        [] call BattleRacer_fnc_startCountdown;
    };
};

BattleRacer_fnc_submitProgress = {
    params ["_player", "_lap", "_gate", "_lapTime", "_isFinished"];
    if (!isServer) exitWith {};

    private _idx = BR_Leaderboard findIf { (_x select 0) == _player };
    if (_idx == -1) exitWith { diag_log "[BattleRacer] submitProgress: Player not found"; };

    private _entry = BR_Leaderboard select _idx;
    _entry set [1, _lap];
    _entry set [2, _gate];
    _entry set [4, serverTime];

    if (_lapTime > 0) then {
        private _best = _entry select 3;
        if (_best < 0 || _lapTime < _best) then { _entry set [3, _lapTime]; };
    };

    BR_Leaderboard = [BR_Leaderboard, [], {
        (_x select 1) * 1000 + (_x select 2)
    }, "DESCEND"] call BIS_fnc_sortBy;

    // Bei gleichem Fortschritt: wer zuerst ankam, bleibt vorne
    private _len = count BR_Leaderboard;
    private _swapped = true;
    while {_swapped} do {
        _swapped = false;
        for "_i" from 0 to (_len - 2) do {
            private _a = BR_Leaderboard select _i;
            private _b = BR_Leaderboard select (_i + 1);
            if ((_a select 1) == (_b select 1)
                && {(_a select 2) == (_b select 2)}
                && {(_a select 4) > (_b select 4)}) then {
                BR_Leaderboard set [_i, _b];
                BR_Leaderboard set [_i + 1, _a];
                _swapped = true;
            };
        };
    };

    publicVariable "BR_Leaderboard";

    // Update sides: all BLUFOR, leader INDEPENDENT
    [] call BattleRacer_fnc_markAsTarget;

    if (_isFinished) then {
        private _totalTime = serverTime - BR_StartTime;
        BR_Results pushBack [_player, true, _totalTime, _entry select 3];
        BR_FinishedCount = BR_FinishedCount + 1;

        private _totalPlayers = count allPlayers;

        if (BR_FinishedCount == 1) then {
            [_totalPlayers] spawn {
                params ["_total"];
                sleep BR_FinishTimeout;
                if (BR_FinishedCount < _total) then {
                    {
                        private _p    = _x select 0;
                        private _done = BR_Results findIf { (_x select 0) == _p };
                        if (_done == -1) then {
                            BR_Results pushBack [_p, false, -1, -1];
                        };
                    } forEach BR_Leaderboard;
                    [] call BattleRacer_fnc_broadcastResults;
                };
            };
        };

        if (BR_FinishedCount >= _totalPlayers) then {
            [] call BattleRacer_fnc_broadcastResults;
        };
    };
};

BattleRacer_fnc_finishGateExplosion = {
    params ["_pos"];
    if (!isServer) exitWith {};
    "Bo_GBU12_LGB" createVehicle _pos;
};

BattleRacer_fnc_broadcastResults = {
    if (!isServer) exitWith {};
    [] spawn {
        sleep 5;
        BR_Results = [BR_Results, [], {
            private _t = _x select 2;
            [_t, 999999] select (_t < 0)
        }, "ASCEND"] call BIS_fnc_sortBy;
        publicVariable "BR_Results";
        [] remoteExec ["BattleRacer_fnc_showFinish", 0];
    };
};
