/// Pins the one window of good stock (AD-14, DW-244) over a span of dates, with no instance: <method>OcuRush.Engine.Lots.IsGood</method> at the edges of the window (the last day
/// of the window is not good, the day after is, a date-time counts by its date, a year and a leap day roll over), <method>OcuRush.Engine.Lots.Good</method> keeps exactly the lots
/// <method>OcuRush.Engine.Lots.IsGood</method> accepts, and <method>OcuRush.BI.Figures.ExpiringUnits</method> counts the lots after the game date that <method>OcuRush.Engine.Lots.IsGood</method>
/// leaves out and nothing else, for the default window and for another one. Each test builds its own values.
Class OcuRush.Test.LotsWindow Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The ISO date <var>offset</var> days after <var>date</var>.
ClassMethod Shift(date As %String, offset As %Integer) As %String
{
    Return $ZDate($ZDateH(date, 3) + offset, 3)
}

/// The window's edges for the default days and for other days, over a year end and a leap day: a lot that expires on the last day of the window is not good, one that expires the day
/// after is, and a date-time counts by its first ten characters, also as the game date.
Method TestTheWindowIsClosedOnItsLastDayAndOpenTheDayAfter()
{
    Set tDays = ##class(OcuRush.Engine.Lots).#MINDAYS
    Set tToday = "2026-12-30"
    Set tEdge = ..Shift(tToday, tDays)
    Do $$$AssertEquals(tEdge, "2027-01-20", "the window of the default days ends in the next year")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood(tEdge, tToday), 0, "a lot that expires on the last day of the window is not good")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood(..Shift(tEdge, 1), tToday), 1, "one that expires the day after is good")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood(tEdge _ "T23:59:59Z", tToday), 0, "the last second of the last day is not good")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood(..Shift(tEdge, 1) _ "T00:00:00Z", tToday), 1, "the first second of the day after is good")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood(..Shift(tEdge, 1), tToday _ "T10:00:00Z"), 1, "a game date given as a date-time is read by its date")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood(tEdge, tToday, tDays), 0, "the default days are the days of Lots")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood(tToday, tToday, 0), 0, "with no days a lot that expires on the game date is not good")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood(..Shift(tToday, 1), tToday, 0), 1, "and one that expires the day after is")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood("2028-02-29", "2028-02-28", 1), 0, "the window of one day from 28 February in a leap year ends on the leap day")
    Do $$$AssertEquals(##class(OcuRush.Engine.Lots).IsGood("2028-03-01", "2028-02-28", 1), 1, "and the 1st of March is good")
}

/// <method>OcuRush.Engine.Lots.Good</method> over one lot for each of the dates around a game date, each with its own uid, keeps the lots of the dates after the game date plus the days
/// and no other, in the order of their dates, for the default days and for 0 and 7 days. A lot with no units is never kept.
Method TestGoodKeepsTheLotsOfTheDatesAfterTheWindow()
{
    Set tToday = "2026-12-11"
    For tDays = ##class(OcuRush.Engine.Lots).#MINDAYS, 0, 7 {
        Set tLots = [], tWant = ""
        For tOffset = -2:1:(tDays + 3) {
            Do tLots.%Push(##class(OcuRush.Test.WorldRule).Lot("L" _ tOffset, "P1", "W1", 3, ..Shift(tToday, tOffset) _ "T08:00:00Z"))
            If tOffset > tDays Set tWant = tWant _ $Select(tWant = "": "", 1: ",") _ "L" _ tOffset
        }
        Do tLots.%Push(##class(OcuRush.Test.WorldRule).Lot("LEMPTY", "P1", "W1", 0, ..Shift(tToday, tDays + 40)))
        Set tGot = ##class(OcuRush.Test.WorldRule).Uids(##class(OcuRush.Engine.Lots).Good(tLots, "P1", tToday, tDays))
        Do $$$AssertEquals(tGot, tWant, "with " _ tDays _ " days the good lots are those that expire more than that many days after the game date")
    }
}

/// <method>OcuRush.BI.Figures.ExpiringUnits</method> over one date for each of the offsets around a game date, each holding its own power of two of units, counts the dates after the game
/// date up to the last day of the window, which is the units after the game date less the units of the lots <method>OcuRush.Engine.Lots.Good</method> keeps, for the default days (with no
/// third argument) and for 0 and 7 days; with no date at all it is 0.
Method TestExpiringUnitsCountsWhatTheWindowLeavesOutAndNothingElse()
{
    Set tToday = "2026-12-11"
    Kill tNone
    Do $$$AssertEquals(##class(OcuRush.BI.Figures).ExpiringUnits(.tNone, tToday), 0, "with no date there are no units")
    For tDays = ##class(OcuRush.Engine.Lots).#MINDAYS, 0, 7 {
        Kill tByDate
        Set tLots = [], tAfter = 0, tInWindow = 0
        For tOffset = -2:1:(tDays + 3) {
            Set tUnits = 2 ** (tOffset + 2), tDate = ..Shift(tToday, tOffset)
            Set tByDate(tDate) = tUnits
            Do tLots.%Push(##class(OcuRush.Test.WorldRule).Lot("L" _ tOffset, "P1", "W1", tUnits, tDate))
            If tOffset > 0 Set tAfter = tAfter + tUnits
            If (tOffset > 0) && (tOffset <= tDays) Set tInWindow = tInWindow + tUnits
        }
        Set tGoodUnits = 0, tIter = ##class(OcuRush.Engine.Lots).Good(tLots, "P1", tToday, tDays).%GetIterator()
        While tIter.%GetNext(, .tLot) {
            Set tGoodUnits = tGoodUnits + tLot.quantity
        }
        Do $$$AssertEquals(##class(OcuRush.BI.Figures).ExpiringUnits(.tByDate, tToday, tDays), tInWindow, "with " _ tDays _ " days the units from the day after the game date to the last day of the window")
        Do $$$AssertEquals(tInWindow, tAfter - tGoodUnits, "with " _ tDays _ " days that is the units after the game date less those of the good lots")
        If tDays = ##class(OcuRush.Engine.Lots).#MINDAYS Do $$$AssertEquals(##class(OcuRush.BI.Figures).ExpiringUnits(.tByDate, tToday), tInWindow, "the default days are the days of Lots")
    }
}

}
