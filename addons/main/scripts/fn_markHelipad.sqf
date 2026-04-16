// ============================================================
// fn_markHelipad.sqf – Helipad visibility (client-local)
// Spotlight + rotating status arrow animation.
// Arrows created as local simpleObjects (no network sync).
// Called via remoteExec from server (JIP-safe).
// ============================================================
if (!hasInterface) exitWith {};

params ["_pos", "_helipad"];

// Spotlight above helipad
private _lightPos = [_pos select 0, _pos select 1, (_pos select 2) + 50];
private _light = "#lightreflector" createVehicleLocal _lightPos;
_light setLightColor      [1, 1, 1];
_light setLightAmbient    [1, 1, 1];
_light setLightIntensity  500000;
_light setLightConePars   [15, 5, 1];
_light setLightDayLight   true;
_light setVectorDirAndUp  [[0, 0, -1], [0, 1, 0]];

// Arrow rotation + sine bob (one EachFrame handler for ALL helipads)
if (isNil "BR_HeliArrows") then { BR_HeliArrows = []; };

private _px = _pos select 0;
private _py = _pos select 1;
private _baseZ = (_pos select 2) + 5;
private _arrowPos = [_px, _py, _baseZ];

// Create arrows locally – no network position sync
private _arrowFree = createSimpleObject ["Sign_Arrow_Large_Green_F", _arrowPos, true];
private _arrowBusy = createSimpleObject ["Sign_Arrow_Large_F", _arrowPos, true];
_arrowBusy hideObject true;

BR_HeliArrows pushBack [_arrowFree, _arrowBusy, _px, _py, _baseZ, _helipad];

if (isNil "BR_HeliArrowEH") then {
    BR_HeliArrowEH = addMissionEventHandler ["EachFrame", {
        private _angle = -(time * 300) % 360;
        private _zOff  = 0.5 * sin (time * 300);
        {
            _x params ["_aFree", "_aBusy", "_px", "_py", "_baseZ", "_pad"];
            if (isNull _aFree) then { continue };
            _aFree setDir _angle;
            _aBusy setDir _angle;
            private _p = [_px, _py, _baseZ + _zOff];
            _aFree setPos _p;
            _aBusy setPos _p;

            // Toggle free/busy visibility based on server variable
            private _busy = _pad getVariable ["br_hdz_busy_visual", false];
            _aFree hideObject _busy;
            _aBusy hideObject !_busy;
        } forEach BR_HeliArrows;
    }];
};
