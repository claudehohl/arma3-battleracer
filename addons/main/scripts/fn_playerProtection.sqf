// ============================================================
// fn_playerProtection.sqf – Hunted player on foot
// Players are invulnerable by default (allowDamage false). The server
// lifts this only for the hunted leader on foot (setVehProtection).
// A lethal hit is intercepted: no death, full heal, blink, then
// BR_GraceTime seconds of protection during which hunters back off
// (fn_aiHunter / fn_taskHunter check br_protected).
// ============================================================
if (!hasInterface) exitWith {};

player addEventHandler ["HandleDamage", {
    params ["_unit", "_selection", "_damage", "_source", "_projectile", "_hitIndex"];

    private _old = if (_hitIndex < 0) then { damage _unit } else { _unit getHitIndex _hitIndex };

    // Never hurt inside a vehicle, never hurt during grace time
    if (!isNull objectParent _unit || { _unit getVariable ["br_protected", false] }) exitWith { _old };

    if (_damage < 0.9) exitWith { _damage };

    // Lethal hit → intercept. Set the flag right here, so the other
    // HandleDamage calls of the same hit (one per selection) are ignored.
    _unit setVariable ["br_protected", true, true];
    _unit allowDamage false;

    [_unit] spawn {
        params ["_u"];
        _u setDamage 0;
        playSound "BR_respawn";
        [_u] remoteExec ["BattleRacer_fnc_blinkUnit", 0];
        sleep BR_GraceTime;
        // allowDamage is set again by the server when it hunts him again
        _u setVariable ["br_protected", false, true];
    };

    _old
}];
