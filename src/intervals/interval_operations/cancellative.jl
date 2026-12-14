# This file contains the functions described as
# "Cancellative addition and subtraction" in Section 9.2 of the
# IEEE Standard 1788-2015 and required for set-based flavor in Section 10.5.6

"""
    cancelminus(x, y; dec = :default)

Compute the unique interval `z` such that `y + z == x`.

The keyword `dec` argument controls the decoration of the result. It can be
either a specific decoration, or one of two following options:
    - `:default`: if at least one of the input intervals is `ill`,
        then the result is `ill`, otherwise it is `trv` (Section 11.7.1).
    - `:auto`: the output has the minimal decoration of the inputs.

Implement the `cancelMinus` function of the IEEE Standard 1788-2015 (Section 9.2).
"""
function cancelminus(x::BareInterval{T}, y::BareInterval{S}) where {T<:NumTypes,S<:NumTypes}
    R = promote_numtype(T, S)

    isempty_interval(x) & (isempty_interval(y) | !isunbounded(y)) && return emptyinterval(BareInterval{R})

    isunbounded(x) | isunbounded(y) | isempty_interval(y) && return entireinterval(BareInterval{R})

    # no `z` satisfies `y + z == x` when `x` is narrower than `y`
    _cmpdiff(inf(x), inf(y), sup(x), sup(y)) > 0 && return entireinterval(BareInterval{R})

    # `z` grows with `x` and shrinks with `y`
    x_lo, x_hi = _round(R, inf(x), RoundDown), _round(R, sup(x), RoundUp)
    y_lo, y_hi = _round(R, inf(y), RoundUp), _round(R, sup(y), RoundDown)
    z_lo, z_hi = bounds(@round(R, x_lo - y_lo, x_hi - y_hi))

    # corner case 2 (page 62) involving unbounded z
    z_lo == typemax(R) && return _unsafe_bareinterval(R, _finitemax(R), z_hi)
    z_hi == typemin(R) && return _unsafe_bareinterval(R, z_lo, _finitemin(R))

    return _unsafe_bareinterval(R, z_lo, z_hi)
end

function cancelminus(x::Interval, y::Interval; dec = :default)
    d = min(decoration(x), decoration(y))
    d == ill && return _min_decoration(nai(promote_numtype(numtype(x), numtype(y))), ill, isguaranteed(x) & isguaranteed(y)) # one of the inputs is an NaI
    r = cancelminus(_bareinterval(x), _bareinterval(y))
    d = min(d, decoration(r))
    t = isguaranteed(x) & isguaranteed(y)
    return _set_decoration(_unsafe_interval(r, d, t), dec)
end

# sign of `(a - b) - (c - d)`, computed exactly
function _cmpdiff(a::T, b::T, c::T, d::T) where {T<:AbstractFloat}
    if T === BigFloat # all operations at the same precision
        p = max(precision(a), precision(b), precision(c), precision(d))
        a, b, c, d = BigFloat(a; precision = p), BigFloat(b; precision = p), BigFloat(c; precision = p), BigFloat(d; precision = p)
    end
    s, e = _twodiff(a, b)
    t, f = _twodiff(c, d)
    # both overflow: the operands have a magnitude of at least `2^969`, so halving them is exact
    isinf(s) & (s == t) && return _cmpdiff(ldexp(a, -1), ldexp(b, -1), ldexp(c, -1), ldexp(d, -1))
    s == t && return (e > f) - (e < f)
    return (s > t) - (s < t) # rounding to nearest is monotone
end
_cmpdiff(a, b, c, d) = _cmp(_rational(a) - _rational(b), _rational(c) - _rational(d))

# TwoSum: `a - b == s + e` exactly, where `s` is `a - b` rounded to nearest
function _twodiff(a, b)
    s = _rn(-, a, b)
    t = _rn(-, s, a)
    return s, _rn(-, _rn(-, a, _rn(-, s, t)), _rn(+, b, t))
end
_rn(f, x, y) = f(x, y)
_rn(f, x::BigFloat, y::BigFloat) = _fround(f, IntervalRounding{:correct}(), x, y, RoundNearest)

"""
    cancelplus(x, y; dec = :default)

Compute the unique interval `z` such that `z - y == x`; this is semantically
equivalent to `cancelminus(x, -y)`.

The keyword `dec` argument controls the decoration of the result. It can be
either a specific decoration, or one of two following options:
    - `:default`: if at least one of the input intervals is `ill`,
        then the result is `ill`, otherwise it is `trv` (Section 11.7.1).
    - `:auto`: the output has the minimal decoration of the inputs.

Implement the `cancelPlus` function of the IEEE Standard 1788-2015 (Section 9.2).
"""
cancelplus(x::BareInterval, y::BareInterval) = cancelminus(x, -y)

cancelplus(x::Interval, y::Interval; dec = :default) = cancelminus(x, -y; dec = dec)
