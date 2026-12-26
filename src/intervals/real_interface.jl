"""
    numtype(T)

Return the bound type of the interval.

# Examples

```jldoctest
julia> numtype(interval(1, 2))
Float64

julia> numtype(interval(Float32, 1, 2))
Float32
```
"""
numtype(::Type{BareInterval{T}}) where {T<:NumTypes} = T
numtype(::Type{Interval{T}}) where {T<:NumTypes} = T
numtype(::Type{Complex{T}}) where {T<:Real} = numtype(T)
numtype(::Type{T}) where {T} = T
numtype(::T) where {T} = numtype(T)

# standard `Real` functions

for f ∈ (:float, :big)
    @eval begin
        Base.$f(x::BareInterval{T}) where {T<:NumTypes} = BareInterval{$f(T)}(x)
        Base.$f(x::Interval{<:NumTypes}) = _unsafe_interval($f(bareinterval(x)), decoration(x), isguaranteed(x))
    end
end

for f ∈ (:zero, :one, :floatmin, :floatmax)
    @eval begin
        Base.$f(::Type{BareInterval{T}}) where {T<:NumTypes} = _unsafe_bareinterval(T, $f(T), $f(T))
        Base.$f(::BareInterval{T}) where {T<:NumTypes} = $f(BareInterval{T})

        Base.$f(::Type{Interval{T}}) where {T<:NumTypes} = _unsafe_interval($f(BareInterval{T}), com, true)
        # conservative: generic code may return the constant in place of a computation with `x`
        Base.$f(x::Interval{T}) where {T<:NumTypes} =
            isnai(x) ? x : _unsafe_interval($f(BareInterval{T}), decoration(x), isguaranteed(x))
    end
end

Base.zero(::Type{Complex{Interval{T}}}) where {T<:NumTypes} = complex(zero(Interval{T}), zero(Interval{T}))
Base.zero(x::Complex{<:Interval}) = complex(zero(real(x)), zero(imag(x)))

Base.one(::Type{Complex{Interval{T}}}) where {T<:NumTypes} = complex(one(Interval{T}), zero(Interval{T}))
Base.one(x::Complex{<:Interval}) = complex(one(real(x)), zero(imag(x)))

Base.typemin(::Type{BareInterval{T}}) where {T<:NumTypes} =
    _unsafe_bareinterval(T, typemin(T), _finitemin(T))
Base.typemin(::Type{Interval{T}}) where {T<:NumTypes} =
    _unsafe_interval(typemin(BareInterval{T}), dac, true)

Base.typemax(::Type{BareInterval{T}}) where {T<:NumTypes} =
    _unsafe_bareinterval(T, _finitemax(T), typemax(T))
Base.typemax(::Type{Interval{T}}) where {T<:NumTypes} =
    _unsafe_interval(typemax(BareInterval{T}), dac, true)

for f ∈ (:typemin, :typemax) # as `zero` and `one`
    @eval Base.$f(x::Interval{T}) where {T<:NumTypes} =
        isnai(x) ? x : _unsafe_interval($f(BareInterval{T}), min(decoration(x), dac), isguaranteed(x))
end

"""
    eps(x::BareInterval)
    eps(x::Interval)

Enclose `eps(t)` for every `t` in `x`. As Base's `eps`, for `BigFloat` bounds
it is computed at the current precision, not at the precision of the bounds.
"""
Base.eps(::Type{BareInterval{T}}) where {T<:FloatNumType} =
    _unsafe_bareinterval(T, eps(T), eps(T))
function Base.eps(x::BareInterval{T}) where {T<:FloatNumType}
    isempty_interval(x) && return x
    # `eps` is even and non-decreasing in magnitude, except that for `BigFloat`
    # it underflows to `0` near `0` while `eps(0) > 0`; `eps(±Inf)` is `NaN`
    m = mig(x)
    M = mag(x)
    lo = eps(m)
    hi = ifelse(isinf(M), M, eps(M))
    iszero(m) || return _unsafe_bareinterval(T, lo, hi)
    iszero(M) && return _unsafe_bareinterval(T, lo, lo)
    return _unsafe_bareinterval(T, min(lo, eps(nextfloat(m))), max(lo, hi))
end

Base.eps(::Type{Interval{T}}) where {T<:FloatNumType} =
    _unsafe_interval(eps(BareInterval{T}), com, true)
function Base.eps(x::Interval{T}) where {T<:FloatNumType}
    isnai(x) && return x
    r = eps(bareinterval(x))
    d = min(decoration(x), _step_decoration(r, _eps_jump(mig(bareinterval(x)), inf(r))))
    return _unsafe_interval(r, d, isguaranteed(x))
end

# whether `eps` jumps at `±m`, given `e = eps(m)`: at a power of two above `floatmin(T)`
_eps_jump(m::T, e::T) where {T<:Base.IEEEFloat} = (m == e / eps(T)) & (m > floatmin(T))
# near `0`, where `eps` underflows, a jump is assumed
function _eps_jump(m::T, e::T) where {T<:AbstractFloat}
    p = prevfloat(m)
    return !(p > 0) | (eps(p) != e)
end

"""
    isequal(x::BareInterval, y::BareInterval)
    isequal(x::Interval, y::Interval)

Structural identity: the bounds, and for an `Interval` the decoration and the NG
flag, are identical. An interval is not `isequal` to a number. Note that equality
of intervals as sets is given by [`isequal_interval`](@ref).
"""
Base.isequal(x::BareInterval, y::BareInterval) = isequal(inf(x), inf(y)) & isequal(sup(x), sup(y))
Base.isequal(x::Interval, y::Interval) = isequal(_bareinterval(x), _bareinterval(y)) &
    (decoration(x) == decoration(y)) & (isguaranteed(x) == isguaranteed(y))
for T ∈ (:Number, :AbstractFloat, :Complex) # `AbstractFloat` and `Complex` resolve ambiguities
    @eval Base.isequal(::Interval, ::$T) = false
    @eval Base.isequal(::$T, ::Interval) = false
end

"""
    hash(x::BareInterval, h::UInt)
    hash(x::Interval, h::UInt)

Compute the integer hash code for an interval, consistent with `isequal`.
"""
Base.hash(x::BareInterval, h::UInt) = hash(sup(x), hash(inf(x), hash(BareInterval, h)))
Base.hash(x::Interval, h::UInt) = hash(isguaranteed(x), hash(decoration(x), hash(_bareinterval(x), hash(Interval, h))))

#

struct InconclusiveBooleanOperation <: Exception
    operation   :: String
    alternative :: String
end

Base.showerror(io::IO, e::InconclusiveBooleanOperation) =
    print(io, "InconclusiveBooleanOperation: The operation `$(e.operation)` cannot be determined unambiguously. See the documentation for more information. See also `$(e.alternative)`.")

#

# `==` is the pointwise extension of equality: it agrees with `isequal_interval`
# whenever the result is unambiguous, i.e. when both intervals are thin or when they
# are disjoint (in particular when one of them is empty), and errors otherwise
function _pointwise_equal(x, y)
    (isthin(x) & isthin(y)) | isdisjoint_interval(x, y) && return isequal_interval(x, y)
    return throw(InconclusiveBooleanOperation("$x == $y", "isequal_interval"))
end

Base.:(==)(x::BareInterval, y::BareInterval) = _pointwise_equal(x, y)
Base.:(==)(x::Interval, y::Interval) = _pointwise_equal(x, y) # also returned when calling `≤`, `≥`
Base.:(==)(x::Complex{<:Interval}, y::Complex{<:Interval}) = _pointwise_equal(x, y)
Base.:(==)(x::Complex{<:Interval}, y::Interval) = _pointwise_equal(x, y)
Base.:(==)(x::Interval, y::Complex{<:Interval}) = _pointwise_equal(x, y)
# an irrational is not a value of any bound type, so it equals no thin interval
function Base.:(==)(x::Interval, y::AbstractIrrational)
    isnai(x) | in_interval(y, x) && return throw(InconclusiveBooleanOperation("$x == $y", "in_interval"))
    return false
end
Base.:(==)(x::AbstractIrrational, y::Interval) = y == x
function Base.:<(x::Interval, y::AbstractIrrational)
    isnai(x) | isempty_interval(x) && return throw(InconclusiveBooleanOperation("$x < $y", "in_interval"))
    _lt(sup(x), y) && return true
    _lt(y, inf(x)) && return false
    return throw(InconclusiveBooleanOperation("$x < $y", "in_interval"))
end
function Base.:<(x::AbstractIrrational, y::Interval)
    isnai(y) | isempty_interval(y) && return throw(InconclusiveBooleanOperation("$x < $y", "in_interval"))
    _lt(x, inf(y)) && return true
    _lt(sup(y), x) && return false
    return throw(InconclusiveBooleanOperation("$x < $y", "in_interval"))
end
Base.:<=(x::Interval, y::AbstractIrrational) = x < y
Base.:<=(x::AbstractIrrational, y::Interval) = x < y
# a non-finite number compares the same way with every real number, hence with every element of an interval
for op ∈ (:(==), :<, :<=)
    @eval begin
        Base.$op(x::Interval, y::AbstractFloat) = isfinite(y) ? $op(promote(x, y)...) : (_check_nonfinite($op, x, "$x $($op) $y"); $op(0, y))
        Base.$op(x::AbstractFloat, y::Interval) = isfinite(x) ? $op(promote(x, y)...) : (_check_nonfinite($op, y, "$x $($op) $y"); $op(x, 0))
    end
end
# `<` throws for an empty interval, as between intervals
_check_nonfinite(op, x::Interval, s) = isnai(x) | ((op !== ==) & isempty_interval(x)) && throw(InconclusiveBooleanOperation(s, "isnai"))

function Base.:<(x::Interval, y::Interval)
    # `strictprecedes` is vacuously true in both directions when an interval is empty
    isempty_interval(x) | isempty_interval(y) && throw(InconclusiveBooleanOperation("$x < $y", "strictprecedes"))
    strictprecedes(x, y) && return true
    precedes(y, x) && return false
    return throw(InconclusiveBooleanOperation("$x < $y", "strictprecedes"))
end

function Base.isfinite(x::Interval) # also returned when calling `isinf`
    isbounded(x) && return true
    return throw(InconclusiveBooleanOperation("isfinite($x)", "isbounded"))
end

Base.isnan(x::Interval) = isnai(x)

function Base.isinteger(x::Interval)
    isthin(x) | isdisjoint_interval(x, floor(x), ceil(x)) && return isthininteger(x)
    return throw(InconclusiveBooleanOperation("isinteger($x)", "isthininteger"))
end

function Base.issubnormal(x::Interval{T}) where {T<:FloatNumType}
    isempty_interval(x) && return false
    lo, hi = bounds(x)
    y = floatmin(T)
    # all elements of `x` lie in `(-floatmin(T), 0) ∪ (0, floatmin(T))`
    ((-y < lo) & (hi < y) & !in_interval(0, x)) && return true
    # no element of `x` lies in `(-floatmin(T), 0) ∪ (0, floatmin(T))`
    ((hi ≤ -y) | (lo ≥ y) | isthinzero(x)) && return false
    return throw(InconclusiveBooleanOperation("issubnormal($x)", "issubset_interval"))
end

# disallowed

Base.in(::Interval, ::Interval) =
    throw(ArgumentError("`in` is purposely not supported for intervals. See instead `in_interval`"))

# `isempty` is the set answer: an interval contains no points exactly when it is the empty interval
Base.isempty(x::Interval) = isempty_interval(x)
Base.isempty(x::BareInterval) = isempty_interval(x)

Base.isapprox(::Interval, ::Interval) =
    throw(ArgumentError("`isapprox` is purposely not supported for intervals"))

Base.isdisjoint(::Interval, ::Interval) =
    throw(ArgumentError("`isdisjoint` is purposely not supported for intervals. See instead `isdisjoint_interval`"))
Base.issubset(::Interval, ::Interval) =
    throw(ArgumentError("`issubset` is purposely not supported for intervals. See instead `issubset_interval`"))
Base.issetequal(::Interval, ::Any) =
    throw(ArgumentError("`issetequal` is purposely not supported for intervals. See instead `isequal_interval`"))
Base.issetequal(::Interval, ::AbstractSet) = # needed to resolve ambiguity
    throw(ArgumentError("`issetequal` is purposely not supported for intervals. See instead `isequal_interval`"))

# catch every call whose first argument is an interval, regardless of the other arguments
for (f, g) ∈ ((:intersect, :intersect_interval), (:union, :hull), (:setdiff, :interiordiff), (:symdiff, :interiordiff))
    msg = "`$f` is purposely not supported for intervals. See instead `$g`"
    @eval Base.$f(::Interval, ::Any...) = throw(ArgumentError($msg))
end

# otherwise, Base iterates the interval as a scalar and silently returns an empty set,
# or fails to put the first argument in a set of intervals
for T ∈ (:Any, :AbstractSet, :Interval) # `AbstractSet` and `Interval` resolve ambiguities
    @eval Base.intersect(::$T, ::Interval, ::Any...) =
        throw(ArgumentError("`intersect` is purposely not supported for intervals. See instead `intersect_interval`"))
end

# set operations not caught above (e.g. `intersect(1, x)`) end up calling `union!`
const _SET_OPERATIONS_ERROR_MESSAGE = "set operations (`union`, `union!`, `intersect`, `setdiff`, `symdiff`, `issetequal`) are purposely not supported for intervals. See instead `hull`, `intersect_interval`, `interiordiff` or `isequal_interval`"

Base.union!(::BitSet, ::Interval) = # needed to resolve ambiguity
    throw(ArgumentError(_SET_OPERATIONS_ERROR_MESSAGE))
Base.union!(::AbstractSet, ::Interval) =
    throw(ArgumentError(_SET_OPERATIONS_ERROR_MESSAGE))
Base.union!(::AbstractVector{S}, ::Interval) where {S} =
    throw(ArgumentError(_SET_OPERATIONS_ERROR_MESSAGE))
Base.union!(::AbstractVector{S}, ::Interval, ::Any, ::Any...) where {S} =
    throw(ArgumentError(_SET_OPERATIONS_ERROR_MESSAGE))
Base.union!(::AbstractVector{S}, ::Interval, ::Interval, ::Any...) where {S} =
    throw(ArgumentError(_SET_OPERATIONS_ERROR_MESSAGE))
Base.union!(::AbstractVector{S}, ::Any, ::Interval, ::Any...) where {S} =
    throw(ArgumentError(_SET_OPERATIONS_ERROR_MESSAGE))

Base.setdiff!(::AbstractSet, ::Interval) =
    throw(ArgumentError("`setdiff!` is purposely not supported for intervals. See instead `interiordiff`"))
