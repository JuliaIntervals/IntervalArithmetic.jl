"""
    ExactReal{T<:Real} <: Real

Real numbers with the assurance that they precisely correspond to the number
described by their binary form. The purpose is to guarantee that a non interval
number is exact, so that `ExactReal` can be used with `Interval` without
producing the "NG" flag.

An `ExactReal` is constructed by wrapping the value with [`exact`](@ref).

!!! danger
    By using `ExactReal`, users acknowledge the responsibility of ensuring that
    the number they input corresponds to their intended value.
    For example, `exact(0.1)` implies that the user knows that ``0.1`` can
    not be represented exactly as a binary number, and that they are using a
    slightly different number than ``0.1``.
    To help identify the binary number, `ExactReal` is displayed with the first
    digits of its value, without any rounding, followed by `…` if there are
    more.

    ```julia
    julia> exact(0.1)
    ExactReal{Float64}(0.10000000000000000555…)
    ```

    In case of doubt, [`has_exact_display`](@ref) can be use to check if the
    string representation of a `Real` is equal to its binary value.

See also: [`exact`](@ref) and [`@exact`](@ref).

# Examples

```jldoctest
julia> using IntervalArithmetic

julia> setdisplay(:full);

julia> 0.5 * interval(1)
Interval{Float64}(0.5, 0.5, com, false)

julia> exact(0.5) * interval(1)
Interval{Float64}(0.5, 0.5, com, true)

julia> setdisplay(:infsup);

julia> [1, interval(2)]
2-element Vector{Interval{Float64}}:
 [1.0, 1.0]_com_NG
 [2.0, 2.0]_com

julia> [exact(1), interval(2)]
2-element Vector{Interval{Float64}}:
 [1.0, 1.0]_com
 [2.0, 2.0]_com
```
"""
struct ExactReal{T<:Real} <: Real
    value :: T

    global exact(value::T) where {T<:Union{Integer,Rational,Float16,Float32,Float64,BigFloat,AbstractIrrational}} =
        isfinite(value) ? new{T}(value) : throw(DomainError(value, "only a finite number can be exact"))
end

"""
    exact(x)

Wrap a number into an [`ExactReal`](@ref). If `x` is complex, then its real and imaginary parts are turned into an [`ExactReal`](@ref).

See also: [`ExactReal`](@ref) and [`@exact`](@ref).
"""
exact(x::Complex) = complex(exact(real(x)), exact(imag(x)))

exact(x::AbstractArray) = exact.(x)

exact(x::ExactReal) = x # avoid nested `ExactReal`
exact(::Union{BareInterval,Interval}) = throw(ArgumentError("an interval cannot be exact"))

_value(x::ExactReal) = x.value # hook for interval constructor

isguaranteed(::ExactReal) = true

# utilities

Base.to_index(i::ExactReal{<:Integer}) = i.value # allow to index with ExactReal

Base.zero(::Type{ExactReal{T}}) where {T<:Real} = exact(zero(T))
Base.zero(::ExactReal{T}) where {T<:Real} = zero(ExactReal{T})

Base.zero(::Type{Complex{ExactReal{T}}}) where {T<:Real} = complex(zero(ExactReal{T}), zero(ExactReal{T}))
Base.zero(::Complex{ExactReal{T}}) where {T<:Real} = zero(Complex{ExactReal{T}})

Base.one(::Type{ExactReal{T}}) where {T<:Real} = exact(one(T))
Base.one(::ExactReal{T}) where {T<:Real} = one(ExactReal{T})

Base.one(::Type{Complex{ExactReal{T}}}) where {T<:Real} = complex(one(ExactReal{T}), zero(ExactReal{T}))
Base.one(::Complex{ExactReal{T}}) where {T<:Real} = one(Complex{ExactReal{T}})

Base.hash(x::ExactReal, h::UInt) = hash(x.value, h)
numtype(::Type{ExactReal{T}}) where {T<:Real} = numtype(T)

Base.isequal(x::ExactReal, y::ExactReal) = isequal(x.value, y.value)
# Base's `==` is `===`, false for equal `BigInt`, `BigFloat` or `0.0` and `-0.0`
Base.:(==)(x::ExactReal, y::ExactReal) = _eq(x.value, y.value)
Base.:<(x::ExactReal, y::ExactReal) = _lt(x.value, y.value)
Base.:<=(x::ExactReal, y::ExactReal) = _le(x.value, y.value)
# Base's fallbacks promote to the type of the plain number, which rounds
for S ∈ (:Integer, :Rational, :AbstractFloat, :AbstractIrrational), (f, g) ∈ ((:(==), :_eq), (:<, :_lt), (:<=, :_le))
    @eval begin
        Base.$f(x::ExactReal, y::$S) = $g(x.value, y)
        Base.$f(x::$S, y::ExactReal) = $g(x, y.value)
    end
end

Base.isfinite(x::ExactReal) = isfinite(x.value)
Base.isinteger(x::ExactReal) = isinteger(x.value)
Base.isnan(x::ExactReal) = isnan(x.value) # also ensures that `Base.isinf` works properly

# conversion and promotion

Base.convert(::Type{ExactReal{T}}, x::ExactReal{T}) where {T<:Real} = x # needed since `ExactReal{T}(::T)` is not allowed

Base.promote_rule(::Type{ExactReal{T}}, ::Type{ExactReal{S}}) where {T<:Real,S<:Real} =
    throw(ArgumentError("promotion between `ExactReal` is not allowed"))

for T ∈ (:Rational, :Integer), S ∈ (:Rational, :Integer)
    @eval Base.convert(::Type{ExactReal{R}}, x::ExactReal{U}) where {R<:$T,U<:$S} = exact(convert(R, x.value))

    @eval Base.promote_rule(::Type{ExactReal{R}}, ::Type{ExactReal{U}}) where {R<:$T,U<:$S} = ExactReal{promote_type(R, U)}
end

# to BareInterval

BareInterval{T}(x::ExactReal) where {T<:NumTypes} = convert(BareInterval{T}, x)
BareInterval(x::ExactReal) = BareInterval{promote_numtype(numtype(x.value), numtype(x.value))}(x)

Base.convert(::Type{BareInterval{T}}, x::ExactReal) where {T<:NumTypes} = bareinterval(T, x.value)

Base.promote_rule(::Type{BareInterval{T}}, ::Type{ExactReal{S}}) where {T<:NumTypes,S<:Real} =
    BareInterval{promote_numtype(T, S)}
Base.promote_rule(::Type{ExactReal{T}}, ::Type{BareInterval{S}}) where {T<:Real,S<:NumTypes} =
    BareInterval{promote_numtype(T, S)}

# to Interval

Base.convert(::Type{Interval{T}}, x::ExactReal) where {T<:NumTypes} = interval(T, x.value)

Base.promote_rule(::Type{Interval{T}}, ::Type{ExactReal{S}}) where {T<:NumTypes,S<:Real} =
    Interval{promote_numtype(T, S)}
Base.promote_rule(::Type{ExactReal{T}}, ::Type{Interval{S}}) where {T<:Real,S<:NumTypes} =
    Interval{promote_numtype(T, S)}

# to Real

Base.Bool(x::ExactReal) = convert(Bool, x) # needed to resolve ambiguity
(::Type{T})(x::ExactReal) where {T<:Real} = convert(T, x)
Interval{T}(x::ExactReal) where {T<:NumTypes} = convert(Interval{T}, x) # needed to resolve ambiguity
Interval(x::ExactReal) = Interval{promote_numtype(numtype(x.value), numtype(x.value))}(x) # needed to resolve ambiguity

Base.convert(::Type{T}, x::ExactReal) where {T<:Real} = convert(T, x.value)

Base.promote_rule(::Type{T}, ::Type{ExactReal{S}}) where {T<:Real,S<:Real} =
    promote_type(T, S)
Base.promote_rule(::Type{ExactReal{T}}, ::Type{S}) where {T<:Real,S<:Real} =
    promote_type(T, S)
# needed to resolve method ambiguities
Base.promote_rule(::Type{ExactReal{T}}, ::Type{Bool}) where {T<:Real} =
    promote_type(T, Bool)
Base.promote_rule(::Type{Bool}, ::Type{ExactReal{T}}) where {T<:Real} =
    promote_type(Bool, T)
Base.promote_rule(::Type{ExactReal{T}}, ::Type{BigFloat}) where {T<:Real} =
    promote_type(T, BigFloat)
Base.promote_rule(::Type{BigFloat}, ::Type{ExactReal{T}}) where {T<:Real} =
    promote_type(BigFloat, T)
Base.promote_rule(::Type{ExactReal{T}}, ::Type{S}) where {T<:Real,S<:AbstractIrrational} =
    promote_type(T, S)
Base.promote_rule(::Type{T}, ::Type{ExactReal{S}}) where {T<:AbstractIrrational,S<:Real} =
    promote_type(T, S)

# to complex -- by-pass default from Base which lead to "NG" flag in the (zero) imaginary part

Base.Complex{T}(x::ExactReal) where {T<:Interval} = Complex{T}(x, zero(x))

# display

Base.show(io::IO, x::ExactReal{T}) where {T<:AbstractFloat} =
    print(io, "ExactReal{$T}($(_str_repr(x)))")

Base.show(io::IO, ::MIME"text/plain", x::ExactReal{T}) where {T<:AbstractFloat} =
    print(io, "ExactReal{$T}($(_str_repr(x)))")

_str_repr(x::ExactReal) = string(x.value)

# the first digits of the value, followed by `…` if there are more
function _str_repr(x::ExactReal{T}) where {T<:AbstractFloat}
    v = x.value
    isfinite(v) || return string(v)
    n = ceil(Int, precision(v) * log10(2)) + 4 # a few more digits than what identifies `v`
    d, p = _digits(v, n, RoundToZero)
    isexact = (d, p) == _digits(v, n, RoundFromZero)
    digits = string(abs(d))
    str = _str_digits(isexact ? rstrip(digits, '0') : digits, ndigits(d) - 1 + p, 6, isexact ? "" : "…")
    return ifelse(signbit(v), string('-', str), str)
end

# always exact

Base.://(x::ExactReal{<:Union{Integer,Rational}}, y::ExactReal{<:Union{Integer,Rational}}) = _exact_rdiv(x, y)
Base.://(x::ExactReal{<:Union{Integer,Rational}}, y::Union{Integer,Rational}) = _rational_div(x.value, y)
Base.://(x::Union{Integer,Rational}, y::ExactReal{<:Union{Integer,Rational}}) = _rational_div(x, y.value)

Base.:-(x::ExactReal{<:Union{Float16,Float32,Float64,BigFloat}}) = exact(_fexact(-, x.value))
Base.:-(x::ExactReal{<:Rational}) = exact(-x.value)
Base.:-(x::ExactReal{<:Integer}) = exact(Base.checked_neg(x.value))

# `x * true` is `x`; `x * false` may not be exact, e.g. for an irrational `x`
Base.:*(x::ExactReal, y::ExactReal{Bool}) = y.value ? x : x.value * y.value
Base.:*(x::ExactReal{Bool}, y::ExactReal) = y * x
Base.:*(x::ExactReal{<:AbstractFloat}, y::ExactReal{Bool}) = y.value ? x : exact(x.value * zero(x.value))
Base.:*(x::ExactReal{Bool}, y::ExactReal{<:AbstractFloat}) = y * x
Base.:/(x::ExactReal{<:AbstractFloat}, y::ExactReal{Bool}) = y.value ? x : x.value / y.value

for T ∈ (:Rational, :Integer)
    @eval Base.:^(x::ExactReal{<:$T}, y::ExactReal{<:Integer}) = (r = _exact_pow(x.value, y.value); isfinite(r) ? exact(r) : r)
    for S ∈ (:Rational, :Integer)
        @eval begin
            Base.:+(x::ExactReal{<:$T}, y::ExactReal{<:$S}) = exact(_exact_add(x.value, y.value))
            Base.:-(x::ExactReal{<:$T}, y::ExactReal{<:$S}) = exact(_exact_sub(x.value, y.value))
            Base.:*(x::ExactReal{<:$T}, y::ExactReal{<:$S}) = exact(_exact_mul(x.value, y.value))
        end
    end
end
Base.:/(x::ExactReal{<:Rational}, y::ExactReal{<:Rational}) = _exact_rdiv(x, y)
Base.:/(x::ExactReal{<:Rational}, y::ExactReal{<:Integer}) = _exact_rdiv(x, y)
Base.:/(x::ExactReal{<:Integer}, y::ExactReal{<:Rational}) = _exact_rdiv(x, y)
Base.:/(x::ExactReal{<:Integer}, y::ExactReal{<:Integer}) = _exact_div(x, y)
# not exact, as with promotion
Base.:/(x::ExactReal{<:Rational}, y::Union{Integer,Rational}) = _rational_div(x.value, y)
Base.:/(x::ExactReal{<:Integer}, y::Rational) = _rational_div(x.value, y)
Base.:/(x::Union{Integer,Rational}, y::ExactReal{<:Rational}) = _rational_div(x, y.value)
Base.:/(x::Rational, y::ExactReal{<:Integer}) = _rational_div(x, y.value)
function _exact_div(x::ExactReal{T}, y::ExactReal{S}) where {T<:Integer,S<:Integer}
    r = x.value / y.value
    r isa BigFloat && return r # the exactness of a `BigFloat` quotient is not checked
    iszero(y.value) && return r # a division by zero is not exact
    big(x.value) // big(y.value) == r || return r # `big` prevents overflows
    return exact(r)
end

#- needed to resolve method ambiguities (since `Bool <: Integer`)
Base.:*(x::ExactReal{Bool}, y::ExactReal{Bool}) = exact(x.value * y.value)
Base.:*(x::ExactReal{<:Integer}, y::ExactReal{Bool}) = exact(x.value * y.value)
Base.:*(x::ExactReal{Bool}, y::ExactReal{<:Integer}) = exact(x.value * y.value)
Base.:*(x::ExactReal{<:Rational}, y::ExactReal{Bool}) = exact(x.value * y.value)
Base.:*(x::ExactReal{Bool}, y::ExactReal{<:Rational}) = y * x
#-

function _exact_rdiv(x::ExactReal, y::ExactReal)
    r = _rational_div(x.value, y.value)
    iszero(y.value) && return r
    return exact(r)
end

_exact_add(x::Union{Rational,Integer}, y::Union{Rational,Integer}) = x + y
_exact_add(x::Integer, y::Integer) = Base.checked_add(x, y)

_exact_sub(x::Union{Rational,Integer}, y::Union{Rational,Integer}) = x - y
_exact_sub(x::Integer, y::Integer) = Base.checked_sub(x, y)

_exact_mul(x::Union{Rational,Integer}, y::Union{Rational,Integer}) = x * y
_exact_mul(x::Integer, y::Integer) = Base.checked_mul(x, y)

_exact_pow(x::Rational, y::Integer) = _rational_pow(x, y)
function _exact_pow(x::Integer, y::Integer)
    # `Base.checked_pow` gives `typemax(UInt) ^ -1 == typemax(UInt)`
    if y < 0
        isone(x) && return x
        x == -1 && return isodd(y) ? x : one(x)
        throw(DomainError(y, "an integer other than 1 and -1 cannot be raised exactly to a negative power"))
    end
    return VERSION ≥ v"1.11" ? Base.checked_pow(x, y) : Integer(Rational(x)^y)
end

# Base's fallbacks use `ifelse`, which computes `-x` even when unused and may overflow

Base.abs(x::ExactReal) = x < 0 ? -x : x
Base.flipsign(x::ExactReal, y::ExactReal) = y < 0 ? -x : x
Base.copysign(x::ExactReal, y::ExactReal) = (x < 0) == (y < 0) ? x : -x

# Base's fallbacks would keep the label of a result selected by a plain number

for f ∈ (:flipsign, :copysign)
    @eval Base.$f(x::ExactReal, y::Real) = $f(x.value, y)
end
for f ∈ (:nextpow, :prevpow)
    @eval Base.$f(a::ExactReal, x::Real) = $f(a.value, x)
end
Base.flipsign(x::Complex{<:ExactReal}, y::Real) = complex(flipsign(real(x), y), flipsign(imag(x), y))


Base.literal_pow(::typeof(^), x::ExactReal, ::Val{p}) where {p} =
    x ^ exact(p)
Base.:^(x::ExactReal, p::Integer) = x.value ^ p # by-pass default integer power behaviour

# in general, exactness is lost

Base.:-(x::ExactReal) = -x.value
Base.:+(x::ExactReal, y::ExactReal) = x.value + y.value
Base.:-(x::ExactReal, y::ExactReal) = x.value - y.value
Base.:*(x::ExactReal, y::ExactReal) = x.value * y.value
Base.:^(x::ExactReal, y::ExactReal) = x.value ^ y.value
Base.:/(x::ExactReal, y::ExactReal) = x.value / y.value

# basic operations with `BareInterval` and `ExactReal`

for f ∈ (:+, :-, :*, :/, :\) # `^` in arithmetic/power.jl
    @eval Base.$f(x::BareInterval, y::ExactReal) = $f(promote(x, y)...)
    @eval Base.$f(x::ExactReal, y::BareInterval) = $f(promote(x, y)...)
end

# These specializations improve efficiency, but always agree precisely with the
# promoting fallbacks above, which handle an unbounded interval times a point (`0 * ∞`
# is flavor dependent) and division by zero (likewise). The type parameter is bounded
# so that these methods are more specific than the generic fallbacks, whose own
# parameters are bounded by `Real` and `NumTypes`.

function Base.:+(x::BareInterval{T}, y::ExactReal{T}) where {T<:NumTypes}
    v = y.value
    isempty_interval(x) && return x
    return @round(T, inf(x) + v, sup(x) + v)
end
Base.:+(x::ExactReal{T}, y::BareInterval{T}) where {T<:NumTypes} = y + x

function Base.:-(x::BareInterval{T}, y::ExactReal{T}) where {T<:NumTypes}
    v = y.value
    isempty_interval(x) && return x
    return @round(T, inf(x) - v, sup(x) - v)
end

function Base.:-(x::ExactReal{T}, y::BareInterval{T}) where {T<:NumTypes}
    v = x.value
    isempty_interval(y) && return y
    return @round(T, v - sup(y), v - inf(y))
end

function Base.:*(x::BareInterval{T}, y::ExactReal{T}) where {T<:NumTypes}
    v = y.value
    isempty_interval(x) && return x # `isbounded` is true for the empty interval
    isbounded(x) || return *(promote(x, y)...)
    signbit(v) && return @round(T, v * sup(x), v * inf(x))
    return @round(T, v * inf(x), v * sup(x))
end
Base.:*(x::ExactReal{T}, y::BareInterval{T}) where {T<:NumTypes} = y * x

function Base.:/(x::BareInterval{T}, y::ExactReal{T}) where {T<:NumTypes}
    v = y.value
    isempty_interval(x) && return x
    iszero(v) && return /(promote(x, y)...)
    signbit(v) && return @round(T, sup(x) / v, inf(x) / v)
    return @round(T, inf(x) / v, sup(x) / v)
end

# `x \ y` is `y / x`; the reverse case is a point divided by an interval, which
# has no shortcut — the zero-crossing tree of `/` is the whole computation.
Base.:\(x::ExactReal{T}, y::BareInterval{T}) where {T<:NumTypes} = y / x

"""
    has_exact_display(x::Real)

Determine if the number displayed by Julia for `x` is equal to the bitwise
value of `x`. This is famously not true for the float displayed as `0.1`.
"""
has_exact_display(x::Real) = true

function has_exact_display(x::AbstractFloat)
    isfinite(x) || return true # `Inf` and `NaN` display as themselves
    d, p = _decimal(x, typemax(Int), RoundNearest) # the number displayed by Julia
    return d * (big(10)//1)^p == _rational(x)
end

#

"""
    @exact

Wrap every literal numbers of the expression in an [`ExactReal`](@ref). This
macro allows defining generic functions, seamlessly accepting both `Number` and
[`Interval`](@ref) arguments, without producing the "NG" flag.

!!! danger
    By using [`ExactReal`](@ref), users acknowledge the responsibility of
    ensuring that the number they input corresponds to their intended value.
    For example, `exact(0.1)` implies that the user knows that ``0.1`` can
    not be represented exactly as a binary number, and that they are using a
    slightly different number than ``0.1``.
    To help identify the binary number, `ExactReal` is displayed with the first
    digits of its value, without any rounding, followed by `…` if there are
    more.

    ```julia
    julia> exact(0.1)
    ExactReal{Float64}(0.10000000000000000555…)
    ```

    In case of doubt, [`has_exact_display`](@ref) can be use to check if the
    string representation of a `Real` is equal to its binary value.

See also: [`ExactReal`](@ref) and [`exact`](@ref).

# Examples

```jldoctest
julia> using IntervalArithmetic

julia> setdisplay(:infsup);

julia> f(x) = 1.2 * x + 0.1
f (generic function with 1 method)

julia> f(interval(1, 2))
[1.29999, 2.5]_com_NG

julia> @exact g(x) = 1.2 * x + 0.1
g (generic function with 1 method)

julia> g(interval(1, 2))
[1.29999, 2.5]_com

julia> g(1.4)
1.78
```
"""
macro exact(expr)
    exact_expr = postwalk(expr) do x
        x isa Real && return exact(x)
        return x
    end

    # functions are spliced so that the expansion does not depend on the caller's bindings
    exact_expr = prewalk(exact_expr) do x
        if @capture(x, im)
            return exact(im)
        end

        if @capture(x, a_ + im) || @capture(x, im + a_)
            if a isa ExactReal
                return :($complex($a, $one($a)))
            end
        end
        if @capture(x, a_ - im) || @capture(x, -im + a_)
            if a isa ExactReal
                return :($complex($a, $(-)($one($a))))
            end
        end

        if @capture(x, b_ * im) || @capture(x, im * b_)
            if b isa ExactReal
                return :($complex($zero($b), $b))
            end
        end

        if @capture(x, a_ + b_ * im) || @capture(x, a_ + im * b_) || @capture(x, b_ * im + a_) || @capture(x, im * b_ + a_)
            if a isa ExactReal && b isa ExactReal
                return :($complex($a, $b))
            end
        end
        if @capture(x, a_ - b_ * im) || @capture(x, a_ - im * b_)
            if a isa ExactReal && b isa ExactReal
                return :($complex($a, $(-)($b)))
            end
        end
        if @capture(x, b_ * im - a_) || @capture(x, im * b_ - a_)
            if a isa ExactReal && b isa ExactReal
                return :($complex($(-)($a), $b))
            end
        end

        return x
    end

    return esc(exact_expr)
end
