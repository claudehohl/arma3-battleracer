// ============================================================
// fn_markAsTarget.sqf – Set sides: all BLUFOR, leader INDEPENDENT
// Called on server whenever the leaderboard changes.
// ============================================================
if (!isServer) exitWith {};

// Reset everyone to BLUFOR
{
    if (isPlayer _x && side _x != west) then {
        [_x] joinSilent createGroup [west, true];
    };
} forEach allPlayers;

// Leader → INDEPENDENT (so hunters attack them)
if (count BR_Leaderboard > 0) then {
    private _leader = (BR_Leaderboard select 0) select 0;
    if (isPlayer _leader) then {
        [_leader] joinSilent createGroup [resistance, true];
    };
};
