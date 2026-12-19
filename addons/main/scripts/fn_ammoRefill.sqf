// ============================================================
// fn_ammoRefill.sqf – Refill the player's magazines to race-start stock
// Called once on the client after race start (only if BR_AmmoRefill).
// No polling loop: a Fired EH arms a single delayed refill, so nothing
// runs while the player does not shoot or throw.
// ============================================================
if (!hasInterface) exitWith {};

// Count non-empty magazines per class (includes loaded ones,
// rifle grenades and hand grenades)
BattleRacer_fnc_countMagazines = {
    params ["_unit"];
    private _counts = createHashMap;
    {
        _x params ["_class", "_ammo"];
        if (_ammo > 0) then {
            _counts set [_class, (_counts getOrDefault [_class, 0]) + 1];
        };
    } forEach magazinesAmmoFull _unit;
    _counts
};

player setVariable ["br_ammoTarget", [player] call BattleRacer_fnc_countMagazines];

// FiredMan (not Fired): also fires while the skier sits in a ski carrier
player addEventHandler ["FiredMan", {
    params ["_unit"];
    if (_unit getVariable ["br_refillPending", false]) exitWith {};
    _unit setVariable ["br_refillPending", true];

    _unit spawn {
        sleep BR_AmmoRefillDelay;
        if (BR_Started) then {
            private _target = _this getVariable ["br_ammoTarget", createHashMap];
            private _have   = [_this] call BattleRacer_fnc_countMagazines;
            {
                for "_i" from 1 to (_y - (_have getOrDefault [_x, 0])) do {
                    _this addMagazine _x;
                };
            } forEach _target;
        };
        _this setVariable ["br_refillPending", false];
    };
}];
