// ============================================================
// fn_moduleHunterGroup.sqf – Activate hunter group from a specific lap
// Sync module with vehicles/units; parameter: BR_HG_FromLap
// ============================================================
if (!isServer) exitWith {};

params ["_module"];

waitUntil { !isNil "BR_HunterSkill" };

private _fromLap    = _module getVariable ["BR_HG_FromLap",        2];
private _hideUntil  = _module getVariable ["BR_HG_HideUntilActive", false];

// Register synchronized objects as hunter group (crews as vehicle, infantry directly)
private _hunters = [];
{
    if (!isPlayer _x) then {
        private _entry = if (!isNull objectParent _x) then { vehicle _x } else { _x };
        if !(_entry in _hunters) then { _hunters pushBack _entry; };
    };
} forEach synchronizedObjects _module;

// Mark hunters as "pending" – fn_aiHunter.sqf skips these when building BR_HunterUnits
{ _x setVariable ["br_groupPending", true]; } forEach _hunters;

// Hide immediately if configured
if (_hideUntil) then { { _x hideObjectGlobal true; } forEach _hunters; };

// Wait until race is running (so the starting shot can fire normally)
waitUntil { !isNil "BR_Started" && {BR_Started} };

// Freeze only after race start (and optionally hide)
{
    private _h = _x;
    private _crew = if (crew _h isEqualTo []) then { [_h] } else { crew _h };
    private _isAircraft = _h isKindOf "Air";
    {
        _x setSkill ["aimingAccuracy", BR_HunterSkill];
        _x setSkill ["courage", 1];
        _x setSkill BR_HunterSkill;
        if (!_isAircraft) then { _x disableAI "PATH"; };
    } forEach _crew;
    (group (driver _h)) setCombatMode "BLUE";
    // Sleep like the active hunters until a player comes near (BR_DynSimDistance)
    (group (driver _h)) enableDynamicSimulation true;
} forEach _hunters;

// Wait until leader reaches the target lap
waitUntil {
    sleep 2;
    if (isNil "BR_Leaderboard" || { count BR_Leaderboard == 0 }) exitWith { false };
    (BR_Leaderboard select 0 select 1) >= _fromLap
};

// Remove pending flag, optionally unhide, enable AI abilities and hook hunters into loop
private _leaderProtected = if (count BR_Leaderboard > 0) then {
    !isNil { (BR_Leaderboard select 0 select 0) getVariable "br_airlift_protected" }
} else { false };

{
    if (_hideUntil) then { _x hideObjectGlobal false; };
    _x setVariable ["br_groupPending", nil];

    // Move to OPFOR so they engage targets
    private _crew = if (crew _x isEqualTo []) then { [_x] } else { crew _x };
    private _grp = group (_crew select 0);
    [_grp] call BattleRacer_fnc_makeHunterGroup;

    if (!(_x in BR_HunterUnits)) then { BR_HunterUnits pushBack _x; };
    if (!isNull BR_CurrentTarget && alive _x && !_leaderProtected) then {
        [_x, BR_CurrentTarget] call BattleRacer_fnc_taskHunter;
    };
} forEach _hunters;
