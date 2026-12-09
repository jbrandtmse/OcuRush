/// Pins that two games of the fixture in a row are the same game (Story 3.1, AD-5, AD-19), over the real HTTP routes of <b>/ocurush/api</b> on an
/// installed instance whose active season is <b>fixture-3day</b>: a new game between them, then each day lands the same trucks at the same times, with the
/// same scenes and the same figures.
Class OcuRush.Test.SupplierOnTimeGames Extends OcuRush.Test.SupplierOnTimeGameCase
{

/// Two games in a row, a new game between them: each day of the second game lands the same trucks, with the same arrival times, and gives the same
/// figures as that day of the first, with the same scenes (their ids with the run taken out, kinds and content ids) and, in the supplier scenes of days 2 and 3, the same figure
/// texts, and the figures after the new game are those at the start of the first. The first game's days land 89, 7 and 6 trucks and
/// two trucks hold an updated arrival, so that the equality is not between two empty games; each day's map of updated arrivals is part of what is compared.
Method TestTwoGamesInARowLandTheSameTrucksAndGiveTheSameFigures()
{
    If '..PlayGame(.tFirst, .tStart) Return
    Do ..Settle()
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Suppliers).OnTime(.tBack), "the figures after the new game are read")
    Do $$$AssertTrue($IsObject($Get(tBack)) && (tBack.%ToJSON() = tStart), "the figures after the new game are those at the start of the first game")
    If '..PlayGame(.tSecond, .tStartAgain) Return
    Do $$$AssertTrue(tStartAgain = tStart, "the second game starts from the same figures")
    Set tWanted = $ListFromString(..#LANDED), tDiffer = 0, tEmpty = 0
    For tDay = 1:1:..#DAYS {
        Set tOne = tFirst.%Get(tDay - 1), tTwo = tSecond.%Get(tDay - 1)
        If tOne.landed.%Size() '= $List(tWanted, tDay) Set tEmpty = tEmpty + 1
        If (tOne.%ToJSON() '= tTwo.%ToJSON()) Set tDiffer = tDiffer + 1
    }
    Do $$$AssertEquals(tEmpty, 0, "the first game landed 89, 7 and 6 trucks")
    Do $$$AssertEquals(tFirst.%Get(1).slipped.%Size() + tFirst.%Get(2).slipped.%Size(), 2, "and two trucks held an updated arrival after days 2 and 3")
    Do $$$AssertEquals(tDiffer, 0, "no day of the second game differs from that day of the first in its scenes, trucks, arrival times or figures")
    Set tSupplierScenes = ""
    For tDay = 1:1:..#DAYS {
        Set tCount = 0, tScenes = tFirst.%Get(tDay - 1).scenes.%GetIterator()
        While tScenes.%GetNext(, .tScene) {
            If (tScene.kind = "supplier") && (tScene.content = "supplier-late-truck") && (tScene.figures [ "share=") Set tCount = tCount + 1
        }
        Set tSupplierScenes = tSupplierScenes _ $Select(tSupplierScenes = "": "", 1: ",") _ tCount
    }
    Do $$$AssertEquals(tSupplierScenes, "0,1,1", "the games' scenes hold the late truck of days 2 and 3 with its figures, so that the comparison is not between two games with none: " _ tSupplierScenes)
}

}
