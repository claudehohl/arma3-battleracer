// ============================================================
// fn_aiHunter.sqf – Send AI hunters after the leader
// ============================================================
if (!isServer) exitWith {};

waitUntil { !isNil "BattleRacer_fnc_taskHunter" };
waitUntil { !isNil "BR_HunterSkill" };

BR_CurrentTarget = objNull;

// Dynamic simulation: hunter groups sleep until a player comes within
// BR_DynSimDistance (set per group in BattleRacer_fnc_makeHunterGroup).
// Coef 1: the distance stays the same when the player moves.
enableDynamicSimulationSystem true;
"Group" setDynamicSimulationDistance BR_DynSimDistance;
"IsMoving" setDynamicSimulationDistanceCoef 1;

// Normalize all non-player units to BLUFOR so they don't fight each other before race start
private _normalizedGroups = [];
{
    if (!isPlayer _x) then {
        private _grp = group _x;
        if (side _grp != west && !(_grp in _normalizedGroups)) then {
            _normalizedGroups pushBack _grp;
            (units _grp) joinSilent createGroup [west, true];
        };
    };
} forEach allUnits;

// Freeze all AI units before race start
{
    if (!isPlayer _x) then {
        private _veh = if (!isNull objectParent _x) then { vehicle _x } else { _x };
        private _isAircraft = _veh isKindOf "Air";
        if (!_isAircraft) then { _x disableAI "PATH"; };
    };
} forEach allUnits;

// No AI simulation at all before race start: the hunters are not in play yet,
// so they cost no FPS on the way to the start. Not frozen: the starting shot
// tanks (they fire in the countdown) and the airlift helis (they fly to their
// hover position before the start). Objects whose simulation the mission maker
// switched off stay as they are.
private _keepAwake = vehicles select { toLower (vehicleVarName _x) regexMatch "^startschuss.*" };
{ _keepAwake append synchronizedObjects _x; } forEach allMissionObjects "BattleRacer_HeliAirliftModule";
private _frozen = [];
{
    if (!isPlayer _x) then {
        private _obj = if (!isNull objectParent _x) then { vehicle _x } else { _x };
        if (!(_obj in _frozen) && !(_obj in _keepAwake) && { simulationEnabled _obj }
            && { crew _obj findIf { isPlayer _x } < 0 }) then {
            _frozen pushBack _obj;
            { _x enableSimulationGlobal false; } forEach crew _obj;
            _obj enableSimulationGlobal false;
        };
    };
} forEach allUnits;

_frozen spawn {
    waitUntil { !isNil "BR_Started" && {BR_Started} };

    // Wake the AI frozen before the start; dynamic simulation takes over
    { { _x enableSimulationGlobal true; } forEach crew _x; _x enableSimulationGlobal true; } forEach _this;

    // Register hunters only after race start – HunterGroup modules have already
    // set br_groupPending by now and are automatically skipped here
    BR_HunterUnits = [];
    {
        if (!isPlayer _x) then {
            private _entry = if (!isNull objectParent _x) then { vehicle _x } else { _x };
            if !(_entry in BR_HunterUnits || _entry getVariable ["br_groupPending", false] || _entry getVariable ["br_noHunter", false]) then {
                BR_HunterUnits pushBack _entry;
            };
        };
    } forEach allUnits;

    {
        private _hunter = _x;
        if (!isNull _hunter) then {
            private _crew = crew _hunter;
            if (_crew isEqualTo []) then { _crew = [_hunter]; }; // infantry unit
            private _isAircraft = _hunter isKindOf "Air";
            {
                _x setSkill ["aimingAccuracy", BR_HunterSkill];
                _x setSkill ["courage", 1];
                _x setSkill BR_HunterSkill;
            } forEach _crew;
        };
    } forEach BR_HunterUnits;

    // Move active hunter groups to OPFOR (Zeus: red, attack target/INDEPENDENT)
    private _processedGroups = [];
    {
        private _crew = crew _x;
        if (_crew isEqualTo []) then { _crew = [_x]; };
        private _grp = group (_crew select 0);
        if (!isNull _grp && !(_grp in _processedGroups)) then {
            _processedGroups pushBack _grp;
            [_grp] call BattleRacer_fnc_makeHunterGroup;
        };
    } forEach BR_HunterUnits;

    // Only players wake sleeping hunters: no AI unit may trigger dynamic
    // simulation. Repeated in the loop for units created later.
    private _fnc_aiNoTrigger = {
        { if (!isPlayer _x && { canTriggerDynamicSimulation _x }) then { _x triggerDynamicSimulation false; }; } forEach allUnits;
    };
    call _fnc_aiNoTrigger;

    while { !isNil "BR_Started" && {BR_Started} } do {
        sleep BR_HunterCheckDelay;

        call _fnc_aiNoTrigger;

        // Aircraft: once a player has come near, keep them awake for good –
        // else a heli that chases the leader away from all players falls
        // asleep again and hangs in the air
        {
            if (!isNull _x && { alive _x && { _x isKindOf "Air" } }) then {
                private _grp = group (driver _x);
                if (dynamicSimulationEnabled _grp) then {
                    private _h = _x;
                    if (allPlayers findIf { _x distance _h < BR_DynSimDistance } >= 0) then {
                        _grp enableDynamicSimulation false;
                    };
                };
            };
        } forEach BR_HunterUnits;

        // Target detection first, so BR_CurrentTarget is up to date
        // before the protection block decides which vehicles to protect
        if (count BR_Leaderboard > 0) then {
            private _leaderEntry  = BR_Leaderboard select 0;
            private _leaderPlayer = _leaderEntry select 0;
            private _leaderScore  = (_leaderEntry select 1) * 1000 + (_leaderEntry select 2);

            private _secondScore = if (count BR_Leaderboard > 1) then {
                private _e = BR_Leaderboard select 1;
                (_e select 1) * 1000 + (_e select 2)
            } else { 0 };

            // Switch hunter target to current leader's vehicle
            if (_leaderScore - _secondScore >= BR_LeadBuffer) then {
                // Airlift protection: don't attack leader while waiting for pickup
                private _protectedSince = _leaderPlayer getVariable ["br_airlift_protected", -1];
                private _isProtected = _protectedSince > 0 && { (serverTime - _protectedSince) < 180 };

                if (_isProtected) then {
                    // Leader is being airlifted – release target
                    if (!isNull BR_CurrentTarget) then {
                        [BR_CurrentTarget, true] remoteExec ["BattleRacer_fnc_setVehProtection", 0];
                        BR_CurrentTarget = objNull;
                    };
                } else {
                    // Target: the leader's vehicle, or the leader himself when on foot
                    private _leaderVeh = [_leaderPlayer] call BattleRacer_fnc_raceVehicle;
                    if (_leaderVeh getVariable ["br_protected", false]) then {
                        // Grace time after respawn / intercepted hit – release target
                        if (!isNull BR_CurrentTarget) then {
                            [BR_CurrentTarget, true] remoteExec ["BattleRacer_fnc_setVehProtection", 0];
                            BR_CurrentTarget = objNull;
                        };
                    } else { if (!isNull _leaderVeh && _leaderVeh != BR_CurrentTarget) then {

                        if (!isNull BR_CurrentTarget) then {
                            [BR_CurrentTarget, true] remoteExec ["BattleRacer_fnc_setVehProtection", 0];
                        };

                        BR_CurrentTarget = _leaderVeh;
                        [BR_CurrentTarget, false] remoteExec ["BattleRacer_fnc_setVehProtection", 0];

                        {
                            if (!isNull _x && alive _x) then {
                                [_x, BR_CurrentTarget] call BattleRacer_fnc_taskHunter;
                            };
                        } forEach BR_HunterUnits;

                        [name _leaderPlayer] remoteExec ["BattleRacer_fnc_showHunterAlert", 0];
                    }};
                };
            } else {
                // Lead buffer not met – release target
                if (!isNull BR_CurrentTarget) then {
                    [BR_CurrentTarget, true] remoteExec ["BattleRacer_fnc_setVehProtection", 0];
                    BR_CurrentTarget = objNull;
                };
            };
        };

        // Make all player vehicles invulnerable (except the current target)
        // Runs AFTER target detection, so BR_CurrentTarget is already up to date
        if (BR_VehiclesInvulnerable) then {
            {
                private _veh = [_x] call BattleRacer_fnc_raceVehicle;
                if (_veh != _x && _veh != BR_CurrentTarget) then {
                    [_veh, true] remoteExec ["BattleRacer_fnc_setVehProtection", 0];
                };
            } forEach allPlayers;
        };
    };

    if (!isNull BR_CurrentTarget) then {
        [BR_CurrentTarget, true] remoteExec ["BattleRacer_fnc_setVehProtection", 0];
        BR_CurrentTarget = objNull;
    };

    // Remove protection from all player vehicles
    {
        private _veh = [_x] call BattleRacer_fnc_raceVehicle;
        if (_veh != _x) then {
            [_veh, false] remoteExec ["BattleRacer_fnc_setVehProtection", 0];
        };
    } forEach allPlayers;

    // Stop all hunters and revoke fire orders
    {
        if (!isNull _x && alive _x) then {
            private _grp = group (driver _x);
            while { waypoints _grp isNotEqualTo [] } do { deleteWaypoint [_grp, 0]; };
            _grp setCombatMode "BLUE";
            { _x doTarget objNull; } forEach crew _x;
        };
    } forEach BR_HunterUnits;
};
