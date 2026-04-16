// ============================================================
// fn_showLapBanner.sqf
// ============================================================
BattleRacer_fnc_showLapBanner = {
    params ["_lap", "_lapTime"];
    if (!hasInterface) exitWith {};

    private _timeStr = [_lapTime] call BattleRacer_fnc_formatTime;
    private _ctrl    = uiNamespace getVariable ["br_ctrl_lapbanner", controlNull];
    if (isNull _ctrl) exitWith {};

    private _targetX = safeZoneX + 0.27 * safeZoneW;
    private _startX  = safeZoneX + safeZoneW;
    private _exitX   = safeZoneX - 0.46 * safeZoneW;
    private _y = safeZoneY + 0.34 * safeZoneH;
    private _w = 0.46 * safeZoneW;
    private _h = 0.14 * safeZoneH;

    private _isFinalLap = _lap >= BR_TotalLaps;
    if (_isFinalLap) then {
        _ctrl ctrlSetText "FINAL LAP";
    } else {
        _ctrl ctrlSetText format ["LAP %1", _lap];
    };
    _ctrl ctrlSetTextColor [1, 1, 1, 1];

    // Background: expand from thin line at center → full band
    private _bg = uiNamespace getVariable ["br_ctrl_lapbannerbg", controlNull];
    if (!isNull _bg) then {
        _bg ctrlShow true;
        _bg ctrlSetPosition [safeZoneX, safeZoneY + 0.41 * safeZoneH, safeZoneW, 0.001];
        _bg ctrlSetFade 0;
        _bg ctrlCommit 0;
        _bg ctrlSetPosition [safeZoneX, safeZoneY + 0.326 * safeZoneH, safeZoneW, 0.168 * safeZoneH];
        _bg ctrlCommit 0.2;
    };

    // Show first, then set position and animate
    _ctrl ctrlShow true;
    _ctrl ctrlSetPosition [_startX, _y, _w, _h];
    _ctrl ctrlSetFade 0;
    _ctrl ctrlCommit 0;

    // Slide in
    _ctrl ctrlSetPosition [_targetX, _y, _w, _h];
    _ctrl ctrlCommit 0.2;

    [_ctrl, _targetX, _exitX, _y, _w, _h, _isFinalLap] spawn {
        params ["_c", "_tx", "_ex", "_cy", "_cw", "_ch", "_final"];

        // Final lap: fade text from white to yellow over 1.5s
        if (_final) then {
            private _colorSteps = 30;
            private _colorDt = 0.05; // 30 * 0.05 = 1.5s
            for "_i" from 1 to _colorSteps do {
                private _t = _i / _colorSteps;
                _c ctrlSetTextColor [1, 1, 1 - _t, 1];
                sleep _colorDt;
            };
            sleep 1.5; // remaining hold (0.2 slide-in + 1.5 fade + 1.5 hold = 3.2s)
        } else {
            sleep 3.2;  // 0.2 slide-in + 3.0 hold
        };

        // Fade background out (0.5s) — starts simultaneously with text slide-out
        private _bg = uiNamespace getVariable ["br_ctrl_lapbannerbg", controlNull];
        if (!isNull _bg) then {
            _bg ctrlSetFade 1;
            _bg ctrlCommit 0.5;
        };

        // Quadratic ease-in slide out to left (slow start, fast end)
        private _steps = 10;
        private _dt = 0.02;
        for "_i" from 1 to _steps do {
            private _t = _i / _steps;
            private _x = _tx + (_ex - _tx) * _t * _t;
            _c ctrlSetPosition [_x, _cy, _cw, _ch];
            _c ctrlCommit _dt;
            sleep _dt;
        };

        _c ctrlShow false;
        // Reset position and color for next use
        _c ctrlSetPosition [_tx, _cy, _cw, _ch];
        _c ctrlSetFade 0;
        _c ctrlSetTextColor [1, 1, 1, 1];
        _c ctrlCommit 0;

        // Wait remaining background fade (0.5s − ~0.2s text-slide = 0.3s)
        sleep 0.3;
        if (!isNull _bg) then {
            _bg ctrlShow false;
            _bg ctrlSetPosition [safeZoneX, safeZoneY + 0.326 * safeZoneH, safeZoneW, 0.168 * safeZoneH];
            _bg ctrlSetFade 0;
            _bg ctrlCommit 0;
        };
    };
};

BattleRacer_fnc_showNewBestLap = {
    if (!hasInterface) exitWith {};

    private _ctrl = uiNamespace getVariable ["br_ctrl_bestlap", controlNull];
    if (isNull _ctrl) exitWith {};

    _ctrl ctrlSetText "BEST LAP!";

    // Reset
    _ctrl ctrlSetFontHeight (0.01975 * safeZoneH);
    _ctrl ctrlSetFade 1;
    _ctrl ctrlCommit 0;
    _ctrl ctrlShow true;

    // FadeIn 0.3s
    _ctrl ctrlSetFade 0;
    _ctrl ctrlCommit 0.3;

    [_ctrl] spawn {
        params ["_c"];
        sleep 0.3;

        sleep 2.5;

        // FadeOut
        _c ctrlSetFade 1;
        _c ctrlCommit 0.5;
        sleep 0.5;
        _c ctrlShow false;
        _c ctrlSetFade 0;
        _c ctrlCommit 0;
    };
};
