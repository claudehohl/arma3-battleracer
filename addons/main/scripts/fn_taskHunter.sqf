// ============================================================
// fn_taskHunter.sqf – Assign AI hunter to target
// ============================================================

// Move a group's units into a new OPFOR group with dynamic simulation:
// the hunters sleep until a player comes within BR_DynSimDistance.
// (Dynamic simulation is per group, so the new group must get it again.)
BattleRacer_fnc_makeHunterGroup = {
    params ["_grp"];
    private _new = createGroup [east, true];
    (units _grp) joinSilent _new;
    _new enableDynamicSimulation true;
    _new
};

BattleRacer_fnc_taskHunter = {
    params ["_hunter", "_target"];
    if (!isServer) exitWith {};
    if (isNull _hunter || isNull _target) exitWith {};

    private _grp = group (driver _hunter);

    while { waypoints _grp isNotEqualTo [] } do { deleteWaypoint [_grp, 0]; };

    private _wp = _grp addWaypoint [getPos _target, 5];
    _wp setWaypointType "SAD";
    _wp setWaypointBehaviour "COMBAT";
    _wp setWaypointSpeed "FULL";
    _wp setWaypointCombatMode "RED";

    (driver _hunter) doTarget _target;
    { _x setUnitPos "UP"; } forEach units _grp;

    [_hunter, _target] spawn {
        params ["_h", "_t"];
        private _g = group (driver _h);

        while {
            alive _h && alive _t && !isNull _t && BR_Started &&
            ([BR_Leaderboard select 0 select 0] call BattleRacer_fnc_raceVehicle) == _t &&
            !(_t getVariable ["br_protected", false]) &&
            isNil { (BR_Leaderboard select 0 select 0) getVariable "br_airlift_protected" }
        } do {
            sleep BR_HunterUpdateDelay;

            while { waypoints _g isNotEqualTo [] } do { deleteWaypoint [_g, 0]; };

            private _wp2 = _g addWaypoint [getPos _t, 5];
            _wp2 setWaypointType "SAD";
            _wp2 setWaypointBehaviour "COMBAT";
            _wp2 setWaypointSpeed "FULL";
            _wp2 setWaypointCombatMode "RED";

            (driver _h) doTarget _t;
            { _x setUnitPos "UP"; } forEach units _g;
        };

        while { waypoints _g isNotEqualTo [] } do { deleteWaypoint [_g, 0]; };
        _g setCombatMode "BLUE";
        (driver _h) doTarget objNull;
    };
};
