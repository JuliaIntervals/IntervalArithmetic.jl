mutable struct DisplayOptions
    format      :: Symbol
    decorations :: Bool
    ng_flag     :: Bool
    sigdigits   :: Int
end

function Base.show(io::IO, ::MIME"text/plain", params::DisplayOptions)
    println(io, "Display options:")
    println(io, "  - format: ", params.format)
    if params.format === :full
        println(io, "  - decorations: ", params.decorations, " (ignored)")
        println(io, "  - NG flag: ", params.ng_flag, " (ignored)")
        print(io, "  - significant digits: ", params.sigdigits, " (ignored)")
    else
        println(io, "  - decorations: ", params.decorations)
        println(io, "  - NG flag: ", params.ng_flag)
        print(io, "  - significant digits: ", params.sigdigits)
    end
end

const display_options = DisplayOptions(:infsup, true, true, 6) # default

"""
    setdisplay(format::Symbol; decorations::Bool, ng_flag::Bool, sigdigits::Int)

Change the format used by `show` to display intervals.

Possible options:
- `format` can be:
    - `:infsup`: display intervals as `[a, b]`.
    - `:midpoint`: display intervals as `m ± r`.
    - `:full`: display interval bounds entirely, ignoring `sigdigits`.
- `decorations`: display the decorations or not.
- `ng_flag`: display the NG flag or not.
- `sigdigits`: number (greater or equal to 1) of significant digits to display.

Initially, the display options are set to
`setdisplay(:infsup; decorations = true, ng_flag = true, sigdigits = 6)`. If any
of `format`, `decorations`, `ng_flag` and `sigdigits` is omitted, then their
value is left unchanged.

# Examples

```jldoctest
julia> using IntervalArithmetic

julia> setdisplay(:full)
Display options:
  - format: full
  - decorations: true (ignored)
  - NG flag: true (ignored)
  - significant digits: 6 (ignored)

julia> x = interval(0.1, 0.3)
Interval{Float64}(0.1, 0.3, com, true)

julia> setdisplay(:infsup; sigdigits = 3)
Display options:
  - format: infsup
  - decorations: true
  - NG flag: true
  - significant digits: 3

julia> x
[0.1, 0.3]_com

julia> setdisplay(; decorations = false)
Display options:
  - format: infsup
  - decorations: false
  - NG flag: true
  - significant digits: 3

julia> x
[0.1, 0.3]

julia> setdisplay(:infsup; decorations = true, ng_flag = true, sigdigits = 6) # default display options
Display options:
  - format: infsup
  - decorations: true
  - NG flag: true
  - significant digits: 6

julia> x
[0.1, 0.3]_com
```
"""
function setdisplay(format::Symbol = display_options.format;
        decorations::Bool = display_options.decorations,
        ng_flag::Bool = display_options.ng_flag,
        sigdigits::Int = display_options.sigdigits)

    format ∉ (:infsup, :midpoint, :full) && return throw(ArgumentError("`format` must be `:infsup`, `:midpoint` or `:full`"))
    sigdigits < 1 && return throw(ArgumentError("`sigdigits` must be `≥ 1`"))

    display_options.format = format
    display_options.decorations = decorations
    display_options.ng_flag = ng_flag
    display_options.sigdigits = sigdigits

    return display_options
end

# printing mechanism

Base.show(io::IO, a::Union{BareInterval,Interval,Complex{<:Interval}}) =
    print(io, _str_repr(a, display_options.format))

Base.show(io::IO, ::MIME"text/plain", a::Union{BareInterval,Interval,Complex{<:Interval}}) =
    print(io, _str_repr(a, display_options.format))

# `String` representation

function _str_repr(a::BareInterval{T}, format::Symbol) where {T<:NumTypes}
    # `format` is either `:infsup`, `:midpoint` or `:full`
    str_interval = _str_basic_repr(a, format)
    ((format === :full) & (str_interval != "∅")) && return string("BareInterval{", T, "}(", str_interval, ')')
    return _str_precision(str_interval, a, format)
end

function _str_repr(a::Interval{T}, format::Symbol) where {T<:NumTypes}
    isnai(a) && return "NaI"

    # `format` is either `:infsup`, `:midpoint` or `:full`
    str_interval = _str_basic_repr(a.bareinterval, format) # use `a.bareinterval` to not print a warning if `a` is an NaI
    if format === :full && str_interval != "∅"
        return string("Interval{", T, "}(", str_interval, ", ", decoration(a), ", ", isguaranteed(a), ')')
    else
        str_interval = _str_precision(str_interval, a, format)
        if format === :midpoint && str_interval != "∅" && T !== BigFloat && (display_options.decorations | (display_options.ng_flag & !isguaranteed(a)))
            str_interval = string('(', str_interval, ')')
        end
        str_interval = ifelse(display_options.decorations, string(str_interval, '_', decoration(a)), str_interval)
        return ifelse(display_options.ng_flag & !isguaranteed(a), string(str_interval, "_NG"), str_interval)
    end
end

function _str_repr(x::Complex{Interval{T}}, format::Symbol) where {T<:NumTypes}
    # `format` is either `:infsup`, `:midpoint` or `:full`
    re, im = reim(x)
    # a negative imaginary part is displayed as `- im*` its opposite
    neg = !isnai(im) && !isempty_interval(im) && (format === :midpoint ?
        first(_display_midpoint_radius(im.bareinterval, display_options.sigdigits)) < 0 :
        !isthinzero(im) & (sup(im) ≤ 0))
    str_real = _str_repr(re, format)
    str_imag = _str_repr(neg ? -im : im, format)
    if format === :midpoint
        startswith(str_real, '(') || (str_real = string('(', str_real, ')'))
        startswith(str_imag, '(') || (str_imag = string('(', str_imag, ')'))
    end
    return string(str_real, ifelse(neg, " - im*", " + im*"), str_imag)
end

#

_str_precision(str_interval, x, format) = str_interval

function _str_precision(str_interval, x::Union{BareInterval{BigFloat},Interval{BigFloat}}, format)
    plo = precision(inf(x))
    phi = precision(sup(x))
    pstr = _subscriptify(plo)
    if format === :midpoint && str_interval != "∅"
        str_interval = string('(', str_interval, ')')
    end
    str_interval = string(str_interval, pstr)
    return ifelse(plo == phi, str_interval, string(str_interval, '_', _subscriptify(phi)))
end

#

function _str_basic_repr(a::BareInterval{T}, format::Symbol) where {T<:NumTypes}
    # `format` is either `:infsup`, `:midpoint` or `:full`
    isempty_interval(a) && return "∅"
    lo, hi = bounds(a) # do not use `inf(a)` to avoid `-0.0`
    sigdigits = display_options.sigdigits
    if format === :full
        return string(repr(lo), ", ", repr(hi))
    elseif format === :midpoint
        m, r = _display_midpoint_radius(a, sigdigits)
        return string(_round_string(m, sigdigits), " ± ", isfinite(r) ? _round_string(r, sigdigits, RoundUp) : '∞')
    else
        str_lo = isfinite(lo) ? string('[', _round_string(lo, sigdigits, RoundDown)) : "(-∞"
        str_hi = isfinite(hi) ? string(_round_string(hi, sigdigits, RoundUp), ']') : "∞)"
        return string(str_lo, ", ", str_hi)
    end
end

# compute display values `(m_d, r_d)` for the midpoint format such that
# `[m_d - r_d, m_d + r_d]` encloses the original interval. For floating-point
# bounds, both are rounded to `sigdigits` significant digits (`RoundNearest`
# for `m_d`, `RoundUp` for `r_d`)

function _display_midpoint_radius(a::BareInterval{T}, ::Int) where {T<:RatNumType}
    lo, hi = _rational(inf(a)), _rational(sup(a)) # `mid` and `radius` may overflow
    isbounded(a) && return (lo + hi) / 2, (hi - lo) / 2
    # there is no largest finite `Rational{BigInt}`: the finite bound is displayed
    m = T === Rational{BigInt} ? ifelse(isfinite(lo), lo, ifelse(isfinite(hi), hi, zero(lo))) : _rational(mid(a))
    return m, oftype(lo, 1//0)
end

function _display_midpoint_radius(a::BareInterval{<:FloatNumType}, sigdigits::Int)
    m_d = _round_sigdigits(mid(a), sigdigits, RoundNearest)
    isbounded(a) || return m_d, radius(a)
    lo, hi = bounds(a)
    diff_hi = sup(bareinterval(hi) - bareinterval(m_d))
    diff_lo = sup(bareinterval(m_d) - bareinterval(lo))
    return m_d, _round_sigdigits(max(diff_hi, diff_lo), sigdigits, RoundUp)
end

# The number displayed for `x`: `x` itself if Julia Base displays it within `sigdigits`
# significant digits, otherwise `x` rounded to `sigdigits` significant digits in the
# direction `r`

_round_string(x::Rational, ::Int, ::RoundingMode = RoundNearest) = string(x)

function _round_string(x::T, sigdigits::Int, r::RoundingMode = RoundNearest) where {T<:AbstractFloat}
    isfinite(x) || return string(x)
    d, p = _decimal(x, sigdigits, r)
    str = _str_digits(rstrip(string(abs(d)), '0'), ndigits(d) - 1 + p, sigdigits)
    return _str_numtype(T, ifelse(d < 0, string('-', str), str))
end

# `d₁.d₂… × 10^k` as the C format `%.{sigdigits}g`, with at least one digit after the decimal
# point; `mark` follows the digits
function _str_digits(digits::AbstractString, k::Int, sigdigits::Int, mark::String = "")
    isempty(digits) && return "0.0"
    if k < -4 || k ≥ sigdigits
        return string(digits[1], '.', length(digits) > 1 ? digits[2:end] : '0', mark, 'e', k)
    elseif k < 0
        return string("0.", '0'^(-k - 1), digits, mark)
    else
        return string(rpad(digits, k + 1, '0')[1:k+1], '.', length(digits) > k + 1 ? digits[k+2:end] : '0', mark)
    end
end

_str_numtype(::Type{<:Union{Float64,BigFloat}}, str) = str
_str_numtype(::Type{Float32}, str) = 'e' ∈ str ? replace(str, 'e' => 'f') : string(str, "f0")
_str_numtype(::Type{Float16}, str) = string("Float16(", str, ')')

_round_sigdigits(x::AbstractFloat, sigdigits::Int, r::RoundingMode) =
    isfinite(x) ? _literal(x, _decimal(x, sigdigits, r)...) : x

# the value of the literal `d * 10^p` displayed for `x`
_literal(x::BigFloat, d::BigInt, p::Int) = parse(BigFloat, string(d, 'e', p); precision = precision(x))
_literal(::T, d::BigInt, p::Int) where {T<:Base.IEEEFloat} = T(parse(ifelse(T === Float16, Float64, T), string(d, 'e', p)))

# the number displayed for `x`, as `d * 10^p`
function _decimal(x::T, sigdigits::Int, r::RoundingMode) where {T<:AbstractFloat}
    mantissa, exponent... = split(string(x), 'e')
    digits = replace(mantissa, '.' => "")
    d = parse(BigInt, digits)
    p = sum(t -> parse(Int, t), exponent; init = 0) - (length(mantissa) - findfirst('.', mantissa))
    length(rstrip(lstrip(digits, ['-', '0']), '0')) ≤ sigdigits && return d, p
    for mode ∈ (RoundNearest, r) # a literal whose value is `x`, otherwise `x` rounded
        d_r, p_r = _digits(x, sigdigits, mode)
        # the rounded number must be representable
        T <: Base.IEEEFloat && abs(d_r) * (big(10)//1)^p_r > floatmax(T) && continue
        (mode === r || _literal(x, d_r, p_r) == x) && return d_r, p_r
    end
    return d, p
end

# `(d, p)` such that `d * 10^p` is `x` rounded to `n` significant digits in the direction `r`
function _digits(x::AbstractFloat, n::Int, r::RoundingMode)
    buffer = Vector{UInt8}(undef, n + 2)
    e = Ref{Clong}()
    @ccall Base.MPFR.libmpfr.mpfr_get_str(
            buffer::Ptr{UInt8},
            e::Ref{Clong},
            10::Cint,
            n::Csize_t,
            BigFloat(x; precision = precision(x))::Ref{BigFloat},
            r::Base.MPFR.MPFRRoundingMode
        )::Ptr{UInt8}
    return parse(BigInt, unsafe_string(pointer(buffer))), e[] - n
end

#

_subscriptify(n::Integer) = map(c -> c + ('₀' - '0'), string(n))
