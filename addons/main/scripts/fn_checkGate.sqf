// ============================================================
// fn_checkGate.sqf – Check gate crossing (entire race)
// Runs as a single loop for all gates + laps. No execVM restart.
// ============================================================
if (!hasInterface) exitWith {};

private _gateIndex    = 0;
private _totalGates   = count BR_Gates;
private _prevPos      = getPos (vehicle player);
private _lastGateTime = 0; // cooldown: suppress wrong-gate check right after any gate crossing

// Gate crossing detection: paired (2D segment intersection) or single (projection distance).
//
// Paired case: gate has a partner pole. The two poles define segment A-B.
// The player's previous and current vehicle positions define segment P-Q.
// Two segments intersect iff each segment straddles the line through the
// other. We test both directions using 2D cross products (signed area /
// side-of-line tests):
//   _d1, _d2 = cross product of (B-A) with (P-A) and (Q-A).
//              Same sign → P and Q are on the same side of line A-B → no
//              intersection. Opposite signs → P and Q straddle A-B.
//   _d3, _d4 = analogous test, with segment P-Q acting as the line and
//              poles A, B as the points being classified.
// Both straddle conditions must hold (_d1*_d2 < 0 AND _d3*_d4 < 0) for the
// segments to actually cross — otherwise the player line could pass beyond
// either pole without touching the gate ribbon.
//
// Single case (no partner): treat the gate as a sphere of radius = half its
// largest bounding-box dimension. Find the closest point on the player's
// movement segment to the gate center; if it's inside the sphere, count it
// as a crossing. This handles single-pole gates (e.g. wall-mounted) where
// the player can pass on either side.
private _fnCrossed = {
    params ["_g", "_par", "_pPos", "_cPos"];
    private _result = false;
    if (!isNull _par) then {
        private _a = getPos _g;
        private _b = getPos _par;
        private _abx = (_b select 0) - (_a select 0);
        private _aby = (_b select 1) - (_a select 1);
        // Side-of-line test: P and Q vs line A-B
        private _d1 = _abx * ((_pPos select 1) - (_a select 1)) - _aby * ((_pPos select 0) - (_a select 0));
        private _d2 = _abx * ((_cPos select 1) - (_a select 1)) - _aby * ((_cPos select 0) - (_a select 0));
        if (_d1 * _d2 < 0) then {
            // P and Q straddle A-B → check inverse direction: A and B vs line P-Q
            private _pqx = (_cPos select 0) - (_pPos select 0);
            private _pqy = (_cPos select 1) - (_pPos select 1);
            private _d3 = _pqx * ((_a select 1) - (_pPos select 1)) - _pqy * ((_a select 0) - (_pPos select 0));
            private _d4 = _pqx * ((_b select 1) - (_pPos select 1)) - _pqy * ((_b select 0) - (_pPos select 0));
            if (_d3 * _d4 < 0) then { _result = true; };
        };
    } else {
        private _gPos = getPos _g;
        private _bb   = boundingBoxReal _g;
        private _radius = (
            ((_bb select 1 select 0) - (_bb select 0 select 0))
            max ((_bb select 1 select 1) - (_bb select 0 select 1))
            max ((_bb select 1 select 2) - (_bb select 0 select 2))
        ) / 2;
        private _seg  = _cPos vectorDiff _pPos;
        private _len2 = _seg vectorDotProduct _seg;
        private _closest = if (_len2 < 0.0001) then { _pPos } else {
            private _t = (((_gPos vectorDiff _pPos) vectorDotProduct _seg) / _len2) max 0 min 1;
            _pPos vectorAdd (_seg vectorMultiply _t)
        };
        if (_closest distance _gPos < _radius) then { _result = true; };
    };
    _result
};

[BR_Gates select 0, true] call BattleRacer_fnc_activateGate;

while { BR_Started } do {
    private _gate    = BR_Gates select _gateIndex;
    private _partner = BR_GatePartners select _gateIndex;
    private _curPos  = getPos (vehicle player);

    private _passed = [_gate, _partner, _prevPos, _curPos] call _fnCrossed;

    // Wrong gate: if current gate not crossed, check all others
    // Cooldown prevents re-triggering right after a valid gate was crossed
    if (!_passed && (time - _lastGateTime) > 4.0) then {
        private _wrongPassed = false;
        for "_i" from 0 to (_totalGates - 1) do {
            if (!_wrongPassed && _i != _gateIndex) then {
                if ([BR_Gates select _i, BR_GatePartners select _i, _prevPos, _curPos] call _fnCrossed) then {
                    _wrongPassed = true;
                };
            };
        };
        if (_wrongPassed) then {
            _lastGateTime = time;
            playSound "BR_wrong_gate";
            private _ctrl = uiNamespace getVariable ["br_ctrl_alert", controlNull];
            if (!isNull _ctrl) then {
                _ctrl ctrlSetText "WRONG GATE!";
                _ctrl ctrlSetTextColor [1, 0.5, 0, 1];
                _ctrl ctrlSetFade 0;
                _ctrl ctrlCommit 0;
                _ctrl ctrlShow true;
                [] spawn {
                    sleep 3;
                    private _c = uiNamespace getVariable ["br_ctrl_alert", controlNull];
                    if (!isNull _c) then {
                        _c ctrlSetFade 1;
                        _c ctrlCommit 0.5;
                        sleep 0.5;
                        _c ctrlShow false;
                    };
                };
            };
        };
    };

    _prevPos = _curPos;

    if (_passed) then {
        _lastGateTime = time;
        [_gate, false] call BattleRacer_fnc_activateGate;
        playSound "BR_checkpoint";

        private _isFinish = (_gateIndex >= _totalGates - 1);

        if (_isFinish) then {
            // completeLap setzt br_currentLap + br_currentGate,
            // and on the last lap BR_Started = false → loop ends
            [] call BattleRacer_fnc_completeLap;

            if (BR_Started) then {
                // New lap: reset gate index
                _gateIndex = 0;
                _prevPos   = getPos (vehicle player);
                [BR_Gates select 0, true] call BattleRacer_fnc_activateGate;
            };
        } else {
            _gateIndex = _gateIndex + 1;
            player setVariable ["br_currentGate", _gateIndex, false];

            private _args = [player, player getVariable ["br_currentLap", 1], _gateIndex, 0, false];
            if (isServer) then {
                _args call BattleRacer_fnc_submitProgress;
            } else {
                _args remoteExec ["BattleRacer_fnc_submitProgress", 2];
            };

            [BR_Gates select _gateIndex, true] call BattleRacer_fnc_activateGate;
        };
    };
    sleep 0.1;
};
