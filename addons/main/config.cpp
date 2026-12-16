// ============================================================
// config.cpp – BattleRacer Mod
// ============================================================

#include "scripts\gui\battleracer_hud.hpp"

class CfgPatches {
    class BattleRacer_battleracer {
        name        = "BattleRacer";
        units[]     = {"BattleRacer_ConfigModule", "BattleRacer_ActionCamera", "BattleRacer_HunterGroupModule", "BattleRacer_HeliAirliftModule", "BattleRacer_ExplodeModule", "BattleRacer_LetItFallModule", "BattleRacer_HitProxy"};
        weapons[]   = {};
        requiredVersion = 2.08;
        requiredAddons[] = {"A3_Modules_F"};
    };
};

class CfgFactionClasses {
    class NO_CATEGORY;
    class BattleRacer : NO_CATEGORY {
        displayName = "BattleRacer";
    };
};

class CfgVehicles {
    class Logic;
    class NonStrategic;
    class Module_F : Logic {
        class AttributesBase {
            class Edit;
            class Checkbox;
            class Combo;
            class ModuleDescription;
        };
        class ModuleDescription {};
    };

    class BattleRacer_ConfigModule : Module_F {
        scope        = 2;
        displayName  = "BattleRacer Config";
        category     = "BattleRacer";
        function     = "BattleRacer_fnc_moduleInit";
        isGlobal     = 1;
        isTriggerActivated = 0;

        class Attributes : AttributesBase {

            class BR_TotalLaps : Edit {
                property     = "BR_TotalLaps";
                displayName  = "Number of Laps";
                tooltip      = "How many laps players must complete";
                defaultValue = "3";
                typeName     = "NUMBER";
            };

            class BR_ReverseGates : Checkbox {
                property     = "BR_ReverseGates";
                displayName  = "Reverse Gate Order";
                tooltip      = "If checked, gates are driven in reverse order (gate_XX down to gate_01)";
                defaultValue = "false";
                typeName     = "BOOL";
            };

            class BR_ShowGateLight : Checkbox {
                property     = "BR_ShowGateLight";
                displayName  = "Mark next gate with light";
                tooltip      = "If checked, a white light beam marks the next gate to drive through";
                defaultValue = "true";
                typeName     = "BOOL";
            };

            class BR_ShowTrackOnMap : Checkbox {
                property     = "BR_ShowTrackOnMap";
                displayName  = "Show track on map before start";
                tooltip      = "If unchecked, gate and arrow markers are hidden on the map until the race starts (surprise race).";
                defaultValue = "true";
                typeName     = "BOOL";
            };

            class BR_HideUIUntilEnabled : Checkbox {
                property     = "BR_HideUIUntilEnabled";
                displayName  = "Hide race UI until Zeus enables it";
                tooltip      = "If checked, the race HUD and the 'Ready to Race' action stay hidden until BR_ShowUI is set to true (e.g. in the debug console as Zeus; any exec button works). Then the HUD fades in for all players.";
                defaultValue = "false";
                typeName     = "BOOL";
            };

            class BR_SyncSystemTime : Checkbox {
                property     = "BR_SyncSystemTime";
                displayName  = "Sync time of day to server";
                tooltip      = "If checked, the in-game time is set to the server's system clock at mission start";
                defaultValue = "true";
                typeName     = "BOOL";
            };

            class BR_LockVehiclesBeforeStart : Checkbox {
                property     = "BR_LockVehiclesBeforeStart";
                displayName  = "Lock vehicles before race start";
                tooltip      = "If checked, vehicles have no fuel and engine off until the race starts";
                defaultValue = "true";
                typeName     = "BOOL";
            };

            class BR_VehiclesInvulnerable : Checkbox {
                property     = "BR_VehiclesInvulnerable";
                displayName  = "Invulnerable Vehicles";
                tooltip      = "If checked, race vehicles are permanently invulnerable. If unchecked, vehicles are only invulnerable for the grace time after spawning/respawning, then become vulnerable.";
                defaultValue = "true";
                typeName     = "BOOL";
            };

            class BR_GraceTime : Edit {
                property     = "BR_GraceTime";
                displayName  = "Grace Time (s)";
                tooltip      = "Seconds of protection after a vehicle respawn or after a player on foot is shot down. During this time the racer takes no damage, the hunters leave him alone and he trails no red smoke.";
                defaultValue = "20";
                typeName     = "NUMBER";
            };

            class BR_AmmoRefill : Checkbox {
                property     = "BR_AmmoRefill";
                displayName  = "Refill ammunition";
                tooltip      = "If checked, each player's magazines and grenades are refilled to the amount carried at race start, 10 seconds after firing or throwing. Partly used magazines are not topped up.";
                defaultValue = "false";
                typeName     = "BOOL";
            };

            class BR_SmokeHunted : Checkbox {
                property     = "BR_SmokeHunted";
                displayName  = "Mark hunted racer with red smoke";
                tooltip      = "If checked, the racer the hunters attack trails red smoke while moving. Not during the grace time after a respawn or shot-down.";
                defaultValue = "false";
                typeName     = "BOOL";
            };

            class BR_SmokeDust : Checkbox {
                property     = "BR_SmokeDust";
                displayName  = "Powder snow dust behind racers";
                tooltip      = "If checked, all other racers trail white dust while moving, denser at higher speed.";
                defaultValue = "false";
                typeName     = "BOOL";
            };

            class BR_ViewDistance : Edit {
                property     = "BR_ViewDistance";
                displayName  = "View Distance (m)";
                tooltip      = "Overall view distance in meters, applied to server and all clients at mission start. Arma 3 MP limits this server-side.";
                defaultValue = "4000";
                typeName     = "NUMBER";
            };

            class BR_ObjectViewDistance : Edit {
                property     = "BR_ObjectViewDistance";
                displayName  = "Object View Distance (m)";
                tooltip      = "Object view distance in meters, applied to server and all clients at mission start.";
                defaultValue = "3000";
                typeName     = "NUMBER";
            };

            class ModuleDescription : ModuleDescription {};
        };
        class ModuleDescription : ModuleDescription {
            description = "Place this module once per mission to configure BattleRacer. Gates are detected automatically (gate_01, gate_02, ...). INDEPENDENT vehicles are automatically used as hunters.";
        };
    };

    class BattleRacer_ActionCamera : Module_F {
        scope        = 2;
        displayName  = "BattleRacer Action Camera";
        category     = "BattleRacer";
        function     = "";
        isGlobal     = 0;
        isTriggerActivated = 0;
        canBeLinked  = 1;

        class Attributes : AttributesBase {
            class BR_AC_mode : Combo {
                property     = "BR_AC_mode";
                displayName  = "Camera Mode";
                tooltip      = "Static: fixed position at module, tracks vehicle. Chase: smooth follow from behind with banking.";
                defaultValue = "0";
                typeName     = "NUMBER";
                class values {
                    class v0 { name = "Static (fixed position)"; value = 0; default = 1; };
                    class v1 { name = "Chase (follow from behind)"; value = 1; };
                };
            };
            class BR_AC_fromLap : Edit {
                property     = "BR_AC_fromLap";
                displayName  = "From Lap";
                tooltip      = "Activate from this lap onwards. 0 = from the start.";
                defaultValue = "0";
                typeName     = "NUMBER";
            };
            class BR_AC_toLap : Edit {
                property     = "BR_AC_toLap";
                displayName  = "To Lap";
                tooltip      = "Deactivate after this lap. 0 = no limit.";
                defaultValue = "0";
                typeName     = "NUMBER";
            };
            class BR_AC_dollySpeed : Edit {
                property     = "BR_AC_dollySpeed";
                displayName  = "Dolly Speed (m/s)";
                tooltip      = "Static mode only: camera moves from module position toward a synced end-point object at this speed. 0 = static (no dolly).";
                defaultValue = "5";
                typeName     = "NUMBER";
            };
            class ModuleDescription : ModuleDescription {};
        };
        class ModuleDescription : ModuleDescription {
            description = "Static: place module as camera position, sync trigger to module for zone. Chase: module position is ignored, camera follows from behind. From/To Lap: 0 = no restriction. Dolly: sync any object as end-point, set Dolly Speed > 0.";
        };
    };

    class BattleRacer_HeliAirliftModule : Module_F {
        scope        = 2;
        displayName  = "BattleRacer Heli Airlift";
        category     = "BattleRacer";
        function     = "BattleRacer_fnc_moduleHeliAirlift";
        isGlobal     = 1;
        isTriggerActivated = 0;
        canBeLinked  = 1;

        class Attributes : AttributesBase {

            class BR_HA_HoverHeightPickup : Edit {
                property     = "BR_HA_HoverHeightPickup";
                displayName  = "Hover Height Pickup (m)";
                tooltip      = "Altitude above the helipad at which the helicopter waits for vehicles. Default: 300";
                defaultValue = "300";
                typeName     = "NUMBER";
            };

            class BR_HA_HoverHeightDropoff : Edit {
                property     = "BR_HA_HoverHeightDropoff";
                displayName  = "Hover Height Dropoff (m)";
                tooltip      = "Arrival altitude above the dropoff zone (MOVE waypoint before cargo release). Default: 100";
                defaultValue = "100";
                typeName     = "NUMBER";
            };

            class ModuleDescription : ModuleDescription {};
        };
        class ModuleDescription : ModuleDescription {
            description = "Sync this module with a helicopter, a helipad (pickup zone) and a jump target (dropoff). The helicopter waits above the helipad, sling-loads any ground vehicle that drives onto it, flies it to the jump target, and returns.";
        };
    };

    class BattleRacer_ExplodeModule : Module_F {
        scope        = 2;
        displayName  = "BattleRacer Explode";
        category     = "BattleRacer";
        function     = "BattleRacer_fnc_moduleExplode";
        isGlobal     = 1;
        isTriggerActivated = 0;
        canBeLinked  = 1;

        class Attributes : AttributesBase {
            class BR_EX_FromLap : Edit {
                property     = "BR_EX_FromLap";
                displayName  = "From Lap";
                tooltip      = "Explode synchronized objects when the triggering player is on this lap or higher. 1 = from the start.";
                defaultValue = "1";
                typeName     = "NUMBER";
            };
            class BR_EX_Delay : Edit {
                property     = "BR_EX_Delay";
                displayName  = "Delay (s)";
                tooltip      = "Delay in seconds between each explosion. 0 = all at once. Negative = reverse order.";
                defaultValue = "0";
                typeName     = "NUMBER";
            };
            class ModuleDescription : ModuleDescription {};
        };
        class ModuleDescription : ModuleDescription {
            description = "Synchronize this module with a trigger (activation zone) and the objects to destroy. When a player enters the trigger and the leader has reached the configured lap, all synchronized objects explode.";
        };
    };

    class BattleRacer_LetItFallModule : Module_F {
        scope        = 2;
        displayName  = "BattleRacer Let It Fall";
        category     = "BattleRacer";
        function     = "BattleRacer_fnc_moduleLetItFall";
        isGlobal     = 1;
        isTriggerActivated = 0;
        canBeLinked  = 1;

        class Attributes : AttributesBase {
            class BR_LF_FromLap : Edit {
                property     = "BR_LF_FromLap";
                displayName  = "From Lap";
                tooltip      = "Topple synchronized objects when the triggering player is on this lap or higher. 1 = from the start.";
                defaultValue = "1";
                typeName     = "NUMBER";
            };
            class BR_LF_Duration : Edit {
                property     = "BR_LF_Duration";
                displayName  = "Duration (s)";
                tooltip      = "Animation duration in seconds (ease-in).";
                defaultValue = "6";
                typeName     = "NUMBER";
            };
            class BR_LF_FallDirection : Edit {
                property     = "BR_LF_FallDirection";
                displayName  = "Fall Direction (deg)";
                tooltip      = "Fall direction relative to object heading: 0=forward, 90=right, 180=backward, 270=left.";
                defaultValue = "0";
                typeName     = "NUMBER";
            };
            class ModuleDescription : ModuleDescription {};
        };
        class ModuleDescription : ModuleDescription {
            description = "Synchronize this module with a trigger (activation zone) and objects to topple. When a player enters the trigger and the leader has reached the configured lap, all synchronized objects fall over with an animated tilt.";
        };
    };

    class BattleRacer_HunterGroupModule : Module_F {
        scope        = 2;
        displayName  = "BattleRacer Hunter Group";
        category     = "BattleRacer";
        function     = "BattleRacer_fnc_moduleHunterGroup";
        isGlobal     = 1;
        isTriggerActivated = 0;
        canBeLinked  = 1;

        class Attributes : AttributesBase {
            class BR_HG_FromLap : Edit {
                property     = "BR_HG_FromLap";
                displayName  = "Activate from Lap";
                tooltip      = "Hunters attack the leader starting from this lap (1 = immediately)";
                defaultValue = "2";
                typeName     = "NUMBER";
            };
            class BR_HG_HideUntilActive : Checkbox {
                property     = "BR_HG_HideUntilActive";
                displayName  = "Hide until active";
                tooltip      = "Hunters are invisible until the activation lap is reached";
                defaultValue = "false";
                typeName     = "BOOL";
            };
            class ModuleDescription : ModuleDescription {};
        };
        class ModuleDescription : ModuleDescription {
            description = "Synchronize this module with vehicles/units to define a hunter group. They will start attacking the race leader when the leader reaches the configured lap.";
        };
    };

    // Invisible shape that bullets hit (Fire Geometry only, no collision):
    // two slabs above and below the aim point with an open gap, so the AI
    // still sees its target (a full box made it stop firing). Attached to
    // the invisible carrier of RIP - Skis, where the AI aims at a skier
    // with a raised weapon (fn_playerProtection). The model is written by
    // tools/hitproxy.py.
    class BattleRacer_HitProxy : NonStrategic {
        scope       = 1;
        displayName = "BattleRacer Hit Proxy";
        model       = "\z\battleracer\addons\main\data\br_hitproxy.p3d";
        destrType   = "DestructNo";
    };
};

class CfgEditorCategories {
    class BattleRacer {
        displayName = "BattleRacer";
    };
};

class Cfg3DEN {
    class Compositions {
        class BattleRacer_RaceCar {
            path           = "z\battleracer\addons\main\compositions\racecar";
            side           = 8;
            editorCategory = "BattleRacer";
            displayName    = "Race Car";
        };
        class BattleRacer_RaceGate {
            path           = "z\battleracer\addons\main\compositions\racegate";
            side           = 8;
            editorCategory = "BattleRacer";
            displayName    = "Race Gate";
        };
        class BattleRacer_RaceGateCircle {
            path           = "z\battleracer\addons\main\compositions\racegate_circle";
            side           = 8;
            editorCategory = "BattleRacer";
            displayName    = "Race Gate (Circle)";
        };
        class BattleRacer_RaceGateBuoys {
            path           = "z\battleracer\addons\main\compositions\racegate_buoys";
            side           = 8;
            editorCategory = "BattleRacer";
            displayName    = "Race Gate (Buoys)";
        };
        class BattleRacer_Startschuss {
            path           = "z\battleracer\addons\main\compositions\startschuss";
            side           = 8;
            editorCategory = "BattleRacer";
            displayName    = "Startschuss";
        };
    };
};

class CfgSounds {
    class BR_countdown_ping {
        sound[]  = { "\z\battleracer\addons\main\sounds\countdown-ping.ogg", 2, 1 };
        titles[] = {};
    };
    class BR_starthorn {
        sound[]  = { "\z\battleracer\addons\main\sounds\starthorn.ogg", 2, 1 };
        titles[] = {};
    };
    class BR_checkpoint {
        sound[]  = { "\z\battleracer\addons\main\sounds\checkpoint.ogg", 2, 1 };
        titles[] = {};
    };
    class BR_fanfare {
        sound[]  = { "\z\battleracer\addons\main\sounds\fanfare.ogg", 2, 1 };
        titles[] = {};
    };
    class BR_you_are_hunted {
        sound[]  = { "\z\battleracer\addons\main\sounds\you-are-hunted.ogg", 2, 1 };
        titles[] = {};
    };
    class BR_other_player_hunted {
        sound[]  = { "\z\battleracer\addons\main\sounds\other-player-hunted.ogg", 2, 1 };
        titles[] = {};
    };
    class BR_respawn {
        sound[]  = { "\z\battleracer\addons\main\sounds\respawn.ogg", 2, 1 };
        titles[] = {};
    };
    class BR_wrong_gate {
        sound[]  = { "\z\battleracer\addons\main\sounds\wrong-gate.ogg", 2, 1 };
        titles[] = {};
    };
};

class CfgMissions {
    class MPMissions {
        class BattleRacer_BanditTown {
            directory = "z\battleracer\addons\main\mpmissions\Battleracer_Bandit_Town.Altis";
        };
        class BattleRacer_BigJump {
            directory = "z\battleracer\addons\main\mpmissions\Battleracer_Big_Jump.Tanoa";
        };
        class BattleRacer_Training {
            directory = "z\battleracer\addons\main\mpmissions\Battleracer_Training.VR";
        };
    };
};

// allowedTargets: 0=any, 2=server only
class CfgRemoteExec {
    class Functions {
        mode = 1;
        jip  = 0;
        class BattleRacer_fnc_playerReady         { allowedTargets = 2; };
        class BattleRacer_fnc_submitProgress      { allowedTargets = 2; };
        class BattleRacer_fnc_finishGateExplosion { allowedTargets = 2; };
        class BattleRacer_fnc_showCountdown       { allowedTargets = 0; };
        class BattleRacer_fnc_markAsTarget        { allowedTargets = 0; };
        class BattleRacer_fnc_showHunterAlert     { allowedTargets = 0; };
        class BattleRacer_fnc_setVehProtection   { allowedTargets = 0; };
        class BattleRacer_fnc_showFinish          { allowedTargets = 0; };
        class BattleRacer_fnc_letItFall           { allowedTargets = 0; };
        class BattleRacer_fnc_blinkUnit           { allowedTargets = 0; };
        class BattleRacer_fnc_registerHitProxy    { allowedTargets = 2; };
        class BattleRacer_fnc_playerHit           { allowedTargets = 1; };
        class BattleRacer_fnc_markHelipad  { allowedTargets = 0; jip = 1; };
    };
};

class CfgFunctions {
    class BattleRacer {
        class scripts {
            file = "z\battleracer\addons\main\scripts";
            class moduleInit         {};
            class hudInit            {};
            class hudCreate          {};
            class checkGate          {};
            class completeLap        {};
            class showFinish         {};
            class startCountdown     {};
            class showCountdown      {};
            class aiHunter           {};
            class moduleHunterGroup  {};
            class moduleHeliAirlift     {};
            class markHelipad   {};
            class markAsTarget       {};
            class showHunterAlert    {};
            class letItFall          {};
            class moduleExplode      {};
            class moduleLetItFall    {};
            class readySystem        {};
            class vehicleInit        {};
            class attachVehEH        {};
            class actionCameraLoop   {};
            class staticCamera       {};
            class chaseCamera        {};
            class segmentInArea      {};
            class blinkUnit          {};
            class playerProtection   {};
            class ammoRefill         {};
            class racerSmoke         {};
        };
    };
};
