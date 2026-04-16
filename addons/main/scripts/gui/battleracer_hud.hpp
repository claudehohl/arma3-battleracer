// ============================================================
// gui\battleracer_hud.hpp – HUD + Finish-Screen Definitionen
// ============================================================

// ── Font Size Scale ──────────────────────────────────────────
// XS   → tiny hints / fine print
// SM   → secondary info (alerts, delta, best lap)
// MD   → body text (leaderboard rows)
// LG   → headings, primary buttons
// XL   → section labels (LAP, POS, PLAYERS)
// 2XL  → sub-numbers (/X laps)
// 3XL  → large race numbers (lap counter, position)
// 4XL  → countdown / lap banner
#define BR_FONT_XS   "0.01645 * safeZoneH"
#define BR_FONT_SM   "0.01975 * safeZoneH"
#define BR_FONT_MD   "0.02116 * safeZoneH"
#define BR_FONT_LG   "0.02727 * safeZoneH"
#define BR_FONT_XL   "0.03385 * safeZoneH"
#define BR_FONT_2XL  "0.04701 * safeZoneH"
#define BR_FONT_3XL  "0.09402 * safeZoneH"
#define BR_FONT_4XL  "0.14104 * safeZoneH"

class RscText {
    type = 0;
    idc = -1;
    style = 0;
    x = 0; y = 0; w = 0.1; h = 0.04;
    font = "TahomaB";
    sizeEx = BR_FONT_SM;
    text = "";
    colorText[] = {1,1,1,1};
    colorBackground[] = {0,0,0,0};
    shadow = 0;
};

class RscPicture {
    type = 0;
    idc = -1;
    style = 48;
    x = 0; y = 0; w = 0.1; h = 0.1;
    font = "TahomaB";
    sizeEx = 0;
    text = "";
    colorText[] = {1,1,1,1};
    colorBackground[] = {0,0,0,0};
    shadow = 0;
};

class RscButton {
    type = 1;
    idc = -1;
    style = 0;
    x = 0; y = 0; w = 0.1; h = 0.04;
    font = "TahomaB";
    sizeEx = BR_FONT_SM;
    text = "";
    action = "";
    colorText[] = {1,1,1,1};
    colorBackground[] = {0,0,0,1};
    colorBackgroundActive[] = {0.6,0.6,0.6,1};
    colorBackgroundDisabled[] = {0,0,0,0};
    colorDisabled[] = {0.4,0.4,0.4,1};
    colorFocused[] = {0,0,0,1};
    colorShadow[] = {0,0,0,0};
    colorBorder[] = {0,0,0,1};
    offsetX = 0;
    offsetY = 0;
    offsetPressedX = 0;
    offsetPressedY = 0;
    borderSize = 0;
    soundEnter[] = {"", 0, 1};
    soundPush[] = {"", 0, 1};
    soundClick[] = {"", 0, 1};
    soundEscape[] = {"", 0, 1};
};

// ── HUD ─────────────────────────────────────────────────────
class RscTitles {
    class BR_HUD {
        idd = 9001;
        movingEnable = 0;
        enableSimulation = 1;
        duration = 1e10;
        fadein = 0;
        fadeout = 0;
        onLoad = "uiNamespace setVariable ['br_display', _this select 0]";

        class Controls {

            // ── LAP display (top left) ───────────────────────────
            class LAP_BG : RscText {
                idc = 1020;
                x = "safeZoneX + 0.01 * safeZoneW";
                y = "safeZoneY + 0.10  * safeZoneH";
                w = "0.09  * safeZoneW";
                h = "0.05 * safeZoneH";
                colorBackground[] = {0, 0, 0, 0.4};
                text = "";
            };
            class LAP_Label : RscText {
                idc = 1021;
                x = "safeZoneX + 0.02 * safeZoneW";
                y = "safeZoneY + 0.11 * safeZoneH";
                w = "0.09  * safeZoneW";
                h = "0.028 * safeZoneH";
                sizeEx = BR_FONT_XL;
                font = "PuristaBold";
                colorText[] = {0.518, 0.702, 0.996, 1};
                colorBackground[] = {0, 0, 0, 0};
                style = 2;
                text = "LAP";
            };
            class LapCounter : RscText {
                idc = 1001;
                x = "safeZoneX + 0.02 * safeZoneW";
                y = "safeZoneY + 0.098 * safeZoneH";
                w = "0.09  * safeZoneW";
                h = "0.105 * safeZoneH";
                sizeEx = BR_FONT_3XL;
                font = "PuristaBold";
                colorText[] = {1, 0.84, 0, 1};
                text = "?";
            };
            class LAP_Total : RscText {
                idc = 1022;
                x = "safeZoneX + 0.045 * safeZoneW";
                y = "safeZoneY + 0.14 * safeZoneH";
                w = "0.09  * safeZoneW";
                h = "0.050 * safeZoneH";
                sizeEx = BR_FONT_2XL;
                font = "PuristaBold";
                colorText[] = {1, 0.84, 0, 1};
                text = "/?";
            };

            // ── POS display (top right) ──────────────────────────
            class POS_BG : RscText {
                idc = 1014;
                x = "safeZoneX + 0.90 * safeZoneW";
                y = "safeZoneY + 0.10  * safeZoneH";
                w = "0.09  * safeZoneW";
                h = "0.05 * safeZoneH";
                colorBackground[] = {0, 0, 0, 0.4};
                text = "";
            };
            class POS_Label : RscText {
                idc = 1015;
                x = "safeZoneX + 0.90 * safeZoneW";
                y = "safeZoneY + 0.11 * safeZoneH";
                w = "0.09  * safeZoneW";
                h = "0.028 * safeZoneH";
                sizeEx = BR_FONT_XL;
                font = "PuristaBold";
                colorText[] = {0.518, 0.702, 0.996, 1};
                colorBackground[] = {0, 0, 0, 0};
                style = 2;
                text = "POS";
            };
            class POS_Rank : RscText {
                idc = 1016;
                x = "safeZoneX + 0.905 * safeZoneW";
                y = "safeZoneY + 0.098 * safeZoneH";
                w = "0.09  * safeZoneW";
                h = "0.105 * safeZoneH";
                sizeEx = BR_FONT_3XL;
                font = "PuristaBold";
                colorText[] = {1, 0.84, 0, 1};
                text = "?";
            };
            class POS_Total : RscText {
                idc = 1017;
                x = "safeZoneX + 0.90 * safeZoneW";
                y = "safeZoneY + 0.14 * safeZoneH";
                w = "0.09  * safeZoneW";
                h = "0.050 * safeZoneH";
                sizeEx = BR_FONT_2XL;
                font = "PuristaBold";
                colorText[] = {1, 0.84, 0, 1};
                style = 2;
                text = "/?";
            };

            class LeaderboardBG : RscText {
                idc = 1002;
                x = "safeZoneX + 0.01 * safeZoneW";
                y = "safeZoneY + 0.250 * safeZoneH";
                w = "0.20 * safeZoneW";
                h = "0.42 * safeZoneH";
                colorBackground[] = {0, 0, 0, 0};
                text = "";
            };

            class LeaderboardHeader : RscText {
                idc = 1009;
                x = "safeZoneX + 0.01  * safeZoneW";
                y = "safeZoneY + 0.250 * safeZoneH";
                w = "0.186 * safeZoneW";
                h = "0.056 * safeZoneH";
                sizeEx = BR_FONT_XL;
                font = "PuristaBold";
                colorText[] = {1, 0.84, 0, 1};
                style = 0;
                text = "PLAYERS";
            };

            class LeaderboardText {
                type = 13; // CT_STRUCTURED_TEXT
                idc = 1003;
                x = "safeZoneX + 0.01  * safeZoneW";
                y = "safeZoneY + 0.316 * safeZoneH";
                w = "0.186 * safeZoneW";
                h = "0.35  * safeZoneH";
                size = BR_FONT_MD;
                colorText[] = {1, 1, 1, 1};
                font = "PuristaBold";
                style = 0;
                shadow = 0;
                colorBackground[] = {0, 0, 0, 0};
                text = "";
            };

            class DeltaTime : RscText {
                idc = 1006;
                x = "safeZoneX + 0.87  * safeZoneW";
                y = "safeZoneY + 0.945 * safeZoneH";
                w = "0.11  * safeZoneW";
                h = "0.033 * safeZoneH";
                sizeEx = BR_FONT_SM;
                font = "PuristaMedium";
                colorText[] = {1, 0.3, 0.3, 1};
                colorBackground[] = {0, 0, 0, 0.4};
                style = 2;
                text = "";
            };

            class CountdownText : RscText {
                idc = 1004;
                x = "safeZoneX + 0.44 * safeZoneW";
                y = "safeZoneY + 0.36 * safeZoneH - 0.30";
                w = "0.12 * safeZoneW";
                h = "0.18 * safeZoneH";
                sizeEx = BR_FONT_4XL;
                font = "PuristaBold";
                colorText[] = {1, 0.3, 0, 1};
                style = 2;
                text = "";
            };

            class LapBannerBg : RscText {
                idc = 1018;
                x = "safeZoneX";
                y = "safeZoneY + 0.326 * safeZoneH";
                w = "safeZoneW";
                h = "0.168 * safeZoneH";
                sizeEx = 0;
                colorBackground[] = {0, 0, 0, 0.4};
                colorText[] = {0, 0, 0, 0};
                style = 0;
                text = "";
            };

            class LapBanner : RscText {
                idc = 1005;
                x = "safeZoneX + 0.27 * safeZoneW";
                y = "safeZoneY + 0.34 * safeZoneH";
                w = "0.46 * safeZoneW";
                h = "0.14 * safeZoneH";
                sizeEx = BR_FONT_4XL;
                font = "PuristaBold";
                colorText[] = {1, 1, 1, 1};
                colorBackground[] = {0, 0, 0, 0};
                style = 2;
                text = "";
            };

            class HunterAlert : RscText {
                idc = 1007;
                x = "safeZoneX + 0.39  * safeZoneW";
                y = "safeZoneY + 0.08  * safeZoneH";
                w = "0.22  * safeZoneW";
                h = "0.056 * safeZoneH";
                sizeEx = BR_FONT_SM;
                font = "PuristaBold";
                colorText[] = {1, 0.1, 0.1, 1};
                colorBackground[] = {0.12, 0, 0, 0.4};
                style = 2;
                text = "";
            };

            class BestLapBanner : RscText {
                idc = 1008;
                x = "safeZoneX + 0.28  * safeZoneW";
                y = "safeZoneY + 0.53  * safeZoneH";
                w = "0.44  * safeZoneW";
                h = "0.05  * safeZoneH";
                sizeEx = BR_FONT_SM;
                font = "PuristaBold";
                colorText[] = {0.4, 1, 0.4, 1};
                colorBackground[] = {0, 0, 0, 0.4};
                style = 2;
                text = "";
            };

            class ReadyStatus : RscText {
                idc = 1011;
                x = "safeZoneX + 0.39  * safeZoneW";
                y = "safeZoneY + 0.076 * safeZoneH";
                w = "0.22  * safeZoneW";
                h = "0.056 * safeZoneH";
                sizeEx = BR_FONT_XL;
                font = "PuristaMedium";
                colorText[] = {0.4, 1, 0.4, 1};
                colorBackground[] = {0, 0, 0, 0.4};
                style = 2;
                text = "";
            };

            class ThrottleHint : RscText {
                idc = 1012;
                x = "safeZoneX + 0.2  * safeZoneW";
                y = "safeZoneY + 0.44 * safeZoneH";
                w = "0.6   * safeZoneW";
                h = "0.045 * safeZoneH";
                sizeEx = BR_FONT_XS;
                font = "RobotoCondensed";
                colorText[] = {1, 1, 1, 1};
                colorBackground[] = {0, 0, 0, 0};
                style = 2;
                text = "";
            };

            class GateDirectionArrow : RscPicture {
                idc = 1010;
                x = "safeZoneX + 0.475 * safeZoneW";
                y = "safeZoneY + 0.475 * safeZoneH";
                w = "0.05 * safeZoneW";
                h = "0.05 * safeZoneH";
                text = "\A3\ui_f\data\map\markers\military\arrow_CA.paa";
                colorBackground[] = {0, 0, 0, 0};
            };
        };

        // ── 3D Objects ──────────────────────────────────────────
        // x/y in normalized screen space (0..1), NO safeZone expressions
        // Control camera looks in +Y direction (North)
        // direction/up in config: Y and Z are swapped compared to script
        //   Script [x,y,z] → Config {x,z,y}
        class Objects {
            class GateArrow3D {
                idc = 1013;
                type = 82;   // CT_OBJECT_CONTAINER
                model = "\A3\Misc_F\Helpers\Sign_Arrow_Direction_F.p3d";
                scale = 0.55;
                direction[] = {0, 0, 1};
                up[] = {0, 1, 0};
                x    = 0.5;
                y    = "safeZoneY + 0.17094 * safeZoneH";
                z    = 1.4;
                xBack = 0.5;
                yBack = "safeZoneY + 0.17094 * safeZoneH";
                zBack = 1.4;
                inBack = 0;
                enableZoom = 0;
                zoomDuration = 0.001;
            };
        };
    };
};

// ── Finish-Screen ────────────────────────────────────────────
class BR_FINISH {
    idd = 9002;
    movingEnable = 0;

    class Controls {

        class BG : RscText {
            idc = 2000;
            x = "safeZoneX + 0.34 * safeZoneW";
            y = "safeZoneY + 0.09 * safeZoneH";
            w = "0.32 * safeZoneW";
            h = "0.80 * safeZoneH";
            colorBackground[] = {0, 0, 0, 0.4};
            text = "";
        };

        class Title : RscText {
            idc = 2001;
            x = "safeZoneX + 0.22 * safeZoneW";
            y = "safeZoneY + 0.12 * safeZoneH";
            w = "0.56 * safeZoneW";
            h = "0.07 * safeZoneH";
            sizeEx = BR_FONT_LG;
            font = "PuristaBold";
            colorText[] = {1, 1, 1, 1};
            style = 2;
            text = "RACE RESULTS";
        };

        class Divider : RscText {
            idc = 2005;
            x = "safeZoneX + 0.35  * safeZoneW";
            y = "safeZoneY + 0.182 * safeZoneH";
            w = "0.30  * safeZoneW";
            h = "0.003 * safeZoneH";
            colorBackground[] = {1, 0.84, 0, 0.6};
            text = "";
        };

        class HeaderDivider : RscText {
            idc = 2009;
            x = "safeZoneX + 0.35  * safeZoneW";
            y = "safeZoneY + 0.215 * safeZoneH";
            w = "0.30  * safeZoneW";
            h = "0.001 * safeZoneH";
            colorBackground[] = {1, 1, 1, 0.15};
            text = "";
        };

        class BtnClose : RscButton {
            idc = 2004;
            x = "safeZoneX + 0.4   * safeZoneW";
            y = "safeZoneY + 0.78  * safeZoneH";
            w = "0.2   * safeZoneW";
            h = "0.052 * safeZoneH";
            sizeEx = BR_FONT_LG;
            font = "PuristaMedium";
            colorText[] = {1, 1, 1, 1};
            colorBackground[] = {0.18, 0.18, 0.18, 0.95};
            colorBackgroundActive[] = {0.35, 0.35, 0.35, 1};
            text = "Continue";
            action = "closeDialog 0;";
        };
    };
};
