# This file contains the functions described as "Power functions" in Section 9.1
# of the IEEE Standard 1788-2015 and required for set-based flavor in Section
# 10.5.3
# Some of the "Recommended operations" (Section 10.6.1) are also present

# power mechanism used in `^`

"""
    PowerMode

Power mode type for `^`.

Available mode types:
- `:fast` (default): `x ^ y` is semantically equivalent to `fastpow(x, y)`,
    unless `isthininteger(y)` is true in which case it is semantically
    equivalent to `fastpown(x, sup(y))`.
- `:slow`: `x ^ y` is semantically equivalent to `pow(x, y)`, unless
    `isthininteger(y)` is true in which case it is semantically equivalent to
    `pown(x, sup(y))`.
"""
struct PowerMode{T} end

#

"""
    ^(x::BareInterval, y::BareInterval)
    ^(x::Interval, y::Interval)

Compute the power of `x` by `y`. This function is not part of the IEEE Standard 1788-2015, but
it follows the rules of the standard. Its behaviour depends on `y` and on the current
[`PowerMode`](@ref):

- if `y` is a thin integer `n`, then `x ^ y` is the interval extension of the
  point function `x -> x^n`, which is defined for negative values of `x`; this
  is [`pown`](@ref) in `:slow` mode and [`fastpown`](@ref) in `:fast` mode.

- otherwise, `x ^ y` is the interval extension of the point function
  `(x, y) -> exp(y * log(x))`, which is only defined for positive values of
  `x`; this is [`pow`](@ref) in `:slow` mode and [`fastpow`](@ref) in `:fast`
  mode. In particular, the part of `x` lying in `(-Inf, 0)` is discarded.

See also: [`pow`](@ref), [`pown`](@ref), [`fastpow`](@ref) and
[`fastpown`](@ref).

# Examples

```jldoctest
julia> using IntervalArithmetic

julia> setdisplay(:full);

julia> bareinterval(2, 3) ^ bareinterval(2)
BareInterval{Float64}(4.0, 9.0)

julia> interval(-1, 1) ^ interval(3)
Interval{Float64}(-1.0, 1.0, com, true)

julia> interval(-1, 1) ^ interval(-3)
Interval{Float64}(-Inf, Inf, trv, true)

julia> interval(-4, -2) ^ interval(2) # thin integer exponent, `pown` is used
Interval{Float64}(4.0, 16.0, com, true)

julia> interval(-4, -2) ^ interval(2.5) # otherwise `pow` is used
∅_trv
```
"""
function Base.:^(x::BareInterval, y::BareInterval)
    isthininteger(y) || return _select_pow(x, y)
    return _select_pown(first(promote(x, y)), _integer(sup(y)))
end

function Base.:^(x::Interval, y::Interval)
    isthininteger(y) || return _select_pow(x, y)
    r = _select_pown(first(promote(x, y)), _integer(sup(y)))
    d = min(decoration(r), decoration(y))
    t = isguaranteed(r) & isguaranteed(y)
    return _unsafe_interval(bareinterval(r), d, t)
end

# `Integer` throws for an integer float beyond the range of `Int`
_integer(x) = typemin(Int) ≤ x ≤ typemax(Int) ? Int(x) : BigInt(x)

for T ∈ (:Interval, :(Complex{<:Interval})), S ∈ (:Integer, :Rational, :AbstractFloat, :ExactReal, :Complex)
    @eval Base.:^(x::$T, y::$S) = _plain_pow(x, y)
end

# A plain or exact exponent: an integer value selects `x -> x^n` and is kept exact (rounded to
# a thick interval, it would select `pow`); an integer keeps the bound type of `x`, as a literal
# exponent, and a float promotes it, as in other operations. Otherwise the exponent is converted
# to an interval, a rational one in its own type. A plain exponent sets the NG flag
function _plain_pow(x, y::Real)
    v = _value(y)
    r = if v isa Integer
        _select_pown(x, v)
    elseif v isa Rational
        x ^ convert(Interval{promote_numtype(typeof(v), typeof(v))}, y)
    elseif isinteger(v)
        _select_pown(first(promote(x, y)), _integer(v))
    else
        ^(promote(x, y)...)
    end
    return _min_decoration(r, com, y isa ExactReal)
end
# a complex exponent with an integer value is that integer
_plain_pow(x, y::Complex) = iszero(imag(y)) & isinteger(real(y)) ? complex(x) ^ real(y) : ^(promote(x, y)...)

# a plain or exact base is converted alone: the exponent keeps its own bound type
Base.:^(x::Real, y::Interval) = first(promote(x, y)) ^ y
Base.:^(::Irrational{:ℯ}, y::Interval) = exp(y) # needed to resolve ambiguity
Base.:^(x::BareInterval, n::ExactReal{<:Integer}) = _select_pown(x, n.value)
Base.:^(x::BareInterval, y::ExactReal) = x ^ BareInterval(y)
Base.:^(x::ExactReal, y::BareInterval) = BareInterval(x) ^ y

# `BareInterval` has no `convert` method for scalar exponents.
Base.:^(x::BareInterval, n::Integer) = ^(x, n//one(n))
Base.:^(x::BareInterval, y::Rational) = ^(x, bareinterval(typeof(y), y))

# power for complex intervals
# See Improve power of complex intervals #745 for a description of the algorithm
# as for real intervals, a thin integer `y` gives `x -> x^y`; otherwise `x ^ y` is
# `exp(y * log(x))`, extended at `x = 0` by `0` where `real(y) > 0`

function Base.:^(x::Complex{<:Interval}, y::Complex{<:Interval})
    d = min(decoration(x), decoration(y))
    t = isguaranteed(x) & isguaranteed(y)
    d == ill && return _min_decoration(nai(promote_type(typeof(x), typeof(y))), d, t)
    # the integer is read in the bound type of `y`, before any promotion
    isthinzero(imag(y)) & isthininteger(real(y)) && return _min_decoration(_select_pown(first(promote(x, y)), _integer(sup(real(y)))), d, t)
    # `_complex_pow` builds parts of its result from constants
    return _min_decoration(_complex_pow(promote(x, y)...), d, t)
end

# rational bounds: computed with floating-point bounds, then rounded outward, as `pow`
_complex_pow(x::Complex{Interval{T}}, y::Complex{Interval{T}}) where {T<:RatNumType} =
    convert(Complex{Interval{T}}, _complex_pow(float(x), float(y)))

function _complex_pow(x::Complex{Interval{T}}, y::Complex{Interval{T}}) where {T<:FloatNumType}
    (isempty_interval(x) | isempty_interval(y)) && return emptyinterval(Complex{Interval{T}})
    if isthinzero(x)
        sup(real(y)) > 0 || return emptyinterval(Complex{Interval{T}})
        return _min_decoration(zero(Complex{Interval{T}}), ifelse(inf(real(y)) > 0, com, trv), true)
    end
    if isbounded(y) & isthinzero(imag(y))
        p = real(y)
        logx = log(x)
        a, b = bounds(p)
        # one slice per integer: bound the work
        ((b - a > 64) | !(-0x1p62 < a) | !(b < 0x1p62)) && return exp(y * log(x))
        kmin = ceil(Int64, a)
        kmax = floor(Int64, b)
        if kmax - kmin < 1 # only one integer in the interval
            n = round(Int64, mid(p)) # pick nearest integer
            return _pow(x, n, p - exact(n), logx)
        end
        # kmin slice
        u = interval(T, inf(p - exact(kmin)), 0.5)
        res = _pow(x, kmin, u, logx)
        u = interval(T, -0.5, 0.5)
        for k ∈ kmin+1:kmax-1
            res = union_interval(res, _pow(x, k, u, logx); dec = :auto)
        end
        # kmax slice
        u = interval(T, -0.5, sup(p - exact(kmax)))
        res = union_interval(res, _pow(x, kmax, u, logx); dec = :auto)
        return res
    end
    return exp(y * log(x))
end

_pow(x, n, u, logx) = fastpown(x, n) * exp(u * logx) # `x^(n+u)` for `x != 0`

# cap the decoration at `d`, and set the "NG" flag unless `t`
function _min_decoration(x::Interval{T}, d::Decoration, t::Bool) where {T<:NumTypes}
    d = min(decoration(x), d)
    t = isguaranteed(x) & t
    d == ill && return _unsafe_interval(emptyinterval(BareInterval{T}), ill, t)
    return _unsafe_interval(_bareinterval(x), d, t)
end
_min_decoration(x::Complex{<:Interval}, d::Decoration, t::Bool) =
    complex(_min_decoration(real(x), d, t), _min_decoration(imag(x), d, t))

Base.:^(x::Complex{<:Interval}, y::Interval) = x ^ complex(y)
Base.:^(x::Interval, y::Complex{<:Interval}) = complex(x) ^ y

# needed to avoid method ambiguities with Base
Base.:^(x::Complex{Interval{T}}, y::Complex{Interval{T}}) where {T<:NumTypes} =
    invoke(^, Tuple{Complex{<:Interval},Complex{<:Interval}}, x, y)
Base.:^(x::Complex{Interval{T}}, y::Interval{T}) where {T<:NumTypes} = x ^ complex(y)
Base.:^(x::Complex{<:Interval}, n::Bool) = x ^ (n//one(n))

# overwrite behaviour for small integer powers from https://github.com/JuliaLang/julia/pull/24240
Base.literal_pow(::typeof(^), x::BareInterval, ::Val{n}) where {n} = _select_pown(x, n)
Base.literal_pow(::typeof(^), x::Interval, ::Val{n}) where {n} = _select_pown(x, n)
Base.literal_pow(::typeof(^), x::Complex{<:Interval}, ::Val{n}) where {n} = _select_pown(x, n)

# helper functions for power

_select_pow(x, y) = _select_pow(default_power(), x, y)
_select_pown(x, y) = _select_pown(default_power(), x, y)
_select_pown(x::Complex{<:Interval}, n) = fastpown(x, n) # no `pown` for complex intervals

_select_pow(::PowerMode{:fast}, x, y) = fastpow(x, y)
_select_pown(::PowerMode{:fast}, x, y) = fastpown(x, y)
_select_pow(::PowerMode{:slow}, x, y) = pow(x, y)
_select_pown(::PowerMode{:slow}, x, y) = pown(x, y)

"""
    pow(x::BareInterval, y::BareInterval)
    pow(x::Interval, y::Interval)

Compute the power of `x` by `y`, that is the interval extension of the point
function `(x, y) -> exp(y * log(x))`. This point function is only defined for
`x > 0`, together with `x = 0` whenever `y > 0` where it is extended by
continuity. Accordingly:

- the part of `x` lying in `(-Inf, 0)` is discarded; in particular the result
  is empty whenever `sup(x) < 0`.

- the decoration of the result is `trv` whenever the pair `(x, y)` is not
  contained in the domain of definition.

Even if `y` is a thin integer `n`, this is not equivalent to `pown(x, n)`, since
the point function `x -> x^n` is also defined for negative values of `x`. Note
also that `pow` is not an alias for `^`, which dispatches on `pown` for thin
integer exponents.

Implement the `pow` function of the IEEE Standard 1788-2015 (Table 9.1).

See also: [`fastpow`](@ref), [`pown`](@ref) and [`fastpown`](@ref).

# Examples

```jldoctest
julia> using IntervalArithmetic

julia> setdisplay(:full);

julia> pow(bareinterval(2, 3), bareinterval(2))
BareInterval{Float64}(4.0, 9.0)

julia> pow(interval(-1, 1), interval(3)) # only the part [0, 1] contributes
Interval{Float64}(0.0, 1.0, trv, true)

julia> pow(interval(-1, 1), interval(-3))
Interval{Float64}(1.0, Inf, trv, true)

julia> pow(interval(-4, -2), interval(2)) # empty, the base is negative
∅_trv
```
"""
pow(x, y)
pow(x::BareInterval{T}, y::BareInterval{T}) where {T<:FloatNumType} = _pow_on_domain(_hull_pow, x, y)
pow(x::BareInterval, y::BareInterval) = pow(promote(x, y)...)
# specialize on rational to improve exactness
pow(x::BareInterval{T}, y::BareInterval{S}) where {T<:NumTypes,S<:RatNumType} =
    BareInterval{promote_numtype(T, S)}(_pow_on_domain(_hull_pow, x, y))

pow(x::BareInterval, n::Integer) = pow(x, n//one(n))
pow(x::Interval, n::Integer) = pow(x, n//one(n))

# helper functions for `pow` and `fastpow`

for f ∈ (:pow, :fastpow)
    @eval begin
        $f(x::BareInterval, y::Real) = $f(x, bareinterval(y))
        $f(x::Interval, y::Real) = $f(x, interval(y))

        function $f(x::Interval, y::Interval)
            bx = bareinterval(x)
            by = bareinterval(y)
            r = $f(bx, by)
            d = min(decoration(x), decoration(y), decoration(r))
            d = min(d, ifelse((inf(bx) > 0) | ((inf(bx) == 0) & (inf(by) > 0)), d, trv))
            return _unsafe_interval(r, d, isguaranteed(x) & isguaranteed(y))
        end
    end
end

# `x^y` restricted to `x ≥ 0`, where `0^y = 0` for `y > 0`; `f` handles `sup(x) > 0`
function _pow_on_domain(f, x::BareInterval{T}, y::BareInterval) where {T<:NumTypes}
    isempty_interval(y) && return emptyinterval(BareInterval{T})
    x = intersect_interval(x, _unsafe_bareinterval(T, zero(T), typemax(T)))
    isempty_interval(x) && return x
    sup(x) == 0 && return ifelse(sup(y) > 0, x, emptyinterval(BareInterval{T}))
    return f(x, y)
end

# an infinite bound of `y` contributes the limit of `x^y`
function _hull_pow(x::BareInterval{T}, y::BareInterval) where {T<:NumTypes}
    a, b = bounds(y)
    isthin(y) && return _thin_pow(x, b)
    if isinf(a) & isinf(b)
        isthinone(x) && return x
        return _unsafe_bareinterval(T, zero(T), typemax(T))
    elseif isinf(b)
        r = _thin_pow(x, a)
        R = numtype(r)
        return _unsafe_bareinterval(R, ifelse(inf(x) < 1, zero(R), inf(r)), ifelse(sup(x) > 1, typemax(R), sup(r)))
    elseif isinf(a)
        r = _thin_pow(x, b)
        R = numtype(r)
        return _unsafe_bareinterval(R, ifelse(sup(x) > 1, zero(R), inf(r)), ifelse(inf(x) < 1, typemax(R), sup(r)))
    end
    return hull(_thin_pow(x, a), _thin_pow(x, b))
end

function _thin_pow(x::BareInterval{T}, y::T) where {T<:FloatNumType}
    isinteger(y) && return pown(x, _integer(y))
    y == 0.5 && return sqrt(x)
    lo = @round(T, inf(x)^y, inf(x)^y)
    hi = @round(T, sup(x)^y, sup(x)^y)
    return hull(lo, hi)
end

function _thin_pow(x::BareInterval{T}, y::Rational{S}) where {T<:NumTypes,S<:Signed}
    isinteger(y) && return pown(x, S(y))
    return pown(rootn(x, denominator(y)), numerator(y))
end

"""
    pown(x::BareInterval, n::Integer)
    pown(x::Interval, n::Integer)

Compute the `n`-th power of `x`, that is the interval extension of the point
function `x -> x^n`. In contrast with [`pow`](@ref), this point function is
defined for every real number when `n ≥ 0`, and for every non-zero real number
when `n < 0`; in particular, negative values of `x` are allowed.

Implement the `pown` function of the IEEE Standard 1788-2015 (Table 9.1).

See also: [`fastpown`](@ref), [`pow`](@ref) and [`fastpow`](@ref).

# Examples

```jldoctest
julia> using IntervalArithmetic

julia> setdisplay(:full);

julia> pown(bareinterval(2, 3), 2)
BareInterval{Float64}(4.0, 9.0)

julia> pown(interval(-1, 1), 3)
Interval{Float64}(-1.0, 1.0, com, true)

julia> pown(interval(-1, 1), -3)
Interval{Float64}(-Inf, Inf, trv, true)

julia> pown(interval(-4, -2), 2)
Interval{Float64}(4.0, 16.0, com, true)
```
"""
function pown(x::BareInterval{T}, n::Integer) where {T<:NumTypes}
    isempty_interval(x) && return x
    n == 0 && return one(BareInterval{T})
    n == 1 && return x
    (n < 0) & isthinzero(x) && return emptyinterval(BareInterval{T})
    if isodd(n)
        isentire_interval(x) && return x
        if n > 0
            inf(x) == 0 && return @round(T, zero(T), sup(x)^n)
            sup(x) == 0 && return @round(T, inf(x)^n, zero(T))
            return @round(T, inf(x)^n, sup(x)^n)
        else
            if inf(x) ≥ 0
                inf(x) == 0 && return @round(T, sup(x)^n, typemax(T))
                return @round(T, sup(x)^n, inf(x)^n)
            elseif sup(x) ≤ 0
                sup(x) == 0 && return @round(T, typemin(T), inf(x)^n)
                return @round(T, sup(x)^n, inf(x)^n)
            else
                return entireinterval(BareInterval{T})
            end
        end
    else
        if n > 0
            if inf(x) ≥ 0
                return @round(T, inf(x)^n, sup(x)^n)
            elseif sup(x) ≤ 0
                return @round(T, sup(x)^n, inf(x)^n)
            else
                return @round(T, mig(x)^n, mag(x)^n)
            end
        else
            if inf(x) ≥ 0
                return @round(T, sup(x)^n, inf(x)^n)
            elseif sup(x) ≤ 0
                return @round(T, inf(x)^n, sup(x)^n)
            else
                return @round(T, mag(x)^n, mig(x)^n)
            end
        end
    end
end

function pown(x::Interval, n::Integer)
    r = pown(bareinterval(x), n)
    d = min(decoration(x), decoration(r))
    d = min(d, ifelse((n < 0) & in_interval(0, x), trv, d))
    return _unsafe_interval(r, d, isguaranteed(x))
end

"""
    rootn(x::BareInterval, n::Integer)
    rootn(x::Interval, n::Integer)

Compute the real `n`-th root of `x`, that is the interval extension of the
point function `x -> x^(1/n)`. This point function is defined for every real
number when `n` is odd, and only for non-negative real numbers when `n` is
even; in the latter case, the part of `x` lying in `(-Inf, 0)` is discarded.
Moreover, it is not defined at `0` when `n` is negative, and nowhere when
`n = 0`. The decoration of the result is `trv` whenever `x` is not contained in
the domain of definition.

Implement the `rootn` function of the IEEE Standard 1788-2015 (Table 10.5).

See also: [`pow`](@ref), [`pown`](@ref), [`fastpow`](@ref) and
[`fastpown`](@ref).

# Examples

```jldoctest
julia> using IntervalArithmetic

julia> setdisplay(:full);

julia> rootn(bareinterval(4, 9), 2)
BareInterval{Float64}(2.0, 3.0)

julia> rootn(interval(-8, -1), 3)
Interval{Float64}(-2.0, -1.0, com, true)

julia> rootn(interval(-8, -1), 2)
∅_trv
```
"""
function rootn(x::BareInterval{T}, n::Integer) where {T<:FloatNumType}
    isempty_interval(x) && return x
    n == 0 && return emptyinterval(BareInterval{T})
    n == 1 && return x
    n == 2 && return sqrt(x)
    n < 0 && return inv(rootn(x, Base.uabs(n))) # `-n` overflows for `typemin`

    domain = _unsafe_bareinterval(T, ifelse(iseven(n), zero(T), typemin(T)), typemax(T))
    x = intersect_interval(x, domain)
    isempty_interval(x) && return x

    return @round(T, rootn(inf(x), n), rootn(sup(x), n))
end

rootn(x::BareInterval{<:RatNumType}, n::Integer) = rootn(float(x), n::Integer)

function rootn(x::Interval{T}, n::Integer) where {T<:NumTypes}
    domain = _unsafe_bareinterval(T, ifelse(iseven(n), zero(T), typemin(T)), typemax(T))
    bx = bareinterval(x)
    r = rootn(bx, n)
    d = min(decoration(x), decoration(r))
    d = min(d, ifelse(issubset_interval(bx, domain), d, trv))
    d = min(d, ifelse((n < 0) & in_interval(0, bx), trv, d))
    return _unsafe_interval(r, d, isguaranteed(x))
end

"""
    hypot(x, y)

Compute the hypotenuse.

Implement the `hypot` function of the IEEE Standard 1788-2015 (Table 10.5).
"""
Base.hypot(x::BareInterval, y::BareInterval) = sqrt(_select_pown(x, 2) + _select_pown(y, 2))

Base.hypot(x::Interval, y::Interval) = sqrt(_select_pown(x, 2) + _select_pown(y, 2))

# Base's algorithm, reached after promotion, drops an operand below a tolerance
Base.Math._hypot(x::T, y::T) where {T<:Union{Interval,Complex{<:Interval}}} = sqrt(abs2(x) + abs2(y))
Base.Math._hypot(x::Tuple{T,Vararg{T}}) where {T<:Union{Interval,Complex{<:Interval}}} = sqrt(sum(abs2, x))

"""
    fastpow(x, y)

A faster implementation of `pow(x, y)`, at the cost of maybe returning a larger
interval. In particular, it obeys the same domain convention, so the part of `x`
lying in `(-Inf, 0)` is discarded.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.

See also: [`pow`](@ref), [`pown`](@ref) and [`fastpown`](@ref).

# Examples

```jldoctest
julia> using IntervalArithmetic

julia> setdisplay(:full);

julia> fastpow(bareinterval(2, 3), bareinterval(2))
BareInterval{Float64}(4.0, 9.0)

julia> fastpow(interval(-4, -2), interval(2)) # empty, the base is negative
∅_trv

julia> fastpown(interval(-4, -2), 2) # `fastpown` is defined for negative bases
Interval{Float64}(4.0, 16.0, com, true)
```
"""
fastpow(x::BareInterval{T}, y::BareInterval{T}) where {T<:FloatNumType} = _pow_on_domain(_fastpow, x, y)
fastpow(x::BareInterval{T}, y::BareInterval{T}) where {T<:RatNumType} = BareInterval{T}(_pow_on_domain(_fastpow, x, y))
fastpow(x::BareInterval, y::BareInterval) = fastpow(promote(x, y)...)

function _fastpow(x::BareInterval, y::BareInterval)
    isthininteger(y) || return exp(y * log(x))
    n = _integer(sup(y))
    n < 0 && return inv(_positive_power_by_squaring(x, Base.uabs(n))) # `-n` overflows for `typemin`
    return _positive_power_by_squaring(x, n)
end

"""
    fastpown(x, n)

A faster implementation of `pown(x, n)`, at the cost of maybe returning a larger
interval. In particular, it obeys the same domain convention so negative values
of `x` are allowed.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.

See also: [`pown`](@ref), [`pow`](@ref) and [`fastpow`](@ref).

# Examples

```jldoctest
julia> using IntervalArithmetic

julia> setdisplay(:full);

julia> fastpown(bareinterval(2, 3), 2)
BareInterval{Float64}(4.0, 9.0)

julia> fastpown(interval(-4, -2), 2)
Interval{Float64}(4.0, 16.0, com, true)

julia> fastpown(interval(-1, 1), -3)
Interval{Float64}(-Inf, Inf, trv, true)
```
"""
function fastpown(x::BareInterval{T}, n::Integer) where {T<:NumTypes}
    isempty_interval(x) && return x
    Base.uabs(n) > 64 && return pown(x, n) # above n=64, pown is faster
    n < 0 && return inv(fastpown(x, Base.uabs(n))) # `-n` overflows for `typemin`
    range = _unsafe_bareinterval(T, ifelse(iseven(n), zero(T), typemin(T)), typemax(T))
    return intersect_interval(_positive_power_by_squaring(x, n), range)
end

function fastpown(x::Interval, n::Integer)
    r = fastpown(bareinterval(x), n)
    d = min(decoration(x), decoration(r))
    d = min(d, ifelse((n < 0) & in_interval(0, x), trv, d))
    return _unsafe_interval(r, d, isguaranteed(x))
end

# the thin zero component, or `x` itself for `n = 0`, may not reach the result
function fastpown(x::Complex{<:Interval}, n::Integer)
    r = _complex_fastpown(x, n)
    # a box with an empty component is empty, also for `n = 0`
    r = ifelse(isempty_interval(x) | isempty_interval(r), emptyinterval(r), r)
    return _min_decoration(r, decoration(x), isguaranteed(x))
end

function _complex_fastpown(x::Complex{<:Interval}, n::Integer)
    if isthinzero(imag(x))
        return complex(fastpown(real(x), n))
    elseif isthinzero(real(x)) # (im * y)^n = im^n * y^n
        yn = fastpown(imag(x), n)
        rem4 = mod(n, 4)
        imn = ifelse(rem4 == 0, 1+0im,
              ifelse(rem4 == 1, 1im,
              ifelse(rem4 == 2, -1+0im, -1im)))
        return exact(imn) * yn
    else
        n < 0 && return inv(_positive_power_by_squaring(x, Base.uabs(n))) # `-n` overflows for `typemin`
        return _positive_power_by_squaring(x, n)
    end
end

# helper function for `fastpow` and `fastpown`

# code inspired by `power_by_squaring(::Any, ::Integer)` in base/intfuncs.jl
Base.@assume_effects :terminates_locally function _positive_power_by_squaring(x, n)
    n == 0 && return one(x)
    n == 1 && return x
    n == 2 && return x*x
    t = trailing_zeros(n) + 1
    n >>= t
    while (t -= 1) > 0
        x *= x
    end
    y = x
    while n > 0
        t = trailing_zeros(n) + 1
        n >>= t
        while (t -= 1) >= 0
            x *= x
        end
        y *= x
    end
    return y
end

#

for (f, doc) ∈ ((:cbrt, "This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard."),
                 (:exp, "Implement the `exp` function of the IEEE Standard 1788-2015 (Table 9.1)."),
                 (:exp2, "Implement the `exp2` function of the IEEE Standard 1788-2015 (Table 9.1)."),
                 (:exp10, "Implement the `exp10` function of the IEEE Standard 1788-2015 (Table 9.1)."),
                 (:expm1, "Implement the `expm1` function of the IEEE Standard 1788-2015 (Table 10.5)."))
    @eval begin
        """
            $($f)(::BareInterval)
            $($f)(::Interval)

        $($doc)
        """
        function Base.$f(x::BareInterval{T}) where {T<:FloatNumType}
            isempty_interval(x) && return x
            return @round(T, $f(inf(x)), $f(sup(x)))
        end

        Base.$f(x::BareInterval{<:RatNumType}) = $f(float(x))

        function Base.$f(x::Interval)
            r = $f(bareinterval(x))
            d = min(decoration(x), decoration(r))
            return _unsafe_interval(r, d, isguaranteed(x))
        end
    end
end

Base.exp(x::Complex{<:Interval}) = exp(real(x)) * cis(imag(x))

Base.exp2(x::Complex{<:Interval}) = exp2(real(x)) * cis(imag(x) * log(interval(numtype(x), 2)))

Base.exp10(x::Complex{<:Interval}) = exp10(real(x)) * cis(imag(x) * log(interval(numtype(x), 10)))

Base.expm1(x::Complex{<:Interval}) = exp(x) - one(Interval{numtype(x)})

#

for f ∈ (:log, :log2, :log10)
    @eval begin
        """
            $($f)(::BareInterval)
            $($f)(::Interval)

        Implement the `$($f)` function of the IEEE Standard 1788-2015 (Table 9.1).
        """
        function Base.$f(x::BareInterval{T}) where {T<:FloatNumType}
            domain = _unsafe_bareinterval(T, zero(T), typemax(T))
            x = intersect_interval(x, domain)
            isempty_interval(x) | (sup(x) == 0) && return emptyinterval(BareInterval{T})
            return @round(T, $f(inf(x)), $f(sup(x)))
        end

        Base.$f(x::BareInterval{<:RatNumType}) = $f(float(x))

        function Base.$f(x::Interval{T}) where {T<:NumTypes}
            domain = _unsafe_bareinterval(T, zero(T), typemax(T))
            bx = bareinterval(x)
            r = $f(bx)
            d = min(decoration(x), decoration(r))
            d = min(d, ifelse(isinterior(bx, domain), d, trv))
            return _unsafe_interval(r, d, isguaranteed(x))
        end
    end
end

Base.log(x::Complex{<:Interval}) = complex(log(abs(x)), angle(x))

Base.log2(x::Complex{<:Interval}) = complex(log2(abs(x)), angle(x)/log(interval(numtype(x), 2)))

Base.log10(x::Complex{<:Interval}) = complex(log10(abs(x)), angle(x)/log(interval(numtype(x), 10)))

"""
    log1p(::BareInterval)
    log1p(::Interval)

Implement the `logp1` function of the IEEE Standard 1788-2015 (Table 10.5).
"""
function Base.log1p(x::BareInterval{T}) where {T<:FloatNumType}
    domain = _unsafe_bareinterval(T, -one(T), typemax(T))
    x = intersect_interval(x, domain)
    isempty_interval(x) | (sup(x) == -1) && return emptyinterval(BareInterval{T})
    return @round(T, log1p(inf(x)), log1p(sup(x)))
end

Base.log1p(x::BareInterval{<:RatNumType}) = log1p(float(x))

function Base.log1p(x::Interval{T}) where {T<:NumTypes}
    domain = _unsafe_bareinterval(T, -one(T), typemax(T))
    bx = bareinterval(x)
    r = log1p(bx)
    d = min(decoration(x), decoration(r))
    d = min(d, ifelse(isinterior(bx, domain), d, trv))
    return _unsafe_interval(r, d, isguaranteed(x))
end

Base.log1p(x::Complex{<:Interval}) = log(one(Interval{numtype(x)}) + x)
