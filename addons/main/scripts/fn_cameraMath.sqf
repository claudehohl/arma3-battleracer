// ============================================================
// fn_cameraMath.sqf – Camera math helpers
// Loaded via call compile from fn_moduleInit.sqf (analog to fn_formatTime).
// ============================================================

// Spherical linear interpolation between two unit vectors.
// Returns _v0 if the angle is below the small-angle threshold (avoids div-by-zero
// at sin θ ≈ 0). Falls back gracefully when inputs are nearly parallel.
//
// Params: [_v0, _v1, _t] – _t in [0,1]
// Returns: interpolated unit vector
BattleRacer_fnc_slerp = {
    params ["_v0", "_v1", "_t"];
    private _cos   = (_v0 vectorDotProduct _v1) max -1 min 1;
    private _theta = acos _cos;
    if (_theta < 0.001) exitWith { _v1 };
    private _sinT = sin _theta;
    private _w0   = sin((1 - _t) * _theta) / _sinT;
    private _w1   = sin(_t * _theta) / _sinT;
    vectorNormalized [
        _w0 * (_v0 select 0) + _w1 * (_v1 select 0),
        _w0 * (_v0 select 1) + _w1 * (_v1 select 1),
        _w0 * (_v0 select 2) + _w1 * (_v1 select 2)
    ]
};

// SLERP from an arbitrary up vector back to world-up [0,0,1].
// Optimised: target is constant, so _w1 only contributes to Z.
// Used by camera outros that smoothly remove accumulated bank/tilt.
//
// Params: [_upFrom, _t]
// Returns: interpolated up vector
BattleRacer_fnc_slerpToWorldUp = {
    params ["_upFrom", "_t"];
    private _cos   = (_upFrom vectorDotProduct [0,0,1]) max -1 min 1;
    private _theta = acos _cos;
    if (_theta < 0.001) exitWith { [0,0,1] };
    private _sinT = sin _theta;
    private _w0   = sin((1 - _t) * _theta) / _sinT;
    private _w1   = sin(_t * _theta) / _sinT;
    vectorNormalized [
        _w0 * (_upFrom select 0),
        _w0 * (_upFrom select 1),
        _w0 * (_upFrom select 2) + _w1
    ]
};

// Ease-out quadratic: starts fast, decelerates to a stop. Good for camera
// arrivals where the rest position should feel "settled".
// f(0)=0, f(1)=1, f'(1)=0
BattleRacer_fnc_easeOutQuad = {
    params ["_t"];
    1 - (1 - _t) * (1 - _t)
};

// Ease-in quadratic: starts slow, accelerates. Good for outros that should
// linger before snapping back to live view.
// f(0)=0, f(1)=1, f'(0)=0
BattleRacer_fnc_easeInQuad = {
    params ["_t"];
    _t * _t
};

// Compute bank angle (roll around look axis) of an up vector.
// Returns degrees: 0 = upright, positive = clockwise roll.
//
// Params: [_upVec, _lookDir]
// Returns: bank angle in degrees
BattleRacer_fnc_bankAngle = {
    params ["_upVec", "_lookDir"];
    private _dot0      = [0,0,1] vectorDotProduct _lookDir;
    private _uprightUp = vectorNormalized ([0,0,1] vectorDiff (_lookDir vectorMultiply _dot0));
    private _right     = _lookDir vectorCrossProduct _uprightUp;
    (_upVec vectorDotProduct _right) atan2 (_upVec vectorDotProduct _uprightUp)
};

// Construct an up vector from a look direction and a bank angle (degrees).
// bank = 0 → upright, positive → clockwise roll.
//
// Params: [_lookDir, _bankDeg]
// Returns: up vector (unit)
BattleRacer_fnc_upFromBank = {
    params ["_lookDir", "_bankDeg"];
    private _dot0      = [0,0,1] vectorDotProduct _lookDir;
    private _uprightUp = vectorNormalized ([0,0,1] vectorDiff (_lookDir vectorMultiply _dot0));
    private _right     = _lookDir vectorCrossProduct _uprightUp;
    vectorNormalized ((_uprightUp vectorMultiply (cos _bankDeg)) vectorAdd (_right vectorMultiply (sin _bankDeg)))
};

// Linear interpolation between two 3D vectors.
//
// Params: [_a, _b, _t]
BattleRacer_fnc_lerpVec3 = {
    params ["_a", "_b", "_t"];
    private _u = 1 - _t;
    [
        (_a select 0) * _u + (_b select 0) * _t,
        (_a select 1) * _u + (_b select 1) * _t,
        (_a select 2) * _u + (_b select 2) * _t
    ]
};
