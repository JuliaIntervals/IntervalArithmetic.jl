# workarounds for Julia 1.10; delete this file (and its `include`) when 1.10 is dropped

# Base's `//` wraps the sign of `typemin(T) // -d` instead of throwing
function _rational_div(x::Union{Base.BitSigned,Rational{<:Base.BitSigned}}, y::Union{Integer,Rational})
    r = invoke(_rational_div, Tuple{Union{Integer,Rational},Union{Integer,Rational}}, x, y)
    iszero(r) | (signbit(r) == (signbit(x) ⊻ signbit(y))) || throw(OverflowError("$x // $y overflowed"))
    return r
end

# Base's `^` is wrong for exponents of large magnitude
_fround(::typeof(^), ::IntervalRounding{:none}, x::T, n::Integer, ::RoundingMode) where {T<:Union{Float16,Float32,Float64}} =
    T(_fround(^, IntervalRounding{:correct}(), x, n, RoundNearest))
_fround(::typeof(^), ::IntervalRounding{:none}, x::T, y::T, ::RoundingMode) where {T<:Union{Float16,Float32,Float64}} =
    T(_fround(^, IntervalRounding{:correct}(), x, y, RoundNearest))
