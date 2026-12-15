using Test
using IntervalArithmetic

@testset "ExactReal construction" begin
    @test ExactReal{Float64} <: Real
    @test fieldnames(ExactReal) == (:value,)

    @test exact(0.5) isa ExactReal{Float64}
    @test exact(3).value == 3
    @test IntervalArithmetic._value(exact(3)) == 3
    @test exact(exact(0.5)) === exact(0.5)

    @test_throws MethodError ExactReal{Float64}(1//3)
    @test_throws MethodError ExactReal{Float64}(1.0)
    @test_throws MethodError ExactReal(1.0)
    @test_throws MethodError convert(ExactReal{Float64}, 2)
    @test ExactReal{Float64}(exact(0.5)) === exact(0.5)

    c = exact(complex(1, 2))
    @test c isa Complex{ExactReal{Int}}
    @test (real(c) === exact(1)) & (imag(c) === exact(2))
    @test exact([1, 2]) isa Vector{ExactReal{Int}}
    @test exact([1, 2]) == [exact(1), exact(2)]

    @test isguaranteed(exact(1))
    @test !isguaranteed(1)
end

@testset "Display" begin
    @test repr(exact(0.1)) == "ExactReal{Float64}(0.10000000000000000555…)"
    @test repr(exact(0.3)) == "ExactReal{Float64}(0.29999999999999998889…)" # truncated, not rounded
    @test repr(exact(-0.5)) == "ExactReal{Float64}(-0.5)"
    @test repr(exact(1e22)) == "ExactReal{Float64}(1.0e22)"
    @test repr(exact(5e-324)) == "ExactReal{Float64}(4.9406564584124654417…e-324)"
    @test repr(exact(0.1f0)) == "ExactReal{Float32}(0.100000001490…)"
    @test repr("text/plain", exact(0.1)) == repr(exact(0.1))
    @test repr(exact(1//2)) == "ExactReal{Rational{$Int}}(1//2)"
    @test repr(exact(1)) == "ExactReal{$Int}(1)"

    @test has_exact_display(0.5)
    @test !has_exact_display(0.1)
    @test has_exact_display(1)
    @test has_exact_display(1//3)
    @test has_exact_display(1e22) & has_exact_display(1.0) & has_exact_display(Float16(1000)) & has_exact_display(big(1.5))
    @test !has_exact_display(2.0^60) & !has_exact_display(big"0.1")
end

@testset "Utilities" begin
    @test [10, 20, 30][exact(2)] == 20

    @test zero(ExactReal{Float64}) === exact(0.0)
    @test one(ExactReal{Int}) === exact(1)
    @test zero(exact(1.0)) === exact(0.0)
    @test one(exact(2)) === exact(1)
    @test zero(Complex{ExactReal{Float64}}) === complex(exact(0.0), exact(0.0))
    @test one(Complex{ExactReal{Int}}) === complex(exact(1), exact(0))
    @test zero(complex(exact(1.0), exact(2.0))) === complex(exact(0.0), exact(0.0))
    @test one(complex(exact(1), exact(2))) === complex(exact(1), exact(0))

    @test hash(exact(1)) == hash(1)

    @test isfinite(exact(2.0))
    @test isinteger(exact(2.0))

    # only finite real numbers can be exact
    for v ∈ (Inf, -Inf, NaN, Inf32, NaN16, big(Inf), 1//0, -1//0, Int8(1)//Int8(0))
        @test_throws DomainError exact(v)
    end
    @test_throws DomainError exact(complex(1.0, Inf))
    @test_throws DomainError exact([1.0, NaN])
    # an interval carries its own guarantee
    @test_throws ArgumentError exact(interval(1))
    @test_throws ArgumentError exact(interval(1) + 0.0)
    @test_throws ArgumentError exact(complex(interval(1), interval(2)))
    @test_throws ArgumentError exact([interval(1)])
    @test_throws ArgumentError exact(bareinterval(1))
    @test exact(π) isa ExactReal{Irrational{:π}}
    @test exact(true) isa ExactReal{Bool}
    @test exact(big(2)//3) isa ExactReal{Rational{BigInt}}
    @test exact(big"0.5") isa ExactReal{BigFloat}
    @test exact(Float16(0.5)) isa ExactReal{Float16}
    @test has_exact_display(Inf) && has_exact_display(NaN)
end

@testset "Conversion and promotion" begin
    @test convert(ExactReal{Float64}, exact(0.5)) === exact(0.5)
    @test convert(ExactReal{Int}, exact(Int8(1))) === exact(1)
    @test convert(ExactReal{Rational{Int}}, exact(2)) === exact(2//1)

    @test_throws ArgumentError promote_type(ExactReal{Float64}, ExactReal{Float32})
    @test promote_type(ExactReal{Int8}, ExactReal{Int16}) == ExactReal{Int16}
    @test promote_type(ExactReal{Int}, ExactReal{Rational{Int}}) == ExactReal{Rational{Int}}

    @test bounds(convert(BareInterval{Float64}, exact(0.1))) == (0.1, 0.1)
    x = convert(Interval{Float64}, exact(0.1))
    @test (bounds(x) == (0.1, 0.1)) & (decoration(x) == com) & isguaranteed(x)

    @test BareInterval(exact(1)) === bareinterval(1)
    @test BareInterval{Float32}(exact(1)) === bareinterval(Float32, 1)
    @test Interval(exact(1)) isa Interval{Float64}
    @test isguaranteed(Interval(exact(1)))
    @test Interval{Float32}(exact(1)) isa Interval{Float32}

    @test isequal_interval(promote(bareinterval(1, 2), exact(3))[2], bareinterval(3))
    @test isequal_interval(promote(interval(1, 2), exact(3))[2], interval(3))

    @test promote_type(BareInterval{Float64}, ExactReal{Int}) == BareInterval{Float64}
    @test promote_type(ExactReal{Int}, BareInterval{Float64}) == BareInterval{Float64}
    @test promote_type(Interval{Float64}, ExactReal{Int}) == Interval{Float64}
    @test promote_type(ExactReal{Int}, Interval{Float32}) == Interval{Float32}

    @test promote_type(ExactReal{Float64}, Float32) == Float64
    @test promote_type(Float32, ExactReal{Float64}) == Float64
    @test promote_type(ExactReal{Int}, Bool) == Int
    @test promote_type(Bool, ExactReal{Int}) == Int
    @test promote_type(ExactReal{Bool}, Bool) == Bool
    @test promote_type(Bool, ExactReal{Bool}) == Bool
    @test promote_type(ExactReal{Int}, BigFloat) == BigFloat
    @test promote_type(BigFloat, ExactReal{Int}) == BigFloat
    @test promote_type(ExactReal{Int}, Irrational{:π}) == Float64
    @test promote_type(Irrational{:π}, ExactReal{Int}) == Float64
    @test promote_type(ExactReal{Float32}, Irrational{:π}) == Float32
    @test promote_type(Irrational{:π}, ExactReal{Float32}) == Float32

    @test Float64(exact(1)) === 1.0
    @test Int(exact(2)) === 2
    @test Bool(exact(1)) === true

    c = Complex{Interval{Float64}}(exact(1))
    @test isguaranteed(c)
    @test isthinzero(imag(c))
end

@testset "Exact arithmetic" begin
    @test exact(1)//exact(2) === exact(1//2)
    @test exact(1)//2 === 1//2
    @test 1//exact(2) === 1//2

    @test -exact(0.5) === exact(-0.5)
    @test -exact(1//2) === exact(-1//2)
    @test -exact(1) === exact(-1)
    @test (-exact(big"0.5")) isa ExactReal{BigFloat}
    @test (-exact(big"0.5")).value == -0.5
    @test_throws OverflowError -exact(typemin(Int))
    @test -exact(π) === -Float64(π)

    @test exact(1) + exact(2) === exact(3)
    @test exact(1) - exact(3) === exact(-2)
    @test exact(2) * exact(3) === exact(6)
    @test exact(2) + exact(1//2) === exact(5//2)
    @test exact(2) * exact(1//2) === exact(1//1)
    @test exact(1//2) + exact(1//4) === exact(3//4)
    @test exact(1//2) - exact(1//4) === exact(1//4)
    @test exact(1//2) * exact(1//2) === exact(1//4)

    @test_throws OverflowError exact(typemax(Int)) + exact(1)
    @test_throws OverflowError exact(typemin(Int)) - exact(1)
    @test_throws OverflowError exact(typemax(Int)) * exact(2)
    @test_throws OverflowError exact(2) ^ exact(1000)

    @test exact(2) ^ exact(3) === exact(8)
    @test exact(1//2) ^ exact(3) === exact(1//8)
    @test exact(2) ^ 3 === exact(8)
    let p = 3
        @test exact(2) ^ p === 8
    end
    @test exact(2.0) ^ 2 === 4.0
    @test exact(2.0) ^ exact(3) === 8.0
    @test_throws DomainError exact(2) ^ (-2)

    let x = exact(1.5)
        @test x * exact(true) === exact(1.5)
        @test x * exact(false) === exact(0.0)
        @test x / exact(true) === exact(1.5)
        @test exact(true) * x === exact(1.5)
        @test exact(true) * exact(true) === exact(true)
        @test exact(true) * exact(2) === exact(2)
        @test exact(true) / exact(true) === exact(1.0)
        @test exact(2) / exact(true) === exact(2.0)
        @test exact(1//2) / exact(true) === exact(1//2)
        @test exact(true) / exact(1//2) === exact(2//1)
        @test exact(true) / exact(2) === exact(0.5)
    end

    # the product with an exact `Bool` is never a rounded product
    for c ∈ (π, ℯ)
        @test exact(c) * exact(true) === exact(c)
        @test exact(true) * exact(c) === exact(c)
        @test exact(c) * exact(false) === 0.0
        @test exact(false) * exact(c) === 0.0
        @test isequal_interval(interval(1) * (exact(c) * exact(true)), interval(c))
        @test isguaranteed(interval(1) * (exact(c) * exact(true)))
        @test !isguaranteed((exact(c) * exact(im)) * interval(1))
    end
    @test exact(-1.5) * exact(false) === exact(-0.0)
    @test exact(false) * exact(-1.5f0) === exact(-0.0f0)
    @test exact(0xff) * exact(true) === exact(0xff)
    @test exact(typemin(Int)) * exact(true) === exact(typemin(Int))
    @test exact(1//2) * exact(false) === exact(0//1)
    @test @inferred(exact(2.5) * exact(false)) === exact(0.0)
    @test @inferred(exact(2.5) * exact(im)) === complex(exact(0.0), exact(2.5))

    # a result which is not a finite real number is not exact
    @test exact(1) // exact(0) === 1//0
    @test exact(-1//2) // exact(0//1) === -1//0
    @test exact(1//2) / exact(0) === 1//0
    @test exact(0//1) ^ exact(-1) === 1//0

    # the sign of an exact quotient of integers or rationals is not wrapped
    for T ∈ (Int8, Int64), d ∈ (-1, -3)
        @test_throws OverflowError exact(typemin(T)) // exact(T(d))
        @test_throws OverflowError exact(typemin(T)//T(1)) / exact(T(d))
        @test_throws OverflowError exact(typemin(T)) / exact(T(d)//T(1))
        @test_throws OverflowError exact(typemin(T)//T(1)) // exact(T(d)//T(1))
        @test_throws OverflowError exact(typemin(T)) // T(d)
        @test_throws OverflowError typemin(T) // exact(T(d))
        @test_throws OverflowError interval(typemin(T)//T(1)) / interval(T(d)//T(1))
    end
    @test exact(typemin(Int)) // exact(1) === exact(typemin(Int)//1)
    @test exact(-1) // exact(typemin(Int) + 1) === exact(1//typemax(Int))
    @test exact(0) // exact(-3) === exact(0//1)

    # only `1` and `-1` have an exact integer power with a negative exponent
    for T ∈ (UInt8, UInt64, UInt128), p ∈ (-1, -2)
        @test_throws DomainError exact(typemax(T)) ^ exact(p)
        @test exact(one(T)) ^ exact(p) === exact(one(T))
    end
    @test exact(-1) ^ exact(-3) === exact(-1)
    @test exact(-1) ^ exact(-2) === exact(1)
    @test exact(true) ^ exact(-2) === exact(true)
    @test_throws DomainError exact(0) ^ exact(-1)
    @test_throws DomainError exact(2) ^ exact(-1)

    # the sign of a plain number is not exact
    @test copysign(exact(2), exact(-0.5)) === exact(-2)
    @test flipsign(exact(-3), exact(-1//2)) === exact(3)
    @test copysign(exact(0x05), exact(1)) === exact(0x05)
    @test abs(exact(0x05)) === exact(0x05)
    @test abs(exact(-2//3)) === exact(2//3)
    @test copysign(exact(2), exact(-0.0)) === exact(2)
    @test flipsign(exact(2.5), exact(-0.0)) === exact(2.5)
    @test flipsign(exact(typemin(Int)), exact(1)) === exact(typemin(Int))
    @test copysign(exact(typemin(Int)), exact(-1)) === exact(typemin(Int))
    @test copysign(exact(2), exact(0)) === exact(2)
    @test @inferred(flipsign(exact(2), exact(-1))) === exact(-2)
    @test copysign(exact(2), -0.5) === -2
    @test flipsign(exact(2), -0.5) === -2
    @test nextpow(exact(2), 0.5) === 1
    @test prevpow(exact(2), 5.0) === 4
    @test flipsign(complex(exact(1), exact(2)), -0.5) === complex(-1, -2)
    @test flipsign(complex(exact(1), exact(2)), exact(-1)) === complex(exact(-1), exact(-2))
    @test !isguaranteed(interval(1) * copysign(exact(2), -0.5))
    @test !isguaranteed(interval(1) * (@exact 3 / (1//0 + 2im)))

    @test exact(4) / exact(2) === exact(2.0)
    @test exact(1) / exact(2) === exact(0.5)
    @test exact(1) / exact(4) === exact(0.25)
    @test exact(1) / exact(3) === 1/3
    @test exact(1) / exact(Int64(2)^Int64(60) + Int64(1)) === 1/Int64(2)^Int64(60)
    @test exact(-Int64(1)) / exact(typemin(Int32)) === exact(-Int64(1)/typemin(Int32))
    @test exact(-1) / exact(typemin(Int)) === exact(-1/typemin(Int))
    @test exact(typemin(Int)) / exact(-1) === exact(typemin(Int)/-1)

    @test exact(1//2) / exact(2) === exact(1//4)
    @test exact(1//2) / exact(1//4) === exact(2//1)
    @test exact(1) / exact(1//4) === exact(4//1)
    # infinite dividend and negative divisor: Base returns the opposite infinity
    for (a, b) ∈ ((1//0, -2//1), (1//0, -2), (-1//0, -2//1), (-1//0, Int8(-3)), (1//0, 2), (-1//0, big(2)//3))
        q = sign(a) * sign(b) > 0 ? 1//0 : -1//0
        @test (a / exact(b) == a // exact(b) == q) & !(a / exact(b) isa ExactReal)
    end

    @test exact(1.5) + exact(2.0) === 3.5
    @test exact(1.5) * exact(2.0) === 3.0
    @test exact(1.5) - exact(2.0) === -0.5
    @test exact(2.0) ^ exact(3.0) === 8.0
    @test exact(0.5) + exact(0.25) === 0.75
    @test exact(0.5) * exact(0.5) === 0.25

    t = setprecision(() -> big(1) / 3, BigFloat, 512)
    @test precision((-exact(t)).value) == 512
    @test (-exact(t)).value == setprecision(() -> -t, BigFloat, 512)

    @test !(exact(true) / exact(3.0) isa ExactReal)
    @test !(exact(true) / exact(3) isa ExactReal)
    @test !(exact(Int64(2)^60 + 1) / exact(true) isa ExactReal)
    @test exact(6) / exact(true) === exact(6.0)
    @test exact(true) / exact(4) === exact(0.25)
    @test exact(2.5) / exact(true) === exact(2.5)
    @test exact(1//3) / exact(true) === exact(1//3)
    @test (exact(t) / exact(true)).value === t
    @test (exact(t) * exact(true)).value === t
    @test (exact(true) * exact(t)).value === t

    @test exact(true) / exact(typemin(Int64)) === exact(-0x1p-63)
    @test exact(1) / exact(typemin(Int64)) === exact(-0x1p-63)
    @test exact(big(6)) / exact(true) == 6 # the exactness of a `BigFloat` quotient is not checked
    @test !(exact(big(6)) / exact(true) isa ExactReal)
    @test !(exact(true) / exact(big(3)) isa ExactReal)
    @test !(exact(big(6)) / exact(big(3)) isa ExactReal)
    @test !(exact(big(2)^300 + 1) / exact(1) isa ExactReal)
    @test exact(6) / exact(0) === Inf
    @test exact(6) / exact(false) === Inf
    @test isnan(exact(0) / exact(0)) & !(exact(0) / exact(0) isa ExactReal)
    @test isnan(exact(false) / exact(false)) & !(exact(false) / exact(false) isa ExactReal)
end

@testset "Interaction with intervals" begin
    x = @exact 0.5

    @test (2 * x) isa Float64
    @test isone(2 * x)

    @test (bareinterval(2) * x) isa BareInterval
    @test isthinone(bareinterval(2) * x)

    @test (interval(2) * x) isa Interval
    @test isthinone(interval(2) * x)
    @test isguaranteed(interval(2) * x)

    y = interval(1.0, 2.0) + exact(0.5)
    z = interval(1.0, 2.0) + 0.5
    @test isguaranteed(y) & !isguaranteed(z)
    @test isequal_interval(y, z)
end

@testset "Exact literals with bare intervals" begin
    specialized(f, S, R) = which(f, Tuple{S,R}).sig isa UnionAll
    @test all(f -> specialized(f, BareInterval{Float64}, ExactReal{Float64}), (+, -, *, /))
    @test all(f -> specialized(f, ExactReal{Float64}, BareInterval{Float64}), (+, -, *, \))
    @test !specialized(*, BareInterval{Float64}, ExactReal{Int})

    viapromotion(f, x, y) = f(promote(x, y)...)
    samebits(x::BareInterval, y::BareInterval) = (inf(x) === inf(y)) & (sup(x) === sup(y))

    for T ∈ (Float64, Float32, Rational{Int})
        vals = T <: Rational ?
            (zero(T), one(T), -one(T), T(1//2), T(-5//3)) :
            (zero(T), -zero(T), one(T), -one(T), T(0.5), T(-2.5), T(0.1), T(-0.1),
             floatmax(T), floatmin(T))
        ivs = (bareinterval(T, 1, 2), bareinterval(T, -2, -1), bareinterval(T, -1, 2),
               bareinterval(T, 0, 1), bareinterval(T, -1, 0), bareinterval(T, 0, 0),
               bareinterval(T(1//10), T(1//10)), bareinterval(T, -Inf, 2),
               bareinterval(T, 3, Inf), entireinterval(BareInterval{T}),
               emptyinterval(BareInterval{T}))
        for v ∈ vals, x ∈ ivs
            k = exact(v)
            @test samebits(x + k, viapromotion(+, x, k))
            @test samebits(k + x, viapromotion(+, k, x))
            @test samebits(x - k, viapromotion(-, x, k))
            @test samebits(k - x, viapromotion(-, k, x))
            @test samebits(x * k, viapromotion(*, x, k))
            @test samebits(k * x, viapromotion(*, k, x))
            @test samebits(x / k, viapromotion(/, x, k))
            @test samebits(k \ x, viapromotion(\, k, x))
        end
    end

    b = bareinterval(1.0, 2.0)
    e = exact(0.5)
    @test bounds(b + e) == (1.5, 2.5)
    @test bounds(b - e) == (0.5, 1.5)
    @test bounds(e - b) == (-1.5, -0.5)
    @test bounds(b * e) == (0.5, 1.0)
    @test bounds(b / e) == (2.0, 4.0)
    @test bounds(e \ b) == (2.0, 4.0)
    @test samebits(b ^ e, viapromotion(^, b, e))
    @test bounds(bareinterval(1.0, 2.0) * exact(-2.0)) == (-4.0, -2.0)
    @test bounds(bareinterval(1.0, 2.0) / exact(-2.0)) == (-1.0, -0.5)
    @test bounds(bareinterval(0.1, 0.2) * exact(3.0)) == (0.3, 0.6000000000000001)

    let e = emptyinterval(BareInterval{Float64})
        @test isempty_interval(e + exact(1.0))
        @test isempty_interval(e - exact(1.0))
        @test isempty_interval(e * exact(1.0))
        @test isempty_interval(e / exact(1.0))
    end

    @test bounds(bareinterval(-Inf, 1.0) * exact(0.0)) == (0.0, 0.0)
    @test isempty_interval(bareinterval(1.0, 2.0) / exact(0.0))

    @test bareinterval(1, 2) + exact(1) === bareinterval(2.0, 3.0)
    @test (bareinterval(Float32, 1, 2) + exact(1.0f0)) isa BareInterval{Float32}
    @test bareinterval(1//2, 3//4) + exact(1//4) === bareinterval(3//4, 1//1)

    @test isequal_interval(bareinterval(1.0, 2.0) * exact(2), bareinterval(2.0, 4.0))
    @test isequal_interval(bareinterval(1.0, 2.0) + exact(1//3),
                           bareinterval(1.0, 2.0) + bareinterval(Float64, 1//3))
end

@testset "@exact macro" begin
    @test (@exact 1.5) === exact(1.5)
    @test (@exact 1 + 2) === exact(3)
    @test (@exact 1//2) === exact(1//2)
    @test (@exact [1.0, 2.0]) isa Vector{ExactReal{Float64}}

    @test (@exact 2im) isa Complex{<:ExactReal}
    @test (@exact 1.2 + 3.4im) isa Complex{<:ExactReal}
    @test_throws ArgumentError (@exact 1.2 + 3im)

    @test (@exact im) === complex(exact(false), exact(true))
    @test (@exact 1 + im) === complex(exact(1), exact(1))
    @test (@exact im + 1) === complex(exact(1), exact(1))
    @test (@exact 1 - im) === complex(exact(1), exact(-1))
    @test (@exact 2im) === complex(exact(0), exact(2))
    @test (@exact 2 * im) === complex(exact(0), exact(2))
    @test (@exact im * 2) === complex(exact(0), exact(2))
    @test (@exact 2.5 * im) === complex(exact(0.0), exact(2.5))
    @test (@exact 1 + 2im) === complex(exact(1), exact(2))
    @test (@exact 1 - 2im) === complex(exact(1), exact(-2))
    @test (@exact 1 + im * 2) === complex(exact(1), exact(2))
    @test (@exact 2im + 1) === complex(exact(1), exact(2))
    @test (@exact im * 2 + 1) === complex(exact(1), exact(2))
    @test (@exact 1 - im * 2) === complex(exact(1), exact(-2))
    @test (@exact 2im - 1) === complex(exact(-1), exact(2))
    @test (@exact im * 2 - 1) === complex(exact(-1), exact(2))
    @test (@exact 2.5im - 1.5) === complex(exact(-1.5), exact(2.5))
    @test (@exact -im + 1) === complex(exact(1), exact(-1))
    @test (@exact im - 1) === complex(exact(-1), exact(1))
    @test isequal_interval(interval(1) * (@exact 2im - 1), interval(-1) + interval(2) * interval(im))

    # every sign and ordering of the rewritten patterns agrees with the plain expression
    for a ∈ (1, -3, 2.5, -0.5), b ∈ (2, -7, 0.25, -1.5)
        typeof(a) == typeof(b) || continue
        for t ∈ (:($b * im), :(im * $b)), ex ∈ (:($a + $t), :($t + $a), :($a - $t), :($t - $a))
            z = @eval @exact $ex
            @test z isa Complex{ExactReal{typeof(a)}}
            @test (real(z).value, imag(z).value) === reim(@eval $ex)
        end
    end
    for a ∈ (1, -3, 2.5, -0.5), ex ∈ (:($a + im), :(im + $a), :($a - im), :(-im + $a), :(im - $a), :(-im - $a))
        z = @eval @exact $ex
        @test (z isa Complex{ExactReal{typeof(a)}}) | (z isa Complex{typeof(a)})
        @test (Float64(real(z)), Float64(imag(z))) == reim(@eval $ex)
    end

    # the sign change of an unsigned literal is checked
    @test_throws OverflowError @exact 0x01 - im
    @test_throws OverflowError @exact -im + 0x01
    @test_throws OverflowError @exact 0x01 - 0x02 * im
    @test_throws OverflowError @exact 0x02 * im - 0x01
    @test (@exact true - im) === complex(exact(1), exact(-1))

    # the rewriting does not depend on the bindings of the caller's module
    let m = Module()
        Core.eval(m, :(one(x) = 5; zero(x) = 5; complex(x, y) = 5; exact(x) = 5))
        @test Core.eval(m, :($IntervalArithmetic.@exact 1 + im)) === complex(exact(1), exact(1))
        @test Core.eval(m, :($IntervalArithmetic.@exact 1 - im)) === complex(exact(1), exact(-1))
        @test Core.eval(m, :($IntervalArithmetic.@exact 2im)) === complex(exact(0), exact(2))
        @test Core.eval(m, :($IntervalArithmetic.@exact 1 + 2im)) === complex(exact(1), exact(2))
        @test Core.eval(m, :($IntervalArithmetic.@exact 1 - 2im)) === complex(exact(1), exact(-2))
        @test Core.eval(m, :($IntervalArithmetic.@exact 2im - 1)) === complex(exact(-1), exact(2))
    end

    @exact function f(x)
        return x^2 - 2x + 1
    end

    @test f(1.0) isa Real
    @test iszero(f(1.0))

    @test f(bareinterval(1)) isa BareInterval
    @test isthinzero(f(bareinterval(1)))

    @test f(interval(1)) isa Interval
    @test isthinzero(f(interval(1)))
    @test isguaranteed(f(interval(1)))

    g_plain(x) = 1.2 * x + 0.1
    @exact g_exact(x) = 1.2 * x + 0.1
    @test !isguaranteed(g_plain(interval(1, 2)))
    @test isguaranteed(g_exact(interval(1, 2)))
    @test isequal_interval(g_exact(interval(1, 2)), g_plain(interval(1, 2)))
    @test g_exact(1.4) === 1.78

    h = @exact (x -> 2x + 1)
    @test isguaranteed(h(interval(1)))
    @test isequal_interval(h(interval(1)), interval(3))
end

@testset "ExactReal equality across value types" begin
    @test (exact(1) == exact(1.0)) & (exact(1//2) == exact(0.5)) & (exact(big(1.0)) == exact(1.0)) & (exact(1) != exact(2.0))
    @test !iszero(exact(π)) & !isone(exact(π))
end

@testset "ExactReal compared with a plain number" begin
    n = Int64(2)^53 + 1
    @test (exact(0.1) != 1//10) & (1//10 != exact(0.1)) & (1//10 < exact(0.1)) & !(exact(0.1) <= 1//10)
    @test (exact(n) != 2.0^53) & (2.0^53 < exact(n)) & (exact(big(1)/3) != 1//3) & (exact(1//3) != 0.3333333333333333)
    @test (exact(π) == π) & (π == exact(π)) & (exact(π) != big(π)) & (exact(ℯ) < π) & (exact(π) <= π) & !(exact(π) < π)
    @test (exact(2) == 2) & (exact(0.5) == 1//2) & (exact(1) == true) & (exact(1) < Inf) & !(exact(1.0) < NaN)
    @test (exact(1//10) < exact(0.1)) & !(exact(0.1) <= exact(1//10)) & (exact(n) > exact(2.0^53)) & (exact(ℯ) < exact(π)) & (exact(π) <= exact(π))
    @test (max(exact(1), exact(2)) === exact(2)) & (min(exact(1.5), exact(2.0)) === exact(1.5))
end
