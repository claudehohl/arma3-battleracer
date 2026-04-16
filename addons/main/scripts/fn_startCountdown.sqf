// ============================================================
// fn_startCountdown.sqf – Start countdown (from trigger)
// Aufruf: [] call BattleRacer_fnc_startCountdown
// ============================================================
if (!isServer) exitWith {};

// Rebuild leaderboard – all players are guaranteed to be connected now
BR_Leaderboard = [];
{ BR_Leaderboard pushBack [_x, 1, 0, -1, 0]; } forEach allPlayers;
publicVariable "BR_Leaderboard";

// Starting shot tanks: raise barrel (all objects whose variable name starts with "startschuss")
private _startTanks = vehicles select { toLower (vehicleVarName _x) regexMatch "^startschuss.*" };
{ gunner _x doWatch (_x modelToWorld [0, 100, 500]); } forEach _startTanks;

BR_CountdownStarting = true;
publicVariable "BR_CountdownStarting";
sleep 2;

{ [_x] remoteExec ["BattleRacer_fnc_showCountdown", 0]; sleep 1; } forEach [3, 2, 1];

[0] remoteExec ["BattleRacer_fnc_showCountdown", 0];

// Fire starting shot
{ _x fire ((weapons _x) select 0); } forEach _startTanks;

sleep 0.3;

BR_Started   = true;
BR_StartTime = serverTime;
publicVariable "BR_Started";
publicVariable "BR_StartTime";
