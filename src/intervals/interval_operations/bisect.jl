"""
    bisect(x, α=0.5)
    bisect(x, i, α=0.5)

Split an interval `x` at a relative position `α`, where `α = 0.5` corresponds
to the midpoint.

Split the `i`-th component of a vector `x` at a relative position `α`, where
`α = 0.5` corresponds to the midpoint.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
function bisect(x::BareInterval{T}, α::Real = 0.5) where {T<:NumTypes}
    0 < α < 1 || return throw(DomainError(α, "α must be strictly between 0 and 1"))
    isatomic(x) && return (x, emptyinterval(BareInterval{T}))
    m = mid(x, α)
    return (_unsafe_bareinterval(T, inf(x), m), _unsafe_bareinterval(T, m, sup(x)))
end

function bisect(x::Interval, α::Real = 0.5)
    r₁, r₂ = bisect(bareinterval(x), α)
    d₁, d₂ = min(decoration(x), decoration(r₁)), min(decoration(x), decoration(r₂))
    t = isguaranteed(x)
    return (_unsafe_interval(r₁, d₁, t), _unsafe_interval(r₂, d₂, t))
end

function bisect(x::AbstractVector, i::Integer, α::Real = 0.5)
    x₁ = copy(x)
    x₂ = copy(x)
    x₁[i], x₂[i] = bisect(x[i], α)
    return (x₁, x₂)
end

"""
    mince(x, n)

Split an interval `x` in `n` intervals of the same diameter. An unbounded `x`
has no such splitting and is rejected; use [`bisect`](@ref) instead.

Split the `i`-th component of a vector `x` in `n[i]` intervals of the
same diameter; `n` can be a tuple of integers, or a single integer in which case
the same `n` is used for all the components of `x`.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
mince(x::BareInterval{T}, n::Integer) where {T<:NumTypes} = mince!(Vector{BareInterval{T}}(undef, n), x, n)

mince(x::Interval{T}, n::Integer) where {T<:NumTypes} = mince!(Vector{Interval{T}}(undef, n), x, n)

mince(x::AbstractVector, n::NTuple{N,Integer}) where {N} = mince!(Vector{typeof(x)}(undef, prod(n)), x, n)

# The boxes allocated by mince! are independent arrays, not views of the input.
mince(x::SubArray{T,1}, n::NTuple{N,Integer}) where {T,N} = mince!(Vector{Vector{T}}(undef, prod(n)), x, n)

mince(x::AbstractVector, n::Integer) = mince(x, ntuple(_ -> n, length(x)))

# an infinite diameter cannot be divided in equal parts: interpolating between
# infinite bounds yields nodes that are not a number
_check_minceable(x) = isbounded(x) ||
    throw(DomainError(x, "cannot split an unbounded interval in intervals of the same diameter; see instead `bisect`"))

"""
    mince!(v, x, n)

In-place version of [`mince`](@ref).

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
function mince!(v::AbstractVector{<:BareInterval}, x::BareInterval{T}, n::Integer) where {T<:NumTypes}
    resize!(v, n)
    if isempty_interval(x) # an empty interval has no nodes to interpolate
        for i ∈ 1:n
            v[i] = emptyinterval(x)
        end
        return v
    end
    _check_minceable(x)
    nodes = LinRange(inf(x), sup(x), n+1)
    lo = inf(x)
    @inbounds for i ∈ 1:n
        # `LinRange` may interpolate non-monotonically, clamp the nodes to keep every piece valid
        hi = i == n ? sup(x) : min(max(nodes[i+1], lo), sup(x))
        v[i] = _unsafe_bareinterval(T, lo, hi)
        lo = hi
    end
    return v
end

function mince!(v::AbstractVector{<:Interval}, x::Interval{T}, n::Integer) where {T<:NumTypes}
    resize!(v, n)
    if isnai(x) | isempty_interval(x) # neither has nodes to interpolate
        y = isnai(x) ? nai(x) : emptyinterval(x)
        for i ∈ 1:n
            v[i] = y
        end
        return v
    end
    _check_minceable(x)
    nodes = LinRange(inf(x), sup(x), n+1)
    d = decoration(x)
    t = isguaranteed(x)
    lo = inf(x)
    @inbounds for i ∈ 1:n
        # `LinRange` may interpolate non-monotonically, clamp the nodes to keep every piece valid
        hi = i == n ? sup(x) : min(max(nodes[i+1], lo), sup(x))
        rᵢ = _unsafe_bareinterval(T, lo, hi)
        dᵢ = min(d, decoration(rᵢ))
        v[i] = _unsafe_interval(rᵢ, dᵢ, t)
        lo = hi
    end
    return v
end

function mince!(v::AbstractVector, x::AbstractVector, n::NTuple{N,Integer}) where {N}
    len = length(x)
    len == N || return throw(DimensionMismatch("x has length $len, n has length $N"))
    @inbounds minced_intervals = [mince(xᵢ, nᵢ) for (xᵢ, nᵢ) ∈ zip(x, n)]
    resize!(v, prod(n))
    @inbounds for (k, cut_indices) ∈ enumerate(CartesianIndices(n))
        y = similar(x, N)
        @inbounds for (i, j) ∈ enumerate(eachindex(y))
            y[j] = minced_intervals[i][cut_indices[i]]
        end
        v[k] = y
    end
    return v
end

mince!(v::AbstractVector, x::AbstractVector, n::Integer) = mince!(v, x, ntuple(_ -> n, length(x)))
