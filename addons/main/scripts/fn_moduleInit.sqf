// ============================================================
// fn_moduleInit.sqf – BattleRacer: Initialize module
// Reads editor attributes, sets BR_ variables, starts everything
// ============================================================
params ["_logic", "_units", "_activated"];

// Configurable via Eden module
BR_TotalLaps                = _logic getVariable ["BR_TotalLaps",                3];
BR_ReverseGates             = _logic getVariable ["BR_ReverseGates",             false];
BR_ShowGateLight            = _logic getVariable ["BR_ShowGateLight",            true];
BR_ShowTrackOnMap           = _logic getVariable ["BR_ShowTrackOnMap",           true];  // false: map markers hidden until race start
BR_HideUIUntilEnabled       = _logic getVariable ["BR_HideUIUntilEnabled",       false]; // true: HUD + ready action wait for BR_ShowUI = true
BR_SyncSystemTime           = _logic getVariable ["BR_SyncSystemTime",           true];
BR_LockVehiclesBeforeStart  = _logic getVariable ["BR_LockVehiclesBeforeStart",  true];
BR_VehiclesInvulnerable     = _logic getVariable ["BR_VehiclesInvulnerable",     true];
BR_GraceTime                = _logic getVariable ["BR_GraceTime",                20];    // seconds of protection after a vehicle respawn or a shot-down on foot
BR_AmmoRefill               = _logic getVariable ["BR_AmmoRefill",               false];
BR_SmokeHunted              = _logic getVariable ["BR_SmokeHunted",              false];
BR_SmokeDust                = _logic getVariable ["BR_SmokeDust",                false];
BR_ViewDistance             = _logic getVariable ["BR_ViewDistance",             4000];
BR_ObjectViewDistance       = _logic getVariable ["BR_ObjectViewDistance",       3000];

// Constants
BR_HunterSkill       = 1.0;   // 0: easy, 1: hard
BR_LeadBuffer        = 0;     // how many gates lead before hunters hunt
BR_HunterCheckDelay  = 5;     // how often to check for leader (seconds)
BR_HunterUpdateDelay = 3;     // how often to retarget (seconds)
BR_FinishTimeout     = 90;    // seconds after all players are marked finished
BR_SecondsPerGate    = 8;     // estimated seconds between gates (used for gap-calculation in the HUD)
BR_Gates             = [];    // Array needed for the gates
BR_AmmoRefillDelay   = 10;    // seconds after a shot/throw until magazines are refilled
BR_DynSimDistance    = 1000;  // hunters sleep until a player comes this near (m); aircraft then stay awake
BR_HitsLethal        = 20;    // hits on a hunted player on foot (or his ski carrier) that count as shot down
BR_UIFadeInTime      = 2;     // seconds the HUD takes to fade in when Zeus enables it (BR_ShowUI)

// UI gate: Zeus sets BR_ShowUI = true in the debug console. Whichever machine
// sees it first (local, server or global exec) broadcasts it to all, JIP
// included. Never set BR_ShowUI here: it would overwrite the value a JIP
// client already received.
if (BR_HideUIUntilEnabled) then {
    [] spawn {
        waitUntil { sleep 0.5; missionNamespace getVariable ["BR_ShowUI", false] isEqualTo true };
        publicVariable "BR_ShowUI";
    };
};

// Side relations: hunters (OPFOR) attack target (INDEPENDENT)
// Players (BLUFOR) and hunters are mutually friendly
// Players (BLUFOR) and target (INDEPENDENT) are mutually friendly (e.g. start-shot tank)
east       setFriend [west,       1];  // hunters don't attack players
east       setFriend [resistance, 0];  // hunters attack target
west       setFriend [east,       1];  // players don't auto-attack hunters
west       setFriend [resistance, 1];  // players don't attack resistance (e.g. start-shot tank)
resistance setFriend [east,       0];  // target enemy to hunters
resistance setFriend [west,       1];  // resistance friendly to players

// Auto-detect gates: gate_01, gate_02, ...
private _i = 1;
private _varName = "gate_01";
while { !isNil _varName } do {
    BR_Gates pushBack (missionNamespace getVariable _varName);
    _i = _i + 1;
    _varName = if (_i < 10) then { format ["gate_0%1", _i] } else { format ["gate_%1", _i] };
};

if (BR_ReverseGates) then { reverse BR_Gates; };

// Detect gate partners: gate_partner_01, gate_partner_02, ... (paired gate, e.g. buoy pairs)
BR_GatePartners = [];
{
    private _idx = _forEachIndex + 1;
    private _pName = if (_idx < 10) then { format ["gate_partner_0%1", _idx] } else { format ["gate_partner_%1", _idx] };
    private _partner = if (isNil _pName) then { objNull } else { missionNamespace getVariable _pName };
    BR_GatePartners pushBack _partner;
} forEach BR_Gates;

// Set circle gates to inactive color (blue)
{ if (typeOf _x == "Sign_Circle_F") then { _x setObjectTextureGlobal [0, "#(argb,8,8,3)color(0,0.3,1,0.8,ca)"]; }; } forEach BR_Gates;

// Broadcast to all machines
publicVariable "BR_TotalLaps";
publicVariable "BR_ShowGateLight";
publicVariable "BR_HunterSkill";
publicVariable "BR_LeadBuffer";
publicVariable "BR_HunterCheckDelay";
publicVariable "BR_HunterUpdateDelay";
publicVariable "BR_FinishTimeout";
publicVariable "BR_SecondsPerGate";
publicVariable "BR_Gates";
publicVariable "BR_GatePartners";
publicVariable "BR_LockVehiclesBeforeStart";
publicVariable "BR_GraceTime";
publicVariable "BR_AmmoRefill";
publicVariable "BR_SmokeHunted";
publicVariable "BR_SmokeDust";
publicVariable "BR_AmmoRefillDelay";
publicVariable "BR_HitsLethal";
publicVariable "BR_VehiclesInvulnerable";
publicVariable "BR_ViewDistance";
publicVariable "BR_ObjectViewDistance";

// Apply view distances on every machine (module is isGlobal=1)
setViewDistance BR_ViewDistance;
setObjectViewDistance BR_ObjectViewDistance;

// These files define multiple functions per file or use
// self-assignment – therefore call compile instead of CfgFunctions.
call compile preprocessFileLineNumbers "\z\battleracer\addons\main\scripts\fn_formatTime.sqf";
call compile preprocessFileLineNumbers "\z\battleracer\addons\main\scripts\fn_cameraMath.sqf";
call compile preprocessFileLineNumbers "\z\battleracer\addons\main\scripts\fn_showLapBanner.sqf";
call compile preprocessFileLineNumbers "\z\battleracer\addons\main\scripts\fn_drawGateArrow.sqf";
call compile preprocessFileLineNumbers "\z\battleracer\addons\main\scripts\fn_drawHUD.sqf";
call compile preprocessFileLineNumbers "\z\battleracer\addons\main\scripts\fn_activateGate.sqf";

// Invisible helper vehicles of ski mods: a player inside counts as on foot
// (RIP - Skis moves the skier into a carrier while the weapon is raised)
BR_OnFootCarrierTypes = ["RIP_SKI_Carrier"];

// The object hunters attack for a player: his vehicle, or himself when on foot
BattleRacer_fnc_raceVehicle = {
    params ["_u"];
    private _v = objectParent _u;
    [_v, _u] select (isNull _v || { BR_OnFootCarrierTypes findIf { _v isKindOf _x } >= 0 })
};

// Server: count hits on a skier's hit proxy (fn_playerProtection).
// HitPart fires on the shooter's machine, and the hunters are AI on the
// server – so the EH goes on there, and each hit is sent to the skier.
BattleRacer_fnc_registerHitProxy = {
    params [["_proxy", objNull, [objNull]]];
    if (!isServer || isNull _proxy) exitWith {};
    _proxy addEventHandler ["HitPart", {
        ((_this select 0) select 0) params ["_proxy", "_shooter"];
        // Only hunters count, never another racer
        if (isPlayer _shooter || { isPlayer effectiveCommander _shooter }) exitWith {};
        private _u = _proxy getVariable ["br_proxyUnit", objNull];
        if (!isNull _u) then { [] remoteExec ["BattleRacer_fnc_playerHit", _u]; };
    }];
};

// Vehicles: allowDamage directly. Players: only flag them as hunted –
// the player's own client sets allowDamage (fn_playerProtection), because
// ski mods switch damage on and off on their own.
BattleRacer_fnc_setVehProtection = {
    params ["_veh", "_protect"];
    if (isNull _veh) exitWith {};
    // Local flag on every machine: read by fn_playerProtection and fn_racerSmoke
    _veh setVariable ["br_hunted", !_protect];
    if (_veh isKindOf "CAManBase") exitWith {};
    _veh allowDamage (!_protect);
};

// Create map markers
private _trackMarkers = [];   // all gate and arrow markers (hidden until race start if !BR_ShowTrackOnMap)
{
    private _gate    = _x;
    private _idx     = _forEachIndex;
    private _partner = BR_GatePartners select _idx;
    private _isLast  = (_idx == count BR_Gates - 1);
    private _mName   = format ["br_gate_marker_%1", _idx];

    // Paired gate: marker at midpoint between both objects
    private _mPos = if (!isNull _partner) then {
        private _a = getPos _gate; private _b = getPos _partner;
        [((_a select 0) + (_b select 0)) / 2, ((_a select 1) + (_b select 1)) / 2]
    } else { getPos _gate };

    createMarkerLocal [_mName, _mPos];

    if (_isLast) then {
        _mName setMarkerTypeLocal  "mil_end";
        _mName setMarkerColorLocal "ColorGreen";
        _mName setMarkerTextLocal  "FINISH";
    } else { if (_idx == 0) then {
        _mName setMarkerTypeLocal  "mil_start";
        _mName setMarkerColorLocal "ColorGreen";
        _mName setMarkerTextLocal  "START";
    } else {
        _mName setMarkerTypeLocal  "mil_dot";
        _mName setMarkerColorLocal "ColorYellow";
        _mName setMarkerTextLocal  format ["T%1", _idx + 1];
    }};
    _mName setMarkerSizeLocal [0.5, 0.5];
    _trackMarkers pushBack _mName;
} forEach BR_Gates;

// Track arrows
// Helper: gate midpoint (accounts for paired gates)
private _gateMidpoint = {
    params ["_idx"];
    private _g = BR_Gates select _idx;
    private _p = BR_GatePartners select _idx;
    if (!isNull _p) then {
        private _a = getPos _g; private _b = getPos _p;
        [((_a select 0) + (_b select 0)) / 2, ((_a select 1) + (_b select 1)) / 2, ((_a select 2) + (_b select 2)) / 2]
    } else { getPos _g }
};
for "_i" from 1 to (count BR_Gates - 2) do {
    private _mLine = format ["br_track_line_%1", _i];
    private _posA = _i call _gateMidpoint;
    private _posB = (_i + 1) call _gateMidpoint;
    createMarkerLocal [_mLine, _posA];
    _mLine setMarkerTypeLocal  "mil_arrow2";
    _mLine setMarkerColorLocal "ColorOrange";
    _mLine setMarkerSizeLocal  [0.4, 0.4];
    _mLine setMarkerDirLocal (_posA getDir _posB);
    _trackMarkers pushBack _mLine;
};

// Surprise race: hide the track on the map until the race starts
// (JIP after the start: BR_Started is already true, markers show at once)
if (!BR_ShowTrackOnMap) then {
    { _x setMarkerAlphaLocal 0; } forEach _trackMarkers;
    _trackMarkers spawn {
        waitUntil { !isNil "BR_Started" && { BR_Started } };
        { _x setMarkerAlphaLocal 1; } forEach _this;
    };
};

// Sync game time to server system time
if (isServer && BR_SyncSystemTime) then {
    private _t = systemTime; // [year, month, day, hour, minute, second]
    setDate [_t select 0, _t select 1, _t select 2, _t select 3, _t select 4];
};

// Server logic
if (isServer) then {
    call compile preprocessFileLineNumbers "\z\battleracer\addons\main\scripts\fn_serverInit.sqf";
    call compile preprocessFileLineNumbers "\z\battleracer\addons\main\scripts\fn_taskHunter.sqf";
    [] execVM "\z\battleracer\addons\main\scripts\fn_aiHunter.sqf";
};

// Client logic
if (hasInterface) then {
    waitUntil { !isNull player };
    [] execVM "\z\battleracer\addons\main\scripts\fn_hudInit.sqf";
};
