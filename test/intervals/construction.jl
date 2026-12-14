using Test
using IntervalArithmetic
using IntervalArithmetic: NumTypes, promote_numtype, _unsafe_bareinterval, _round, __round,
    _unsafe_interval, setdecoration, atomic, _atomic
using InteractiveUtils

struct UnsupportedTestIrrational <: AbstractIrrational end

@testset "NumTypes and promote_numtype" begin
    @test NumTypes === Union{IntervalArithmetic.RatNumType,Float16,Float32,Float64,BigFloat}
    @test !(Rational{UInt8} <: NumTypes) && !(Float32 <: IntervalArithmetic.RatNumType)

    @test promote_numtype(Float64, Float32) == Float64
    @test promote_numtype(BigFloat, Float64) == BigFloat
    @test promote_numtype(Rational{Int}, Float64) == Float64
    @test promote_numtype(Float16, Int8) == Float16
    @test promote_numtype(Int, Int) == Float64
    @test promote_numtype(Bool, Bool) == Float64
    @test promote_numtype(Rational{Int32}, Irrational{:π}) == Rational{Int64}
    @test promote_numtype(Irrational{:π}, Rational{Int32}) == Rational{Int64}
    @test promote_numtype(Rational{Int64}, Irrational{:π}) == Rational{Int64}
    @test promote_numtype(Irrational{:π}, Irrational{:ℯ}) == Float64
    # unsigned rationals are replaced by signed ones holding their values
    @test promote_numtype(Rational{UInt8}, Rational{UInt8}) == Rational{Int16}
    @test promote_numtype(Rational{Bool}, Rational{Bool}) == Rational{Int8}
    @test promote_numtype(Rational{Int}, UInt64) == Rational{Int128}
    @test promote_numtype(Rational{Int8}, UInt8) == Rational{Int16}
    @test promote_numtype(Rational{Int}, Rational{UInt128}) == Rational{BigInt}
    @test promote_numtype(Rational{UInt8}, Irrational{:π}) == Rational{Int64}
    @test promote_numtype(Float16, UInt128) == Float16
    @test promote_numtype(UInt128, UInt128) == Float64
    @test isequal_interval(interval(UInt8(0)//UInt8(1)), interval(0//1))
    @test isequal_interval(interval(1//2) + UInt64(1), interval(3//2))
end

IntervalArithmetic.configure(numtype = Float32)
try
    @testset "configured default numtype" begin
        @test promote_numtype(Int, Int) == Float32
        @test IntervalArithmetic.default_numtype() == Float32
    end
finally
    IntervalArithmetic.configure(numtype = Float64)
end

@testset "default numtype restored" begin
    @test promote_numtype(Int, Int) == Float64
    @test IntervalArithmetic.default_numtype() == Float64
end

@testset "Representation invariants of the bounds" begin
    @test !(BareInterval{Float64} <: Real)
    @test_throws TypeError BareInterval{Int}
    @test fieldnames(BareInterval) == (:lo, :hi)
    @test fieldtypes(BareInterval{Float64}) == (Float64, Float64)

    for T ∈ (Float16, Float32, Float64, BigFloat, Rational{Int}, Rational{BigInt})
        e = emptyinterval(BareInterval{T})
        @test (e.lo == typemax(T)) & (e.hi == typemin(T))
        @test isempty_interval(e)
        @test (inf(e) == typemax(T)) & (sup(e) == typemin(T))

        f = @test_logs (:warn,) bareinterval(T, 2, 1)
        @test (f.lo == typemax(T)) & (f.hi == typemin(T))

        g = nai(Interval{T})
        @test (g.bareinterval.lo == typemax(T)) & (g.bareinterval.hi == typemin(T))
    end
    @test bounds(emptyinterval(BareInterval{Float64})) === (Inf, -Inf)
    @test bounds(emptyinterval(BareInterval{Rational{Int64}})) == (1//0, -1//0)

    x = bareinterval(0.0, 1.0)
    @test (x.lo === 0.0) & (inf(x) === -0.0) & (sup(x) === 1.0)
    y = bareinterval(-1.0, -0.0)
    @test (y.hi === 0.0) & (sup(y) === 0.0)
    z = bareinterval(-0.0, 0.0)
    @test (z.lo === 0.0) & (z.hi === 0.0)
    @test (inf(z) === -0.0) & (sup(z) === 0.0)

    @test bounds(x) === (0.0, 1.0)
    @test bounds(bareinterval(-0.0, 1.0)) == (0.0, 1.0)

    b = bareinterval(BigFloat, -0.0, 0.0)
    @test !signbit(b.lo)
    @test bounds(b) == (0.0, 0.0)
end

@testset "Difference between checked and unchecked bare intervals" begin
    @test IntervalArithmetic._unsafe_bareinterval(Float64, 1, 2) === bareinterval(1, 2)

    @test inf(_unsafe_bareinterval(Float64, 3, 2)) == 3
    @test isempty_interval(@test_logs (:warn,) bareinterval(3, 2))
    @test isnai(@test_logs (:warn,) interval(3, 2))

    x = _unsafe_bareinterval(Float64, 0.1, 0.2)
    @test (x.lo === 0.1) & (x.hi === 0.2)
    y = _unsafe_bareinterval(Float64, 1//10, 1//5)
    @test (inf(y) === 0.09999999999999999) & (sup(y) === 0.2)

    r8 = _unsafe_bareinterval(Rational{Int8}, 1//2, 3//4)
    @test (inf(r8) == 1//2) & (sup(r8) == 3//4)
    r16 = _unsafe_bareinterval(Rational{Int16}, 1//2, 3//4)
    @test (inf(r16) == 1//2) & (sup(r16) == 3//4)
end

@testset "Directed rounding of the bounds" begin
    @test _round(Float64, π, RoundDown) == 3.141592653589793
    @test _round(Float64, π, RoundUp) == 3.1415926535897936 == nextfloat(3.141592653589793)
    @test _round(Float64, ℯ, RoundDown) == 2.718281828459045
    @test _round(Float64, ℯ, RoundUp) == 2.7182818284590455
    @test _round(Float64, MathConstants.φ, RoundDown) == 1.6180339887498947
    @test _round(Float64, MathConstants.φ, RoundUp) == 1.618033988749895
    @test setprecision(BigFloat, 2) do
        bounds(interval(BigFloat, MathConstants.φ)) == (1.5, 2)
    end
    @test _round(Float64, MathConstants.γ, RoundDown) == 0.5772156649015328
    @test _round(Float64, MathConstants.catalan, RoundDown) == 0.915965594177219

    @test_throws ArgumentError _round(Float64, UnsupportedTestIrrational(), RoundDown)
    @test_throws ArgumentError _round(Rational{Int}, UnsupportedTestIrrational(), RoundUp)

    @test _round(Rational{Int64}, π, RoundDown) == 884279719003555//281474976710656 == 3.141592653589793
    @test _round(Rational{Int64}, π, RoundUp) == 7074237752028441//2251799813685248 == 3.1415926535897936

    @test __round(Rational{Int}, 1//3, RoundDown) == __round(Rational{Int}, 1//3, RoundUp) == 1//3

    # non-`Rational` values: exact if the value fits, otherwise enclosed by `q // 2^k`
    for T ∈ (Int8, Int16, Int32, Int64, Int128, BigInt), x ∈ (0, 1, true, 0.0, -0.0, 1.0, big(1), big(1.0), 1f0, Float16(1))
        @test __round(Rational{T}, x, RoundDown) == __round(Rational{T}, x, RoundUp) == x
    end
    for x ∈ (0.1, 0.1f0, Float16(0.1), big"0.1", 5e-324, floatmax(), Int64(2)^53 + 1, typemax(Int64), typemin(Int64), big(2)^70)
        @test __round(Rational{BigInt}, x, RoundDown) == __round(Rational{BigInt}, x, RoundUp) == x
    end
    # a `BigFloat` more precise than the current precision, which `Rational{BigInt}(x)` rounds
    for x ∈ (BigFloat(π; precision = 1000), BigFloat(-1//3; precision = 2000), BigFloat(big(2)^3000 // 3; precision = 600), BigFloat(1 // (3 * big(2)^3000); precision = 600))
        q = setprecision(() -> Rational{BigInt}(x), BigFloat, precision(x))
        @test __round(Rational{BigInt}, x, RoundDown) == __round(Rational{BigInt}, x, RoundUp) == q
        @test __round(Rational{Int64}, x, RoundDown) < q < __round(Rational{Int64}, x, RoundUp)
    end
    @test __round(Rational{Int64}, 0.1, RoundDown) == __round(Rational{Int64}, 0.1, RoundUp) == 3602879701896397//36028797018963968
    @test __round(Rational{Int64}, Int64(2)^53 + 1, RoundDown) == __round(Rational{Int64}, Int64(2)^53 + 1, RoundUp) == Int64(2)^53 + 1
    @test __round(Rational{Int64}, typemax(Int64), RoundDown) == __round(Rational{Int64}, typemax(Int64), RoundUp) == typemax(Int64)
    @test __round(Rational{Int64}, typemin(Int64), RoundDown) == __round(Rational{Int64}, typemin(Int64), RoundUp) == typemin(Int64)
    @test (__round(Rational{Int8}, 0.3, RoundDown), __round(Rational{Int8}, 0.3, RoundUp)) == (19//64, 5//16)
    @test (__round(Rational{Int8}, 0.3f0, RoundDown), __round(Rational{Int8}, 0.3f0, RoundUp)) == (19//64, 5//16)
    @test (__round(Rational{Int8}, -0.3, RoundDown), __round(Rational{Int8}, -0.3, RoundUp)) == (-5//16, -19//64)
    @test (__round(Rational{Int8}, 47.261965483981264, RoundDown), __round(Rational{Int8}, 47.261965483981264, RoundUp)) == (47//1, 48//1)
    for x ∈ (1e-30, 5e-324, big"1e-25")
        @test (__round(Rational{Int64}, x, RoundDown), __round(Rational{Int64}, x, RoundUp)) == (0//1, 1//Int64(2)^62)
        @test (__round(Rational{Int64}, -x, RoundDown), __round(Rational{Int64}, -x, RoundUp)) == (-1//Int64(2)^62, 0//1)
    end
    x = 1 // big(10)^30
    @test (__round(Rational{Int64}, x, RoundDown), __round(Rational{Int64}, x, RoundUp)) == (0//1, 1//Int64(2)^62)
    for x ∈ (1e30, floatmax(), big(2)^70, big"1e400", Int128(2)^63 + 1)
        @test (__round(Rational{Int64}, x, RoundDown), __round(Rational{Int64}, x, RoundUp)) == (typemax(Int64)//1, 1//0)
        @test (__round(Rational{Int64}, -x, RoundDown), __round(Rational{Int64}, -x, RoundUp)) == (-1//0, typemin(Int64)//1)
    end
    @test (__round(Rational{Int8}, 128, RoundDown), __round(Rational{Int8}, 128, RoundUp)) == (127//1, 1//0)
    @test (__round(Rational{Int8}, -128, RoundDown), __round(Rational{Int8}, -128, RoundUp)) == (-128//1, -128//1)
    @test (__round(Rational{Int8}, -129, RoundDown), __round(Rational{Int8}, -129, RoundUp)) == (-1//0, -128//1)
    for T ∈ (Int8, Int64, BigInt)
        @test __round(Rational{T}, Inf, RoundDown) == __round(Rational{T}, Inf, RoundUp) == 1//0
        @test __round(Rational{T}, -Inf, RoundDown) == __round(Rational{T}, -Inf32, RoundUp) == -1//0
    end
    @test_throws MethodError __round(Rational{Int8}, UnsupportedTestIrrational(), RoundDown)
    # extreme exponents
    for x ∈ (prevfloat(big(Inf)), BigFloat(3)^(10^6))
        @test (__round(Rational{Int64}, x, RoundDown), __round(Rational{Int64}, x, RoundUp)) == (typemax(Int64)//1, 1//0)
        @test (__round(Rational{Int8}, -x, RoundDown), __round(Rational{Int8}, -x, RoundUp)) == (-1//0, -128//1)
    end
    for x ∈ (nextfloat(big(0.0)), BigFloat(3)^(-10^6))
        @test (__round(Rational{Int64}, x, RoundDown), __round(Rational{Int64}, x, RoundUp)) == (0//1, 1//Int64(2)^62)
        @test (__round(Rational{Int8}, -x, RoundDown), __round(Rational{Int8}, -x, RoundUp)) == (-1//64, 0//1)
    end
    @test __round(Rational{BigInt}, BigFloat(2)^(10^5), RoundUp) == big(2)^(10^5)
    @test __round(Rational{BigInt}, BigFloat(2)^(-10^5), RoundDown) == 1 // big(2)^(10^5)
    for x ∈ (prevfloat(big(Inf)), nextfloat(big(0.0)))
        @test_throws ArgumentError __round(Rational{BigInt}, x, RoundDown)
    end
    # enclosure
    for T ∈ (Int8, Int16, Int64, Int128), x ∈ Any[2.0^62, 2.0^63, -2.0^63, 2.0^64, 0.5, -0.5, 1.5, 2.0^-62, 2.0^-63, 2.0^-64, 5e-324,
            127.5, -128.5, 255.0, 256.0, rand(Float64, 100)..., (rand(Float32, 100) .- 0.5f0)..., ldexp.(rand(100), rand(-70:70, 100))...]
        for r ∈ (RoundDown, RoundUp)
            q = __round(Rational{T}, x, r)
            @test ifelse(r === RoundDown, q ≤ Rational{BigInt}(x), q ≥ Rational{BigInt}(x))
        end
    end
    @test all(Iterators.filter(!isnan, reinterpret.(Float16, 0x0000:0xffff))) do x
        return __round(Rational{Int8}, x, RoundDown) ≤ Rational{BigInt}(x) ≤ __round(Rational{Int8}, x, RoundUp)
    end
end

@testset "bareinterval constructors" begin
    x = bareinterval(Rational{Int64}, 0.1)
    @test isthin(x) & in_interval(0.1, x) & !in_interval(1//10, x)

    y = bareinterval(Rational{Int32}, 0.1)
    @test bounds(y) == (53687091//536870912, 107374183//1073741824)
    @test in_interval(0.1, y)
    z = bareinterval(Rational{Int8}, 0.1)
    @test bounds(z) == (3//32, 7//64)
    @test in_interval(0.1, z)

    @test bounds(bareinterval(Rational{Int8}, 1000)) == (127//1, 1//0)
    @test bounds(bareinterval(Rational{Int64}, 1e-30)) == (0//1, 1//Int64(2)^62)
    @test bounds(bareinterval(Rational{Int8}, bareinterval(-1e10, 1e-10))) == (-1//0, 1//64)
    @test bounds(bareinterval(Rational{Int8}, -Inf, 0.3)) == (-1//0, 5//16)
    @test isempty_interval(convert(BareInterval{Rational{Int8}}, emptyinterval(BareInterval{Float64})))
    @test isentire_interval(convert(BareInterval{Rational{Int8}}, entireinterval(BareInterval{Float64})))

    p8 = bareinterval(Rational{Int8}, π)
    @test bounds(p8) == (25//8, 51//16)
    p16 = bareinterval(Rational{Int16}, π)
    @test bounds(p16) == (12867//4096, 3217//1024)

    a = bareinterval(1//1, π)
    @test typeof(a) == BareInterval{Rational{Int64}}
    @test (inf(a) == 1//1) & (sup(a) == 7074237752028441//2251799813685248)
    b = bareinterval(Rational{Int32}, 1//1, π)
    @test typeof(b) == BareInterval{Rational{Int32}}
    @test (inf(b) == 1//1) & (sup(b) == 843314857//268435456)
    c = bareinterval(1, π)
    @test typeof(c) == BareInterval{Float64}
    @test bounds(c) == (1.0, 3.1415926535897936)

    @test precision(sup(bareinterval(BigFloat, 1, π))) == precision(BigFloat) == 256
    @test precision(inf(bareinterval(BigFloat, 0.1))) == 256
    setprecision(BigFloat, 53) do
        @test bounds(bareinterval(BigFloat, 1, π)) == (1.0, 3.1415926535897936)
    end
    setprecision(BigFloat, 20) do
        for c ∈ (π, ℯ, MathConstants.φ)
            @test nextfloat(IntervalArithmetic._round(Float64, c, RoundDown)) == IntervalArithmetic._round(Float64, c, RoundUp)
        end
    end
    p20 = setprecision(() -> bareinterval(Rational{BigInt}, π), BigFloat, 20)
    @test diam(bareinterval(Rational{BigInt}, π)) < diam(p20)

    @test bareinterval(1) === bareinterval(1.0, 1.0)
    @test typeof(bareinterval(1)) == BareInterval{Float64}
    @test typeof(bareinterval(1//2)) == BareInterval{Rational{Int}}
    @test typeof(bareinterval(Float32, 1)) == BareInterval{Float32}
    @test bounds(bareinterval(Float32, 0.1)) === (0.099999994f0, 0.1f0)
    @test bounds(bareinterval(Float16, 1, π)) === (Float16(1.0), Float16(3.143))

    @test bareinterval((1, 2)) === bareinterval(1, 2)
    @test bareinterval((1,)) === bareinterval(1)
    @test typeof(bareinterval(Float32, (1, 2))) == BareInterval{Float32}
    @test_throws MethodError bareinterval((1, 2, 3))

    @test bounds(bareinterval(Float32, bareinterval(0.1))) === (0.099999994f0, 0.1f0)
    @test bareinterval(bareinterval(1, 2)) === bareinterval(1, 2)

    @test isempty_interval(@test_logs (:warn, r"ill-formed bare interval") bareinterval(1, -1))
    @test isempty_interval(@test_logs (:warn,) bareinterval(NaN))
    @test isempty_interval(@test_logs (:warn,) bareinterval(1, NaN))
    @test isempty_interval(@test_logs (:warn,) bareinterval(Inf, Inf))
    @test isempty_interval(@test_logs (:warn,) bareinterval(-Inf, -Inf))

    @test promote_type(BareInterval{Float64}, BareInterval{Float32}) == BareInterval{Float64}
    @test convert(BareInterval{Float32}, bareinterval(0.1)) === bareinterval(Float32, 0.1)
    @test BareInterval{Float32}(bareinterval(0.1)) === bareinterval(Float32, 0.1)

    @test_throws MethodError bareinterval(Int, 1, 2)
    @test_throws MethodError bareinterval(Complex{Float64}, 1, 2)
    @test_throws MethodError interval(Int, 1, 2)
end

@testset "Decoration enum" begin
    @test Decoration isa Type
    @test (Int(ill), Int(trv), Int(def), Int(dac), Int(com)) == (0, 1, 2, 3, 4)
    @test instances(Decoration) == (ill, trv, def, dac, com)
    @test trv < def
    @test min(com, trv) == trv
    @test max(def, dac) == dac
    @test Decoration(2) === def

    @test decoration(emptyinterval(BareInterval{Float64})) == trv
    @test decoration(bareinterval(1, Inf)) == dac
    @test decoration(entireinterval(BareInterval{Float64})) == dac
    @test decoration(bareinterval(1, 2)) == com

    @test decoration(nai(Interval{Float64})) == ill
    @test decoration(interval(1, 2)) == com
    @test decoration(complex(interval(1, 2), interval(1, Inf))) == dac
end

@testset "Interval type and setdecoration" begin
    @test Interval{Float64} <: Real
    @test fieldnames(Interval) == (:bareinterval, :decoration, :isguaranteed)

    x = _unsafe_interval(bareinterval(1, 2), def, false)
    @test decoration(x) == def
    @test !isguaranteed(x)
    @test bareinterval(x) === bareinterval(1, 2)

    @test isempty_interval(@test_logs (:warn, r"interval part of NaI") bareinterval(nai(Interval{Float64})))
    @test isempty_interval(@test_logs (:warn,) bareinterval(Float32, nai(Interval{Float64})))
    @test typeof(bareinterval(Float32, interval(1, 2))) == BareInterval{Float32}

    @test decoration(setdecoration(interval(1, 2), def)) == def
    @test isnai(setdecoration(interval(1, 2), ill))
    @test decoration(setdecoration(interval(1, 2), ill)) == ill
    @test decoration(setdecoration(emptyinterval(Interval{Float64}), com)) == trv
    @test decoration(setdecoration(interval(1, Inf), com)) == dac
    @test !isguaranteed(setdecoration(convert(Interval{Float64}, 1), def))
    @test isguaranteed(setdecoration(interval(1), def))

    y = @test_logs (:warn,) interval(NaN)
    z = @test_logs (:warn,) setdecoration(y, com)
    @test !isnai(z)
    @test decoration(z) == trv
end

@testset "isguaranteed" begin
    @test isguaranteed(bareinterval(1))
    @test isguaranteed(interval(1))
    @test !isguaranteed(convert(Interval{Float64}, 1))
    @test !isguaranteed(interval(1) + 0)
    @test !isguaranteed(1)
    @test !isguaranteed(1.0)
    @test !isguaranteed(π)
    @test !isguaranteed(complex(interval(1), convert(Interval{Float64}, 2)))
    @test isguaranteed(complex(interval(1), interval(2)))
end

@testset "Basics" begin
    @test typeof(interval(1, 2)) == Interval{Float64}
    @test typeof(big(interval(1, 2))) == Interval{BigFloat}
    for T ∈ (Float16, Float32, Float64, BigFloat)
        @test typeof(interval(T, 1, 2)) == Interval{T}
    end
    for T ∈ InteractiveUtils.subtypes(Signed)
        @test typeof(interval(Rational{T}, 1, 2)) == Interval{Rational{T}}
    end
    # `typemin` of an unsigned type is finite, so it cannot stand for `-∞`
    for T ∈ [InteractiveUtils.subtypes(Unsigned) ; Bool]
        @test_throws MethodError interval(Rational{T}, 1, 2)
    end
    @test eltype(interval(1, 2)) == Interval{Float64}
    @test IntervalArithmetic.numtype(interval(1, 2)) == Float64
    @test typeof(interval(BigInt(1), 11//10)) == Interval{Rational{BigInt}}

    @test isequal_interval(interval(big"3"), interval(3))
    @test isequal_interval(interval(Float64, big"1e10000"), interval(Float64, big(10)^10000), interval(prevfloat(Inf), Inf))

    @test inf(interval(1, 2)) == 1 && sup(interval(1, 2)) == 2

    a = interval(0.1, 1.1)
    @test isequal_interval(a, interval(inf(a), sup(a)))
    @test isequal_interval(emptyinterval(Rational{Int}), emptyinterval())

    @test isequal_interval(
        interval(Float64, 1, 1), interval(Float64, 1), interval(1),
        interval(Float64, interval(1)), interval(interval(1)),
        interval(BigFloat, 1, 1), interval(BigFloat, 1), interval(big(1)),
        interval(1, 1))

    @test isequal_interval(
        interval(Rational{Int}, 1//10, 1//10), interval(1//10, 1//10), interval(Rational{Int}, 1//10), interval(1//10),
        interval(Rational{Int}, interval(1//10)), interval(interval(1//10)),
        interval(Rational{BigInt}, 1//10, 1//10), interval(Rational{BigInt}, 1//10), interval(big(1//10)))

    @test_throws MethodError BareInterval(1)
    @test_throws MethodError BareInterval{Float64}(1)
    @test_throws MethodError BareInterval(1, 2)
    @test_throws MethodError BareInterval{Float64}(1, 2)

    @test !isguaranteed(Interval(1))
    @test !isguaranteed(Interval{Float64}(1))
    @test typeof(Interval(1//2)) == Interval{Rational{Int}}
    @test_throws MethodError Interval(1, 2)
    @test_throws MethodError Interval{Float64}(1, 2)
    @test_throws MethodError interval(Float64, com)

    @test isequal_interval(
        BareInterval{Float64}(bareinterval(3, 4)), BareInterval{BigFloat}(bareinterval(3, 4)),
        BareInterval{Rational{Int}}(bareinterval(3, 4)), BareInterval{Rational{BigInt}}(bareinterval(3, 4)),
        bareinterval(3, 4))

    @test isequal_interval(
        Interval{Float64}(interval(3, 4)), Interval{BigFloat}(interval(3, 4)),
        Interval{Rational{Int}}(interval(3, 4)), Interval{Rational{BigInt}}(interval(3, 4)),
        interval(3, 4))

    @test isempty_interval(@test_logs (:warn,) bareinterval(2, 1))
    @test isempty_interval(@test_logs (:warn,) bareinterval(Inf))
    @test isempty_interval(@test_logs (:warn,) bareinterval(-Inf))
    @test isempty_interval(@test_logs (:warn,) bareinterval(1, NaN))
    @test isempty_interval(@test_logs (:warn,) bareinterval(NaN))

    @test isnai(@test_logs (:warn, r"ill-formed interval") interval(2, 1))
    @test isnai(@test_logs (:warn,) interval(Inf))
    @test isnai(@test_logs (:warn,) interval(-Inf))
    @test isnai(@test_logs (:warn,) interval(1, NaN))
    @test isnai(@test_logs (:warn,) interval(NaN, 3))
    @test isnai(@test_logs (:warn,) interval(NaN))
    @test isnai(@test_logs (:warn,) interval(NaN, NaN))
    @test isnai(@test_logs (:warn,) interval(Inf, Inf))
    @test isnai(@test_logs (:warn,) interval(-Inf, -Inf))

    @test isnai(@test_logs (:warn,) interval(1//0))
    @test isnai(@test_logs (:warn,) interval(-1//0))

    @test isnai(@test_logs (:warn,) interval(1, 2, ill))

    @test bounds(interval(typemin(Int64), typemax(Int64))) == (float(typemin(Int64)), float(typemax(Int64)))

    @test !in_interval(1//10, interval(0.1, 0.2)) && in_interval(2//10, interval(0.1, 0.2))

    @test isequal_interval(interval(1//2), interval(0.5))
    @test inf(interval(1//10)) == 1//10 && sup(interval(1//10)) == 1//10
end

@testset "Rational bounds" begin
    f = 1 // 3
    g = 1 // 3
    @test isequal_interval(interval(f*g), interval(1//9))
    @test isequal_interval(interval(1//9), interval(1//9, 1//9))
    @test isequal_interval(interval(f, g) - interval(1//1), interval(-2//3, -2//3))
    @test issubset_interval(interval(f*g), interval(1)/interval(9))
end

@testset "Irrationals" begin
    for irr ∈ (MathConstants.:π, MathConstants.:γ, MathConstants.:catalan, MathConstants.:φ, MathConstants.:ℯ)
        for T ∈ (Float16, Float32, Float64, BigFloat)
            @test in_interval(irr, interval(T, irr))
            if T !== BigFloat
                @test nextfloat(inf(interval(T, irr))) == sup(interval(T, irr))
            end
        end
        for T ∈ InteractiveUtils.subtypes(Signed)
            @test in_interval(irr, interval(Rational{T}, irr))
        end
    end
end

@testset "Midpoint" begin
    @test isequal_interval(IntervalArithmetic.Symbols.:±(0.5, 1),
        interval(0.5, 1; format = :midpoint),
        interval(0.5, 1+0im; format = :midpoint),
        interval(0.5, interval(1+0im); format = :midpoint),
        interval(-0.5, 1.5))

    @test isequal_interval(IntervalArithmetic.Symbols.:±(interval(0.5, 1), interval(1, 2)),
        interval(interval(0.5, 1), interval(1, 2); format = :midpoint),
        interval(-1.5, 3))

    @test isequal_interval(IntervalArithmetic.Symbols.:±(0.5+im, 1),
        interval(0.5+im, 1; format = :midpoint),
        interval(0.5+im, 1+0im; format = :midpoint),
        interval(interval(0.5+im), interval(1+0im); format = :midpoint),
        complex(interval(-0.5, 1.5), interval(0, 2)))

    @test_throws DomainError interval(0.5+im, 1+im; format = :midpoint)
    @test_throws DomainError interval(0, -1; format = :midpoint)
    @test isequal_interval(interval(1, 0; format = :midpoint), interval(1, 1))
    @test isequal_interval(interval(1, 2; format = :midpoint), interval(-1, 3))
    @test isequal_interval(interval(1; format = :midpoint), interval(1, 1))
    @test_throws ArgumentError interval(1, 2; format = :bad)
    @test_throws ArgumentError interval(1; format = :bad)

    cm = interval(complex(1, 2), 1; format = :midpoint)
    @test isequal_interval(real(cm), interval(0, 2)) & isequal_interval(imag(cm), interval(1, 3))
    @test isequal_interval(interval(1, complex(1, 0); format = :midpoint), interval(0, 2))
end

@testset "Decorations" begin
    a = interval(1, 2)
    b = interval(1, 2, com)
    c = interval(1, 2, dac)
    d = interval(a, dac)

    @test decoration(a) == com
    @test decoration(b) == com
    @test decoration(c) == dac
    @test decoration(d) == dac
    @test decoration(interval(1, Inf)) == dac
    @test decoration(interval(1, 2, def)) == def

    x = @test_logs (:warn,) interval(2, 0.1)
    y = @test_logs (:warn,) interval(2, 0.1, com)
    @test decoration(x) == decoration(y) == ill

    z = interval(1//1, π)
    @test typeof(z) == Interval{Rational{Int64}}
    @test (inf(z) == 1//1) & (sup(z) == 7074237752028441//2251799813685248)
    @test (decoration(z) == com) & isguaranteed(z)
    for (T, x) ∈ ((Rational{Int64}, 1e-30), (Rational{Int8}, 0.3), (Rational{Int8}, 47.261965483981264), (Rational{Int64}, big"1e-25"), (Rational{Int64}, 2.946640075054494e-16))
        v = interval(T, x)
        @test in_interval(x, v) & !isthin(v) & (decoration(v) == com) & isguaranteed(v)
    end
    for (T, x) ∈ ((Rational{Int64}, 1e30), (Rational{Int8}, 1000), (Rational{Int64}, big(2)^70), (Rational{Int8}, -129))
        v = interval(T, x)
        @test in_interval(x, v) & isunbounded(v) & (decoration(v) == dac) & isguaranteed(v)
    end
    for (T, x) ∈ ((Rational{Int64}, typemax(Int64)), (Rational{Int64}, Int64(2)^53 + 1), (Rational{Int8}, -128), (Rational{Int64}, 0.1), (Rational{BigInt}, 0.1), (Rational{BigInt}, big"0.1"))
        v = interval(T, x)
        @test (inf(v) == sup(v) == x) & (decoration(v) == com) & isguaranteed(v)
    end
    v = convert(Interval{Rational{Int8}}, interval(0.1, 0.3))
    @test (bounds(v) == (3//32, 5//16)) & issubset_interval(interval(Rational{BigInt}, 0.1, 0.3), interval(Rational{BigInt}, v))
    v = interval(Rational{Int64}, 0.3, 0.01; format = :midpoint)
    @test in_interval(big(0.3) - big(0.01), v) & in_interval(big(0.3) + big(0.01), v)
    w = interval(1, π)
    @test typeof(w) == Interval{Float64}
    @test bounds(w) == (1.0, 3.1415926535897936)
    @test (decoration(w) == com) & isguaranteed(w)
end

@testset "Constructor branches for intervals and mixed arguments" begin
    x = interval(interval(1, 2), interval(3, 4))
    @test isequal_interval(x, interval(1, 4))
    @test (decoration(x) == com) & isguaranteed(x)
    @test decoration(interval(interval(1, 2, def), interval(3, 4))) == def

    y = interval(entireinterval(), interval(3, 4))
    @test bounds(y) == (-Inf, 4.0)
    @test (decoration(y) == dac) & isguaranteed(y)

    e = @test_logs interval(emptyinterval(Interval{Float64}), emptyinterval(Interval{Float64}))
    @test isempty_interval(e) & (decoration(e) == trv) & isguaranteed(e)
    e_ng = _unsafe_interval(emptyinterval(BareInterval{Float64}), trv, false)
    @test !isguaranteed(interval(e_ng, emptyinterval(Interval{Float64})))

    z = @test_logs (:warn, r"invalid interval") interval(emptyinterval(Interval{Float64}), convert(Interval{Float64}, 1))
    @test isnai(z) & !isguaranteed(z)

    w = @test_logs (:warn, r"invalid interval") interval(interval(3, 4), interval(1, 2))
    @test isnai(w) & isguaranteed(w)
    w_ng = @test_logs (:warn,) interval(interval(3, 4, def), convert(Interval{Float64}, 1))
    @test isnai(w_ng) & !isguaranteed(w_ng)

    v = @test_logs (:warn,) interval(interval(1, 2), interval(3, 4), ill)
    @test isnai(v) & isguaranteed(v)
    v_ng = @test_logs (:warn,) interval(convert(Interval{Float64}, 1), interval(3, 4), ill)
    @test isnai(v_ng) & !isguaranteed(v_ng)

    m = interval(convert(Interval{Float64}, 1), 4.0)
    @test isequal_interval(m, interval(1, 4)) & !isguaranteed(m) & (decoration(m) == com)
    m2 = interval(1.0, convert(Interval{Float64}, 1))
    @test !isguaranteed(m2)
    m3 = @test_logs (:warn, r"invalid interval") interval(convert(Interval{Float64}, 2), 1.0)
    @test isnai(m3) & isguaranteed(m3)

    @test !isguaranteed(interval(convert(Interval{Float64}, 0), interval(convert(Interval{Float64}, 1))))
    @test !isguaranteed(interval(0, convert(Interval{Float64}, 1)))
    @test !isguaranteed(interval(convert(Interval{Float64}, 0), 1))

    c = interval(complex(1, 2), complex(3, 4))
    @test typeof(c) == Complex{Interval{Float64}}
    @test isequal_interval(real(c), interval(1, 3)) & isequal_interval(imag(c), interval(2, 4))
    c2 = interval(complex(1, 2))
    @test isequal_interval(real(c2), interval(1)) & isequal_interval(imag(c2), interval(2))
    c3 = interval(1, complex(3, 4))
    @test isequal_interval(real(c3), interval(1, 3)) & isequal_interval(imag(c3), interval(0, 4))

    A = interval([1, 2], [3, 4])
    @test A isa Vector{Interval{Float64}}
    @test isequal_interval(A[1], interval(1, 3)) & isequal_interval(A[2], interval(2, 4))
    @test interval(Float32[1], Float32[2]) isa Vector{Interval{Float32}}
end

@testset "Complex" begin
    x = interval(1 + 2im)
    @test typeof(x) == Complex{Interval{Float64}}
    @test isequal_interval(x, complex(interval(1), interval(2)))

    a = interval(1im)
    @test typeof(a) == Complex{Interval{Float64}}
    @test isequal_interval(a, interval(0) + interval(1)*interval(im))

    @test isequal_interval(interval(-1 - im, 0), interval(-1 - im, 0 + 0im))
    @test isequal_interval(interval(0, 1 + im), interval(0 + 0im, 1 + im))
end

@testset "Conversions and promotions" begin
    bx = bareinterval(Float64, π)
    by = bareinterval(BigFloat, π)
    big_bx, big_by = promote(bx, by)
    @test promote_type(typeof(bx), typeof(by)) == typeof(big_bx) == BareInterval{BigFloat}
    @test isequal_interval(big_bx, BareInterval{BigFloat}(bx))
    @test isequal_interval(big_by, by)
    @test_throws MethodError convert(BareInterval, 1)
    @test_throws MethodError convert(BareInterval{Float64}, 1)

    x = interval(Float64, π)
    y = interval(BigFloat, π)
    big_x, big_y = promote(x, y)
    @test promote_type(typeof(x), typeof(y)) == typeof(big_x) == Interval{BigFloat}
    @test isequal_interval(big_x, Interval{BigFloat}(x))
    @test isequal_interval(big_y, y)

    @test promote_type(Interval{Float64}, Interval{Float32}) == Interval{Float64}
    @test promote_type(Interval{Float64}, Int) == Interval{Float64}
    @test promote_type(Int, Interval{Float32}) == Interval{Float32}
    @test promote_type(Bool, Interval{Float32}) == Interval{Float32}
    @test promote_type(Interval{Float32}, Bool) == Interval{Float32}
    @test promote_type(Interval{Float64}, BigFloat) == Interval{BigFloat}
    @test promote_type(BigFloat, Interval{Float64}) == Interval{BigFloat}
    @test promote_type(Interval{Float64}, Irrational{:π}) == Interval{Float64}
    @test promote_type(Irrational{:π}, Interval{Float64}) == Interval{Float64}

    p = promote(interval(1), 1)
    @test (p isa Tuple{Interval{Float64},Interval{Float64}}) & isguaranteed(p[1]) & !isguaranteed(p[2])

    @test isequal_interval(convert(Interval{Float64}, 1), interval(1))
    @test !isguaranteed(convert(Interval{Float64}, 1)) && isguaranteed(interval(1))
    @test isequal_interval(convert(Complex{Interval{Float64}}, 1), interval(1+0im))
    @test !isguaranteed(convert(Complex{Interval{Float64}}, 1)) && isguaranteed(interval(1+0im))
    @test isequal_interval(convert(Complex{Interval{Float64}}, im), interval(im))
    @test !isguaranteed(convert(Complex{Interval{Float64}}, im)) && isguaranteed(interval(im))
    @test isequal_interval(convert(Interval{Float64}, 1+0im), convert(Interval{Float64}, interval(1+0im)), interval(1))
    @test !isguaranteed(convert(Interval{Float64}, 1+0im))
    @test_throws DomainError convert(Interval{Float64}, 1+im)
    @test_throws DomainError convert(Interval{Float64}, interval(1+im))

    @test isguaranteed(convert(Interval{Float64}, π))
    @test bounds(convert(Interval{Float64}, π)) == (3.141592653589793, 3.1415926535897936)
    @test isguaranteed(convert(Interval{Float64}, interval(Float32, 1)))
    @test isguaranteed(Interval{Float64}(interval(Float32, 1)))
    @test isguaranteed(convert(Complex{Interval{Float64}}, interval(1)))
    @test isguaranteed(convert(Complex{Interval{Float64}}, π))
    @test isguaranteed(convert(Interval{Float64}, complex(interval(1), interval(0))))
    @test_throws DomainError convert(Interval{Float64}, complex(interval(1), interval(2)))
    # box rule: a NaI or empty component makes the box NaI or empty
    @test isnai(convert(Interval{Float64}, complex(interval(1), nai(interval(1)))))
    @test isempty_interval(convert(Interval{Float64}, complex(interval(1), emptyinterval())))
    @test interval(exact(1//3)) isa Interval{Rational{Int}}
    @test !isguaranteed(convert(Interval{Float64}, complex(interval(1.0), interval(0.1) - 0.1)))
    @test decoration(convert(Interval{Float64}, complex(interval(1.0), interval(0, 0, trv)))) == trv
    @test !isguaranteed(Interval{Float64}(complex(interval(1.0), interval(0.1) - 0.1)))
    @test decoration(Interval(complex(interval(1.0), interval(0, 0, trv)))) == trv
    w = interval(1.0, complex(interval(0.5), interval(0.1) - 0.1); format = :midpoint)
    @test isequal_interval(w, interval(0.5, 1.5)) & !isguaranteed(w)
end

@testset "Rounding of rationals" begin
    # numerator and denominator which are not representable as `Float64`
    q = -2691471182270816692//5988537021250517473
    x = interval(Float64, q)
    @test (inf(x) < big(q) < sup(x)) & (sup(x) == nextfloat(inf(x)))
    # negative value whose denominator does not fit in the precision
    q = -1 // (big(2)^300 + 1)
    x = interval(BigFloat, q)
    @test (inf(x) < q < sup(x)) & (sup(x) == nextfloat(inf(x)))
    # the global `BigFloat` precision does not affect the other bound types
    setprecision(BigFloat, 32) do
        @test bounds(interval(Float64, big(1)//1000)) == (0.0009999999999999998, 0.001)
    end
    @test bounds(interval(Float64, 1//2)) == (0.5, 0.5)
    @test bounds(interval(Float32, 1//3)) === (0.3333333f0, 0.33333334f0)
    # the result is of the bound type for every rounding mode
    @test _round(Float64, 1//3, RoundNearest) === 1/3
    @test _round(Float64, big(1) // big(3)^50, RoundNearest) === Float64(big(1) // big(3)^50)

    # `Rational` bound types: exact if the value fits, otherwise enclosed
    @test bounds(interval(Rational{Int8}, 22//7)) == (22//7, 22//7)
    @test bounds(interval(Rational{Int8}, -128//1)) == (-128//1, -128//1)
    @test bounds(interval(Rational{Int8}, 1//1000)) == (0//1, 1//64)
    @test bounds(interval(Rational{Int8}, -1//1000)) == (-1//64, 0//1)
    @test bounds(interval(Rational{Int8}, 355//113)) == (25//8, 51//16)
    @test bounds(interval(Rational{Int8}, 1000//1)) == (127//1, 1//0)
    @test bounds(interval(Rational{Int8}, -129//1)) == (-1//0, -128//1)
    @test bounds(interval(Rational{Int8}, -1537//1527)) == (-33//32, -1//1)
    @test bounds(interval(Rational{Int64}, big(10)^30 // 1)) == (typemax(Int64)//1, 1//0)
    @test bounds(interval(Rational{BigInt}, 1//3)) == (1//3, 1//3)
end

@testset "atomic" begin
    x = atomic(Float64, 0.1)
    @test bounds(x) == (0.09999999999999999, 0.1)
    @test (decoration(x) == com) & isguaranteed(x)
    @test in_interval(1//10, x)

    y = atomic(Float64, 0.3)
    @test bounds(y) == (0.3, 0.30000000000000004)
    @test in_interval(3//10, y)

    @test isequal_interval(atomic(Float64, 1), interval(1))
    @test isequal_interval(atomic(Float64, π), interval(Float64, π))
    @test isequal_interval(atomic(Float64, interval(1, 2)), interval(1, 2))
    @test isequal_interval(atomic(Float64, "0.1"), atomic(Float64, 0.1))
    @test bounds(atomic(Float32, 0.1)) === (0.099999994f0, 0.1f0)
    @test bounds(atomic(Rational{Int64}, 0.1)) == (1//10, 1//10)
    @test bounds(atomic(Float64, big"0.1")) == (0.09999999999999999, 0.1)
    @test isequal_interval(atomic(0.1), atomic(Float64, 0.1))
    @test bounds(atomic(Float64, 1//3)) == (0.3333333333333333, 0.33333333333333337)
    @test bounds(atomic(Rational{Int64}, 1e-30)) == (0//1, 1//Int64(2)^62)
    x = big(2.0)^10_000_000
    @test isnai(@test_logs (:warn, r"exponent larger than 10\^6") atomic(BigFloat, x))
    @test isnai(@test_logs (:warn, r"parsing error") atomic(Float64, NaN))
    @test isnai(@test_logs (:warn, r"parsing error") atomic(Float64, Inf))
    @test_throws ArgumentError atomic(Float64, NaN + 1im)
    @test bounds(atomic(Float64, "1//3")) == bounds(parse(Interval{Float64}, string(1//3))) == (0.3333333333333333, 0.33333333333333337)
    @test_throws ArgumentError atomic(Float64, 1 + 2im)
end

@testset "`@interval` macro" begin
    x = 1
    T = Float32
    @test isequal_interval(@interval(sin(1)), sin(interval(1)))
    @test bounds(@interval sin(1)) == (0.8414709848078965, 0.8414709848078966)
    @test isguaranteed(@interval sin(1))
    @test isequal_interval(@interval(Float32, sin(1)), sin(interval(Float32, 1)))
    @test bounds(@interval Float32 sin(1)) === (0.84147096f0, 0.841471f0)
    @test isequal_interval(@interval(Float64, x), interval(1))
    @test isequal_interval(@interval(T, sin(x)), sin(interval(Float32, 1)))
    @test isequal_interval(@interval(Float64, sin(1), exp(1)), interval(inf(sin(interval(1))), sup(exp(interval(1)))))
    @test bounds(@interval sin(1) exp(1)) == (0.8414709848078965, 2.7182818284590455)
    @test bounds(@interval Float64 sin(1) exp(1)) == (0.8414709848078965, 2.7182818284590455)
    @test isequal_interval(@interval(1, 2), interval(1, 2))
    @test isequal_interval(@interval(x, 2), interval(1, 2))
    @test isequal_interval(@interval(exp(1), exp(1)), exp(interval(1)))
    @test isequal_interval(@interval(sin(1), exp(1)), interval(inf(sin(interval(1))), sup(exp(interval(1)))))
    @test isequal_interval(@interval(3, sin(5) + 10), interval(3, sup(sin(interval(5)) + interval(10))))
    @test typeof(@interval Float32 1 2) == Interval{Float32}

    @test isequal_interval(@interval(0.1), atomic(Float64, 0.1))
    let x = 3
        @test isequal_interval(@interval(x), interval(3))
    end
    @test isequal_interval(@interval(big"0.1"), atomic(Float64, big"0.1"))
    A = [1.0, 2.0]
    @test isequal_interval(@interval(A[1]), interval(1))
    @test isequal_interval(@interval(Base.MathConstants.pi), atomic(Float64, π))
    @test isequal_interval(@interval(2^3), interval(8))
    @test bounds(@interval sqrt(2)) == (1.414213562373095, 1.4142135623730951)

    @test isnai(@test_logs (:warn,) @interval(2, 1))
    @test isnai(@test_logs (:warn,) @interval(x, sin(x)))
    @test isnai(@test_logs (:warn,) @interval(Float64, 2, 1))

    @test _atomic(Float64, Float32) === Float32
    @test isequal_interval(_atomic(Float64, 0.1), atomic(Float64, 0.1))
end

@testset "Loop variables" begin
    i = 1

    @test inf(interval(i, i)) == 1
    @test inf(interval(i)) == 1

    for i ∈ 1:10
        a = interval(i)
        @test inf(a) == i
    end
end

@testset "ExactReal interoperability" begin
    x = interval(exact(0.1))
    @test bounds(x) == (0.1, 0.1)
    @test isguaranteed(x)
    y = interval(exact(1), 2)
    @test isequal_interval(y, interval(1, 2)) & isguaranteed(y)
end
