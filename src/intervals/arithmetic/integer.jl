# This file contains the functions described as "Integer functions" in Section
# 9.1 of the IEEE Standard 1788-2015 and required for set-based flavor in
# Section 10.5.3

# decoration of a step function with range `r`; `jump` tells whether `x` contains a
# discontinuity point, which can only be a bound of `x` when `r` is thin
_step_decoration(r::BareInterval, jump::Bool) = ifelse(isthin(r), ifelse(jump, dac, com), def)

_ishalfinteger(x::AbstractFloat) = !isinteger(x) & isinteger(_fexact(ldexp, x, 1))
_ishalfinteger(x::Rational) = denominator(x) == 2

"""
    sign(x::BareInterval)
    sign(x::Interval)

Implement the `sign` function of the IEEE Standard 1788-2015 (Table 9.1).
"""
function Base.sign(x::BareInterval{T}) where {T<:NumTypes}
    isempty_interval(x) && return x
    lo, hi = bounds(x)
    return _unsafe_bareinterval(T, sign(lo), sign(hi))
end

function Base.sign(x::Interval)
    bx = bareinterval(x)
    r = sign(bx)
    d = min(decoration(x), _step_decoration(r, in_interval(0, bx)))
    return _unsafe_interval(r, d, isguaranteed(x))
end

# `z / |z|`, and 0 at 0; each component depends on both components of `z`
function Base.sign(x::Complex{Interval{T}}) where {T<:NumTypes}
    a, b = reim(x)
    t = isguaranteed(a) & isguaranteed(b)
    isnai(x) && return _min_decoration(nai(x), ill, t)
    isempty_interval(x) && return _min_decoration(emptyinterval(x), trv, t)
    d = min(decoration(a), decoration(b))
    isthinzero(x) && return complex(_unsafe_interval(bareinterval(a), min(d, dac), t), _unsafe_interval(bareinterval(b), min(d, dac), t))
    # continuous away from 0; the components lie in [-1, 1] even when `|z|` is rounded
    d = ifelse(in_interval(0, a) & in_interval(0, b), min(d, def), d)
    r = x / abs(x)
    u = _unsafe_bareinterval(T, -one(T), one(T))
    return complex(_unsafe_interval(intersect_interval(bareinterval(real(r)), u), d, t),
        _unsafe_interval(intersect_interval(bareinterval(imag(r)), u), d, t))
end

"""
    ceil(x::BareInterval)
    ceil(x::Interval)

Implement the `ceil` function of the IEEE Standard 1788-2015 (Table 9.1).
"""
function Base.ceil(x::BareInterval{T}) where {T<:NumTypes}
    isempty_interval(x) && return x
    lo, hi = bounds(x)
    return _unsafe_bareinterval(T, _fexact(ceil, lo), _fexact(ceil, hi))
end

function Base.ceil(x::Interval)
    bx = bareinterval(x) # an NaI has no bounds as an `Interval`
    r = ceil(bx)
    d = min(decoration(x), _step_decoration(r, isinteger(sup(bx))))
    return _unsafe_interval(r, d, isguaranteed(x))
end

"""
    floor(x::BareInterval)
    floor(x::Interval)

Implement the `floor` function of the IEEE Standard 1788-2015 (Table 9.1).
"""
function Base.floor(x::BareInterval{T}) where {T<:NumTypes}
    isempty_interval(x) && return x
    lo, hi = bounds(x)
    return _unsafe_bareinterval(T, _fexact(floor, lo), _fexact(floor, hi))
end

function Base.floor(x::Interval)
    bx = bareinterval(x)
    r = floor(bx)
    d = min(decoration(x), _step_decoration(r, isinteger(inf(bx))))
    return _unsafe_interval(r, d, isguaranteed(x))
end

"""
    trunc(x::BareInterval)
    trunc(x::Interval)

Implement the `trunc` function of the IEEE Standard 1788-2015 (Table 9.1).
"""
function Base.trunc(x::BareInterval{T}) where {T<:NumTypes}
    isempty_interval(x) && return x
    lo, hi = bounds(x)
    return _unsafe_bareinterval(T, _fexact(trunc, lo), _fexact(trunc, hi))
end

function Base.trunc(x::Interval)
    bx = bareinterval(x)
    r = trunc(bx)
    d = min(decoration(x), _step_decoration(r, (isinteger(inf(bx)) & (inf(bx) > 0)) | (isinteger(sup(bx)) & (sup(bx) < 0))))
    return _unsafe_interval(r, d, isguaranteed(x))
end

"""
    round(x::BareInterval, [RoundingMode])
    round(x::Interval, [RoundingMode])

Return an interval with the bounds of `x` rounded to an integer.

Implement the functions `roundTiesToEven` and `roundTiesToAway` of the IEEE Standard 1788-2015.
"""
Base.round(x::Union{BareInterval,Interval}; kwargs...) =
    isempty(kwargs) ? round(x, RoundNearest) : round(x, RoundNearest; kwargs...)
# `digits` and `sigdigits` give a decimal, not a bound; Base's method recurses on an interval
Base.round(x::Union{BareInterval,Interval}, r::RoundingMode; kwargs...) =
    throw(ArgumentError(isempty(kwargs) ? "`round` with $r is not supported for intervals" : "`round` with keyword arguments is not supported for intervals"))
Base.round(x::Union{BareInterval,Interval}, ::RoundingMode{:ToZero}) = trunc(x)
Base.round(x::Union{BareInterval,Interval}, ::RoundingMode{:Up}) = ceil(x)
Base.round(x::Union{BareInterval,Interval}, ::RoundingMode{:Down}) = floor(x)

for (S, R) ∈ ((:(:Nearest), :RoundNearest), (:(:NearestTiesAway), :RoundNearestTiesAway))
    @eval begin
        function Base.round(x::BareInterval{T}, ::RoundingMode{$S}) where {T<:NumTypes}
            isempty_interval(x) && return x
            lo, hi = bounds(x)
            return _unsafe_bareinterval(T, _fexact(round, lo, $R), _fexact(round, hi, $R))
        end

        function Base.round(x::Interval, ::RoundingMode{$S})
            bx = bareinterval(x)
            r = round(bx, $R)
            d = min(decoration(x), _step_decoration(r, _ishalfinteger(inf(bx)) | _ishalfinteger(sup(bx))))
            return _unsafe_interval(r, d, isguaranteed(x))
        end
    end
end
