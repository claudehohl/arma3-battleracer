// ============================================================
// fn_showCountdown.sqf – Display countdown in HUD
// ============================================================
params ["_count"];
if (!hasInterface) exitWith {};

// Sound first: it must play even when the HUD is missing
playSound (["BR_countdown_ping", "BR_starthorn"] select (_count == 0));

private _ctrl = uiNamespace getVariable ["br_ctrl_countdown", controlNull];
if (isNull _ctrl) exitWith {};

if (_count == 0) then {
    _ctrl ctrlSetText "GO!";
    _ctrl ctrlSetTextColor [0.1, 1, 0.1, 1];
} else {
    _ctrl ctrlSetText str _count;
    _ctrl ctrlSetTextColor [1, 0.3, 0, 1];
};

_ctrl ctrlShow true;
_ctrl ctrlSetFade 0;
_ctrl ctrlCommit 0;

[_ctrl, _count] spawn {
    params ["_c", "_n"];
    private _hold = [0.7, 3] select (_n == 0);
    sleep _hold;
    _c ctrlSetFade 1;
    _c ctrlCommit 0.2;
    sleep 0.2;
    _c ctrlShow false;
};
