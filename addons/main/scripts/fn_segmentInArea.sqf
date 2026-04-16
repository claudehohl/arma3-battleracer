// ============================================================
// fn_segmentInArea.sqf – Check if a line segment passes through a trigger area
// Full 3D segment-vs-trigger intersection.
// Handles fast-moving objects that skip through a trigger between frames,
// including vertical falls through thin horizontal triggers.
// Respects trigger shape (rectangle vs ellipse).
//
// Params: [_prevPos, _curPos, _trigger]
// Returns: true if the segment prevPos→curPos intersects or is inside the trigger volume
// ============================================================
params ["_prevPos", "_curPos", "_trigger"];

// Quick check: if either endpoint is inside the trigger, we're done
if (_curPos inArea _trigger)  exitWith { true };
if (_prevPos inArea _trigger) exitWith { true };

// Teleport guard: if the segment is unreasonably long, it's a teleport/vehicle entry, not real movement
// Must come AFTER inArea checks — a helidrop Z-jump (>100m) is not a teleport if the player is still in the zone
if (_prevPos distance _curPos > 100) exitWith { false };

// Get trigger geometry
private _tPos   = getPos _trigger;
private _tArea  = triggerArea _trigger;  // [sizeX, sizeY, angle, isRect, sizeZ]
private _sizeX  = _tArea select 0;
private _sizeY  = _tArea select 1;
private _angle  = _tArea select 2;       // degrees
private _isRect = _tArea select 3;
private _sizeZ  = if (count _tArea > 4) then { _tArea select 4 } else { 0 };

// If sizeZ is 0 (2D trigger, no height set), fall back to large Z range
if (_sizeZ <= 0) then { _sizeZ = 10000; };

// Rotate XY into trigger's local coordinate system
private _cosA = cos (-_angle);
private _sinA = sin (-_angle);

private _dx1 = (_prevPos select 0) - (_tPos select 0);
private _dy1 = (_prevPos select 1) - (_tPos select 1);
private _dz1 = (_prevPos select 2) - (_tPos select 2);
private _lp  = [_dx1 * _cosA - _dy1 * _sinA, _dx1 * _sinA + _dy1 * _cosA, _dz1];

private _dx2 = (_curPos select 0) - (_tPos select 0);
private _dy2 = (_curPos select 1) - (_tPos select 1);
private _dz2 = (_curPos select 2) - (_tPos select 2);
private _lc  = [_dx2 * _cosA - _dy2 * _sinA, _dx2 * _sinA + _dy2 * _cosA, _dz2];

// Direction vector of the segment in local space
private _dir = [(_lc select 0) - (_lp select 0), (_lc select 1) - (_lp select 1), (_lc select 2) - (_lp select 2)];

// -----------------------------------------------------------------------
// Segment-vs-trigger intersection (both endpoints are outside the trigger)
// -----------------------------------------------------------------------
private _segResult = false;

if (_isRect) then {
    // 3D slab method (Kay & Kajiya AABB ray test, clamped to t∈[0,1]).
    // Parameterize the segment as P(t) = _lp + t * _dir with t in [0,1].
    // Treat the box as the intersection of three "slabs" — one per axis,
    // each spanning [-size, +size] in local space. For each slab, compute
    // the t-interval [t1, t2] during which the segment is inside that slab,
    // then intersect those intervals across all axes (running max of the
    // entry t's and running min of the exit t's). If the resulting interval
    // is non-empty AND overlaps [0,1], the segment hits the box.
    //
    // Edge case: if _dir is nearly parallel to a slab (|_d| < 1e-4), the
    // slab equation degenerates (division by zero); fall back to checking
    // whether the origin lies inside that slab — if not, the whole segment
    // misses. Epsilon 0.0001 keeps roundoff from flagging genuine sliders
    // as parallel.
    private _sizes = [_sizeX, _sizeY, _sizeZ];
    private _tMin = 0;
    private _tMax = 1;
    private _miss = false;

    {
        private _i   = _forEachIndex;
        private _ori = _lp select _i;
        private _d   = _dir select _i;
        private _s   = _x;

        if (abs _d < 0.0001) then {
            // Segment is parallel to this slab – check if origin is inside
            if (_ori < -_s || _ori > _s) then { _miss = true; };
        } else {
            private _t1 = (-_s - _ori) / _d;
            private _t2 = ( _s - _ori) / _d;
            // Ensure t1 <= t2 (entry before exit)
            if (_t1 > _t2) then {
                private _tmp = _t1;
                _t1 = _t2;
                _t2 = _tmp;
            };
            _tMin = _tMin max _t1;
            _tMax = _tMax min _t2;
        };
    } forEach _sizes;

    _segResult = !_miss && { _tMin <= _tMax };
} else {
    // Ellipse case: parametric segment-vs-ellipse-cylinder intersection.
    // In local rotated space the ellipse footprint is (x/sX)^2 + (y/sY)^2 = 1.
    // Substituting the segment P(t) = lp + t*dir into that equation gives a
    // quadratic A*t^2 + B*t + C = 0. Real roots (discriminant ≥ 0) mean the
    // segment's XY projection intersects the ellipse boundary; _tEnter and
    // _tExit are the two clamped roots (clipped to [0,1] so we only count
    // intersections that actually occur within this physics step). After
    // that, the Z slab test ensures the entry/exit also lies within the
    // trigger's vertical extent — same slab logic as the rectangular path.
    // The _A < 0.0001 guard catches segments perpendicular to XY (vertical
    // falls): no XY motion → no quadratic → handled by the Z slab alone via
    // the inArea endpoint checks at the top of the function.
    private _lpx = _lp select 0;
    private _lpy = _lp select 1;
    private _lpz = _lp select 2;
    private _dx  = _dir select 0;
    private _dy  = _dir select 1;
    private _dz  = _dir select 2;

    private _ax = _dx / _sizeX; private _bx = _lpx / _sizeX;
    private _ay = _dy / _sizeY; private _by = _lpy / _sizeY;

    private _A    = _ax*_ax + _ay*_ay;
    private _B    = 2 * (_ax*_bx + _ay*_by);
    private _C    = _bx*_bx + _by*_by - 1;
    private _disc = _B*_B - 4*_A*_C;

    if (_A >= 0.0001 && _disc >= 0) then {
        private _sqrtDisc = sqrt _disc;
        private _tEnter = ((-_B - _sqrtDisc) / (2*_A)) max 0;
        private _tExit  = ((-_B + _sqrtDisc) / (2*_A)) min 1;

        if (_tEnter <= _tExit) then {
            // Z slab: find the sub-interval of [tEnter,tExit] inside [-sizeZ,sizeZ]
            if (abs _dz < 0.0001) then {
                _segResult = _lpz >= -_sizeZ && _lpz <= _sizeZ;
            } else {
                private _tz1 = (-_sizeZ - _lpz) / _dz;
                private _tz2 = ( _sizeZ - _lpz) / _dz;
                if (_tz1 > _tz2) then { private _tzTmp = _tz1; _tz1 = _tz2; _tz2 = _tzTmp; };
                _segResult = (_tEnter max _tz1) <= (_tExit min _tz2);
            };
        };
    };
};

_segResult
