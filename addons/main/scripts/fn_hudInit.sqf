// ============================================================
// fn_hudInit.sqf – HUD initialisieren (Orchestrator)
// ============================================================
if (!hasInterface) exitWith {};
waitUntil { !isNull player };
waitUntil { !isNull findDisplay 46 };

player setVariable ["br_currentLap",   1,  false];
player setVariable ["br_currentGate",  0,  false];
player setVariable ["br_lapStartTime", -1, false];
player setVariable ["br_bestLapTime",  -1, false];

player allowDamage false;
[] call BattleRacer_fnc_playerProtection;
player addItem "ItemGPS";
player linkItem "ItemGPS";

// Show HUD + cache controls
cutRsc ["BR_HUD", "PLAIN", 0, false, false];
waitUntil { !isNull (uiNamespace getVariable ["br_display", displayNull]) };
private _display = uiNamespace getVariable ["br_display", displayNull];

uiNamespace setVariable ["br_ctrl_lap",               _display displayCtrl 1001];
uiNamespace setVariable ["br_ctrl_list",              _display displayCtrl 1003];
uiNamespace setVariable ["br_ctrl_countdown",         _display displayCtrl 1004];
uiNamespace setVariable ["br_ctrl_lapbannerbg",        _display displayCtrl 1018];
uiNamespace setVariable ["br_ctrl_lapbanner",         _display displayCtrl 1005];
uiNamespace setVariable ["br_ctrl_delta",             _display displayCtrl 1006];
uiNamespace setVariable ["br_ctrl_alert",             _display displayCtrl 1007];
uiNamespace setVariable ["br_ctrl_bestlap",           _display displayCtrl 1008];
uiNamespace setVariable ["br_ctrl_leaderboardheader", _display displayCtrl 1009];
uiNamespace setVariable ["br_ctrl_dirArrow",          _display displayCtrl 1010];
uiNamespace setVariable ["br_ctrl_ready",             _display displayCtrl 1011];
uiNamespace setVariable ["br_ctrl_throttlehint",      _display displayCtrl 1012];
uiNamespace setVariable ["br_ctrl_pos",               _display displayCtrl 1016];
uiNamespace setVariable ["br_ctrl_pos_total",         _display displayCtrl 1017];
uiNamespace setVariable ["br_ctrl_lap_total",         _display displayCtrl 1022];

private _arrow3D = _display displayCtrl 1013;
uiNamespace setVariable ["br_ctrl_gateArrow3D", _arrow3D];
_arrow3D ctrlEnable false;

{ (_display displayCtrl _x) ctrlShow false; } forEach [1004, 1005, 1006, 1007, 1008, 1010, 1012, 1013, 1018];

// Start sub-systems
[] call BattleRacer_fnc_readySystem;
[] spawn { [] call BattleRacer_fnc_vehicleInit; };

// After race start: gate arrow + gate check + HUD loop
[] spawn {
    waitUntil { !isNil "BR_Started" && BR_Started };
    [] call BattleRacer_fnc_startGateArrow;
    [] spawn BattleRacer_fnc_checkGate;
    [] spawn BattleRacer_fnc_actionCameraLoop;

    [] spawn {
        while { BR_Started } do {
            [] call BattleRacer_fnc_drawHUD;
            sleep 0.5;
        };
        playMusic "";
    };
};
