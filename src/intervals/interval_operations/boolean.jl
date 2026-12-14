# This file contains the functions described as "Boolean functions of intervals"
# in Section 9.5 of the IEEE Standard 1788-2015 and required for set-based
# flavor in Section 10.5.9
# Some other (non required) related functions are also present, as well as some
# of the "Recommended operations" (Section 10.6.3)
# The requirement for decorated intervals are described in Chapter 12,
# mostly sections 12.12.9 and 12.13.3.

# used internally, equivalent to `<` but with `(Inf < Inf) == true`
_strictlessprime(x::Real, y::Real) = _lt(x, y) | ((isinf(x) | isinf(y)) & _eq(x, y))

# A complex interval or a vector of intervals is a box, the Cartesian product of its
# components (Section 10.2): it is an NaI if a component is, otherwise it is empty if a
# component is. Its parts keep their own flags; a result takes the flags of every component
# it depends on
_zip(x::Complex, y::Complex) = zip((real(x), imag(x)), (real(y), imag(y)))
function _zip(x::AbstractVector, y::AbstractVector)
    n, m = length(x), length(y)
    n == m || return throw(DimensionMismatch("dimensions must match: x has length $n, y has length $m"))
    return zip(x, y)
end

"""
    isequal_interval(x, y)

Test whether `x` and `y` are identical.

Implement the `equal` function of the IEEE Standard 1788-2015
(Tables 9.3 and 10.3, and Sections 9.5, 10.5.10 and 12.12.9).
"""
isequal_interval(x::BareInterval, y::BareInterval) = _eq(inf(x), inf(y)) & _eq(sup(x), sup(y))

function isequal_interval(x::Interval, y::Interval)
    isnai(x) | isnai(y) && return false
    return isequal_interval(bareinterval(x), bareinterval(y))
end

isequal_interval(x, y, z, w...) = isequal_interval(x, y) & isequal_interval(y, z, w...)

isequal_interval(x) = Base.Fix2(isequal_interval, x)

"""
    issetequal_interval(x, y)

Return whether the two interval are identical when considered as sets.

Alias of the [`isequal_interval`](@ref) function.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
const issetequal_interval = isequal_interval

"""
    issubset_interval(x, y)

Test whether `x` is contained in `y`.

Implement the `subset` function of the IEEE Standard 1788-2015
(Tables 9.3 and 10.3, and Sections 9.5, 10.5.10 and 12.12.9).

See also: [`isstrictsubset`](@ref) and [`isinterior`](@ref).
"""
issubset_interval(x::BareInterval, y::BareInterval) = _le(inf(y), inf(x)) & _le(sup(x), sup(y))

function issubset_interval(x::Interval, y::Interval)
    isnai(x) | isnai(y) && return false
    return issubset_interval(bareinterval(x), bareinterval(y))
end

issubset_interval(x, y, z, w...) = issubset_interval(x, y) & issubset_interval(y, z, w...)

"""
    isstrictsubset(x, y)

Test whether `x` is a subset of, but not equal to, `y`. If `x` and `y` are
vectors, `x` must be a subset of `y` with at least one of their component being
a strict subset.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.

See also: [`issubset_interval`](@ref) and [`isinterior`](@ref).
"""
isstrictsubset(x::BareInterval, y::BareInterval) = issubset_interval(x, y) & !isequal_interval(x, y)

isstrictsubset(x::Interval, y::Interval) = issubset_interval(x, y) & !isequal_interval(x, y)
isstrictsubset(x::Complex{<:Interval}, y::Complex{<:Interval}) = issubset_interval(x, y) & !isequal_interval(x, y)
isstrictsubset(x::Complex{<:Interval}, y::Interval) = issubset_interval(x, y) & !isequal_interval(x, y)
isstrictsubset(x::Interval, y::Complex{<:Interval}) = issubset_interval(x, y) & !isequal_interval(x, y)

isstrictsubset(x::AbstractVector, y::AbstractVector) = issubset_interval(x, y) & !isequal_interval(x, y)

isstrictsubset(x, y, z, w...) = isstrictsubset(x, y) & isstrictsubset(y, z, w...)

isstrictsubset(x) = Base.Fix2(isstrictsubset, x)

"""
    isinterior(x, y)

Test whether `x` is in the interior of `y`.

Implement the `interior` function of the IEEE Standard 1788-2015
(Tables 9.3 and 10.3, and Sections 9.5, 10.5.10 and 12.12.9).

See also: [`issubset_interval`](@ref) and [`isstrictsubset`](@ref).
"""
isinterior(x::BareInterval, y::BareInterval) =
    _strictlessprime(inf(y), inf(x)) & _strictlessprime(sup(x), sup(y))

function isinterior(x::Interval, y::Interval)
    isnai(x) | isnai(y) && return false
    return isinterior(bareinterval(x), bareinterval(y))
end

isinterior(x, y, z, w...) = isinterior(x, y) & isinterior(y, z, w...)

"""
    isdisjoint_interval(x, y, z...)

Test whether the given intervals have no common elements.

Implement the `disjoint` function of the IEEE Standard 1788-2015.
(Tables 9.3 and 10.3, and Sections 9.5, 10.5.10 and 12.12.9).
"""
isdisjoint_interval(x::BareInterval, y::BareInterval) =
    isempty_interval(x) | isempty_interval(y) | _strictlessprime(sup(y), inf(x)) | _strictlessprime(sup(x), inf(y))

function isdisjoint_interval(x::Interval, y::Interval)
    isnai(x) | isnai(y) && return false
    return isdisjoint_interval(bareinterval(x), bareinterval(y))
end
# boxes; an empty component makes its scalar predicate answer for the whole box, except
# that the box is still compared with the other one when both are empty
for B ∈ (:(Complex{<:Interval}), :AbstractVector)
    @eval begin
        isequal_interval(x::$B, y::$B) =
            all(t -> isequal_interval(t...), _zip(x, y)) || (isempty_interval(x) & isempty_interval(y))
        issubset_interval(x::$B, y::$B) =
            all(t -> issubset_interval(t...), _zip(x, y)) || (isempty_interval(x) & !isnai(y))
        isinterior(x::$B, y::$B) =
            all(t -> isinterior(t...), _zip(x, y)) || (isempty_interval(x) & !isnai(y))
        isdisjoint_interval(x::$B, y::$B) =
            any(t -> isdisjoint_interval(t...), _zip(x, y)) && !(isnai(x) | isnai(y))
    end
end

# an interval is the box with a thin zero imaginary part
for f ∈ (:isequal_interval, :issubset_interval, :isinterior, :isdisjoint_interval)
    @eval begin
        $f(x::Complex{<:Interval}, y::Interval) = $f(x, complex(y))
        $f(x::Interval, y::Complex{<:Interval}) = $f(complex(x), y)
    end
end

isdisjoint_interval(x, y, z, w...) = _isdisjoint_interval(x, y, z, w...)

_isdisjoint_interval(x) = true
_isdisjoint_interval(x, y) = isdisjoint_interval(x, y)
_isdisjoint_interval(x, y, z, w...) = _isdisjoint_interval(x, y) && _isdisjoint_interval(x, z) && _isdisjoint_interval(x, w...) && _isdisjoint_interval(y, z, w...)

"""
    isweakless(x, y)

Test whether `inf(x) ≤ inf(y)` and `sup(x) ≤ sup(y)`.

Implement the `less` function of the IEEE Standard 1788-2015
(Table 10.3, and Sections 10.5.10 and 12.12.9).
"""
isweakless(x::BareInterval, y::BareInterval) = _le(inf(x), inf(y)) & _le(sup(x), sup(y))

function isweakless(x::Interval, y::Interval)
    isnai(x) | isnai(y) && return false
    return isweakless(bareinterval(x), bareinterval(y))
end

"""
    isstrictless(x, y)

Test whether `inf(x) < inf(y)` and `sup(x) < sup(y)`, where `<` is replaced by
`≤` for infinite values.

Implement the `strictLess` function of the IEEE Standard 1788-2015
(Table 10.3, and Sections 10.5.10 and 12.12.9).
"""
isstrictless(x::BareInterval, y::BareInterval) = # this may be flavor dependent? Should _strictlessprime be < for cset flavor?
    _strictlessprime(inf(x), inf(y)) & _strictlessprime(sup(x), sup(y))

function isstrictless(x::Interval, y::Interval)
    isnai(x) | isnai(y) && return false
    return isstrictless(bareinterval(x), bareinterval(y))
end

"""
    precedes(x, y)

Test whether every element of `x` is lesser or equal to every element of `y`.

Implement the `precedes` function of the IEEE Standard 1788-2015
(Table 10.3, and Sections 10.5.10 and 12.12.9).
"""
precedes(x::BareInterval, y::BareInterval) = _le(sup(x), inf(y))

function precedes(x::Interval, y::Interval)
    isnai(x) | isnai(y) && return false
    return precedes(bareinterval(x), bareinterval(y))
end

"""
    strictprecedes(x, y)

Test whether every element of `x` is strictly lesser than every element of `y`.

Implement the `strictPrecedes` function of the IEEE Standard 1788-2015
(Table 10.3, and Sections 10.5.10 and 12.12.9).
"""
strictprecedes(x::BareInterval, y::BareInterval) = isempty_interval(x) | isempty_interval(y) | _lt(sup(x), inf(y))

function strictprecedes(x::Interval, y::Interval)
    isnai(x) | isnai(y) && return false
    return strictprecedes(bareinterval(x), bareinterval(y))
end

"""
    in_interval(x, y)

Test whether `x` is an element of `y`.

Implement the `isMember` function of the IEEE Standard 1788-2015
(Sections 10.6.3 and 12.13.3).
"""
function in_interval(x::Number, y::BareInterval)
    isinf(x) && return contains_infinity(y)
    return _le(inf(y), x) && _le(x, sup(y))
end
in_interval(x::Complex, y::BareInterval) = in_interval(real(x), y) & iszero(imag(x))
in_interval(x::Interval, y::BareInterval) = throw(MethodError(in_interval, (x, y)))
in_interval(::BareInterval, ::BareInterval) =
    throw(ArgumentError("`in_interval` is purposely not supported for two interval arguments. See instead `issubset_interval`"))

function in_interval(x::Number, y::Interval)
    isnai(y) && return false
    return in_interval(x, bareinterval(y))
end
in_interval(x::Number, y::Complex{<:Interval}) = in_interval(x, real(y)) & in_interval(0, imag(y))
in_interval(x::Complex, y::Complex{<:Interval}) = in_interval(real(x), real(y)) & in_interval(imag(x), imag(y))
in_interval(::Interval, ::Interval) =
    throw(ArgumentError("`in_interval` is purposely not supported for two interval arguments. See instead `issubset_interval`"))

in_interval(x) = Base.Fix2(in_interval, x)

"""
    isempty_interval(x)

Test whether `x` contains no elements.

Implement the `isEmpty` function of the IEEE Standard 1788-2015
(Sections 10.5.10 and 12.12.9).
"""
isempty_interval(x::BareInterval{T}) where {T<:NumTypes} = (inf(x) == typemax(T)) & (sup(x) == typemin(T))

function isempty_interval(x::Interval)
    isnai(x) && return false
    return isempty_interval(bareinterval(x))
end
isempty_interval(x::Complex{<:Interval}) = !isnai(x) & (isempty_interval(real(x)) | isempty_interval(imag(x)))

isempty_interval(x::AbstractVector) = !isnai(x) & any(isempty_interval, x)

"""
    isentire_interval(x)

Test whether `x` is the entire real line.

Implement the `isEntire` function of the IEEE Standard 1788-2015
(Sections 10.5.10 and 12.12.9).
"""
isentire_interval(x::BareInterval{T}) where {T<:NumTypes} = (inf(x) == typemin(T)) & (sup(x) == typemax(T))

function isentire_interval(x::Interval)
    isnai(x) && return false
    return isentire_interval(bareinterval(x))
end
isentire_interval(x::Complex{<:Interval}) = isentire_interval(real(x)) & isentire_interval(imag(x))

"""
    isnai(x)

Test whether `x` is an NaI (Not an Interval).

Implement the `isNaI` function of the IEEE Standard 1788-2015 (Section 12.12.9).
"""
isnai(::BareInterval) = false

isnai(x::Interval) = decoration(x) == ill
isnai(x::Complex{<:Interval}) = isnai(real(x)) | isnai(imag(x))
isnai(x::AbstractVector) = any(isnai, x)

"""
    isbounded(x)

Test whether `x` is empty or has finite bounds.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
isbounded(x::BareInterval) = (isfinite(inf(x)) & isfinite(sup(x))) | isempty_interval(x)

function isbounded(x::Interval)
    isnai(x) && return false
    return isbounded(bareinterval(x))
end
isbounded(x::Complex{<:Interval}) = isempty_interval(x) | (isbounded(real(x)) & isbounded(imag(x)))

"""
    isunbounded(x)

Test whether `x` is not empty and has infinite bounds.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
isunbounded(x::BareInterval) = !isbounded(x)

function isunbounded(x::Interval)
    isnai(x) && return false
    return isunbounded(bareinterval(x))
end
isunbounded(x::Complex{<:Interval}) = !isnai(x) & !isbounded(x)

"""
    iscommon(x)

Test whether `x` is not empty and bounded.

Implement the `isCommonInterval` function of the IEEE Standard 1788-2015
(Sections 10.6.3 and 12.13.3).

!!! note
    This does not take into consideration the decoration of the interval.
"""
iscommon(x::BareInterval) = !(isentire_interval(x) | isempty_interval(x) | isunbounded(x))

function iscommon(x::Interval)
    isnai(x) && return false
    return iscommon(bareinterval(x))
end
iscommon(x::Complex{<:Interval}) = iscommon(real(x)) & iscommon(imag(x))

"""
    isatomic(x)

Test whether `x` is unable to be split. This occurs if the interval is empty,
or if its lower and upper bounds are equal, or if the bounds are consecutive
floating-point numbers.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
isatomic(x::BareInterval{<:FloatNumType}) = isempty_interval(x) | (inf(x) == sup(x)) | (sup(x) == nextfloat(inf(x)))
isatomic(x::BareInterval{<:RatNumType}) = isempty_interval(x) | (inf(x) == sup(x))

function isatomic(x::Interval)
    isnai(x) && return false
    return isatomic(bareinterval(x))
end
isatomic(x::Complex{<:Interval}) = isempty_interval(x) | (isatomic(real(x)) & isatomic(imag(x)))

"""
    isthin(x)

Test whether `x` contains only a real.

Implement the `isSingleton` function of the IEEE Standard 1788-2015
(Sections 10.6.3 and 12.13.3).
"""
isthin(x::BareInterval) = inf(x) == sup(x)

function isthin(x::Interval)
    isnai(x) && return false
    return isthin(bareinterval(x))
end
isthin(x::Complex{<:Interval}) = isthin(real(x)) & isthin(imag(x))

"""
    isthin(x, y)

Test whether `x` contains only `y`.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
isthin(x::BareInterval, y::Number) = (inf(x) == sup(x)) && _eq(sup(x), y)
isthin(x::BareInterval, y::Complex) = isthin(x, real(y)) & iszero(imag(y))
isthin(::BareInterval, ::Interval) =
    throw(ArgumentError("`isthin` is purposely not supported for intervals. See instead `isequal_interval`"))

function isthin(x::Interval, y::Number)
    isnai(x) && return false
    return isthin(bareinterval(x), y)
end
isthin(x::Complex{<:Interval}, y::Number) = isthin(real(x), y) & isthinzero(imag(x))
isthin(x::Complex{<:Interval}, y::Complex) = isthin(real(x), real(y)) & isthin(imag(x), imag(y))

"""
    isthinzero(x)

Test whether `x` contains only zero.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
isthinzero(x::BareInterval) = iszero(inf(x)) & iszero(sup(x))

function isthinzero(x::Interval)
    isnai(x) && return false
    return isthinzero(bareinterval(x))
end
isthinzero(x::Complex{<:Interval}) = isthinzero(real(x)) & isthinzero(imag(x))

"""
    isthinone(x)

Test whether `x` contains only one.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
isthinone(x::BareInterval) = isone(inf(x)) & isone(sup(x))

function isthinone(x::Interval)
    isnai(x) && return false
    return isthinone(bareinterval(x))
end
isthinone(x::Complex{<:Interval}) = isthinone(real(x)) & isthinzero(imag(x))

"""
    isthininteger(x)

Test whether `x` contains only an integer.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
isthininteger(x::BareInterval) = (inf(x) == sup(x)) & isinteger(inf(x))

function isthininteger(x::Interval)
    isnai(x) && return false
    return isthininteger(bareinterval(x))
end
isthininteger(x::Complex{<:Interval}) = isthininteger(real(x)) & isthinzero(imag(x))
