// ============================================================
// fn_blinkUnit.sqf – Blink an object for 2 s (Super Mario style)
// Sent once via remoteExec to every machine; each machine then
// hides/shows the object locally – no per-frame network traffic.
// Used for respawned vehicles and for players on foot after a hit.
// ============================================================
params [["_obj", objNull, [objNull]]];
if (!hasInterface || isNull _obj) exitWith {};

_obj spawn {
    private _end = time + 2;
    while { time < _end && !isNull _this } do {
        _this hideObject true;  sleep 0.1;
        _this hideObject false; sleep 0.1;
    };
    if (!isNull _this) then { _this hideObject false; };
};
