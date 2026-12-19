// ============================================================
// fn_hudCreate.sqf – Create HUD on its own layer + cache controls
// ============================================================
// Uses a named layer: the default layer 0 is cleared by anyone calling
// cutText without a layer (e.g. BIS Arsenal on open).
// Called from fn_hudInit.sqf at start and by its watchdog whenever the
// display is gone. Scheduled environment only (waitUntil).
// Param: fade-in time in seconds (0 = appear at once, e.g. watchdog).
if (!hasInterface) exitWith {};
params [["_fadeIn", 0, [0]]];

("BR_HUD" call BIS_fnc_rscLayer) cutRsc ["BR_HUD", "PLAIN", 0, false, false];
waitUntil { !isNull (uiNamespace getVariable ["br_display", displayNull]) };
private _display = uiNamespace getVariable ["br_display", displayNull];

uiNamespace setVariable ["br_ctrl_lap",               _display displayCtrl 1001];
uiNamespace setVariable ["br_ctrl_list",              _display displayCtrl 1003];
uiNamespace setVariable ["br_ctrl_countdown",         _display displayCtrl 1004];
uiNamespace setVariable ["br_ctrl_lapbannerbg",       _display displayCtrl 1018];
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

// Recreated after the countdown began: ready counter, player list and
// throttle hint are already faded out (fn_readySystem.sqf) – keep them hidden.
if (missionNamespace getVariable ["BR_CountdownStarting", false]) then {
    { (_display displayCtrl _x) ctrlShow false; } forEach [1003, 1009, 1011, 1012];
};

// Fade in (Zeus enabled the UI): only the controls shown now. Hidden ones
// (countdown, banners, arrow …) keep fade 0, so they appear normally later.
if (_fadeIn > 0) then {
    private _shown = (allControls _display) select { ctrlShown _x };
    { _x ctrlSetFade 1; _x ctrlCommit 0; } forEach _shown;
    { _x ctrlSetFade 0; _x ctrlCommit _fadeIn; } forEach _shown;
};
