# This file contains the functions described as "Numeric functions" in Section
# 9.4 of the IEEE Std 1788-2015 and required for set-based flavor in Section
# 10.5.9
# See also Section 12.12.8

"""
    inf(x)

Lower bound, or infimum, of `x`. For a zero `AbstractFloat` lower bound, a
negative zero is returned.

Implement the `inf` function of the IEEE Standard 1788-2015 (Table 9.2).

See also: [`sup`](@ref), [`bounds`](@ref), [`mid`](@ref), [`diam`](@ref),
[`radius`](@ref) and [`midradius`](@ref).
"""
inf(x::BareInterval{<:FloatNumType}) = ifelse(iszero(x.lo), copysign(x.lo, -1), x.lo)
function inf(x::BareInterval{BigFloat})
    iszero(x.lo) && return copysign(x.lo, -1)
    return x.lo
end

inf(x::BareInterval{<:RatNumType}) = x.lo

function inf(x::Interval{T}) where {T<:FloatNumType}
    isnai(x) && return convert(T, NaN)
    return inf(bareinterval(x))
end
function inf(x::Interval{<:RatNumType})
    isnai(x) && return throw(ArgumentError("cannot compute the infimum of an NaI; cannot return a `Rational` NaN"))
    return inf(bareinterval(x))
end

inf(x::Real) = inf(interval(x))

"""
    sup(x)

Upper bound, or supremum, of `x`.

Implement the `sup` function of the IEEE Standard 1788-2015 (Table 9.2).

See also: [`inf`](@ref), [`bounds`](@ref), [`mid`](@ref), [`diam`](@ref),
[`radius`](@ref) and [`midradius`](@ref).
"""
sup(x::BareInterval) = x.hi

function sup(x::Interval{T}) where {T<:FloatNumType}
    isnai(x) && return convert(T, NaN)
    return sup(bareinterval(x))
end
function sup(x::Interval{<:RatNumType})
    isnai(x) && return throw(ArgumentError("cannot compute the supremum of an NaI; cannot return a `Rational` NaN"))
    return sup(bareinterval(x))
end

sup(x::Real) = sup(interval(x))

"""
    bounds(x)

Bounds of `x` given as a tuple. Unlike [`inf`](@ref), this function does
not normalize the infimum of the interval.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.

See also: [`inf`](@ref), [`sup`](@ref), [`mid`](@ref), [`diam`](@ref),
[`radius`](@ref) and [`midradius`](@ref).
"""
bounds(x::BareInterval) = (x.lo, x.hi)

function bounds(x::Interval{T}) where {T<:FloatNumType}
    isnai(x) && return (convert(T, NaN), convert(T, NaN))
    return bounds(bareinterval(x))
end
function bounds(x::Interval{<:RatNumType})
    isnai(x) && return throw(ArgumentError("cannot compute the bounds of an NaI; cannot return a `Rational` NaN"))
    return bounds(bareinterval(x))
end

bounds(x::Real) = bounds(interval(x))

# analogues of `nextfloat(typemin(T))` and `prevfloat(typemax(T))` for
# `Rational` bounds (cf. Section 12.12.8); unbounded integer types such as
# `BigInt` have no smallest or largest finite value
_finitemin(::Type{T}) where {T<:AbstractFloat} = nextfloat(typemin(T))
_finitemax(::Type{T}) where {T<:AbstractFloat} = prevfloat(typemax(T))
_finitemin(::Type{Rational{T}}) where {T<:Signed} = convert(Rational{T}, typemin(T))
_finitemax(::Type{Rational{T}}) where {T<:Signed} = convert(Rational{T}, typemax(T))
_finitemin(::Type{Rational{BigInt}}) =
    throw(ArgumentError("there is no smallest finite `Rational{BigInt}`"))
_finitemax(::Type{Rational{BigInt}}) =
    throw(ArgumentError("there is no largest finite `Rational{BigInt}`"))

_midpoint(lo, hi, β) = β * (hi + lo * (1/β - 1))

function _midpoint(lo::BigFloat, hi::BigFloat, β::BigFloat)
    β = BigFloat(β; precision = max(precision(lo), precision(hi), precision(β)))
    γ = _fround(-, _fround(/, one(β), β, RoundNearest), one(β), RoundNearest)
    return _fround(*, β, _fround(+, hi, _fround(*, lo, γ, RoundNearest), RoundNearest), RoundNearest)
end

"""
    mid(x, α = 0.5)

Relative midpoint of `x`, for `α` between 0 and 1 such that `mid(x, 0)` is the
lower bound of the interval, `mid(x, 1)` its upper bound, and `mid(x, 0.5)` its
midpoint. For an unbounded interval, the finite bound is returned whenever `α`
selects its side, and the infinite bound is replaced by the largest finite
value of the bound type otherwise (cf. Section 12.12.8 of the IEEE Standard
1788-2015).

Implement the `mid` function of the IEEE Standard 1788-2015 (Table 9.2).

See also: [`inf`](@ref), [`sup`](@ref), [`bounds`](@ref), [`diam`](@ref),
[`radius`](@ref) and [`midradius`](@ref).
"""
function mid(x::BareInterval{T}, α = 0.5) where {T<:FloatNumType}
    0 < α < 1 || return throw(DomainError(α, "α must be strictly between 0 and 1"))
    isempty_interval(x) && return convert(T, NaN)
    if isentire_interval(x)
        α == 0.5 && return zero(T)
        α > 0.5 && return prevfloat(typemax(T))
        return nextfloat(typemin(T))
    else
        lo, hi = bounds(x)
        if lo == typemin(T) # cf. Section 12.12.8
            return nextfloat(lo)
        end
        if hi == typemax(T) # cf. Section 12.12.8
            return prevfloat(hi)
        end
        β = convert(T, α)
        midpoint = _midpoint(lo, hi, β) # exactly 0.5 * (hi + lo) for β = 0.5
        midpoint = ifelse(isfinite(midpoint), midpoint, (1 - β) * lo + β * hi)
        midpoint = ifelse(midpoint < lo, lo, midpoint)
        midpoint = ifelse(midpoint > hi, hi, midpoint)
        return _normalisezero(midpoint)
    end
end
function mid(x::BareInterval{Rational{T}}, α = 1//2) where {T<:Signed}
    0 < α < 1 || return throw(DomainError(α, "α must be strictly between 0 and 1"))
    isempty_interval(x) && return throw(ArgumentError("cannot compute the midpoint of empty intervals; cannot return a `Rational` NaN"))
    if isentire_interval(x)
        α == 0.5 && return zero(Rational{T})
        α > 0.5 && return _finitemax(Rational{T})
        return _finitemin(Rational{T})
    else
        lo, hi = bounds(x)
        if lo == typemin(Rational{T}) # cf. Section 12.12.8
            return _finitemin(Rational{T})
        end
        if hi == typemax(Rational{T}) # cf. Section 12.12.8
            return _finitemax(Rational{T})
        end
        β = convert(Rational{T}, α)
        return _normalisezero((one(β) - β) * lo + β * hi)
    end
end

function mid(x::Interval{T}, α = 0.5) where {T<:FloatNumType}
    0 < α < 1 || return throw(DomainError(α, "α must be strictly between 0 and 1"))
    isnai(x) && return convert(T, NaN)
    return mid(bareinterval(x), α)
end
function mid(x::Interval{<:RatNumType}, α = 1//2)
    0 < α < 1 || return throw(DomainError(α, "α must be strictly between 0 and 1"))
    isnai(x) && return throw(ArgumentError("cannot compute the midpoint of an NaI; cannot return a `Rational` NaN"))
    return mid(bareinterval(x), α)
end

mid(x::Real, α = 0.5) = mid(interval(x), α)
mid(x::Complex, α = 0.5) = complex(mid(real(x), α), mid(imag(x), α))
# a box with an empty component is empty
mid(x::Complex{<:Interval}, α = 0.5) = isempty_interval(x) ? complex(mid(emptyinterval(real(x)), α), mid(emptyinterval(imag(x)), α)) :
    complex(mid(real(x), α), mid(imag(x), α))

mid(x::AbstractArray, α = 0.5) = mid.(x, α)

"""
    diam(x)

Diameter of `x`. If `x` is complex, then the diameter is the maximum diameter
between its real and imaginary parts.

Implement the `wid` function of the IEEE Standard 1788-2015 (Table 9.2).

See also: [`inf`](@ref), [`sup`](@ref), [`bounds`](@ref), [`mid`](@ref),
[`radius`](@ref) and [`midradius`](@ref).
"""
function diam(x::BareInterval{T}) where {T<:FloatNumType}
    isempty_interval(x) && return convert(T, NaN)
    return _fround(-, sup(x), inf(x), RoundUp) # cf. Section 12.12.8
end
function diam(x::BareInterval{<:RatNumType})
    isempty_interval(x) && return throw(ArgumentError("cannot compute the diameter of empty intervals; cannot return a `Rational` NaN"))
    return _fround(-, sup(x), inf(x), RoundUp) # cf. Section 12.12.8
end

function diam(x::Interval{T}) where {T<:FloatNumType}
    isnai(x) && return convert(T, NaN)
    return diam(bareinterval(x))
end
function diam(x::Interval{<:RatNumType})
    isnai(x) && return throw(ArgumentError("cannot compute the diameter of an NaI; cannot return a `Rational` NaN"))
    return diam(bareinterval(x))
end

diam(x::Real) = diam(interval(x))
diam(x::Complex) = max(diam(real(x)), diam(imag(x)))

"""
    radius(x)

Radius of `x`, such that `issubset_interval(x, mid(x) ± radius(x))`. If `x` is
complex, then the radius is the maximum radius between its real and imaginary
parts.

Implement the `rad` function of the IEEE Standard 1788-2015 (Table 9.2).

See also: [`inf`](@ref), [`sup`](@ref), [`bounds`](@ref), [`mid`](@ref),
[`diam`](@ref) and [`midradius`](@ref).
"""
function radius(x::BareInterval)
    _, r = midradius(x)
    return r
end

function radius(x::Interval{T}) where {T<:FloatNumType}
    isnai(x) && return convert(T, NaN)
    return radius(bareinterval(x))
end
function radius(x::Interval{<:RatNumType})
    isnai(x) && return throw(ArgumentError("cannot compute the radius of an NaI; cannot return a `Rational` NaN"))
    return radius(bareinterval(x))
end

radius(x::Real) = radius(interval(x))
radius(x::Complex) = max(radius(real(x)), radius(imag(x)))

"""
    midradius(x)

Midpoint and radius of `x`.

Function required by the IEEE Standard 1788-2015 in Section 10.5.9 for the
set-based flavor.

See also: [`inf`](@ref), [`sup`](@ref), [`bounds`](@ref), [`mid`](@ref),
[`mid`](@ref) and [`radius`](@ref).
"""
function midradius(x::BareInterval)
    m = mid(x)
    return m, max(_fround(-, m, inf(x), RoundUp), _fround(-, sup(x), m, RoundUp)) # cf. Section 12.12.8
end
function midradius(x::BareInterval{<:RatNumType}) # needed to avoid integer overflow error
    m = mid(x)
    isbounded(x) && return m, max(m - inf(x), sup(x) - m)
    return m, typemax(numtype(x))
end

function midradius(x::Interval{T}) where {T<:FloatNumType}
    isnai(x) && return (convert(T, NaN), convert(T, NaN))
    return midradius(bareinterval(x))
end
function midradius(x::Interval{<:RatNumType})
    isnai(x) && return throw(ArgumentError("cannot compute the midpoint and radius of an NaI; cannot return a `Rational` NaN"))
    return midradius(bareinterval(x))
end

midradius(x::Real) = midradius(interval(x))
midradius(x::Complex) = (mid(x), radius(x))

"""
    mag(x)

Magnitude of `x`.

Implement the `mag` function of the IEEE Standard 1788-2015 (Table 9.2).

See also: [`mig`](@ref).
"""
function mag(x::BareInterval{T}) where {T<:FloatNumType}
    isempty_interval(x) && return convert(T, NaN)
    return max(_fexact(abs, inf(x)), _fexact(abs, sup(x)))
end
function mag(x::BareInterval{<:RatNumType})
    isempty_interval(x) && return throw(ArgumentError("cannot compute the magnitude of empty intervals; cannot return a `Rational` NaN"))
    return max(abs(inf(x)), abs(sup(x)))
end

function mag(x::Interval{T}) where {T<:FloatNumType}
    isnai(x) && return convert(T, NaN)
    return mag(bareinterval(x))
end
function mag(x::Interval{<:RatNumType})
    isnai(x) && return throw(ArgumentError("cannot compute the magnitude of an NaI; cannot return a `Rational` NaN"))
    return mag(bareinterval(x))
end

mag(x::Real) = mag(interval(x))
function mag(x::Complex)
    z = interval(x)
    isempty_interval(z) && return mag(emptyinterval(real(z)))
    return sup(abs(z))
end

"""
    mig(x)

Mignitude of `x`.

Implement the `mig` function of the IEEE Standard 1788-2015 (Table 9.2).

See also: [`mag`](@ref).
"""
function mig(x::BareInterval{T}) where {T<:NumTypes}
    isempty_interval(x) && return convert(T, NaN)
    in_interval(0, x) && return zero(T)
    return min(_fexact(abs, inf(x)), _fexact(abs, sup(x)))
end
function mig(x::BareInterval{T}) where {T<:RatNumType}
    isempty_interval(x) && return throw(ArgumentError("cannot compute the mignitude of empty intervals; cannot return a `Rational` NaN"))
    in_interval(0, x) && return zero(T)
    return min(abs(inf(x)), abs(sup(x)))
end

function mig(x::Interval{T}) where {T<:FloatNumType}
    isnai(x) && return convert(T, NaN)
    return mig(bareinterval(x))
end
function mig(x::Interval{<:RatNumType})
    isnai(x) && return throw(ArgumentError("cannot compute the mignitude of an NaI; cannot return a `Rational` NaN"))
    return mig(bareinterval(x))
end

mig(x::Real) = mig(interval(x))
function mig(x::Complex)
    z = interval(x)
    isempty_interval(z) && return mig(emptyinterval(real(z)))
    return _normalisezero(inf(abs(z)))
end

"""
    dist(x, y)

Upper bound of the Hausdorff distance between `x` and `y`: the bound
differences are rounded upward, and equal bounds, including infinite ones, are
at distance zero.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
function dist(x::BareInterval{T}, y::BareInterval{T}) where {T<:FloatNumType}
    isempty_interval(x) | isempty_interval(y) && return convert(T, NaN)
    return max(_dist(T, inf(x), inf(y)), _dist(T, sup(x), sup(y)))
end
function dist(x::BareInterval{T}, y::BareInterval{T}) where {T<:RatNumType}
    isempty_interval(x) | isempty_interval(y) && return throw(ArgumentError("cannot compute the distance of empty intervals; cannot return a `Rational` NaN"))
    return max(_dist(T, inf(x), inf(y)), _dist(T, sup(x), sup(y)))
end
# promotion would round the bounds outward, which can decrease the distance
function dist(x::BareInterval{T}, y::BareInterval{S}) where {T<:NumTypes,S<:NumTypes}
    isempty_interval(x) | isempty_interval(y) && return dist(promote(x, y)...) # NaN, or an error for rational bounds
    R = promote_numtype(T, S)
    return max(_dist(R, inf(x), inf(y)), _dist(R, sup(x), sup(y)))
end

function dist(x::Interval{T}, y::Interval{T}) where {T<:FloatNumType}
    isnai(x) | isnai(y) && return convert(T, NaN)
    return dist(bareinterval(x), bareinterval(y))
end
function dist(x::Interval{T}, y::Interval{T}) where {T<:RatNumType}
    isnai(x) | isnai(y) && return throw(ArgumentError("cannot compute the distance of an NaI; cannot return a `Rational` NaN"))
    return dist(bareinterval(x), bareinterval(y))
end
function dist(x::Interval, y::Interval)
    R = promote_numtype(numtype(x), numtype(y))
    isnai(x) | isnai(y) && return dist(nai(R), nai(R)) # NaN, or an error for rational bounds
    return dist(bareinterval(x), bareinterval(y))
end

# upper bound of `abs(a - b)` in `R`, with equal infinities at distance zero
function _dist(::Type{R}, a, b) where {R<:NumTypes}
    isinf(a) & isinf(b) && return ifelse(a == b, zero(R), typemax(R))
    a_lo, a_hi = _round(R, a, RoundDown), _round(R, a, RoundUp)
    b_lo, b_hi = _round(R, b, RoundDown), _round(R, b, RoundUp)
    # a finite bound may round to an infinity: only positive differences, no `Inf - Inf`
    d₁ = a_hi > b_lo ? _fround(-, a_hi, b_lo, RoundUp) : zero(R)
    d₂ = b_hi > a_lo ? _fround(-, b_hi, a_lo, RoundUp) : zero(R)
    return max(d₁, d₂)
end
