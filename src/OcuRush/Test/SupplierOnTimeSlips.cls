/// Pins the fixture's table of slips (Story 3.1b, AD-14) over the real HTTP routes of <b>/ocurush/api</b> on an installed instance whose active
/// season is <b>fixture-3day</b>: which named truck lands or is held back on which day holds in each of two games, a new game between them.
Class OcuRush.Test.SupplierOnTimeSlips Extends OcuRush.Test.SupplierOnTimeGameCase
{

/// The table of the fixture's slips holds over real HTTP, in a game and again in the game after a new game: <method>AssertTable</method> on each game, and after
/// the new game every truck is in transit with no <b>updatedEta</b> (110 trucks, none slipped) before the second game's day 1.
Method TestTheSlipTableHoldsOverHttpInEachOfTwoGames()
{
    If '..PlayGame(.tFirst) Return
    Do ..AssertTable(tFirst, "game 1: ")
    Do ..Settle()
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertEquals(##class(OcuRush.Test.SupplierOnTime).InTransit().%Size() _ "|" _ ##class(OcuRush.Test.Slip).Slipped(), "110|0", "after the new game 110 trucks are in transit and none holds an updated arrival time")
    If '..PlayGame(.tSecond) Return
    Do ..AssertTable(tSecond, "game 2: ")
}

}
