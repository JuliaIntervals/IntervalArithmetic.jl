# This file contains the `overlap` function required for set-based flavor in
# Section 10.6.4 of the IEEE Standard 1788-2015

"""
    Overlap

Module containing the enumeration constant `State` described in Section 10.6.4
of the IEEE Standard 1788-2015.
"""
module Overlap
    @enum State begin
        both_empty = 1
        first_empty
        second_empty
        before
        meets
        overlaps
        starts
        contained_by
        finishes
        equals
        finished_by
        contains
        started_by
        overlapped_by
        met_by
        after
    end
end

"""
    overlap(x::BareInterval, y::BareInterval)
    overlap(x::Interval, y::Interval)

Implement the `overlap` function of the IEEE Standard 1788-2015 (Table 10.7).
"""
function overlap(x::BareInterval, y::BareInterval)
    # at least one interval is empty
    isempty_interval(x) & isempty_interval(y) && return Overlap.both_empty
    isempty_interval(x) && return Overlap.first_empty
    isempty_interval(y) && return Overlap.second_empty

    # states with both intervals non-empty
    xlo, xhi, ylo, yhi = inf(x), sup(x), inf(y), sup(y)
    _lt(xhi, ylo) && return Overlap.before
    (xlo != xhi) & (ylo != yhi) & _eq(xhi, ylo) && return Overlap.meets
    _lt(xlo, ylo) & _lt(xhi, yhi) & _lt(ylo, xhi) && return Overlap.overlaps
    _eq(xlo, ylo) & _lt(xhi, yhi) && return Overlap.starts
    _lt(ylo, xlo) & _lt(xhi, yhi) && return Overlap.contained_by
    _lt(ylo, xlo) & _eq(xhi, yhi) && return Overlap.finishes
    _eq(xlo, ylo) & _eq(xhi, yhi) && return Overlap.equals
    _lt(xlo, ylo) & _eq(xhi, yhi) && return Overlap.finished_by
    _lt(xlo, ylo) & _lt(yhi, xhi) && return Overlap.contains
    _eq(xlo, ylo) & _lt(yhi, xhi) && return Overlap.started_by
    _lt(ylo, xlo) & _lt(yhi, xhi) & _lt(xlo, yhi) && return Overlap.overlapped_by
    (xlo != xhi) & (ylo != yhi) & _eq(xlo, yhi) && return Overlap.met_by
    return Overlap.after
end

function overlap(x::Interval, y::Interval)
    isnai(x) | isnai(y) && return throw(ArgumentError("overlap is not defined for NaI"))
    return overlap(bareinterval(x), bareinterval(y))
end
