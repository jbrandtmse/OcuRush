/// Pins the handover between players (AD-10, AD-5; <class>OcuRush.Engine.Seat.Handover</class> through <class>OcuRush.Engine.Turn</class>) over real HTTP as the
/// unprivileged web user: after a day with choices that change the warehouse (all applied and confirmed), giving up, an idle seat with a waiter and the seated player's own new game
/// each leave the starting fingerprint, the next run and the next player at day 0; the seat is idle after more than 180 seconds with a waiter (the times move through
/// <method>OcuRush.Engine.Seat.Age</method>, and the waiter polls so that its place stays alive) and after more than 1800 seconds alone, and an idle seat
/// alone is kept and not reset until someone joins; a handover that finds the turn held is skipped plainly and done by the next poll; a reset that fails admits nobody and is
/// retried; a request of the seated visitor that waits for the turn while its seat ends reads and changes nothing of the game; and a handover after a quiet game takes
/// at most 2 seconds, the gate's limit for a reset (AD-17). The case holds the seat of the visitor <b>A</b> (<property>SeatToken</property>); the visitor
/// <b>B</b> is made by <method>Visitor</method>.
Class OcuRush.Test.SeatHandover Extends OcuRush.Test.ApiCase
{

/// The seconds the handover after a quiet game may take (the gate's limit for a reset).
Parameter QUIETLIMIT = 2;

/// <b>POST /seat</b> with no token; <var>token</var> returns the new token.
Method Visitor(Output token As %String) As %DynamicObject
{
    Set tStatus = ..Post("/seat", .tBody, , , , "")
    Do $$$AssertEquals(tStatus, 200, "a visitor joins")
    Set token = $Select($IsObject(tBody): tBody.%Get("token"), 1: "")
    Return tBody
}

/// <b>GET /state</b> for <var>token</var>: <b>status|position|phase|day</b> of the answer, or the HTTP status when it is not 200.
Method SeatOf(token As %String) As %String
{
    Set tStatus = ..Get("/state", .tBody, , token)
    If (tStatus '= 200) || '$IsObject(tBody) Return tStatus
    Return tBody.seat.status _ "|" _ tBody.seat.position _ "|" _ tBody.game.phase _ "|" _ tBody.game.day
}

/// Plays day 1 for the case's visitor: the advance, the first option of the expiry scene (it sells the lot) and the humidity scene's wait, then reads until every scene is applied and
/// the first decision is confirmed by the product, so that nothing of the day is in flight.
Method PlayADay()
{
    Set tUid = ..ReadyScene(.tState)
    Set tOption = tState.scenes.%Get(0).options.%Get(0).id
    Do $$$AssertEquals(..Choose(tUid, tOption, .tBody), 202, "the expiry scene is chosen")
    Do ..ChooseDamp()
    Do $$$AssertTrue(..ReadUntilAllApplied(.tApplied, , 600, 0.1), "every scene of the day is applied")
    Do $$$AssertTrue(..ReadUntilApplied(.tConfirmed, , "applied", "confirmed", 600, 0.1), "and the product confirmed the choice")
}

/// Asserts that the world reads the starting fingerprint (<method>OcuRush.Engine.Snapshot.Differences</method> is "").
Method AssertStarting(label As %String)
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow), label _ ": the fingerprint is read")
    Set tDifferences = ##class(OcuRush.Engine.Snapshot).Differences(tNow, ##class(OcuRush.Engine.Snapshot).Starting())
    Do $$$AssertEquals(tDifferences, "", label _ ": the world reads the starting fingerprint: " _ tDifferences)
}

/// After a day with choices that changed the warehouse, the seated player gives up: the answer is 200 <b>none</b>, the world reads the starting fingerprint, the run is one higher, the
/// waiting visitor is seated at day 0, and the visitor who gave up holds nothing.
Method TestGivingUpAfterADayWithChoicesHandsOverAFreshGame()
{
    Do ..Visitor(.tB)
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..PlayADay()
    Set tStatus = ..Send("DELETE", "/seat", .tGone, .tMs)
    Do $$$AssertEquals(tStatus _ "|" _ tGone.seat.status, "200|none", "giving up is answered 200 none")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the run is one higher")
    Do ..AssertStarting("after the give-up")
    Do $$$AssertEquals(..SeatOf(tB), "seated||dayStart|0", "the waiting visitor is seated at day 0")
    Do $$$AssertEquals(..SeatOf(..SeatToken), "none||queue|0", "the visitor who gave up holds nothing")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).View(tB).status, "seated", "the store seats the waiter")
}

/// After a day with choices that changed the warehouse, an idle seat with a waiter ends at its next request and the waiter gets a fresh game: the seat is 181 seconds idle, the waiter's
/// poll hands over, the world reads the starting fingerprint, the run is one higher and the waiter is seated at day 0; the old player's requests that change the game are answered 423
/// with no place. The waiter joins after the day is played, so that its place is not older than the queue's limit.
Method TestAnIdleSeatIsHandedOverToTheWaiter()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..PlayADay()
    Do ..Visitor(.tB)
    Do ##class(OcuRush.Engine.Seat).Age(100)
    Do $$$AssertEquals(..SeatOf(tB), "queued|1|queue|0", "the waiter's poll at 100 seconds is the queue view")
    Do ##class(OcuRush.Engine.Seat).Age(70)
    Do $$$AssertEquals(..SeatOf(tB), "queued|1|queue|0", "at 170 seconds the seat is kept and the waiter still waits")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "and no new game was made")
    Do ##class(OcuRush.Engine.Seat).Age(11)
    Do $$$AssertEquals(..SeatOf(tB), "seated||dayStart|0", "at 181 seconds the waiter's poll hands over: it is seated at day 0")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the run is one higher")
    Do ..AssertStarting("after the idle handover")
    Set tStatus = ..Post("/day/advance", .tRefused)
    Do $$$AssertEquals(tStatus _ "|" _ tRefused.error.code _ "|" _ tRefused.error.%GetTypeOf("position"), "423|not-seated|null", "the old player's advance is refused with no place")
}

/// Alone, an idle seat is kept after 181 seconds (the player's own poll counts as activity) and ends after more than 1800 seconds with no reset; the next visitor to join is
/// seated after a new game.
Method TestAnIdleSeatAloneIsKeptThenEnds()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ##class(OcuRush.Engine.Seat).Age(181)
    Do $$$AssertEquals(..SeatOf(..SeatToken), "seated||dayStart|0", "after 181 seconds alone the seat is kept")
    Do ##class(OcuRush.Engine.Seat).Age(1801)
    Do $$$AssertEquals(..SeatOf(..SeatToken), "none||queue|0", "after 1801 seconds the seat has ended")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "and no reset was made, nobody being there to need one")
    Do ..Visitor(.tB)
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "the next visitor to join is given a new game")
    Do $$$AssertEquals(..SeatOf(tB), "seated||dayStart|0", "and the seat")
}

/// The seated player's own <b>POST /game</b>, after a day with choices, does the same reset as a handover: the world reads the starting fingerprint, the run is one higher and the
/// player keeps the seat at day 0 (a local install's "New game").
Method TestTheSeatedPlayersNewGameGivesTheStartingFingerprint()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Do ..PlayADay()
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game is answered 200")
    Do $$$AssertEquals(tNew.run, tRun + 1, "with the next run")
    Do ..AssertStarting("after the new game")
    Do $$$AssertEquals(..SeatOf(..SeatToken), "seated||dayStart|0", "the player keeps the seat at day 0")
}

/// A handover due while another process holds the turn is skipped plainly: the give-up waits the turn's 5 seconds and is answered 200, nobody is admitted and nothing in the world changes;
/// once the turn is free, the waiter's next poll does the handover.
Method TestAHandoverWhileTheTurnIsHeldIsSkippedAndTheNextPollDoesIt()
{
    Do ..Visitor(.tB)
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tState = ..State()
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Set tStatus = ..Send("DELETE", "/seat", .tGone, .tMs)
    Do $$$AssertEquals(tStatus _ "|" _ tGone.seat.status, "200|none", "giving up is answered 200 none")
    Do $$$AssertTrue((tMs >= 4500) && (tMs < 10000), "after the turn's wait: " _ tMs _ " ms")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).View(tB).status _ "|" _ ##class(OcuRush.Engine.Seat).View(tB).position, "queued|1", "the waiter is still first in the queue")
    Do $$$AssertEquals(..State(), tState, "and the run and the game are unchanged")
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Do $$$AssertEquals(..SeatOf(tB), "seated||dayStart|0", "the waiter's next poll hands over: it is seated at day 0")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "with a new game")
    Do ..AssertStarting("after the skipped handover")
}

/// A reset that fails admits nobody, over HTTP: with the seat empty, a visitor's join runs the handover, whose reset fails, and is answered 200 with the visitor first in the queue; the failure is
/// one engine log row of the handover that holds neither the visitor's token nor its hash, and no new game was made. The visitor's next request, with the reset working again, does the
/// handover and seats it at day 0 with a new game. (The reset fails because no season is active for the moment of the join.)
Method TestAFailedResetAdmitsNobodyAndTheNextRequestRetries()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tB = ""
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Leave(..SeatToken), "the seated visitor leaves, so the seat is empty")
    Do ..MarkEngineLog()
    Set tSeason = ^OcuRush.Season("id")
    Set ^OcuRush.Season("id") = ""
    Try {
        Set tBody = ..Visitor(.tB)
    } Catch ex {
        Set tBody = ""
    }
    Set ^OcuRush.Season("id") = tSeason
    Do $$$AssertEquals($Select($IsObject(tBody) && $IsObject(tBody.%Get("seat")): tBody.seat.status _ "|" _ tBody.seat.position, 1: "no answer"), "queued|1", "nobody was admitted: the visitor is answered first in the queue")
    Set tRows = ..LogRows("OcuRush.Engine.Seat:Handover", "server-error")
    Do $$$AssertEquals(tRows.%Size(), 1, "the failed reset is one row of the handover: " _ ..RowCodes(tRows))
    Set tLog = ..LogRows().%ToJSON()
    Do $$$AssertTrue((tB '= "") && '(tLog [ tB) && '(tLog [ ##class(OcuRush.Engine.Seat).Hash(tB)), "the engine log holds neither the visitor's token nor its hash")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "and no new game was made")
    Do $$$AssertEquals(..SeatOf(tB), "seated||dayStart|0", "the visitor's next request hands over: it is seated at day 0")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "with a new game")
}

/// The job of <method>WaitedRequest</method>: <var>action</var> of <var>token</var> through the engine's gated entry (<method>OcuRush.Engine.Turn.Route</method>); the answer is left in the
/// global <b>^OcuRush.Test.SeatHandover</b> as <b>refusal|seat status|phase|done</b>, the seat status and the phase "" when the answer holds no state.
ClassMethod RouteJob(action As %String, token As %String)
{
    Do ##class(OcuRush.Engine.Turn).Route(action, token, .tReply)
    Set tState = tReply.state
    Set ^OcuRush.Test.SeatHandover = tReply.refusal _ "|" _ $Select($IsObject(tState): tState.seat.status _ "|" _ tState.game.phase, 1: "|") _ "|done"
}

/// Runs <var>action</var> of the case's seated visitor in a job (<method>RouteJob</method>) while another process holds the turn; once the job has passed the seat's gate as the seated visitor (the
/// gate stamped the seat's activity), gives the seat up, releases the turn and returns the job's answer, "" when none came within 6 seconds.
Method WaitedRequest(action As %String) As %String
{
    Kill ^OcuRush.Test.SeatHandover
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return ""
    Set tStamp = $ListGet($Get(^OcuRush.Seat("seat")), 3)
    Job ##class(OcuRush.Test.SeatHandover).RouteJob(action, ..SeatToken)::5
    Do $$$AssertTrue($Test, "the job of the " _ action _ " started")
    For tRound = 1:1:50 {
        If $ListGet($Get(^OcuRush.Seat("seat")), 3) '= tStamp Quit
        Hang 0.1
    }
    Do $$$AssertNotEquals($ListGet($Get(^OcuRush.Seat("seat")), 3), tStamp, "the " _ action _ " passed the seat's gate as the seated visitor before the seat ended")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Leave(..SeatToken), "the seat is given up while the " _ action _ " waits for the turn")
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    For tRound = 1:1:60 {
        If $Get(^OcuRush.Test.SeatHandover) '= "" Quit
        Hang 0.1
    }
    Set tAnswer = $Get(^OcuRush.Test.SeatHandover)
    Kill ^OcuRush.Test.SeatHandover
    Return tAnswer
}

/// An advance that has passed the seat's gate and waits for the turn is refused <b>not-seated</b> when its seat ended while it waited, and changes nothing: it must not run on the world of the
/// next player.
Method TestAnAdvanceThatWaitsForTheTurnIsRefusedWhenTheSeatEndedMeanwhile()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tState = ..State()
    Do $$$AssertEquals(..WaitedRequest("advance"), "not-seated|||done", "the waiting advance is refused not-seated")
    Do $$$AssertEquals(..State(), tState, "and the run and the game are unchanged")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "with no new run")
}

/// A state read that has passed the seat's gate as the seated visitor and waits for the turn is answered with the queue view, seat <b>none</b>, when its seat ended while it waited
/// (AD-10: only the seated player reads the game's state): the visitor who gave up reads nothing of the game, is not told that it still holds the seat, and changes nothing.
Method TestAStateReadThatWaitsForTheTurnGetsTheQueueViewWhenTheSeatEndedMeanwhile()
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tState = ..State()
    Do $$$AssertEquals(..WaitedRequest("state"), "|none|queue|done", "the waiting read is answered with the queue view and the seat none")
    Do $$$AssertEquals(..State(), tState, "and the run and the game are unchanged")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun, "with no new run")
}

/// After a quiet game, the time from the give-up to the waiter being seated is at most 2 seconds, the gate's limit for a reset; the time is in the assertion's words.
Method TestAHandoverAfterAQuietGameTakesAtMostTwoSeconds()
{
    Do ..Visitor(.tB)
    Set tStatus = ..Send("DELETE", "/seat", .tGone, .tMs)
    Do $$$AssertEquals(tStatus _ "|" _ tGone.seat.status, "200|none", "giving up is answered 200 none")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).View(tB).status, "seated", "the waiter is seated when the answer comes")
    Do $$$AssertTrue(tMs <= (..#QUIETLIMIT * 1000), "the handover took " _ tMs _ " ms, at most " _ (..#QUIETLIMIT * 1000))
}

}
