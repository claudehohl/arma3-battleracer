// ============================================================
// fn_drawHUD.sqf – Update HUD contents
// ============================================================
BattleRacer_fnc_drawHUD = {
    if (!hasInterface) exitWith {};
    if (isNil "BR_Leaderboard") exitWith {};

    private _lapCtrl      = uiNamespace getVariable ["br_ctrl_lap",       controlNull];
    private _lapTotalCtrl = uiNamespace getVariable ["br_ctrl_lap_total", controlNull];
    private _listCtrl     = uiNamespace getVariable ["br_ctrl_list",      controlNull];
    private _deltaCtrl    = uiNamespace getVariable ["br_ctrl_delta",     controlNull];
    private _posCtrl      = uiNamespace getVariable ["br_ctrl_pos",       controlNull];
    private _posTotalCtrl = uiNamespace getVariable ["br_ctrl_pos_total", controlNull];

    if (isNull _lapCtrl) exitWith {};

    // Lap display
    private _curLap   = player getVariable ["br_currentLap", 1];
    private _totalLap = BR_TotalLaps;
    _lapCtrl ctrlSetText str _curLap;
    if (!isNull _lapTotalCtrl) then { _lapTotalCtrl ctrlSetText format ["/%1", _totalLap]; };

    // Leaderboard
    private _board = BR_Leaderboard;
    private _nl    = toString [10];
    private _text  = "";
    private _pos   = 1;

    {
        private _p    = _x select 0;
        private _lap  = _x select 1;
        private _best = _x select 3;

        private _pName = name _p;
        if (count _pName > 12) then { _pName = toString ((toArray _pName) select [0, 12]); };
        _pName = [_pName, 12] call BattleRacer_fnc_padRight;

        private _bestStr = if (_best > 0) then { [_best] call BattleRacer_fnc_formatTime } else { "--:--.---" };
        private _marker  = [" ", ">"] select (_p == player);

        _text = _text + format ["<t color='#ffffff'>%1%2. %3 L%4 [%5]</t><br/>",
            _marker, _pos, _pName, _lap, _bestStr];
        _pos = _pos + 1;
    } forEach _board;

    if (!isNull _listCtrl) then { _listCtrl ctrlSetStructuredText parseText _text; };

    // Position display
    if (!isNull _posCtrl) then {
        private _myIdx = _board findIf { (_x select 0) == player };
        private _myPos = if (_myIdx >= 0) then { str (_myIdx + 1) } else { "?" };
        _posCtrl ctrlSetText _myPos;
        if (!isNull _posTotalCtrl) then { _posTotalCtrl ctrlSetText format ["/%1", count _board]; };
    };

    // Delta to leader
    if (!isNull _deltaCtrl) then {
        private _myIdx = _board findIf { (_x select 0) == player };

        if (_myIdx == 0 || _myIdx == -1) then {
            _deltaCtrl ctrlSetText "LEADING";
            _deltaCtrl ctrlSetTextColor [0.2, 1, 0.3, 1];
            _deltaCtrl ctrlShow (count _board > 1);
        } else {
            private _leader  = _board select 0;
            private _myEntry = _board select _myIdx;

            private _leaderTotalGates = ((_leader  select 1) - 1) * count BR_Gates + (_leader  select 2);
            private _myTotalGates     = ((_myEntry select 1) - 1) * count BR_Gates + (_myEntry select 2);
            private _totalGateDiff    = _leaderTotalGates - _myTotalGates;

            private _diffStr = "";
            if (_totalGateDiff == 0) then {
                private _diff = abs ((_myEntry select 4) - (_leader select 4));
                _diffStr = format ["+%1", [_diff] call BattleRacer_fnc_formatTime];
            } else {
                private _avgTimePerGate = if (_leaderTotalGates > 0) then {
                    ((_leader select 4) - BR_StartTime) / _leaderTotalGates
                } else {
                    BR_SecondsPerGate
                };
                _diffStr = format ["+~%1s", round (_totalGateDiff * _avgTimePerGate)];
            };

            _deltaCtrl ctrlSetText format ["Gap: %1", _diffStr];
            _deltaCtrl ctrlSetTextColor [1, 0.3, 0.3, 1];
            _deltaCtrl ctrlShow true;
        };
    };
};
