// ============================================================
// fn_readySystem.sqf – Ready-Button, Ready-Counter, Throttle-Hint
// ============================================================
if (!hasInterface) exitWith {};

// Ready-Button
player addAction [
    "Ready to Race",
    {
        if (isServer) then {
            [player] call BattleRacer_fnc_playerReady;
        } else {
            [player] remoteExec ["BattleRacer_fnc_playerReady", 2];
        };
    },
    nil, 10, false, true, "", "!BR_Started"
];

// Ready-Counter ("X / Y READY")
[] spawn {
    private _ctrl = uiNamespace getVariable ["br_ctrl_ready", controlNull];
    waitUntil { !isNil "BR_ReadyPlayers" };
    private _total = 0;
    while { !BR_Started && !(missionNamespace getVariable ["BR_CountdownStarting", false]) } do {
        _total = count BR_Leaderboard;
        private _ready = count BR_ReadyPlayers;
        _ctrl ctrlSetText format ["%1 / %2 READY", _ready, _total];
        sleep 0.5;
    };
    _ctrl ctrlSetText format ["%1 / %2 READY", _total, _total];
    waitUntil { missionNamespace getVariable ["BR_CountdownStarting", false] };
    _ctrl ctrlSetFade 1;
    _ctrl ctrlCommit 1;
    sleep 1.5;
    _ctrl ctrlShow false;
};

// Player list (green = ready, white = not ready)
[] spawn {
    private _listCtrl = uiNamespace getVariable ["br_ctrl_list",              controlNull];
    private _hdrCtrl  = uiNamespace getVariable ["br_ctrl_leaderboardheader", controlNull];
    waitUntil { !isNil "BR_ReadyPlayers" && !isNil "BR_Leaderboard" };
    while { !BR_Started && !(missionNamespace getVariable ["BR_CountdownStarting", false]) } do {
        private _text = "";
        {
            private _p = _x select 0;
            private _isReady = _p in BR_ReadyPlayers;
            private _color = ["#ffffff", "#00ff66"] select _isReady;
            _text = _text + format ["<t color='%1'>%2</t><br/>", _color, name _p];
        } forEach BR_Leaderboard;
        if (!isNull _listCtrl) then { _listCtrl ctrlSetStructuredText parseText _text; };
        sleep 0.5;
    };
    // Hide during countdown (in sync with ready counter)
    waitUntil { missionNamespace getVariable ["BR_CountdownStarting", false] };
    if (!isNull _listCtrl) then { _listCtrl ctrlSetFade 1; _listCtrl ctrlCommit 1; };
    if (!isNull _hdrCtrl)  then { _hdrCtrl  ctrlSetFade 1; _hdrCtrl  ctrlCommit 1; };
    sleep 1.5;
    if (!isNull _listCtrl) then { _listCtrl ctrlShow false; };
    if (!isNull _hdrCtrl)  then { _hdrCtrl  ctrlShow false; };
};

// Throttle hint: appears once when player presses gas before race starts
[] spawn {
    waitUntil { !isNull objectParent player };
    private _ctrl = uiNamespace getVariable ["br_ctrl_throttlehint", controlNull];
    private _shown = false;
    private _countdownStarting = { missionNamespace getVariable ["BR_CountdownStarting", false] };
    while { (isNil "BR_Started" || !BR_Started) && !call _countdownStarting } do {
        if (!_shown && inputAction "CarForward" > 0 && BR_LockVehiclesBeforeStart) then {
            _shown = true;
            if (!isNull _ctrl) then {
                _ctrl ctrlSetText "[scroll] and select ""Ready to Race"", confirm with [space]";
                _ctrl ctrlSetFade 0;
                _ctrl ctrlCommit 0;
                _ctrl ctrlShow true;
            };
            [] spawn {
                sleep 6;
                private _c = uiNamespace getVariable ["br_ctrl_throttlehint", controlNull];
                if (!isNull _c) then {
                    _c ctrlSetFade 1;
                    _c ctrlCommit 0.5;
                    sleep 0.5;
                    _c ctrlShow false;
                };
            };
            sleep 3;
            _shown = false;
        };
        sleep 0.1;
    };
    if (!isNull _ctrl) then { _ctrl ctrlShow false; };
};
