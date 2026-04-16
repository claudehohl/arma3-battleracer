// ============================================================
// fn_activateGate.sqf – Client: Visually activate/deactivate gate
// Aufruf: [gateObject, true/false] call BattleRacer_fnc_activateGate
// ============================================================
BattleRacer_fnc_activateGate = {
    params ["_gate", "_active"];

    private _markerName = "br_active_gate";
    private _gateIdx = BR_Gates find _gate;
    private _partner = if (_gateIdx >= 0) then { BR_GatePartners select _gateIdx } else { objNull };

    // Helper: create light + beam on a single object
    private _createLight = {
        params ["_obj", ["_circleMode", false]];
        private _pos = getPos _obj;
        private _height = [50, 62.5] select _circleMode;
        private _lightPos = [_pos select 0, _pos select 1, (_pos select 2) + _height];
        private _light = "#lightreflector" createVehicleLocal _lightPos;
        _light setLightColor      [1, 1, 1];
        _light setLightAmbient    [1, 1, 1];
        _light setLightIntensity  ([500000, 625000] select _circleMode);
        _light setLightConePars   [[15, 30] select _circleMode, 5, 1];
        _light setLightDayLight   true;
        _light setVectorDirAndUp  [[0, 0, -1], [0, 1, 0]];

        if (!_circleMode) then {
            private _beamPos = [_pos select 0, _pos select 1, (_pos select 2) + 20];
            private _beam = createSimpleObject ["A3\data_f\VolumeLight_searchLight.p3d", AGLToASL _beamPos, true];
            _beam setObjectScale 3;
            _beam setVectorDirAndUp [[0, 0, 1], [0, 1, 0]];
            _obj setVariable ["br_gateBeam", _beam, false];
        };
        _obj setVariable ["br_gateLight", _light, false];
    };

    // Helper: delete light + beam from a single object
    private _deleteLight = {
        params ["_obj"];
        private _beam = _obj getVariable ["br_gateBeam", objNull];
        if (!isNull _beam) then { deleteVehicle _beam; _obj setVariable ["br_gateBeam", objNull, false]; };
        private _light = _obj getVariable ["br_gateLight", objNull];
        if (!isNull _light) then { deleteVehicle _light; _obj setVariable ["br_gateLight", objNull, false]; };
    };

    private _isCircle = typeOf _gate == "Sign_Circle_F";

    if (_active) then {
        // Marker at midpoint for paired gates
        private _mPos = if (!isNull _partner) then {
            private _a = getPos _gate; private _b = getPos _partner;
            [((_a select 0) + (_b select 0)) / 2, ((_a select 1) + (_b select 1)) / 2]
        } else { getPos _gate };
        _markerName setMarkerPosLocal _mPos;
        _markerName setMarkerAlpha 1;

        if (_isCircle) then {
            _gate setObjectTexture [0, "#(argb,8,8,3)color(1,0.6,0.1,0.1,ca)"];
        };
        if (missionNamespace getVariable ["BR_ShowGateLight", true]) then {
            [_gate, _isCircle] call _createLight;
            if (!isNull _partner) then { [_partner, _isCircle] call _createLight; };
        };

    } else {
        // Hide marker
        if (getMarkerPos _markerName distance _gate < 20) then {
            _markerName setMarkerAlpha 0;
        };

        if (_isCircle) then {
            _gate setObjectTexture [0, "#(argb,8,8,3)color(0,0.3,1,0.8,ca)"];
        };
        [_gate] call _deleteLight;
        if (!isNull _partner) then { [_partner] call _deleteLight; };
    };
};
