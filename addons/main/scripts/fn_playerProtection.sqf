// ============================================================
// fn_playerProtection.sqf – Hunted player on foot
// Players are invulnerable, except the hunted leader on foot
// (br_hunted, set by the server via setVehProtection). A ski carrier
// (BR_OnFootCarrierTypes) counts as on foot.
// Hits are counted, not taken as Arma damage: a heavy machine gun kills
// with almost every hit (measured 2026-12-15: the first hit, in the head,
// was lethal). After BR_HitsLethal hits the player is shot down: full
// heal, speed to zero, blink, then BR_GraceTime seconds of protection
// during which hunters back off (fn_aiHunter / fn_taskHunter check
// br_protected).
// ============================================================
if (!hasInterface) exitWith {};

// ACE Medical stays out: this HandleDamage EH is added after ACE's,
// so its return value counts and it decides alone about damage.
player setVariable ["ace_medical_allowDamage", false];

BattleRacer_fnc_playerVulnerable = {
    params ["_u"];
    _u getVariable ["br_hunted", false]
    && { !(_u getVariable ["br_protected", false]) }
    && { ([_u] call BattleRacer_fnc_raceVehicle) isEqualTo _u }
};

// Shot down: heal, stop, blink, grace time. Sets the flag at once, so
// further HandleDamage calls of the same hit are ignored.
BattleRacer_fnc_playerShotDown = {
    params ["_u"];
    _u setVariable ["br_protected", true, true];
    _u setVariable ["br_hits", 0];
    _u allowDamage false;

    // Lose all speed where the hit happened. RIP - Skis keeps the speed
    // in its own state; set it there too, else the skis slide on.
    _u setVelocity [0, 0, 0];
    if (!isNil "RIP_SKI_st" && { (RIP_SKI_st getOrDefault ["unit", objNull]) isEqualTo _u }) then {
        RIP_SKI_st set ["vel", [0, 0, 0]];
    };

    [_u] spawn {
        params ["_u"];
        _u setDamage 0;
        playSound "BR_respawn";
        [_u] remoteExec ["BattleRacer_fnc_blinkUnit", 0];
        sleep BR_GraceTime;
        _u setVariable ["br_protected", false, true];
    };
};

// One hit on the hunted player: from a projectile on the player himself
// (weapon lowered) or, sent by the server, on the hit proxy of his ski
// carrier (weapon raised). BR_HitsLethal hits = shot down.
BattleRacer_fnc_playerHit = {
    if !([player] call BattleRacer_fnc_playerVulnerable) exitWith {};
    private _hits = (player getVariable ["br_hits", 0]) + 1;
    player setVariable ["br_hits", _hits];
    if (_hits >= BR_HitsLethal) then { [player] call BattleRacer_fnc_playerShotDown; };
};

player addEventHandler ["HandleDamage", {
    params ["_unit", "_selection", "_damage", "_source", "_projectile", "_hitIndex"];

    private _old = if (_hitIndex < 0) then { damage _unit } else { _unit getHitIndex _hitIndex };

    if !([_unit] call BattleRacer_fnc_playerVulnerable) exitWith { _old };

    // Projectile: count the hit, take no damage. One bullet calls this EH
    // once per hit point in the same frame; it counts once.
    if (_projectile != "") exitWith {
        private _key = [diag_frameNo, _source, _projectile];
        if (_unit getVariable ["br_lastHit", []] isNotEqualTo _key) then {
            _unit setVariable ["br_lastHit", _key];
            [] call BattleRacer_fnc_playerHit;
        };
        _old
    };

    // No projectile (fall, collision). While RIP - Skis protects (jumps,
    // steep runs, slope changes at speed – most of a ski run) it stays
    // harmless, as the ski mod wants; otherwise Arma damage, and a lethal
    // one shoots the player down instead of killing him.
    if (!isNil { _unit getVariable "RIP_SKI_dmgSaved" }) exitWith { _old };
    if (_damage < 0.9) exitWith { _damage };

    [_unit] call BattleRacer_fnc_playerShotDown;
    _old
}];

// Ski carrier (weapon raised): the AI aims at the invisible carrier, 2 m
// above the skier, and its bullets fly through there. An invisible hit
// proxy (BattleRacer_HitProxy: two slabs with an open gap at the aim point,
// so the AI keeps its line of fire) hangs at that aim point; the server
// counts its HitPart events and sends each hit here (BattleRacer_fnc_playerHit).

// Keep allowDamage in line with the wanted state (4× per second, local only).
// RIP - Skis switches damage off for most of a ski run (measured 2026-12-15:
// 41 of 45 s) and later restores the state it saved. We set allowDamage
// regardless – the HandleDamage EH above keeps falls harmless while the mod
// protects – and write our state into its saved one, so its restore agrees.
[] spawn {
    while { true } do {
        private _want  = [player] call BattleRacer_fnc_playerVulnerable;
        if (isDamageAllowed player isNotEqualTo _want) then { player allowDamage _want; };
        private _saved = player getVariable "RIP_SKI_dmgSaved";
        if (!isNil "_saved" && { _saved isNotEqualTo [_want, false] }) then {
            player setVariable ["RIP_SKI_dmgSaved", [_want, false]];
        };

        // Hit proxy: only while hunted and in a ski carrier. A new carrier
        // (weapon raised again) gets a new proxy; the old one is deleted.
        private _car   = objectParent player;
        private _proxy = player getVariable ["br_hitProxy", objNull];
        private _need  = _want && { !isNull _car } && { ([player] call BattleRacer_fnc_raceVehicle) isEqualTo player };
        if (!isNull _proxy && { !_need || { attachedTo _proxy isNotEqualTo _car } }) then {
            deleteVehicle _proxy;
            _proxy = objNull;
            player setVariable ["br_hitProxy", objNull];
        };
        if (_need && { isNull _proxy }) then {
            _proxy = createVehicle ["BattleRacer_HitProxy", [0, 0, 0], [], 0, "CAN_COLLIDE"];
            _proxy attachTo [_car, _car worldToModel (ASLToAGL aimPos _car)];
            _proxy setVariable ["br_proxyUnit", player, true];
            player setVariable ["br_hitProxy", _proxy];
            [_proxy] remoteExec ["BattleRacer_fnc_registerHitProxy", 2];
        };

        sleep 0.25;
    };
};
