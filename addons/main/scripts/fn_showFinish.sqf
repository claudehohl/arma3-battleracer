// ============================================================
// fn_showFinish.sqf – Show finish screen
// ============================================================
if (!hasInterface) exitWith {};

[] spawn {
    // ── Debug: inject dummy results (remove before release) ──────
    if (false) then {
        private _names = ["Viper","Ghost","Reaper","Hawk","Nova","Titan","Blaze","Storm",
                          "Shadow","Echo","Raven","Fang","Ace","Cobra","Wolf","Lynx"];
        BR_Results = [];
        private _t = 21.975;
        {
            BR_Results pushBack [player, true, _t, _t / (4 + _forEachIndex * 0.3), _x];
            _t = _t + (5 + random 15);
        } forEach _names;
    };
    // ─────────────────────────────────────────────────────────────

    waitUntil { !isNil "BR_Results" && BR_Results isNotEqualTo [] };
    sleep 0.5;

    uiNamespace setVariable ["br_hudDone", true];
    ("BR_HUD" call BIS_fnc_rscLayer) cutText ["", "PLAIN", 0];

    private _finVeh = player getVariable ["br_finishVeh", objNull];
    if (!isNull _finVeh) then { deleteVehicle _finVeh; };

    createDialog "BR_FINISH";
    private _d = findDisplay 9002;
    if (isNull _d) exitWith { diag_log "[BattleRacer] Finish dialog not found"; };

    // ── Table header (separate controls, same X as data columns) ─
    private _headerLabels = ["PL", "PLAYER", "TOTAL TIME", "BEST LAP"];
    private _headerY = safeZoneY + 0.192 * safeZoneH;
    private _headerH = 0.024 * safeZoneH;
    private _headerColX = [0.350, 0.378, 0.510, 0.592];
    private _headerColW = [0.025, 0.125, 0.075, 0.068];
    {
        private _ci = _forEachIndex;
        private _hc = _d ctrlCreate ["RscText", -1];
        _hc ctrlSetPosition [safeZoneX + ((_headerColX select _ci) * safeZoneW), _headerY, (_headerColW select _ci) * safeZoneW, _headerH];
        _hc ctrlSetText _x;
        _hc ctrlSetTextColor [1, 0.84, 0, 0.85];
        _hc ctrlSetFont "PuristaBold";
        _hc ctrlCommit 0;
    } forEach _headerLabels;

    // ── Per-row color and font lookup ─────────────────────────
    // [r, g, b, a]
    private _posColors = [
        [1,    0.84, 0,    1],    // 1st – gold
        [0.78, 0.78, 0.78, 1],   // 2nd – silver
        [0.8,  0.5,  0.2,  1]    // 3rd – bronze
    ];
    private _colDefault = [0.91, 0.91, 0.91, 1];

    // ── Row layout constants ──────────────────────────────────
    private _rowH   = 0.028 * safeZoneH;
    private _startY = safeZoneY + 0.222 * safeZoneH;
    private _colX   = [0.350, 0.378, 0.510, 0.592]; // PL / NAME / TOTAL / BEST
    private _colW   = [0.025, 0.125, 0.075, 0.068];

    // ── Build rows ────────────────────────────────────────────
    private _rowIdx = 0;

    {
        private _p     = _x select 0;
        private _total = _x select 2;
        private _best  = _x select 3;
        private _pos   = _rowIdx + 1;
        private _isMe  = if (count _x >= 5) then { (_x select 4) == name player } else { _p == player };

        private _rowColor = if (_isMe) then {
            [1, 0.84, 0, 1]
        } else {
            if (_pos <= 3) then { _posColors select (_pos - 1) } else { _colDefault }
        };
        private _rowFont = ["RobotoCondensed", "PuristaBold"] select (_isMe || (_pos <= 3));

        private _totalStr = if (_total > 0) then { [_total] call BattleRacer_fnc_formatTime } else { "DNF" };
        private _bestStr  = if (_best  > 0) then { [_best]  call BattleRacer_fnc_formatTime } else { "--:--.---" };

        // Name: optional 5th element overrides name _p (used for dummy data)
        private _pName = if (count _x >= 5) then { _x select 4 } else { name _p };
        if (count _pName > 15) then { _pName = toString ((toArray _pName) select [0, 15]); };

        private _y = _startY + _rowIdx * _rowH;

        // Background rect
        private _bgColor = if (_isMe) then {
            [1, 0.84, 0, 0.07]
        } else {
            if (_rowIdx % 2 == 0) then { [1, 1, 1, 0.04] } else { [0, 0, 0, 0] }
        };

        private _bg = _d ctrlCreate ["RscText", -1];
        _bg ctrlSetPosition [safeZoneX + 0.35 * safeZoneW, _y, 0.30 * safeZoneW, _rowH];
        _bg ctrlSetBackgroundColor _bgColor;
        _bg ctrlCommit 0;

        // Column texts: PL, NAME, TOTAL TIME, BEST LAP
        private _colTexts = [format ["%1.", _pos], _pName, _totalStr, _bestStr];
        private _rowCtrls = [_bg];

        {
            private _ci = _forEachIndex;
            private _cx = safeZoneX + ((_colX select _ci) * safeZoneW);
            private _cw = (_colW select _ci) * safeZoneW;

            private _c = _d ctrlCreate ["RscText", -1];
            _c ctrlSetPosition [_cx, _y, _cw, _rowH];
            _c ctrlSetText (_colTexts select _ci);
            _c ctrlSetTextColor _rowColor;
            _c ctrlSetFont _rowFont;
            _c ctrlCommit 0;
            _rowCtrls pushBack _c;
        } forEach _colTexts;

        // Staggered fade-in
        { _x ctrlSetFade 1; _x ctrlCommit 0; } forEach _rowCtrls;
        [_rowCtrls, _rowIdx] spawn {
            params ["_ctrls", "_idx"];
            sleep (_idx * 0.12);
            { _x ctrlSetFade 0; _x ctrlCommit 0.35; } forEach _ctrls;
        };

        _rowIdx = _rowIdx + 1;
    } forEach BR_Results;
};
