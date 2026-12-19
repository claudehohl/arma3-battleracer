// ============================================================
// fn_showHunterAlert.sqf – Client: Show hunter alert
// ============================================================
params ["_leaderName"];
if (!hasInterface) exitWith {};

private _isMe = (_leaderName == name player);

// Sound first: it must play even when the HUD is missing
playSound (["BR_other_player_hunted", "BR_you_are_hunted"] select _isMe);

private _ctrl = uiNamespace getVariable ["br_ctrl_alert", controlNull];
if (isNull _ctrl) exitWith {};

if (_isMe) then {
    _ctrl ctrlSetText "!! YOU ARE BEING HUNTED !!";
    _ctrl ctrlSetTextColor [1, 0.05, 0.05, 1];
} else {
    _ctrl ctrlSetText format [">> %1 is being hunted!", _leaderName];
    _ctrl ctrlSetTextColor [1, 0.55, 0.0, 1];
};

_ctrl ctrlSetFade 0;
_ctrl ctrlCommit 0;
_ctrl ctrlShow true;

[] spawn {
    sleep 5;
    private _c = uiNamespace getVariable ["br_ctrl_alert", controlNull];
    if (!isNull _c) then {
        _c ctrlSetFade 1;
        _c ctrlCommit 0.5;
        sleep 0.5;
        _c ctrlShow false;
    };
};
