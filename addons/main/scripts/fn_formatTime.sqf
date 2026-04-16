// ============================================================
// fn_formatTime.sqf – Seconds → "MM:SS.mmm"
// ============================================================
BattleRacer_fnc_formatTime = {
    params ["_t"];
    if (_t < 0) exitWith { "--:--.---" };
    private _m  = floor (_t / 60);
    private _s  = floor (_t mod 60);
    private _ms = floor ((_t - floor _t) * 1000);
    format ["%1:%2.%3",
        [_m,  2] call BattleRacer_fnc_padZero,
        [_s,  2] call BattleRacer_fnc_padZero,
        [_ms, 3] call BattleRacer_fnc_padZero
    ]
};

BattleRacer_fnc_padZero = {
    params ["_num", "_digits"];
    private _str = str (round _num);
    while { count _str < _digits } do { _str = "0" + _str; };
    _str
};

BattleRacer_fnc_padRight = {
    params ["_str", "_width"];
    while { count _str < _width } do { _str = _str + " "; };
    _str
};
