// ============================================================
// fn_drawGateArrow.sqf – 3D-Icon + CT_OBJECT_CONTAINER-Pfeil
// ctrlSetModelDirAndUp nimmt Weltkoordinaten (wie setVectorDirAndUp).
// Wir berechnen denselben dir-Vektor wie beim Welt-Pfeil-Ansatz.
// ============================================================
BattleRacer_fnc_startGateArrow = {
    if (!hasInterface) exitWith {};

    private _old = missionNamespace getVariable ["br_arrowHandler", -1];
    if (_old != -1) then {
        removeMissionEventHandler ["EachFrame", _old];
        missionNamespace setVariable ["br_arrowHandler", -1];
    };

    private _handler = addMissionEventHandler ["EachFrame", {
        if (!BR_Started) exitWith {
            private _a = uiNamespace getVariable ["br_ctrl_gateArrow3D", controlNull];
            if (!isNull _a) then { _a ctrlShow false; };
        };
        if (isNil "BR_Gates") exitWith {};

        private _gateIdx = player getVariable ["br_currentGate", 0];
        if (_gateIdx >= count BR_Gates) exitWith {};

        private _gate    = BR_Gates select _gateIdx;
        private _partner = BR_GatePartners select _gateIdx;

        // Fresh replacement car (fn_attachVehEH): point there instead of the
        // gate while the player is on foot, at most until the time runs out
        private _toVeh = objNull;
        private _rt = player getVariable ["br_respawnTarget", []];
        if (_rt isNotEqualTo []) then {
            _rt params ["_rv", "_until"];
            if (alive _rv && { isNull objectParent player } && { time < _until }) then {
                _toVeh = _rv;
            } else {
                player setVariable ["br_respawnTarget", nil];
            };
        };

        private _gatePos = call {
            if (!isNull _toVeh) exitWith { getPos _toVeh };
            if (!isNull _partner) exitWith {
                private _a = getPos _gate; private _b = getPos _partner;
                [((_a select 0) + (_b select 0)) / 2, ((_a select 1) + (_b select 1)) / 2, ((_a select 2) + (_b select 2)) / 2]
            };
            getPos _gate
        };
        private _dist    = (vehicle player) distance _gatePos;

        private _iconPos = +_gatePos;
        _iconPos set [2, (_iconPos select 2) + ([5, 3] select !isNull _toVeh)];

        private _size = 5 min (2 max (5 - _dist * 0.015));
        private _label = if (_dist < 1000) then {
            format ["%1m", round _dist]
        } else {
            format ["%1km", round (_dist / 100) / 10]
        };

        drawIcon3D [
            "\A3\ui_f\data\map\markers\military\arrow_CA.paa",
            [[1, 0.85, 0, 1], [0.3, 1, 0.3, 1]] select !isNull _toVeh,   // green = car
            _iconPos,
            _size * 0.007,
            _size * 0.007,
            0,
            _label,
            1,
            0.028,
            "PuristaBold",
            "center",
            true    // drawSideArrows: edge arrow when gate is off-screen
        ];

        // 3D compass arrow
        private _arrow3D = uiNamespace getVariable ["br_ctrl_gateArrow3D", controlNull];
        if (!isNull _arrow3D) then {
            // Camera basis vectors in world coordinates (right, up, forward)
            private _o       = positionCameraToWorld [0, 0, 0];
            private _camR    = vectorNormalized ((positionCameraToWorld [1, 0, 0]) vectorDiff _o);
            private _camU    = vectorNormalized ((positionCameraToWorld [0, 1, 0]) vectorDiff _o);
            private _camF    = vectorNormalized ((positionCameraToWorld [0, 0, 1]) vectorDiff _o);

            private _gateFoot = call {
                if (!isNull _toVeh) exitWith { getPosASL _toVeh };
                if (!isNull _partner) exitWith {
                    private _a = getPosASL _gate; private _b = getPosASL _partner;
                    [((_a select 0) + (_b select 0)) / 2, ((_a select 1) + (_b select 1)) / 2, ((_a select 2) + (_b select 2)) / 2]
                };
                getPosASL _gate
            };
            private _gateDir = vectorNormalized (_gateFoot vectorDiff (getPosASL (vehicle player)));
            // Project gate direction into camera space (dot product with each basis vector)
            private _cx = _gateDir vectorDotProduct _camR;   // right component
            private _cy = _gateDir vectorDotProduct _camF;   // depth component
            private _cz = _gateDir vectorDotProduct _camU;   // up component
            // World-up [0,0,1] in camera space: Z components of camera basis
            private _worldUpCam = [_camR select 2, _camF select 2, _camU select 2];
            // Gram-Schmidt orthogonalization: make up vector perpendicular to gate
            // direction so the arrow doesn't roll with the camera
            private _dot = _worldUpCam vectorDotProduct [_cx, _cy, _cz];
            private _up = vectorNormalized [
                (_worldUpCam select 0) - _dot * _cx,
                (_worldUpCam select 1) - _dot * _cy,
                (_worldUpCam select 2) - _dot * _cz
            ];
            // Rodrigues rotation: pitch arrow 30° downward around the camera right axis
            private _cosP = cos(-30);
            private _sinP = sin(-30);
            private _dirP = [_cx, _cy * _cosP - _cz * _sinP, _cy * _sinP + _cz * _cosP];
            private _upP  = [_up select 0, (_up select 1) * _cosP - (_up select 2) * _sinP, (_up select 1) * _sinP + (_up select 2) * _cosP];
            _arrow3D ctrlSetModelDirAndUp [_dirP, _upP];
            _arrow3D ctrlShow true;
        };

        // Distance labels for all other players (blue, leader red)
        // Sorted by distance descending so closest player is drawn last (= on top)
        if (!isNil "BR_Leaderboard") then {
            private _leader = (BR_Leaderboard select 0) select 0;
            private _sorted = BR_Leaderboard apply {
                private _p = _x select 0;
                private _d = if (_p == player) then { -1 } else { (vehicle player) distance (vehicle (_p)) };
                [_d, _x]
            };
            _sorted sort false;
            {
                private _dist = _x select 0;
                if (_dist < 1) then { continue; };
                private _p = (_x select 1) select 0;

                private _veh  = vehicle _p;
                private _pos  = getPosASL _veh;
                private _heightOffset = 2.5 + (_dist * 0.012);
                _pos set [2, (_pos select 2) + _heightOffset];
                private _distStr = if (_dist < 1000) then {
                    format ["%1m", round _dist]
                } else {
                    format ["%1km", round (_dist / 100) / 10]
                };

                private _color = if (_p == _leader) then { [1, 0.2, 0.2, 0.9] } else { [0.3, 0.6, 1, 0.9] };
                drawIcon3D [
                    "\A3\ui_f\data\map\markers\military\dot_CA.paa",
                    _color,
                    ASLToAGL _pos,
                    0.045, 0.045, 0,
                    format ["%1  %2", name _p, _distStr],
                    2, 0.042, "PuristaBold", "center", false
                ];
            } forEach _sorted;
        };
    }];

    missionNamespace setVariable ["br_arrowHandler", _handler];
};

BattleRacer_fnc_stopGateArrow = {
    private _h = missionNamespace getVariable ["br_arrowHandler", -1];
    if (_h != -1) then {
        removeMissionEventHandler ["EachFrame", _h];
        missionNamespace setVariable ["br_arrowHandler", -1];
    };
    private _a = uiNamespace getVariable ["br_ctrl_gateArrow3D", controlNull];
    if (!isNull _a) then { _a ctrlShow false; };
};
