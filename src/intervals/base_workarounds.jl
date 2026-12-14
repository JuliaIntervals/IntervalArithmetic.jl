# Exact replacements for operations of Base which round, wrap or are wrong

# Base's `//` and `/` ignore the sign of the divisor when `x` is infinite
function _rational_div(x::Union{Integer,Rational}, y::Union{Integer,Rational})
    (isinf(x) & isfinite(y) & !iszero(y)) || return x // y
    q = x // one(y)
    return y < 0 ? -q : q
end

# Base's `Rational ^ Integer` negates the exponent, which wraps for `typemin`
_rational_pow(x::Rational, n::Integer) = n isa Base.BitSigned && n == typemin(n) ? inv(x) ^ Base.uabs(n) : x ^ n

_rational(a::Real) = Rational{BigInt}(a)
# Base's `Rational{BigInt}(::BigFloat)` rounds to the current precision
function _rational(a::BigFloat)
    (isfinite(a) & !iszero(a)) || return Rational{BigInt}(a)
    abs(exponent(a)) < 2^30 || throw(ArgumentError("the exponent of $a is too large to convert it exactly to a `Rational{BigInt}`"))
    num, pow, den = Base.decompose(a) # `a == num * 2^pow / den`
    return pow ≥ 0 ? (num << pow) // big(den) : num // (big(den) << -pow)
end

# Sign of `a - b`. Base compares a `BigFloat` with a rational, and an irrational with any
# number, through a rounding to the current precision
_cmp(a::Real, b::Real) = (a > b) - (a < b)
function _cmp(a::BigFloat, b::Rational)
    # two consecutive floats enclosing `b`, or `b` itself
    lo, hi = _bigfloat(b, RoundDown; precision = precision(a)), _bigfloat(b, RoundUp; precision = precision(a))
    return (a > lo) - (a < hi)
end
_cmp(a::Rational, b::BigFloat) = -_cmp(b, a)
function _cmp(a::AbstractIrrational, b::Real)
    # one enclosure, at the precision of `b` (of `BigFloat` for a non-float); inconclusive if it contains `b`
    p = b isa AbstractFloat ? precision(b) : precision(BigFloat)
    lo, hi = _bigfloat(a, RoundDown; precision = p), _bigfloat(a, RoundUp; precision = p)
    _cmp(b, lo) ≤ 0 && return 1
    _cmp(b, hi) ≥ 0 && return -1
    return throw(InconclusiveBooleanOperation("comparison of $a with $b", "setprecision"))
end
_cmp(a::Real, b::AbstractIrrational) = -_cmp(b, a)
function _cmp(a::AbstractIrrational, b::AbstractIrrational)
    a === b && return 0
    p = precision(BigFloat)
    _cmp(a, _bigfloat(b, RoundUp; precision = p)) > 0 && return 1
    _cmp(a, _bigfloat(b, RoundDown; precision = p)) < 0 && return -1
    return throw(InconclusiveBooleanOperation("comparison of $a with $b", "setprecision"))
end
for (f, op) ∈ ((:_eq, :(==)), (:_lt, :<), (:_le, :≤))
    @eval begin
        $f(a::T, b::T) where {T<:NumTypes} = $op(a, b)
        $f(a::Real, b::Real) = !(isnan(a) | isnan(b)) && $op(_cmp(a, b), 0)
    end
end
