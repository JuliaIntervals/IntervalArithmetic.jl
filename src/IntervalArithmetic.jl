"""
    IntervalArithmetic

Library for validated numerics using interval arithmetic. It provides tools for
performing numerical calculations with guaranteed bounds by representing values
as intervals: computed results enclose the true value. It is well-suited for
computer-assisted proofs, and any context requiring certified numerics.

Learn more: https://github.com/JuliaIntervals/IntervalArithmetic.jl.

## Configuration options

The behavior and performance of the library can be customized through the
following parameters. All defaults can be modified using
[`IntervalArithmetic.configure`](@ref).

- **Bound Type**: The default numerical type used for interval endpoints. The
  default is `Float64`, but any subtype of [`IntervalArithmetic.NumTypes`](@ref)
  may be used to adjust precision, or specific numerical requirements.

- **Flavor**: The interval interpretation according to the IEEE Standard
  1788-2015. The default is the *set-based flavor*, which excludes infinity
  from intervals. Learn more: [`IntervalArithmetic.Flavor`](@ref).

- **Interval Rounding**: The rounding behavior for interval arithmetic
  operations. By default, the library employs *correct rounding* to ensure that
  bounds are computed as tightly as possible. Learn more:
  [`IntervalArithmetic.IntervalRounding`](@ref).

- **Power mode**: The performance setting for computing powers. The default is
  an efficient algorithm prioritizing performance over precision. Learn more:
  [`IntervalArithmetic.PowerMode`](@ref).

- **Matrix Multiplication mode**: The performance setting for computing matrix
  multiplications. The default is an efficient algorithm prioritizing
  performance over precision. Learn more:
  [`IntervalArithmetic.MatMulMode`](@ref).

- **Number of threads**: The number of threads used by the custom BLAS library
  backing the `:fast` matrix multiplication mode. By default, it matches the
  number of threads Julia uses for its own BLAS library. Learn more:
  [`IntervalArithmetic.default_threads`](@ref).

## Display settings

The display of intervals is controlled by [`setdisplay`](@ref). By default, the
intervals are shown using the standard mathematical notation ``[a, b]``, along
with decorations and up to 6 significant digits.
"""
module IntervalArithmetic

import RoundingEmulator, CRlibm, CoreMath, Base.MPFR
import OpenBLASConsistentFPCSR_jll # 32-bit systems are not supported

using MacroTools: MacroTools, prewalk, postwalk, @capture

#

include("intervals/intervals.jl")
# convenient alias
const RealOrComplexI{T} = Union{Interval{T},Complex{Interval{T}}}
const ComplexI{T} = Complex{Interval{T}}
const RealIntervalType{T} = Union{BareInterval{T},Interval{T}}
    export RealOrComplexI, ComplexI, RealIntervalType

#

include("piecewise.jl")
    export Domain, Piecewise, domains, discontinuities, pieces

#

import Printf

include("display.jl")
    export setdisplay

#

mutable struct ConfigurationOptions
    numtype  :: Type{<:NumTypes}
    flavor   :: Symbol
    rounding :: Symbol
    power    :: Symbol
    matmul   :: Symbol
    nthreads :: Int
end

function Base.show(io::IO, ::MIME"text/plain", params::ConfigurationOptions)
    println(io, "Configuration options:")
    println(io, "  - bound type: ", params.numtype)
    println(io, "  - flavor: ", params.flavor)
    println(io, "  - interval rounding: ", params.rounding)
    println(io, "  - power mode: ", params.power)
    println(io, "  - matrix multiplication mode: ", params.matmul)
    return print(io,   "  - number of threads for `:fast` matrix multiplication mode: ", params.nthreads)
end

# `nthreads` is resolved in `__init__`, since it depends on the machine
const configuration_options = ConfigurationOptions(Float64, :set_based, :correct, :fast, :fast, 1) # default

function configure_numtype(numtype::Type{<:NumTypes})
    @eval default_numtype() = $numtype
    return numtype
end

function configure_flavor(flavor::Symbol)
    flavor == :set_based || return throw(ArgumentError("only the interval flavor `:set_based` is supported and implemented"))
    @eval default_flavor() = Flavor{$(QuoteNode(flavor))}()
    return flavor
end

function configure_rounding(rounding::Symbol)
    rounding ∈ (:correct, :ulp, :none) || return throw(ArgumentError("only the rounding mode `:correct`, `:ulp` and `:none` are available"))
    @eval default_rounding() = IntervalRounding{$(QuoteNode(rounding))}()
    return rounding
end

function configure_power(power::Symbol)
    power ∈ (:slow, :fast) || return throw(ArgumentError("only the power mode `:slow` and `:fast` are available"))
    @eval default_power() = PowerMode{$(QuoteNode(power))}()
    return power
end

# eigendecomposition algorithm types

"""
    AbstractIntervalEigenAlg

Abstract supertype for interval eigendecomposition algorithms.

See also: [`IntervalEigen`](@ref), [`IntervalEigenContraction`](@ref),
[`IntervalEigenRohn`](@ref), [`IntervalEigenHertz`](@ref).
"""
abstract type AbstractIntervalEigenAlg end

"""
    IntervalEigen

Default eigendecomposition algorithm for interval matrices:
- `eigvals` uses the Gershgorin circle theorem, after a similarity transform by the
  approximate eigenvectors of the midpoint matrix, intersected with
  [`IntervalEigenRohn`](@ref). When the Gershgorin circle theorem fails (e.g. when
  interval radii are too large), it returns the enclosure of [`IntervalEigenRohn`](@ref).
- `eigen` uses the contraction mapping theorem, as [`IntervalEigenContraction`](@ref).
  When it fails, it returns the eigenvalues of `eigvals` and [`nai`](@ref) eigenvectors.
"""
struct IntervalEigen <: AbstractIntervalEigenAlg end

"""
    IntervalEigenContraction

Eigendecomposition via the contraction mapping theorem only, which gives tight bounds
when the interval radii are small and the eigenvalues are simple. Returns [`nai`](@ref)
if the contraction fails (e.g. when interval radii are too large).
"""
struct IntervalEigenContraction <: AbstractIntervalEigenAlg end

"""
    IntervalEigenRohn

Rohn eigenvalue enclosure (fast, O(n³)). Returns a single interval enclosing all
eigenvalues and, when called with `eigen`, [`nai`](@ref) eigenvectors. Valid for any
interval radius.
"""
struct IntervalEigenRohn <: AbstractIntervalEigenAlg end

"""
    IntervalEigenHertz

Hertz exact hull of eigenvalues (exponential O(2ⁿ) complexity). Returns a single
interval enclosing all eigenvalues and, when called with `eigen`, [`nai`](@ref)
eigenvectors.
"""
struct IntervalEigenHertz <: AbstractIntervalEigenAlg end

"""
    MatMulMode{T}

Matrix multiplication mode type.

Available mode types:
- `:fast` (default): Rump's algorithm.
- `:slow` (always used for high-precision number types, e.g., `BigFloat`): generic algorithm.
"""
struct MatMulMode{T} end

# algorithms are defined in the package extension for LinearAlgebra
function configure_matmul(matmul)
    matmul ∈ (:slow, :fast) || return throw(ArgumentError("only the matrix multiplication mode `:slow` and `:fast` are available"))
    @eval default_matmul() = MatMulMode{$(QuoteNode(matmul))}()
    return matmul
end

"""
    default_threads()

Number of threads used by the `:fast` matrix multiplication mode when it is not
configured explicitly.

If one of the environment variables `OPENBLAS_NUM_THREADS`, `GOTO_NUM_THREADS`
or `OMP_NUM_THREADS` is set, the number of threads it prescribes is used.
Otherwise, half of the CPU threads available to the process are used (all of
them on Apple silicon).

See also: [`IntervalArithmetic.configure`](@ref).
"""
function default_threads()
    # cf. the `__init__` of the LinearAlgebra standard library
    if haskey(ENV, "OPENBLAS_NUM_THREADS") || haskey(ENV, "GOTO_NUM_THREADS") || haskey(ENV, "OMP_NUM_THREADS")
        return max(1, _env_threads[])
    end
    # `Sys.EFFECTIVE_CPU_THREADS` accounts for container and CPU affinity limits
    ncpu = isdefined(Sys, :EFFECTIVE_CPU_THREADS) ? Sys.EFFECTIVE_CPU_THREADS : Sys.CPU_THREADS
    if Sys.isapple() && Sys.ARCH === :aarch64
        return max(1, ncpu)
    else
        return max(1, ncpu ÷ 2)
    end
end

# number of threads the BLAS library read from the environment when it was loaded
const _env_threads = Ref(1)

# The BLAS library allocates a large buffer per thread and never releases it, so
# its threads are only started by the first `:fast` matrix multiplication. Until
# then, the requested number of threads is merely recorded.
const _threads_started = Threads.Atomic{Bool}(false)
const _threads_lock = ReentrantLock()

function configure_threads(nthreads::Integer)
    nthreads > 0 || return throw(ArgumentError("the number of threads must be positive"))
    return @lock _threads_lock (_threads_started[] ? _set_num_threads(nthreads) : Int(nthreads))
end

# must be called before any call to the BLAS library
function _ensure_threads()
    _threads_started[] && return nothing
    @lock _threads_lock begin
        if !_threads_started[]
            configuration_options.nthreads = _set_num_threads(configuration_options.nthreads)
            _threads_started[] = true
        end
    end
    return nothing
end

if Int == Int32 # OpenBLASConsistentFPCSR_jll is not available on 32-bit systems
    _get_num_threads() = 1
    _set_num_threads(::Integer) = 1
else
    _get_num_threads() =
        Int(ccall((:openblas_get_num_threads64_, OpenBLASConsistentFPCSR_jll.libopenblas),
            Cint, ()))
    function _set_num_threads(nthreads::Integer)
        ccall((:openblas_set_num_threads64_, OpenBLASConsistentFPCSR_jll.libopenblas),
            Cvoid, (Cint,), nthreads)
        return _get_num_threads()
    end
end

"""
    configure(; numtype=Float64, flavor=:set_based, rounding=:correct, power=:fast, matmul=:fast, nthreads=IntervalArithmetic.default_threads())

Configure the default behavior for:

- **Bound Type**: The default numerical type used for interval endpoints. The
  default is `Float64`, but any subtype of [`IntervalArithmetic.NumTypes`](@ref)
  may be used to adjust precision, or specific numerical requirements.

- **Flavor**: The interval interpretation according to the IEEE Standard
  1788-2015. The default is the *set-based flavor*, which excludes infinity
  from intervals. Learn more: [`IntervalArithmetic.Flavor`](@ref).

- **Interval Rounding**: The rounding behavior for interval arithmetic
  operations. By default, the library employs *correct rounding* to ensure that
  bounds are computed as tightly as possible. Learn more:
  [`IntervalArithmetic.IntervalRounding`](@ref).

- **Power mode**: The performance setting for computing powers. The default is
  an efficient algorithm prioritizing performance over precision. Learn more:
  [`IntervalArithmetic.PowerMode`](@ref).

- **Matrix Multiplication mode**: The performance setting for computing matrix
  multiplications. The default is an efficient algorithm prioritizing
  performance over precision. Learn more:
  [`IntervalArithmetic.MatMulMode`](@ref).

- **Number of threads**: The number of threads used by the custom BLAS library
  backing the `:fast` matrix multiplication mode. By default, it matches the
  number of threads Julia uses for its own BLAS library. Learn more:
  [`IntervalArithmetic.default_threads`](@ref).

Each keyword defaults to the value currently in use, so that only the given
options are modified.
"""
function configure(; numtype::Type{<:NumTypes}=configuration_options.numtype,
        flavor::Symbol=configuration_options.flavor,
        rounding::Symbol=configuration_options.rounding,
        power::Symbol=configuration_options.power,
        matmul::Symbol=configuration_options.matmul,
        nthreads::Integer=configuration_options.nthreads)

    if configuration_options.numtype !== numtype
        configure_numtype(numtype)
        configuration_options.numtype = numtype
    end
    if configuration_options.flavor !== flavor
        configure_flavor(flavor)
        configuration_options.flavor = flavor
    end
    if configuration_options.rounding !== rounding
        configure_rounding(rounding)
        configuration_options.rounding = rounding
    end
    if configuration_options.power !== power
        configure_power(power)
        configuration_options.power = power
    end
    if configuration_options.matmul !== matmul
        configure_matmul(matmul)
        configuration_options.matmul = matmul
    end
    configuration_options.nthreads = configure_threads(nthreads)
    return configuration_options
end

configure_numtype(configuration_options.numtype)
configure_flavor(configuration_options.flavor)
configure_rounding(configuration_options.rounding)
configure_power(configuration_options.power)
configure_matmul(configuration_options.matmul)

# the number of threads can only be resolved at runtime (this only records it)
function __init__()
    _threads_started[] = false
    _env_threads[] = _get_num_threads()
    configuration_options.nthreads = configure_threads(default_threads())
    return nothing
end

#

include("symbols.jl")

# in 1.10, having two standard libraries as package extensions yields circular
# dependencies. We keep LinearAlgebra as a weak dependency and add Random as a
# dependency (cf. https://github.com/JuliaLang/julia/issues/52511)

import Random

Random.rand(rng::Random.AbstractRNG, ::Random.SamplerType{Interval{T}}) where {T<:IntervalArithmetic.NumTypes} =
    interval(rand(rng, T))

sample(x::Interval) = sample(Random.default_rng(), x)

function sample(rng::Random.AbstractRNG, x::Interval{T}) where {T<:AbstractFloat}
    lo, hi = bounds(x)
    β = rand(rng, T)
    lo = ifelse(lo == typemin(T), _value_min(T), lo)
    hi = ifelse(hi == typemax(T), _value_max(T), hi)
    val = convert(T, (1 - β) * lo + β * hi)
    val = ifelse(val < lo, lo, val)
    val = ifelse(val > hi, hi, val)
    return val
end

_value_min(::Type{T}) where {T<:AbstractFloat} = floatmin(T)
_value_max(::Type{T}) where {T<:AbstractFloat} = floatmax(T)

    export sample

#

bareinterval(::Type{T}, a::AbstractIrrational) where {T<:NumTypes} = _unsafe_bareinterval(T, a, a)
bareinterval(::Type{T}, a::Irrational) where {T<:Union{BigFloat,Rational{BigInt}}} = _unsafe_bareinterval(T, a, a)

# Note: generated functions must be defined after all the methods they use
@generated function bareinterval(::Type{T}, a::Irrational) where {T<:NumTypes}
    x = _unsafe_bareinterval(T, a(), a()) # precompute the interval
    return :($x) # set body of the function to return the precomputed result
end

end
