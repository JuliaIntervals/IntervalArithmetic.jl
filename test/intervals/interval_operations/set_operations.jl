using Test
using IntervalArithmetic
using IntervalArithmetic: interval_diff, interiordiff!

sameset(A, B) = length(A) == length(B) &&
    all(a -> any(b -> all(isequal_interval.(a, b)), B), A) &&
    all(b -> any(a -> all(isequal_interval.(a, b)), A), B)

@testset "_set_decoration" begin
    x = interval(1, 2)
    @test IntervalArithmetic._set_decoration(x, :auto) === x
    @test decoration(IntervalArithmetic._set_decoration(x, :default)) == trv
    @test decoration(IntervalArithmetic._set_decoration(x, def)) == def
    @test_throws ArgumentError IntervalArithmetic._set_decoration(x, :bogus)
end

@testset "intersect_interval" begin
    e = emptyinterval(BareInterval{Float64})
    entire = entireinterval(BareInterval{Float64})

    @test isequal_interval(e, @test_logs (:warn,) bareinterval(Inf, -Inf))

    @test isequal_interval(intersect_interval(bareinterval(1, 3), bareinterval(2, 4)), bareinterval(2, 3))
    @test isequal_interval(intersect_interval(bareinterval(1, 2), bareinterval(3, 4)), e)
    @test isequal_interval(intersect_interval(bareinterval(1, 2), bareinterval(2, 3)), bareinterval(2, 2))
    @test isequal_interval(intersect_interval(e, entire), e)
    @test isequal_interval(intersect_interval(e, e), e)
    for x ∈ (bareinterval(1, 2), e, entire, bareinterval(-Inf, 0))
        @test isequal_interval(intersect_interval(entire, x), x)
    end

    @test intersect_interval(bareinterval(Float32, 1, 3), bareinterval(1.5, 4.0)) isa BareInterval{Float64}
    @test isequal_interval(intersect_interval(bareinterval(1//2, 3//2), bareinterval(1//1, 2//1)), bareinterval(1//1, 3//2))
    @test isequal_interval(intersect_interval(bareinterval(BigFloat, 1, 3), bareinterval(BigFloat, 2, 4)), bareinterval(BigFloat, 2, 3))

    @test isequal_interval(intersect_interval(bareinterval(1, 5), bareinterval(2, 6), bareinterval(3, 7)), bareinterval(3, 5))
    @test isequal_interval(intersect_interval(bareinterval(1, 5), bareinterval(2, 6), bareinterval(3, 7), bareinterval(0, 4)), bareinterval(3, 4))

    a = interval(0.1, 1.1)
    @test isequal_interval(intersect_interval(a, interval(-1)), emptyinterval(a))
    @test isempty_interval(intersect_interval(a, interval(-1)))
    @test isequal_interval(intersect_interval(a, hull(a, interval(0.9, 2.0))), a)
    @test isequal_interval(intersect_interval(interval(1.0, 2.0), interval(-1.0, 5.0), interval(1.8, 3.0)), interval(1.8, 2.0))
    @test isequal_interval(intersect_interval(a, emptyinterval(), interval(0.9, 2.0)), emptyinterval())
    @test isequal_interval(intersect_interval(interval(0, 1), interval(3, 4), interval(0, 1), interval(0, 1)), emptyinterval())

    r = intersect_interval(interval(1, 3), interval(2, 4))
    @test isequal_interval(r, interval(2, 3))
    @test decoration(r) == trv
    @test decoration(intersect_interval(interval(1, 3), interval(2, 4); dec = :auto)) == com
    @test decoration(intersect_interval(interval(1, 3), interval(2, 4); dec = com)) == com
    @test decoration(intersect_interval(interval(1, 3), interval(2, 4); dec = def)) == def
    @test isnai(intersect_interval(interval(1, 3), interval(2, 4); dec = ill))
    @test decoration(intersect_interval(interval(1, 2), interval(3, 4); dec = com)) == trv
    # `:auto` must reconcile with what the result can carry: an empty interval is `trv` at best
    @test decoration(intersect_interval(interval(1, 2), interval(3, 4); dec = :auto)) == trv
    @test isempty_interval(intersect_interval(interval(1, 2), interval(3, 4); dec = :auto))
    @test decoration(intersect_interval(interval(1, 2), interval(3, 4); dec = :default)) == trv
    @test decoration(hull(interval(-Inf, 0), interval(1, 2); dec = com)) == dac
    @test_throws ArgumentError intersect_interval(interval(1, 3), interval(2, 4); dec = :bogus)

    @test intersect_interval(interval(Float32, 1, 3), interval(2.0, 4.0)) isa Interval{Float64}
end

@testset "hull" begin
    e = emptyinterval(BareInterval{Float64})
    entire = entireinterval(BareInterval{Float64})

    @test isequal_interval(hull(bareinterval(1, 2), bareinterval(5, 6)), bareinterval(1, 6))
    @test isequal_interval(hull(e, bareinterval(1, 2)), bareinterval(1, 2))
    @test isequal_interval(hull(e, e), e)
    @test isequal_interval(hull(entire, bareinterval(1, 2)), entire)
    @test isequal_interval(hull(bareinterval(-Inf, 0), bareinterval(0, Inf)), entire)
    @test hull(bareinterval(Float32, 1, 2), bareinterval(3.0, 4.0)) isa BareInterval{Float64}

    @test union_interval === hull

    @test isequal_interval(hull(bareinterval(1, 2), bareinterval(5, 6), bareinterval(-1, 0), bareinterval(9, 10)), bareinterval(-1, 10))

    @test isequal_interval(hull(interval(1, 2), interval(3, 4)), interval(1, 4))
    c = complex(interval(1, 2), interval(3, 4))
    for x ∈ (complex(emptyinterval(), interval(5, 6)), complex(interval(5, 6), emptyinterval()), emptyinterval())
        @test isequal_interval(hull(x, c), c) & isequal_interval(hull(c, x), c)
    end
    @test isequal_interval(hull(interval(1//3, 3//4), interval(3, 4)), interval(1/3, 4))
    @test isequal_interval(hull(interval(0.1, 1.1), interval(0.9, 2.0)), interval(0.1, 2.0))

    @test decoration(hull(interval(1, 2), interval(5, 6))) == trv
    @test decoration(hull(interval(1, 2), interval(5, 6); dec = :auto)) == com
    @test decoration(hull(interval(1, 2), interval(-Inf, 0); dec = com)) == dac
end

@testset "hull and intersect_interval" begin
    for T ∈ (Float64, Float32, BigFloat, Rational{Int})
        x = bareinterval(T, 1, 2)
        e = emptyinterval(BareInterval{T})

        @test isequal_interval(hull(e, e), e)
        @test isequal_interval(hull(x, e), x)
        @test isequal_interval(hull(e, x), x)
        @test isequal_interval(hull(x, bareinterval(T, 5, 6)), bareinterval(T, 1, 6))

        @test isempty_interval(intersect_interval(e, e))
        @test isempty_interval(intersect_interval(x, e))
        @test isempty_interval(intersect_interval(e, x))
        @test isempty_interval(intersect_interval(x, bareinterval(T, 5, 6)))
        @test isequal_interval(intersect_interval(x, bareinterval(T, 0, 3)), x)

        y = interval(T, 1, 2)
        f = emptyinterval(Interval{T})

        @test isempty_interval(hull(f, f))
        @test isequal_interval(hull(y, f), y)
        @test isequal_interval(hull(f, y), y)
        @test isempty_interval(intersect_interval(y, f))
        @test isempty_interval(intersect_interval(f, y))
    end

    n = nai(Float64)
    x = interval(1, 2)

    @test isnai(hull(n, x)) & isnai(hull(x, n)) & isnai(hull(n, n))
    @test isnai(intersect_interval(n, x)) & isnai(intersect_interval(x, n))
    @test isnai(hull(x, x, n)) & isnai(hull(x, n, x)) & isnai(hull(n, x, x))
    @test isnai(hull(x, x, x, n))
    @test isnai(intersect_interval(x, x, n)) & isnai(intersect_interval(n, x, x))
    @test isnai(@test_logs hull(n, x))
    @test isnai(@test_logs intersect_interval(n, x))
    @test isnai(@test_logs hull(x, x, x, n))

    y = interval(3, 4)
    z = interval(5, Inf)

    @test decoration(hull(x, y)) == trv
    @test decoration(hull(x, y; dec = :auto)) == com
    @test decoration(hull(x, z; dec = :auto)) == dac
    @test decoration(hull(x, y; dec = def)) == def
    @test decoration(intersect_interval(x, y)) == trv
    @test decoration(intersect_interval(x, interval(2, 3); dec = :auto)) == com
    @test_throws ArgumentError hull(x, y; dec = :nonsense)
    @test_throws ArgumentError intersect_interval(x, y; dec = :nonsense)

    @test decoration(hull(interval(-Inf, 0), interval(1, 2); dec = :auto)) == dac

    bs = (bareinterval(1, 2), bareinterval(-3, 0), bareinterval(5, 6))

    @test isequal_interval(hull(bs...), bareinterval(-3, 6))
    @test isequal_interval(hull(bs..., bareinterval(7, 9)), bareinterval(-3, 9))
    @test isempty_interval(intersect_interval(bs...))
    @test isequal_interval(
        intersect_interval(bareinterval(0, 4), bareinterval(1, 5), bareinterval(2, 6)),
        bareinterval(2, 4))
    @test_throws MethodError hull(bs...; dec = :auto)

    args = (interval(1, 2), interval(-3, 0), interval(5, 6), interval(-1, 8),
        interval(0, 1), interval(-2, 2), interval(4, 7), interval(-5, 5))
    for dec ∈ (:default, :auto, trv, def, com)
        for k ∈ 3:8
            xs = args[1:k]
            @test isequal_interval(hull(xs...; dec = dec), reduce((a, b) -> hull(a, b; dec = dec), xs))
            @test decoration(hull(xs...; dec = dec)) == decoration(reduce((a, b) -> hull(a, b; dec = dec), xs))
            @test isequal_interval(intersect_interval(xs...; dec = dec), reduce((a, b) -> intersect_interval(a, b; dec = dec), xs))
            @test decoration(intersect_interval(xs...; dec = dec)) == decoration(reduce((a, b) -> intersect_interval(a, b; dec = dec), xs))
        end
    end

    ng = convert(Interval{Float64}, 1)

    @test !isguaranteed(hull(x, ng))
    @test !isguaranteed(hull(x, y, ng))
    @test !isguaranteed(hull(x, y, x, ng))
    @test isguaranteed(hull(x, y, x))
    @test !isguaranteed(intersect_interval(x, y, ng))
    @test !isguaranteed(intersect_interval(x, ng))
    @test isguaranteed(intersect_interval(x, y))

    @test numtype(hull(interval(Float32, 1, 2), interval(Float64, 3, 4))) === Float64
    @test numtype(hull(interval(Float32, 1, 2), interval(Float32, 0, 1), interval(Float64, 3, 4))) === Float64
    @test numtype(intersect_interval(interval(Float32, 1, 2), interval(Float32, 0, 3), interval(Float64, 1, 4))) === Float64

    @test inf(hull(interval(0, 1), interval(2, 3))) === -0.0
    @test inf(intersect_interval(interval(0, 1), interval(-1, 3))) === -0.0
end

@testset "complex hull and intersect_interval" begin
    a = complex(interval(0), interval(1))
    b = complex(interval(3), interval(4))
    c = complex(interval(-1, 4), interval(0, 2))

    @test isequal_interval(hull(a, b), complex(interval(0, 3), interval(1, 4)))
    @test isequal_interval(intersect_interval(c, hull(a, b)), complex(interval(0, 3), interval(1, 2)))
    @test isempty_interval(intersect_interval(a, b))
    @test isequal_interval(intersect_interval(a, b), complex(emptyinterval(), emptyinterval()))

    @test isequal_interval(hull(interval(1, 2), complex(interval(3, 4), interval(5, 6))), complex(interval(1, 4), interval(0, 6)))
    @test isequal_interval(hull(complex(interval(3, 4), interval(5, 6)), interval(1, 2)), complex(interval(1, 4), interval(0, 6)))
    @test isequal_interval(intersect_interval(interval(0, 2), complex(interval(1, 3), interval(-1, 1))), complex(interval(1, 2), interval(0)))
    @test isempty_interval(intersect_interval(interval(0, 2), complex(interval(1, 3), interval(1, 2))))
    @test isequal_interval(intersect_interval(complex(interval(1, 3), interval(-1, 1)), interval(0, 2)), complex(interval(1, 2), interval(0)))
end

@testset "interiordiff of intervals" begin
    e = emptyinterval(BareInterval{Float64})
    @test all(isequal_interval.(interiordiff(bareinterval(1, 4), bareinterval(2, 3)), [bareinterval(1, 2), bareinterval(3, 4)]))
    @test all(isequal_interval.(interiordiff(bareinterval(1, 4), bareinterval(1, 4)), [bareinterval(1, 1), bareinterval(4, 4)]))
    @test isequal_interval(only(interiordiff(bareinterval(1, 4), bareinterval(0, 3))), bareinterval(3, 4))
    @test isequal_interval(only(interiordiff(bareinterval(1, 4), bareinterval(2, 5))), bareinterval(1, 2))
    @test isempty(interiordiff(bareinterval(1, 4), bareinterval(0, 5)))
    @test isequal_interval(only(interiordiff(bareinterval(1, 2), bareinterval(3, 4))), bareinterval(1, 2))
    @test isempty(interiordiff(e, bareinterval(1, 2)))
    @test isequal_interval(only(interiordiff(bareinterval(1, 2), e)), bareinterval(1, 2))
    @test interiordiff(bareinterval(Float32, 1, 4), bareinterval(2.0, 3.0)) isa Vector{BareInterval{Float64}}

    for (x, y) ∈ ((bareinterval(1, 4), bareinterval(2, 3)), (bareinterval(1, 4), bareinterval(0, 3)),
                  (bareinterval(1, 4), bareinterval(2, 5)), (bareinterval(1, 2), bareinterval(3, 4)),
                  (bareinterval(1, 4), bareinterval(1, 4)))
        pieces = interiordiff(x, y)
        @test issubset_interval(x, reduce(hull, [pieces; [intersect_interval(x, y)]]))
    end

    x = interval(2, 4)
    y = interval(3, 5)
    @test typeof(interiordiff(x, y)) == Vector{Interval{Float64}}
    @test interiordiff(interval(Float32, 2, 4), interval(3.0, 5.0)) isa Vector{Interval{Float64}}
    @test all(isequal_interval.(interiordiff(x, x), [interval(2), interval(4)]))
    @test isequal_interval(only(interiordiff(x, emptyinterval(x))), x)
    @test isequal_interval(only(interiordiff(x, y)), interval(2, 3))
    @test isequal_interval(only(interiordiff(y, x)), interval(4, 5))
    y = interval(2, 5)
    @test isequal_interval(only(interiordiff(x, y)), interval(2))
    @test all(isequal_interval.(interiordiff(y, x), [interval(2), interval(4, 5)]))
    @test all(isequal_interval.(interiordiff(interval(2, 5), interval(3, 4)), [interval(2, 3), interval(4, 5)]))
    @test interiordiff(interval(1, 3), interval(0, 5)) == Interval{Float64}[]
    @test all(isequal_interval.(interiordiff(interval(0, 5), interval(1, 3)), [interval(0, 1), interval(3, 5)]))

    dtrv = interiordiff(interval(1, 4), interval(2, 3))
    @test (length(dtrv) == 2) && all(d -> d == trv, decoration.(dtrv))
    dauto = interiordiff(interval(1, 4), interval(2, 3); dec = :auto)
    @test (length(dauto) == 2) && all(d -> d == com, decoration.(dauto))
    ddef = interiordiff(interval(1, 4), interval(2, 3); dec = def)
    @test (length(ddef) == 2) && all(d -> d == def, decoration.(ddef))
    dcom = interiordiff(interval(1, 4), interval(2, 3); dec = com)
    @test (length(dcom) == 2) && all(d -> d == com, decoration.(dcom))
    @test (length(dtrv) == 2) && all(isguaranteed, dtrv)
    ngdiff = interiordiff(interval(1, 4), convert(Interval{Float64}, 2))
    @test (length(ngdiff) == 2) && all(z -> !isguaranteed(z), ngdiff)
    @test isempty(interiordiff(convert(Interval{Float64}, 2), interval(1, 4)))

    r = interiordiff(nai(), interval(1, 2))
    @test (length(r) == 1) && isnai(r[1])
    r = interiordiff(interval(1, 2), nai())
    @test (length(r) == 1) && isnai(r[1])

    v = Interval{Float64}[]
    @test interiordiff!(v, interval(1, 4), interval(2, 3)) === v
    @test all(isequal_interval.(v, [interval(1, 2), interval(3, 4)]))
    @test interiordiff!(v, interval(1, 4), interval(0, 5)) === v
    @test isempty(v)
    @test interiordiff!(v, interval(Float32, 1, 4), interval(2.0, 3.0)) === v
    @test all(isequal_interval.(v, [interval(1, 2), interval(3, 4)]))
end

@testset "_interiordiff" begin
    h₁, h₂, inter = IntervalArithmetic._interiordiff(bareinterval(1, 2), bareinterval(3, 4), nothing)
    @test isequal_interval(h₁, bareinterval(1, 2)) & isempty_interval(h₂) & isempty_interval(inter)
    h₁, h₂, inter = IntervalArithmetic._interiordiff(bareinterval(2, 3), bareinterval(1, 4), nothing)
    @test isempty_interval(h₁) & isempty_interval(h₂) & isequal_interval(inter, bareinterval(2, 3))
    h₁, h₂, inter = IntervalArithmetic._interiordiff(bareinterval(1, 4), bareinterval(1, 4), nothing)
    @test isequal_interval(h₁, bareinterval(1, 1)) & isequal_interval(h₂, bareinterval(4, 4)) & isequal_interval(inter, bareinterval(1, 4))
    # a shared endpoint of `y` is a boundary point, so it survives `x \ int(y)`
    h₁, h₂, inter = IntervalArithmetic._interiordiff(bareinterval(1, 4), bareinterval(1, 3), nothing)
    @test isequal_interval(h₁, bareinterval(1, 1)) & isequal_interval(h₂, bareinterval(3, 4)) & isequal_interval(inter, bareinterval(1, 3))
    h₁, h₂, inter = IntervalArithmetic._interiordiff(bareinterval(1, 4), bareinterval(2, 4), nothing)
    @test isequal_interval(h₁, bareinterval(1, 2)) & isequal_interval(h₂, bareinterval(4, 4)) & isequal_interval(inter, bareinterval(2, 4))
    # an infinite bound of `y` has unbounded interior on that side, so no piece survives there
    h₁, h₂, inter = IntervalArithmetic._interiordiff(bareinterval(-Inf, 3), bareinterval(-Inf, 2), nothing)
    @test isempty_interval(h₁) & isequal_interval(h₂, bareinterval(2, 3)) & isequal_interval(inter, bareinterval(-Inf, 2))
    # bounds of different types: the comparisons are exact and only the pieces are rounded, outward
    # `1/3 < 1//3` and `2/3 < 2//3`
    h₁, h₂, inter = IntervalArithmetic._interiordiff(bareinterval(0.0, 1.0), bareinterval(1//3, 2//3), nothing)
    @test isequal_interval(h₁, bareinterval(0, nextfloat(1/3))) & isequal_interval(h₂, bareinterval(2/3, 1)) & isequal_interval(inter, bareinterval(1/3, nextfloat(2/3)))
    h₁, h₂, inter = IntervalArithmetic._interiordiff(bareinterval(1/3, 2/3), bareinterval(1//3, 2//3), nothing)
    @test isequal_interval(h₁, bareinterval(1/3, nextfloat(1/3))) & isempty_interval(h₂) & isequal_interval(inter, bareinterval(1/3, 2/3))
    h₁, h₂, inter = IntervalArithmetic._interiordiff(bareinterval(0.0, prevfloat(1/3)), bareinterval(1//3, 2//3), nothing)
    @test isequal_interval(h₁, bareinterval(0, prevfloat(1/3))) & isempty_interval(h₂) & isempty_interval(inter)
    h₁, h₂, inter = IntervalArithmetic._interiordiff(emptyinterval(BareInterval{Float64}), bareinterval(1//3, 2//3), nothing)
    @test isempty_interval(h₁) & isempty_interval(h₂) & isempty_interval(inter)
    h₁, h₂, inter = IntervalArithmetic._interiordiff(bareinterval(1, 4), bareinterval(2, 3), nothing)
    @test isequal_interval(h₁, bareinterval(1, 2)) & isequal_interval(h₂, bareinterval(3, 4)) & isequal_interval(inter, bareinterval(2, 3))
end

@testset "interiordiff of boxes" begin
    X = [interval(2, 4), interval(3, 5)]
    Y = [interval(3, 5), interval(4, 6)]
    @test sameset(
        interiordiff(X, Y),
        [ [interval(3, 4), interval(3, 4)],
          [interval(2, 3), interval(3, 5)] ])

    X = [interval(2, 5), interval(3, 6)]
    Y = [interval(-10, 10), interval(4, 5)]
    @test sameset(
        interiordiff(X, Y),
        [ [interval(2, 5), interval(3, 4)],
          [interval(2, 5), interval(5, 6)] ])

    X = [interval(2, 5), interval(3, 6)]
    Y = [interval(4, 6), interval(4, 5)]
    @test sameset(
        interiordiff(X, Y),
        [ [interval(4, 5), interval(3, 4)],
          [interval(4, 5), interval(5, 6)],
          [interval(2, 4), interval(3, 6)] ])

    X = [interval(2, 5), interval(3, 6)]
    Y = [interval(3, 4), interval(4, 5)]
    @test sameset(
        interiordiff(X, Y),
        [ [interval(3, 4), interval(3, 4)],
          [interval(3, 4), interval(5, 6)],
          [interval(2, 3), interval(3, 6)],
          [interval(4, 5), interval(3, 6)] ])

    X = [interval(2, 5), interval(3, 6)]
    Y = [interval(2, 4), interval(10, 20)]
    r = interiordiff(X, Y)
    @test sameset(r, typeof(X)[X])
    @test r[1] !== X

    X = [interval(2, 5), interval(3, 6)]
    Y = [interval(-10, 10), interval(-10, 10)]
    @test sameset(interiordiff(X, Y), typeof(X)[])

    X = [interval(1, 4), interval(3, 6), interval(7, 10)]
    Y = [interval(2, 3), interval(4, 5), interval(8, 9)]
    @test sameset(
        interiordiff(X, Y),
        [ [interval(2, 3), interval(4, 5), interval(7, 8)],
          [interval(2, 3), interval(4, 5), interval(9, 10)],
          [interval(2, 3), interval(3, 4), interval(7, 10)],
          [interval(2, 3), interval(5, 6), interval(7, 10)],
          [interval(1, 2), interval(3, 6), interval(7, 10)],
          [interval(3, 4), interval(3, 6), interval(7, 10)] ])

    X = [interval(-Inf, Inf), interval(1, 2)]
    Y = [interval(1, 2), interval(-1, 1.5)]
    @test sameset(
        interiordiff(X, Y),
        [ [interval(-Inf, 1), interval(1, 2)],
          [interval(2, Inf), interval(1, 2)],
          [interval(1, 2), interval(1.5, 2)] ])

    r = interiordiff([bareinterval(0, 2), bareinterval(0, 2)], [bareinterval(1, 3), bareinterval(1, 3)])
    @test length(r) == 2
    @test all(isequal_interval.(r[1], [bareinterval(0, 1), bareinterval(0, 2)]))
    @test all(isequal_interval.(r[2], [bareinterval(1, 2), bareinterval(0, 1)]))
    @test all(box -> !any(z -> isempty_interval(z) | isnai(z), box), r)

    r = interiordiff([interval(0, 2), interval(0, 2)], [interval(1, 3), interval(1, 3)])
    @test decoration.(r[1]) == [trv, trv]
    @test decoration.(r[2]) == [trv, trv]
    r = interiordiff([interval(0, 2), interval(0, 2)], [interval(1, 3), interval(1, 3)]; dec = :auto)
    @test all(box -> all(d -> d == com, decoration.(box)), r)

    # the decoration and the guarantee are shared by all the components
    X = [interval(0, 3), interval(0, 3)]
    Y = [interval(1, 2), interval(1, 2)]
    Z = [interval(5, 6), interval(1, 2)]
    for W ∈ (Y, Z)
        @test all(box -> all(d -> d == trv, decoration.(box)), interiordiff(X, W))
        @test all(box -> all(d -> d == def, decoration.(box)), interiordiff(X, W; dec = def))
        @test all(box -> all(d -> d == com, decoration.(box)), interiordiff(X, W; dec = :auto))
        @test all(box -> all(d -> d == def, decoration.(box)), interiordiff(X, [W[1], IntervalArithmetic.setdecoration(W[2], def)]; dec = :auto))
        @test all(box -> all(isguaranteed, box), interiordiff(X, W))
        @test all(box -> !any(isguaranteed, box), interiordiff(X, [W[1], convert(Interval{Float64}, 1.5)]))
        @test all(box -> !any(isguaranteed, box), interiordiff([X[1], convert(Interval{Float64}, 1.5)], W))
        @test_throws ArgumentError interiordiff(X, W; dec = :foo)
    end
    r = interiordiff([interval(0, Inf), interval(0, 3)], Y; dec = com)
    @test (length(r) == 4) && all(box -> all(z -> decoration(z) == (isbounded(z) ? com : dac), box), r)

    # an NaI component yields a single box of NaIs
    for (A, B) ∈ ((X, [interval(1, 2), nai()]), (X, [nai(), interval(1, 2)]), ([nai(), interval(0, 3)], Y),
                  (X, [interval(5, 6), nai()]), (X, [nai(), interval(5, 6)]), ([interval(0, 3), nai()], Z),
                  ([emptyinterval(), interval(0, 3)], [interval(1, 2), nai()]), ([nai(), nai()], [nai(), nai()])),
            dec ∈ (:default, :auto, com, trv)
        r = interiordiff(A, B; dec = dec)
        @test (length(r) == 1) && (length(r[1]) == 2) && all(isnai, r[1])
    end
    r = interiordiff([interval(Float32, 0, 3)], [nai(Float64)])
    @test r isa Vector{Vector{Interval{Float64}}} && (length(r) == 1) && all(isnai, r[1])

    # the vector method agrees with the scalar method
    e = emptyinterval()
    for x ∈ (interval(1, 4), interval(-Inf, 3), interval(2), e, nai(), convert(Interval{Float64}, 2)),
            y ∈ (interval(2, 3), interval(0, 5), interval(1, 4), interval(5, 6), interval(-Inf, 2), e, nai()),
            dec ∈ (:default, :auto, def)
        r = interiordiff(x, y; dec = dec)
        R = interiordiff([x], [y]; dec = dec)
        @test length(r) == length(R)
        @test all(t -> isequal_interval(t[1], only(t[2])) | (isnai(t[1]) & isnai(only(t[2]))), zip(r, R))
        @test all(t -> decoration(t[1]) == decoration(only(t[2])), zip(r, R))
        @test all(t -> isguaranteed(t[1]) == isguaranteed(only(t[2])), zip(r, R))
    end

    # an empty component of `x` yields no box, an empty component of `y` yields `x`
    @test isempty(interiordiff([e, interval(0, 3)], Y))
    @test isempty(interiordiff([e, interval(0, 3)], [e, interval(1, 2)]))
    r = interiordiff(X, [e, interval(1, 2)])
    @test (length(r) == 1) && all(isequal_interval.(r[1], X)) && all(d -> d == trv, decoration.(r[1]))

    r = interiordiff([interval(Float32, 0, 3), interval(Float32, 0, 3)], [interval(0.1, 0.2), interval(0.1, 0.2)])
    @test r isa Vector{Vector{Interval{Float64}}}
    @test all(isequal_interval.(r[3], [interval(0.1, 0.2), interval(0, 0.1)]))

    # bounds of different types: the interior of `y` is not enlarged by the promotion
    for (x, y) ∈ ((interval(0.0, 1.0), interval(1//3, 2//3)), (interval(0.5, nextfloat(2/3)), interval(-1//1, 2//3)),
                  (interval(Float32, 0, 1), interval(0.1, 0.2)), (interval(1//3, 2//3), interval(0.4, 0.6)))
        for r ∈ (interiordiff(x, y), only.(interiordiff([x], [y])), only.(interiordiff(Interval[x], [y])),
                 interiordiff(bareinterval(x), bareinterval(y)), only.(interiordiff([bareinterval(x)], [bareinterval(y)])))
            @test all(p -> !in_interval(p, x) || (inf(y) < p < sup(y)) || any(z -> in_interval(p, z), r), (inf(x), inf(y), sup(y), sup(x)))
        end
    end
    r = interiordiff(interval(0.0, 1.0), interval(1//3, 2//3))
    @test r isa Vector{Interval{Float64}}
    @test (inf(r[1]) == 0) & (sup(r[1]) == nextfloat(1/3)) & (inf(r[2]) == 2/3) & (sup(r[2]) == 1)
    r = interiordiff(interval(0.5, nextfloat(2/3)), interval(-1//1, 2//3))
    @test (length(r) == 1) && (inf(r[1]) == 2/3) & (sup(r[1]) == nextfloat(2/3))
    r = interiordiff([interval(0.0, 1.0), interval(0.0, 1.0)], [interval(1//3, 2//3), interval(1//3, 2//3)])
    @test any(box -> in_interval(1//3, box[1]) & in_interval(1//2, box[2]), r)
    setprecision(BigFloat, 16) do
        r = interiordiff([interval(BigFloat, 0, 1)], [interval(0.1, 0.2)])
        @test any(box -> in_interval(0.1, box[1]), r) & any(box -> in_interval(0.2, box[1]), r)
    end
    r = interval_diff(interval(0.0, 1.0), interval(1//3, 2//3))
    @test in_interval(1//3, r[1]) & in_interval(2//3, r[2])

    # element types which are not concrete, views
    for (A, B) ∈ (([interval(0, 1)], Interval[interval(0.5, 2)]), (Interval[interval(0, 1)], [interval(0.5, 2)]),
                  (Interval[interval(0, 1)], Interval[interval(0.5, 2)]), (view([interval(0, 1), interval(7)], 1:1), [interval(0.5, 2)]))
        r = interiordiff(A, B)
        @test (length(r) == 1) && isequal_interval(only(r[1]), interval(0, 0.5))
    end
    @test interiordiff([interval(0, 1)], Interval[interval(0.5, 2)]) isa Vector{Vector{Interval}}
    @test all(isnai, only(interiordiff([interval(0, 1)], Interval[nai(Float32)])))

    # the validity of `dec` does not depend on the intervals
    for (A, B) ∈ ((X, Y), (X, Z), (X, [interval(1, 2), nai()]), ([e, interval(0, 3)], Y), (X, [interval(-1, 4), interval(-1, 4)]))
        @test_throws ArgumentError interiordiff(A, B; dec = :foo)
        @test_throws ArgumentError interiordiff(A[1], B[2]; dec = :foo)
    end

    # an NaI is built in the bound type of the container
    A, B = [interval(0.0, 1.0)], [nai()] # built outside `@test_logs`: on Julia 1.10, `[nai()]` itself warns
    w = @test_logs interiordiff!(Vector{Vector{Interval{Float32}}}(), A, B)
    @test (w isa Vector{Vector{Interval{Float32}}}) && isnai(only(only(w)))
    w = @test_logs interiordiff!(Vector{Interval{Float32}}(), interval(0.0, 1.0), nai())
    @test (w isa Vector{Interval{Float32}}) && isnai(only(w))

    @test_throws DimensionMismatch interiordiff([interval(1, 2)], [interval(1, 2), interval(3, 4)])

    v = Vector{Vector{Interval{Float64}}}(undef, 0)
    @test interiordiff!(v, [interval(2, 5), interval(3, 6)], [interval(-10, 10), interval(-10, 10)]) === v
    @test isempty(v)
end

@testset "interval_diff" begin
    A, B = interval_diff(interval(1, 10), interval(2, 5))
    @test isequal_interval(A, interval(1, 2))
    @test isequal_interval(B, interval(5, 10))

    @test isequal_interval(
        only(interval_diff(interval(1, 10), interval(1, 5))),
        interval(5, 10)
    )
    @test isequal_interval(
        only(interval_diff(interval(1, 10), interval(7, 12))),
        interval(1, 7)
    )

    @test isequal_interval(only(interval_diff(interval(1, 10), interval(20, 30))), interval(1, 10))
    @test interval_diff(interval(1, 10), interval(-1, 14)) == []
    @test interval_diff(interval(1, 10), interval(1, 10)) == []
    @test interval_diff(interval(1, 10), interval(-1, 14)) isa Vector{Interval{Float64}}

    r = interval_diff(interval(1, 4), interval(2, 3))
    @test all(isequal_interval.(r, [interval(1, 2), interval(3, 4)]))
    # the pieces are built with the internal constructor, so `trv` at best,
    # and the guarantee is propagated rather than upgraded
    @test all(d -> d == trv, decoration.(r))
    @test all(isguaranteed, r)
    r = interval_diff(interval(1, 10, def), interval(2, 5))
    @test all(d -> d == trv, decoration.(r))
    r = interval_diff(interval(1, 4), convert(Interval{Float64}, 2))
    @test all(!isguaranteed, r)
    @test all(d -> d == trv, decoration.(interval_diff(interval(1, 10), interval(20, 30))))
    @test isnai(only(interval_diff(nai(), interval(1, 2))))
end

@testset "an NaI from the inputs keeps their NG flag" begin
    y = interval(1.0) + 0
    for f ∈ (intersect_interval, hull, cancelminus, cancelplus, (a, b) -> interiordiff(a, b)[1], (a, b) -> interval_diff(a, b)[1])
        @test !isguaranteed(f(nai(), y)) & isguaranteed(f(nai(), interval(1.0)))
    end
    @test !isguaranteed(hull(nai(), y, interval(2.0)))
end

@testset "interval_diff of an empty interval" begin
    @test isempty(interval_diff(emptyinterval(), interval(1, 2)))
    @test length(interval_diff(interval(1, 2), emptyinterval())) == 1
end
