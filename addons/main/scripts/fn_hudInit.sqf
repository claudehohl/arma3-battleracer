// ============================================================
// fn_hudInit.sqf – HUD initialisieren (Orchestrator)
// ============================================================
if (!hasInterface) exitWith {};
waitUntil { !isNull player };
waitUntil { !isNull findDisplay 46 };

player setVariable ["br_currentLap",   1,  false];
player setVariable ["br_currentGate",  0,  false];
player setVariable ["br_lapStartTime", -1, false];
player setVariable ["br_bestLapTime",  -1, false];

player allowDamage false;
[] call BattleRacer_fnc_playerProtection;
player addItem "ItemGPS";
player linkItem "ItemGPS";

// Show HUD + cache controls (uiNamespace outlives the mission: reset flag)
uiNamespace setVariable ["br_hudDone", false];
[] call BattleRacer_fnc_hudCreate;

// Watchdog: recreate the HUD if someone removed it (until finish screen)
[] spawn {
    while { !(uiNamespace getVariable ["br_hudDone", false]) } do {
        if (isNull (uiNamespace getVariable ["br_display", displayNull])) then {
            diag_log "[BattleRacer] HUD display lost – recreating";
            [] call BattleRacer_fnc_hudCreate;
        };
        sleep 0.5;
    };
};

// Start sub-systems
[] call BattleRacer_fnc_readySystem;
[] spawn { [] call BattleRacer_fnc_vehicleInit; };

// After race start: gate arrow + gate check + HUD loop
[] spawn {
    waitUntil { !isNil "BR_Started" && BR_Started };
    [] call BattleRacer_fnc_startGateArrow;
    [] spawn BattleRacer_fnc_checkGate;
    [] spawn BattleRacer_fnc_actionCameraLoop;

    [] spawn {
        while { BR_Started } do {
            [] call BattleRacer_fnc_drawHUD;
            sleep 0.5;
        };
        playMusic "";
    };
};
