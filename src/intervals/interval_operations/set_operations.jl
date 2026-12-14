# This file contains the functions described as "Set operations" in Section 9.3
# of the IEEE Std 1788-2015 and required for set-based flavor in Section 10.5.7
# Some other (non required) related functions are also present

_set_decoration(x::Interval, d::Decoration) = setdecoration(x, d)

function _set_decoration(x::Interval, d::Symbol)
    d === :auto    && return setdecoration(x, decoration(x))
    d === :default && return setdecoration(x, min(trv, decoration(x)))
    return throw(ArgumentError("decoration option must be `:default`, `:auto` or a specific decoration"))
end

"""
    intersect_interval(x, y; dec = :default)

Return the intersection of `x` and `y`, considered as extended sets of real
numbers.

The keyword argument `dec` controls the decoration of the result. It can be a
specific decoration or one of the following two options:
- `:default`: if at least one of the input intervals is `ill`,
  then the result is `ill`, otherwise it is `trv` (Section 11.7.1).
- `:auto`: the output has the minimal decoration of the inputs.

Implement the `intersection` function of the IEEE Standard 1788-2015 (Section 9.3).
"""
function intersect_interval(x::BareInterval{T}, y::BareInterval{T}) where {T<:NumTypes}
    # An empty interval has bounds `(typemax(T), typemin(T))`, so an empty
    # operand makes `lo > hi` without requiring a separate check.
    lo = max(x.lo, y.lo)
    hi = min(x.hi, y.hi)
    lo > hi && return emptyinterval(BareInterval{T})
    return _unsafe_bareinterval(T, lo, hi)
end
intersect_interval(x::BareInterval, y::BareInterval) = intersect_interval(promote(x, y)...)

function intersect_interval(x::Interval{T}, y::Interval{S}; dec = :default) where {T<:NumTypes,S<:NumTypes}
    d = min(decoration(x), decoration(y))
    d == ill && return _min_decoration(nai(promote_numtype(T, S)), ill, isguaranteed(x) & isguaranteed(y)) # one of the inputs is an NaI
    r = intersect_interval(_bareinterval(x), _bareinterval(y))
    t = isguaranteed(x) & isguaranteed(y)
    return _set_decoration(_unsafe_interval(r, d, t), dec)
end

intersect_interval(x, y, z, w...; dec = :default) =
    reduce((a, b) -> intersect_interval(a, b; dec = dec), (x, y, z, w...))

# Bare intervals carry no decoration, so they take no `dec` keyword.
intersect_interval(x::BareInterval, y::BareInterval, z::BareInterval, w::Vararg{BareInterval,N}) where {N} =
    reduce(intersect_interval, (x, y, z, w...))

# Share the decoration checks across all arguments. `Vararg{Interval,N}` is
# required over `Interval...`: without the `N` the method is not specialized on
# the number of arguments past six, and the reductions below then allocate and
# dispatch dynamically.
function intersect_interval(x::Interval, y::Interval, z::Interval, w::Vararg{Interval,N}; dec = :default) where {N}
    xs = (x, y, z, w...)
    r = mapreduce(_bareinterval, intersect_interval, xs)
    d = mapreduce(decoration, min, xs)
    t = mapreduce(isguaranteed, &, xs)
    d == ill && return _min_decoration(nai(numtype(r)), ill, t) # one of the inputs is an NaI
    return _set_decoration(_unsafe_interval(r, d, t), dec)
end

intersect_interval(x::Complex, y::Complex; dec = :default) =
    complex(intersect_interval(real(x), real(y); dec = dec), intersect_interval(imag(x), imag(y); dec = dec))
intersect_interval(x::Real, y::Complex; dec = :default) =
    complex(intersect_interval(x, real(y); dec = dec), intersect_interval(zero(x), imag(y); dec = dec))
intersect_interval(x::Complex, y::Real; dec = :default) =
    complex(intersect_interval(real(x), y; dec = dec), intersect_interval(imag(x), zero(y); dec = dec))

"""
    hull(x, y; dec = :default)

Return the interval hull of the intervals `x` and `y`, considered as (extended)
sets of real numbers, i.e. the smallest interval that contains all of `x` and
`y`.

The keyword argument `dec` controls the decoration of the result. It can be a
specific decoration or one of the following two options:
- `:default`: if at least one of the input intervals is `ill`,
  then the result is `ill`, otherwise it is `trv` (Section 11.7.1).
- `:auto`: the output has the minimal decoration of the inputs.

Implement the `convexHull` function of the IEEE Standard 1788-2015 (Section 9.3).
"""
function hull(x::BareInterval{T}, y::BareInterval{T}) where {T<:NumTypes}
    # The bounds of an empty interval are neutral under `min` and `max`, so no
    # separate emptiness check is required.
    return _unsafe_bareinterval(T, min(x.lo, y.lo), max(x.hi, y.hi))
end
hull(x::BareInterval, y::BareInterval) = hull(promote(x, y)...)

function hull(x::Interval{T}, y::Interval{S}; dec = :default) where {T<:NumTypes,S<:NumTypes}
    d = min(decoration(x), decoration(y))
    d == ill && return _min_decoration(nai(promote_numtype(T, S)), ill, isguaranteed(x) & isguaranteed(y)) # one of the inputs is an NaI
    r = hull(_bareinterval(x), _bareinterval(y))
    t = isguaranteed(x) & isguaranteed(y)
    return _set_decoration(_unsafe_interval(r, d, t), dec)
end

hull(x, y, z, w...; dec = :default) =
    reduce((a, b) -> hull(a, b; dec = dec), (x, y, z, w...))

# Bare intervals carry no decoration, so they take no `dec` keyword.
hull(x::BareInterval, y::BareInterval, z::BareInterval, w::Vararg{BareInterval,N}) where {N} =
    reduce(hull, (x, y, z, w...))

# Share the decoration checks across all arguments. `Vararg{Interval,N}` is
# required over `Interval...`: without the `N` the method is not specialized on
# the number of arguments past six, and the reductions below then allocate and
# dispatch dynamically.
function hull(x::Interval, y::Interval, z::Interval, w::Vararg{Interval,N}; dec = :default) where {N}
    xs = (x, y, z, w...)
    r = mapreduce(_bareinterval, hull, xs)
    d = mapreduce(decoration, min, xs)
    t = mapreduce(isguaranteed, &, xs)
    d == ill && return _min_decoration(nai(numtype(r)), ill, t) # one of the inputs is an NaI
    return _set_decoration(_unsafe_interval(r, d, t), dec)
end

hull(x::Complex, y::Complex; dec = :default) =
    complex(hull(real(x), real(y); dec = dec), hull(imag(x), imag(y); dec = dec))
function hull(x::Complex{<:Interval}, y::Complex{<:Interval}; dec = :default)
    # the parts of an empty box do not contribute
    x = ifelse(isempty_interval(x), emptyinterval(x), x)
    y = ifelse(isempty_interval(y), emptyinterval(y), y)
    return complex(hull(real(x), real(y); dec = dec), hull(imag(x), imag(y); dec = dec))
end
hull(x::Real, y::Complex; dec = :default) = hull(complex(x, zero(x)), y; dec = dec)
hull(x::Complex, y::Real; dec = :default) = hull(x, complex(y, zero(y)); dec = dec)

"""
    union_interval(x, y, z...)

Alias of [`hull`](@ref).

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
const union_interval = hull

"""
    interiordiff(x, y; dec = :default)

Remove the interior of `y` from `x`. If `x` and `y` are vectors, then they are
treated as multi-dimensional intervals.

The result is a vector of non-empty intervals (or boxes) whose union contains
`x` minus the interior of `y`. If `x` or `y` has an NaI component, the result is
a single NaI (or box of NaIs).

The keyword `dec` argument controls the decoration of the result. It can be
either a specific decoration, or one of two following options:
- `:default`: if at least one of the input intervals is `ill`,
  then the result is `ill`, otherwise it is `trv` (Section 11.7.1).
- `:auto`: the output has the minimal decoration of the inputs.

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
interiordiff(x::BareInterval, y::BareInterval) =
    interiordiff!(Vector{promote_type(typeof(x), typeof(y))}(undef, 0), x, y)

interiordiff(x::AbstractVector{<:BareInterval}, y::AbstractVector{<:BareInterval}) =
    interiordiff!(Vector{Vector{_interiordiff_eltype(eltype(x), eltype(y))}}(undef, 0), x, y)

interiordiff(x::Interval, y::Interval; dec = :default) =
    interiordiff!(Vector{promote_type(typeof(x), typeof(y))}(undef, 0), x, y; dec = dec)

interiordiff(x::AbstractVector{<:Interval}, y::AbstractVector{<:Interval}; dec = :default) =
    interiordiff!(Vector{Vector{_interiordiff_eltype(eltype(x), eltype(y))}}(undef, 0), x, y; dec = dec)

# `promote_type` is not defined when only one of the element types is concrete
_interiordiff_eltype(::Type{BareInterval{T}}, ::Type{BareInterval{S}}) where {T<:NumTypes,S<:NumTypes} = BareInterval{promote_numtype(T, S)}
_interiordiff_eltype(::Type{<:BareInterval}, ::Type{<:BareInterval}) = BareInterval
_interiordiff_eltype(::Type{Interval{T}}, ::Type{Interval{S}}) where {T<:NumTypes,S<:NumTypes} = Interval{promote_numtype(T, S)}
_interiordiff_eltype(::Type{<:Interval}, ::Type{<:Interval}) = Interval

"""
    interiordiff!(v, x, y; dec = :default)

In-place version of [`interiordiff`](@ref).

This function is not part of the IEEE Standard 1788-2015, but it follows the rules of the standard.
"""
function interiordiff!(v::AbstractVector, x::BareInterval, y::BareInterval)
    h₁, h₂, _ = _interiordiff(x, y, nothing)
    empty!(v)
    isempty_interval(h₁) || push!(v, h₁)
    isempty_interval(h₂) || push!(v, h₂)
    return v
end
interiordiff!(v::AbstractVector{<:AbstractVector}, x::AbstractVector{<:BareInterval}, y::AbstractVector{<:BareInterval}) =
    _interiordiff!(identity, v, x, y)

function interiordiff!(v::AbstractVector, x::Interval{T}, y::Interval{S}; dec = :default) where {T<:NumTypes,S<:NumTypes}
    _check_decoration_option(dec)
    d = min(decoration(x), decoration(y))
    if d == ill # one of the inputs is an NaI
        resize!(v, 1)
        @inbounds v[begin] = _interiordiff_nai(eltype(v), promote_numtype(T, S), isguaranteed(x) & isguaranteed(y))
        return v
    end
    t = isguaranteed(x) & isguaranteed(y)
    h₁, h₂, _ = _interiordiff(_bareinterval(x), _bareinterval(y), nothing)
    empty!(v)
    isempty_interval(h₁) || push!(v, _set_decoration(_unsafe_interval(h₁, d, t), dec))
    isempty_interval(h₂) || push!(v, _set_decoration(_unsafe_interval(h₂, d, t), dec))
    return v
end
function interiordiff!(v::AbstractVector{<:AbstractVector}, x::AbstractVector{<:Interval}, y::AbstractVector{<:Interval}; dec = :default)
    _check_decoration_option(dec)
    N = length(x)
    len = length(y)
    N == len || return throw(DimensionMismatch("x has length $N, y has length $len"))

    d = min(mapreduce(decoration, min, x; init = com), mapreduce(decoration, min, y; init = com))
    if d == ill # one of the components is an NaI
        u = similar(eltype(v), N)
        for (j, xⱼ, yⱼ) ∈ zip(eachindex(u), x, y)
            u[j] = _interiordiff_nai(eltype(u), promote_numtype(numtype(xⱼ), numtype(yⱼ)), isguaranteed(xⱼ) & isguaranteed(yⱼ))
        end
        resize!(v, 1)
        @inbounds v[begin] = u
        return v
    end
    t = all(isguaranteed, x) & all(isguaranteed, y)
    return _interiordiff!(r -> _set_decoration(_unsafe_interval(r, d, t), dec), v, x, y)
end

_check_decoration_option(::Decoration) = nothing
_check_decoration_option(dec::Symbol) =
    (dec === :auto) | (dec === :default) ? nothing : throw(ArgumentError("decoration option must be `:default`, `:auto` or a specific decoration"))

_interiordiff_nai(::Type{Interval{T}}, ::Type{<:NumTypes}, t) where {T<:NumTypes} = _min_decoration(nai(T), ill, t)
_interiordiff_nai(::Type, ::Type{R}, t) where {R<:NumTypes} = _min_decoration(nai(R), ill, t)

_interiordiff_bare(x::BareInterval) = x
_interiordiff_bare(x::Interval) = _bareinterval(x)

# `wrap` builds the components of the boxes from bare intervals
function _interiordiff!(wrap, v::AbstractVector{<:AbstractVector}, x::AbstractVector, y::AbstractVector)
    # start from the total overlap (in all directions); expand each direction in turn

    N = length(x)
    len = length(y)
    N == len || return throw(DimensionMismatch("x has length $N, y has length $len"))

    empty!(v)

    any(isempty_interval ∘ _interiordiff_bare, x) && return v

    x_bis = similar(eltype(v), N)
    for (j, xⱼ, yⱼ) ∈ zip(eachindex(x_bis), x, y)
        bxⱼ = _interiordiff_bare(xⱼ)
        x_bis[j] = wrap(_interiordiff_bareinterval(promote_numtype(numtype(xⱼ), numtype(yⱼ)), inf(bxⱼ), sup(bxⱼ)))
    end

    if any(t -> isdisjoint_interval(_interiordiff_bare(t[1]), _interiordiff_bare(t[2])), zip(x, y))
        push!(v, x_bis)
    else
        for (i, xᵢ, yᵢ) ∈ zip(eachindex(x_bis), x, y)
            h₁, h₂, inter = _interiordiff(_interiordiff_bare(xᵢ), _interiordiff_bare(yᵢ), nothing)
            for h ∈ (h₁, h₂)
                isempty_interval(h) && continue
                u = copy(x_bis)
                u[i] = wrap(h)
                push!(v, u)
            end
            x_bis[i] = wrap(inter)
        end
    end

    return v
end

_interiordiff_bareinterval(::Type{R}, a, b) where {R<:NumTypes} =
    _unsafe_bareinterval(R, _round(R, a, RoundDown), _round(R, b, RoundUp))

# `x` and `y` are not promoted, which would enlarge the interior of `y`
function _interiordiff(x::BareInterval{T}, y::BareInterval{S}, ::Nothing) where {T<:NumTypes,S<:NumTypes}
    R = promote_numtype(T, S)
    e = emptyinterval(BareInterval{R})
    isempty_interval(x) && return (e, e, e)
    xlo, xhi, ylo, yhi = inf(x), sup(x), inf(y), sup(y)
    isdisjoint_interval(x, y) && return (_interiordiff_bareinterval(R, xlo, xhi), e, e)

    # a piece of `x` survives on a given side only if the corresponding bound
    # of `y` is finite, since an infinite bound means that the interior of `y`
    # is unbounded on that side
    h₁ = (xlo ≤ ylo) & (ylo != typemin(S)) ? _interiordiff_bareinterval(R, xlo, ylo) : e
    h₂ = (yhi ≤ xhi) & (yhi != typemax(S)) ? _interiordiff_bareinterval(R, yhi, xhi) : e
    inter = _unsafe_bareinterval(R,
        max(_round(R, xlo, RoundDown), _round(R, ylo, RoundDown)),
        min(_round(R, xhi, RoundUp), _round(R, yhi, RoundUp)))
    return (h₁, h₂, inter)
end

#

function interval_diff(x::Interval{T}, y::Interval) where {T<:NumTypes}
    d = min(decoration(x), decoration(y))
    d == ill && return [_min_decoration(nai(T), ill, isguaranteed(x) & isguaranteed(y))] # one of the inputs is an NaI
    t = isguaranteed(x) & isguaranteed(y)
    # the pieces are decorated `trv` (Section 11.7.1), including in the
    # disjoint branch where `x` is returned with its decoration downgraded
    issubset_interval(x, y) && return Interval{T}[]
    isdisjoint_interval(x, y) && return [_unsafe_interval(_bareinterval(x), trv, t)]

    v = Interval{T}[]
    inf(x) < inf(y) && push!(v, _unsafe_interval(_interiordiff_bareinterval(T, inf(x), inf(y)), trv, t))
    sup(y) < sup(x) && push!(v, _unsafe_interval(_interiordiff_bareinterval(T, sup(y), sup(x)), trv, t))
    return v
end
