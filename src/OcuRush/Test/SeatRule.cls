/// Pins the seat and the queue (<class>OcuRush.Engine.Seat</class>, AD-10) in this process, with no HTTP and no game: the token's format
/// and length, that the global holds only the hash of a token, the first-in, first-out places, the cap (20 by default), the expiry of a place before the seat's idle
/// rule is applied, the idle limits on both sides of their boundaries (180 seconds while a live place waits, 1800 seconds alone; the times move through
/// <method>OcuRush.Engine.Seat.Age</method>), a stored time that is later than now counting as expired, <method>OcuRush.Engine.Seat.Clear</method>, the
/// wait of 30 seconds that a failed handover's stamp puts on <method>OcuRush.Engine.Seat.Gate</method> (a stamp later than now counting as expired, <b>Age</b> moving it,
/// an admission and <b>Clear</b> removing it), that a join whose handover step throws leaves no place and logs no token
/// (<class>OcuRush.Test.TurnHandOverDouble</class>), the
/// defaults and an override of <class>OcuRush.Engine.Config</class>, and that the queue view holds no field of the game's store. Each test empties the
/// seat first and the end of the run empties it again; each test runs on the config's defaults, and the nine config keys it found are put back, so that the instance's stored config is the same after the class as before it. It needs an installed instance whose active season is on file and
/// runs no reset.
Class OcuRush.Test.SeatRule Extends %UnitTest.TestCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The nine config keys the test found (the nine <method>OcuRush.Engine.Config.StoreSeat</method> writes), as one JSON text, put back after the test.
Property SavedConfig As %String(MAXLEN = "");

/// Empties the seat, saves the nine keys <method>OcuRush.Engine.Config.StoreSeat</method> writes and removes them, so that each test runs on <class>OcuRush.Engine.Config</class>'s defaults whatever the instance stored.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Set tSaved = {}
    For tKey = "queueCap", "seatIdleWaitingSeconds", "seatIdleSeconds", "queueIdleSeconds", "seatActionIdleSeconds", "seatNoticeSeconds", "logKeptDays", "publicCallCap", "teaserLink" {
        If $Data(^OcuRush.Config(tKey)) Do tSaved.%Set(tKey, ^OcuRush.Config(tKey))
        Kill ^OcuRush.Config(tKey)
    }
    Set ..SavedConfig = tSaved.%ToJSON()
    Do ##class(OcuRush.Engine.Seat).Clear()
    Return $$$OK
}

/// Empties the seat and puts the nine keys of the config back.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set tSaved = {}.%FromJSON(..SavedConfig)
    For tKey = "queueCap", "seatIdleWaitingSeconds", "seatIdleSeconds", "queueIdleSeconds", "seatActionIdleSeconds", "seatNoticeSeconds", "logKeptDays", "publicCallCap", "teaserLink" {
        If tSaved.%IsDefined(tKey) {
            Set ^OcuRush.Config(tKey) = tSaved.%Get(tKey)
        } Else {
            Kill ^OcuRush.Config(tKey)
        }
    }
    Return $$$OK
}

/// A new token that has joined the queue.
Method Join() As %String
{
    Set tToken = ##class(OcuRush.Engine.Seat).NewToken()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Join(tToken, .tReply), "a token joins")
    Do $$$AssertEquals(tReply.refusal, "", "the join is not refused")
    Return tToken
}

/// A new token that holds the seat: it joined and the head of the queue was admitted.
Method Seated() As %String
{
    Set tToken = ..Join()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.WorldLock).Take(), "the world lock is taken")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Admit(), 1, "the head of the queue is admitted")
    Do ##class(OcuRush.Engine.WorldLock).Release()
    Return tToken
}

/// The status of the token's view: <b>seated</b>, <b>queued</b> or <b>none</b>, with its position, as <b>status|position</b>.
ClassMethod Show(token As %String) As %String
{
    Set tView = ##class(OcuRush.Engine.Seat).View(token)
    Return tView.status _ "|" _ tView.position
}

/// The gate for <var>token</var> ("" for a request that carries none), and whether a handover is due.
Method Gate(token As %String, Output due As %Boolean) As %String
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Gate(token, .tView, .due), "the gate is passed")
    Return tView.status _ "|" _ tView.position
}

/// Every subscript and value of the seat's global, in one text, so that a search finds a token wherever it was written.
ClassMethod GlobalText() As %String
{
    Set tText = "", tRef = "^OcuRush.Seat"
    For {
        Set tRef = $Query(@tRef)
        Quit:tRef=""
        Set tText = tText _ "|" _ tRef _ "=" _ $Get(@tRef)
    }
    Return tText
}

/// A token is 43 characters of the alphabet <b>A-Z a-z 0-9 - _</b>, two tokens differ, and <b>Valid</b> accepts exactly that format: not 42 or 44 characters, not a
/// padded or standard base64 character, not the empty string.
Method TestATokenIsFortyThreeUrlSafeCharacters()
{
    Set tToken = ##class(OcuRush.Engine.Seat).NewToken()
    Do $$$AssertEquals($Length(tToken), 43, "a token has 43 characters")
    Do $$$AssertEquals($Translate(tToken, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"), "", "all of them are letters, digits, - or _")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Valid(tToken), 1, "it is valid")
    Do $$$AssertNotEquals(tToken, ##class(OcuRush.Engine.Seat).NewToken(), "a second token differs")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Valid($Extract(tToken, 1, 42)), 0, "42 characters are not valid")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Valid(tToken _ "A"), 0, "44 characters are not valid")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Valid($Extract(tToken, 1, 42) _ "="), 0, "padding is not valid")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Valid($Extract(tToken, 1, 42) _ "+"), 0, "a plus is not valid")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Valid($Extract(tToken, 1, 42) _ "/"), 0, "a slash is not valid")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Valid(""), 0, "the empty string is not valid")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Hash("x"), "", "a string that is not a token has no hash")
    Do $$$AssertEquals($Length(##class(OcuRush.Engine.Seat).Hash(tToken)), 64, "a hash is 64 hex characters")
    Do $$$AssertEquals($Translate(##class(OcuRush.Engine.Seat).Hash(tToken), "0123456789abcdef"), "", "all of them are lowercase hex")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Hash($Translate($Justify("", 43), " ", "A")), "0f007385b6f9d4b7eeb2748605afe1a984a0a3bfa3f014d09e2a784ce9e5cd1a", "the hash is the SHA-256 of the token in lowercase hex")
}

/// The global holds the hash of the seat's token and of a place's token and never the token: not in a subscript, not in a value, whatever the token's
/// state (queued, seated, ended).
Method TestOnlyTheHashOfATokenIsStored()
{
    Set tSeated = ..Seated(), tQueued = ..Join()
    Set tText = ..GlobalText()
    Do $$$AssertEquals(tText [ tSeated, 0, "the seat's token is not in the global")
    Do $$$AssertEquals(tText [ tQueued, 0, "a place's token is not in the global")
    Do $$$AssertEquals(tText [ ##class(OcuRush.Engine.Seat).Hash(tSeated), 1, "the seat's hash is in the global")
    Do $$$AssertEquals(tText [ ##class(OcuRush.Engine.Seat).Hash(tQueued), 1, "a place's hash is in the global")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Leave(tSeated), "the seat is given up")
    Do $$$AssertEquals(..GlobalText() [ tSeated, 0, "the ended seat's token is not in the global")
    Do $$$AssertEquals(..GlobalText() [ ##class(OcuRush.Engine.Seat).Hash(tSeated), 0, "its hash is gone too")
}

/// The places are first in, first out: positions 1 and up in the order of the joins, a place that leaves moves the later ones up, and a token that holds neither is <b>none</b>.
Method TestPlacesAreFirstInFirstOut()
{
    Set tSeated = ..Seated()
    Set tB = ..Join(), tC = ..Join(), tD = ..Join()
    Do $$$AssertEquals(..Show(tSeated), "seated|", "the seat's player is seated, with no position")
    Do $$$AssertEquals(..Show(tB), "queued|1", "the first to join is at 1")
    Do $$$AssertEquals(..Show(tC), "queued|2", "the second is at 2")
    Do $$$AssertEquals(..Show(tD), "queued|3", "the third is at 3")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Leave(tB), "the first leaves")
    Do $$$AssertEquals(..Show(tB), "none|", "it holds nothing now")
    Do $$$AssertEquals(..Show(tC) _ "," _ ..Show(tD), "queued|1,queued|2", "the others move up")
    Do $$$AssertEquals(..Show(##class(OcuRush.Engine.Seat).NewToken()), "none|", "a token that never joined is none")
    Do $$$AssertEquals(..Show("x"), "none|", "a string that is not a token is none")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Join(tC, .tReply), "a token that holds a place joins again")
    Do $$$AssertEquals(..Show(tC) _ "," _ ..Show(tD), "queued|1,queued|2", "and keeps its place, with no second entry")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Places(), 2, "two places wait")
}

/// With the default cap, 20 places join and the 21st is refused <b>queue-full</b> and stored nowhere; a place that leaves frees one; a cap of 3 refuses the 4th.
Method TestTheQueueIsCappedAtTwenty()
{
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).QueueCap(), 20, "the cap is 20")
    Do ..Seated()
    For i = 1:1:20 {
        Do ..Join()
    }
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Places(), 20, "20 places wait")
    Set tLate = ##class(OcuRush.Engine.Seat).NewToken()
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Join(tLate, .tReply), "the 21st asks")
    Do $$$AssertEquals(tReply.refusal, "queue-full", "and is refused queue-full")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Places(), 20, "no 21st place was made")
    Do $$$AssertEquals(..Show(tLate), "none|", "the refused token holds nothing")
    Set ^OcuRush.Config("queueCap") = 3
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do ..Seated()
    For i = 1:1:3 {
        Do ..Join()
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Join(##class(OcuRush.Engine.Seat).NewToken(), .tReply), "the 4th asks")
    Do $$$AssertEquals(tReply.refusal, "queue-full", "and is refused when the cap is 3")
}

/// A place that has had no request for more than 120 seconds is dropped, and it is dropped before the seat's idle rule is applied: with only dead places, the seat
/// keeps the long limit.
Method TestADeadPlaceIsDroppedBeforeTheIdleRule()
{
    Set tSeated = ..Seated(), tDead = ..Join()
    Do ##class(OcuRush.Engine.Seat).Age(119)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token is none")
    Do $$$AssertEquals(..Show(tDead), "queued|1", "a place of 119 seconds is alive")
    Do ##class(OcuRush.Engine.Seat).Age(2)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token is none again")
    Do $$$AssertEquals(..Show(tDead), "none|", "a place of 121 seconds is dropped")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Places(), 0, "no place is left")
    Do ##class(OcuRush.Engine.Seat).Age(100)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token passes the gate once more")
    Do $$$AssertEquals(..Show(tSeated), "seated|", "the seat is 221 seconds idle and alone: kept")
    Do $$$AssertEquals(tDue, 0, "no handover is due")
    // The same request finds the seat and the dead place idle together: the place goes first, so nobody waits and the seat keeps the long limit.
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set tSeated = ..Seated(), tDead = ..Join()
    Do ##class(OcuRush.Engine.Seat).Age(181)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "one request meets a seat and a place that are both 181 seconds idle")
    Do $$$AssertEquals(..Show(tDead), "none|", "the dead place is dropped")
    Do $$$AssertEquals(..Show(tSeated) _ "|" _ tDue, "seated||0", "and the seat, with nobody waiting, is kept at 181 seconds and no handover is due")
}

/// While a live place waits, the seat ends after more than 180 seconds without activity: kept at 179, ended at 181 (the waiter polls, so its own place stays alive).
Method TestTheSeatEndsAfterThreeMinutesWhileSomeoneWaits()
{
    Set tSeated = ..Seated(), tB = ..Join()
    Do ##class(OcuRush.Engine.Seat).Age(100)
    Do $$$AssertEquals(..Gate(tB, .tDue), "queued|1", "the waiter polls")
    Do ##class(OcuRush.Engine.Seat).Age(79)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token passes the gate")
    Do $$$AssertEquals(tDue _ "|" _ ..Show(tSeated), "0|seated|", "at 179 seconds the seat is kept and no handover is due")
    Do ##class(OcuRush.Engine.Seat).Age(2)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token passes the gate again")
    Do $$$AssertEquals(tDue, 1, "at 181 seconds a handover is due")
    Do $$$AssertEquals(..Show(tSeated), "none|", "the seat has ended")
    Do $$$AssertEquals(..Show(tB), "queued|1", "the waiter still waits, now for the handover")
}

/// Alone, the seat ends after more than 1800 seconds: kept at 1799, ended at 1801, with no handover due (nobody waits).
Method TestTheSeatEndsAfterThirtyMinutesAlone()
{
    Set tSeated = ..Seated()
    Do ##class(OcuRush.Engine.Seat).Age(1799)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token passes the gate")
    Do $$$AssertEquals(..Show(tSeated), "seated|", "at 1799 seconds the seat is kept")
    Do ##class(OcuRush.Engine.Seat).Age(2)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token passes the gate again")
    Do $$$AssertEquals(..Show(tSeated), "none|", "at 1801 seconds the seat has ended")
    Do $$$AssertEquals(tDue, 0, "and no handover is due")
}

/// A request that carries the seat's token is activity: it stamps the seat, so the seat is idle only from that request on; a request that carries a place's token stamps the place.
Method TestARequestWithTheTokenIsActivity()
{
    Set tSeated = ..Seated(), tB = ..Join()
    Do ##class(OcuRush.Engine.Seat).Age(100)
    Do $$$AssertEquals(..Gate(tB, .tDue), "queued|1", "the waiter's request is answered with its place")
    Do $$$AssertEquals(..Gate(tSeated, .tDue), "seated|", "the player's request is answered seated")
    Do ##class(OcuRush.Engine.Seat).Age(100)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token passes the gate")
    Do $$$AssertEquals(tDue _ "|" _ ..Show(tSeated), "0|seated|", "the seat is 100 seconds idle, not 200: kept")
    Do $$$AssertEquals(..Show(tB), "queued|1", "and the waiter's place, stamped 100 seconds ago, is alive")
    Do ##class(OcuRush.Engine.Seat).Age(81)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token passes the gate again")
    Do $$$AssertEquals(..Show(tB), "none|", "the waiter's place of 181 seconds has ended")
    Do $$$AssertEquals(tDue _ "|" _ ..Show(tSeated), "0|seated|", "so the seat, alone, keeps the long limit")
}

/// A stored time that is later than now counts as expired: a seat and a place whose times lie in the future end at the next request.
Method TestATimeInTheFutureCountsAsExpired()
{
    Set tSeated = ..Seated()
    Do ##class(OcuRush.Engine.Seat).Age(-100000)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token passes the gate")
    Do $$$AssertEquals(..Show(tSeated), "none|", "the seat with a future time has ended")
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set tB = ..Join()
    Do ##class(OcuRush.Engine.Seat).Age(-100000)
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "a request with no token passes the gate again")
    Do $$$AssertEquals(..Show(tB), "none|", "a place with a future time has ended")
}

/// A header that is not a token is never looked up: the gate gives <b>none</b> and changes nothing.
Method TestAStringThatIsNotATokenChangesNothing()
{
    Do ..Seated()
    Set tB = ..Join()
    Set tBefore = ..GlobalText()
    Do $$$AssertEquals(..Gate("x", .tDue), "none|", "a short string is none")
    Do $$$AssertEquals(..Gate(tB _ "A", .tDue), "none|", "a 44-character string is none")
    Do $$$AssertEquals(..GlobalText(), tBefore, "the global is as it was")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Leave("x"), "leaving with a string that is not a token is fine")
    Do $$$AssertEquals(..GlobalText(), tBefore, "and changes nothing")
}

/// <b>Clear</b> empties the seat, the places, the index, the counter and the stamp of a failed handover.
Method TestClearEmptiesEverything()
{
    Do ..Seated()
    Do ..Join()
    Set ^OcuRush.Seat("retry") = ##class(OcuRush.Engine.Seat).Clock()
    Do $$$AssertEquals(..GlobalText() [ "retry", 1, "the stamp is in the global before the clear")
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do $$$AssertEquals(..GlobalText(), "", "nothing is left in the global")
    Do $$$AssertEquals($Data(^OcuRush.Seat("retry")), 0, "the stamp is gone")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Places(), 0, "no place waits")
}

/// With the seat empty and a place waiting, a handover is due with no stamp; with a stamp of now it is not due, still not due after 29 seconds, and due at 30 seconds, the stamp
/// being moved back by <b>Age</b>.
Method TestAFailedHandoversStampDelaysTheNextHandoverByThirtySeconds()
{
    Do ..Join()
    Do $$$AssertEquals(..Gate("", .tDue), "none|", "the gate is passed with no token")
    Do $$$AssertEquals(tDue, 1, "with no stamp the handover is due")
    Set ^OcuRush.Seat("retry") = ##class(OcuRush.Engine.Seat).Clock()
    Do ..Gate("", .tDue)
    Do $$$AssertEquals(tDue, 0, "with a stamp of now it is not due")
    Do ##class(OcuRush.Engine.Seat).Age(29)
    Do ..Gate("", .tDue)
    Do $$$AssertEquals(tDue, 0, "29 seconds later it is still not due")
    Do ##class(OcuRush.Engine.Seat).Age(1)
    Do ..Gate("", .tDue)
    Do $$$AssertEquals(tDue, 1, "at 30 seconds it is due")
}

/// A stamp later than now (the counter started again) counts as expired, like every other seat time: the handover is due.
Method TestAStampLaterThanNowCountsAsExpired()
{
    Do ..Join()
    Set ^OcuRush.Seat("retry") = ##class(OcuRush.Engine.Seat).Clock() + 1000
    Do ..Gate("", .tDue)
    Do $$$AssertEquals(tDue, 1, "the handover is due")
}

/// An admission removes the stamp of a failed handover.
Method TestAnAdmissionRemovesTheStamp()
{
    Set ^OcuRush.Seat("retry") = ##class(OcuRush.Engine.Seat).Clock()
    Do ..Seated()
    Do $$$AssertEquals($Data(^OcuRush.Seat("retry")), 0, "the admission removed the stamp")
}

/// <b>Join</b> of the engine's entry, with a handover step that throws after the place was stored, returns an error, leaves no place and no index entry, and the one failure row of the
/// join holds neither the token nor its hash.
Method TestAJoinWhoseHandoverStepThrowsLeavesNoPlaceAndNoToken()
{
    Set tMark = ##class(OcuRush.Engine.Log).LastId()
    Do ##class(OcuRush.Test.TurnHandOverDouble).Clear()
    Set tSC = ##class(OcuRush.Test.TurnHandOverDouble).Join("", .tReply)
    Set tToken = ##class(OcuRush.Test.TurnHandOverDouble).Seen()
    Do $$$AssertStatusNotOK(tSC, "the join returns an error")
    Do $$$AssertEquals(tReply.token, "", "the reply gives no token")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Valid(tToken), 1, "the failing step ran with a new token")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Places(), 0, "no place waits")
    Do $$$AssertEquals($Data(^OcuRush.Seat("token")), 0, "the token index is empty")
    Do $$$AssertEquals($Data(^OcuRush.Seat("queue")), 0, "the queue is empty")
    Set tRows = 0, tFound = 0
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Source, Code, Text, Subject FROM OcuRush_Engine.Log WHERE ID > ?", tMark)
    While tRS.%Next() {
        If (tRS.%Get("Source") = "OcuRush.Engine.Turn:join") && (tRS.%Get("Code") = "server-error") Set tRows = tRows + 1
        Set tAll = tRS.%Get("Source") _ "|" _ tRS.%Get("Code") _ "|" _ tRS.%Get("Text") _ "|" _ tRS.%Get("Subject")
        If (tAll [ tToken) || (tAll [ ##class(OcuRush.Engine.Seat).Hash(tToken)) Set tFound = 1
    }
    Do ##class(OcuRush.Engine.Log).RemoveAfter(tMark)
    Do ##class(OcuRush.Test.TurnHandOverDouble).Clear()
    Do $$$AssertEquals(tRows, 1, "the failure is one row of the join")
    Do $$$AssertEquals(tFound, 0, "no log row holds the token or its hash")
}

/// The defaults are 20, 180, 1800 and 120, the installer's step stores them, and a stored value overrides each.
Method TestTheLimitsAreTheDefaultsAndCanBeOverridden()
{
    Kill ^OcuRush.Config("queueCap"), ^OcuRush.Config("seatIdleWaitingSeconds"), ^OcuRush.Config("seatIdleSeconds"), ^OcuRush.Config("queueIdleSeconds")
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).QueueCap() _ "|" _ ##class(OcuRush.Engine.Config).SeatIdleWaiting() _ "|" _ ##class(OcuRush.Engine.Config).SeatIdleAlone() _ "|" _ ##class(OcuRush.Engine.Config).QueueIdle(), "20|180|1800|120", "the defaults")
    Do ##class(OcuRush.Engine.Config).StoreSeat("test")
    Do $$$AssertEquals(^OcuRush.Config("queueCap") _ "|" _ ^OcuRush.Config("seatIdleWaitingSeconds") _ "|" _ ^OcuRush.Config("seatIdleSeconds") _ "|" _ ^OcuRush.Config("queueIdleSeconds"), "20|180|1800|120", "the store step writes the defaults")
    Do ##class(OcuRush.Engine.Config).Put("seatIdleWaitingSeconds", 40)
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).SeatIdleWaiting(), 40, "a stored value is used")
    Set tSeated = ..Seated(), tB = ..Join()
    Do ##class(OcuRush.Engine.Seat).Age(41)
    Do $$$AssertEquals(..Gate(tB, .tDue), "queued|1", "the waiter polls")
    Do $$$AssertEquals(tDue _ "|" _ ..Show(tSeated), "1|none|", "with the limit at 40 the seat of 41 seconds ends")
}

/// A stored numeric config value that is out of range, not a whole number or empty is read as the accessor's default, and an in-range value as it is stored. Each key of
/// <class>OcuRush.Engine.Config</class> that holds a seat, log, cap or port number is tried at its low bound less one, its high bound plus one, "x", "1.5" and "", and at its low and its high bound.
/// The idle limits' low bounds are 15 (<b>queueIdleSeconds</b>) and 40 (<b>seatIdleWaitingSeconds</b>, <b>seatIdleSeconds</b>). The engine log gets one <b>notice</b> row with the code
/// <b>config-default-used</b> for each new value given (its subject the key, its text the value, the range and the default), none for a repeated read of the same value, none for a key with no stored value
/// and none for a read in range, which also clears the marker, so that the earlier bad value logs again after it.
/// The test saves and puts back <b>webPort</b> itself, removes its rows and the markers of its keys, and the case puts back the other eight, which <method>OcuRush.Engine.Config.StoreSeat</method> writes.
Method TestOutOfRangeConfigValuesFallBackToTheirDefaults()
{
    Set tRows = $ListBuild(
        $ListBuild("queueCap", "QueueCap", 1, 100, ##class(OcuRush.Engine.Config).#QUEUECAP),
        $ListBuild("seatIdleWaitingSeconds", "SeatIdleWaiting", 40, 3600, ##class(OcuRush.Engine.Config).#SEATIDLEWAITING),
        $ListBuild("seatIdleSeconds", "SeatIdleAlone", 40, 86400, ##class(OcuRush.Engine.Config).#SEATIDLEALONE),
        $ListBuild("queueIdleSeconds", "QueueIdle", 15, 3600, ##class(OcuRush.Engine.Config).#QUEUEIDLE),
        $ListBuild("seatActionIdleSeconds", "SeatActionIdle", 1, 3600, ##class(OcuRush.Engine.Config).#SEATACTIONIDLE),
        $ListBuild("seatNoticeSeconds", "SeatNotice", 1, 600, ##class(OcuRush.Engine.Config).#SEATNOTICE),
        $ListBuild("logKeptDays", "LogKeptDays", 1, 30, ##class(OcuRush.Engine.Config).#LOGKEPTDAYS),
        $ListBuild("publicCallCap", "PublicCallCap", 1, 100000, ##class(OcuRush.Engine.Config).#PUBLICCALLCAP),
        $ListBuild("webPort", "WebPort", 1, 65535, ##class(OcuRush.Product.Gateway).#PORT))
    Set tSaved = {}
    For tKey = "webPort" {
        If $Data(^OcuRush.Config(tKey)) Do tSaved.%Set(tKey, ^OcuRush.Config(tKey))
    }
    Set tMark = ##class(OcuRush.Engine.Log).LastId()
    Set tError = ""
    Try {
        For i = 1:1:$ListLength(tRows) {
            Set tRow = $List(tRows, i), tKey = $List(tRow, 1), tMethod = $List(tRow, 2), tLow = $List(tRow, 3), tHigh = $List(tRow, 4), tDefault = $List(tRow, 5)
            Kill ^OcuRush.Config(tKey)
            Do $$$AssertEquals($ClassMethod("OcuRush.Engine.Config", tMethod), tDefault, tKey _ " with no stored value reads its default " _ tDefault)
            Do $$$AssertEquals(..FallbackRows(tMark, tKey), 0, tKey _ " with no stored value logs nothing")
            Set tExpected = 0
            For tValue = (tLow - 1), (tHigh + 1), "x", "1.5", "" {
                Set ^OcuRush.Config(tKey) = tValue
                For tRead = 1:1:3 {
                    Do $$$AssertEquals($ClassMethod("OcuRush.Engine.Config", tMethod), tDefault, tKey _ " stored as '" _ tValue _ "' reads its default " _ tDefault)
                }
                Set tExpected = tExpected + 1
                Do $$$AssertEquals(..FallbackRows(tMark, tKey), tExpected, tKey _ " stored as '" _ tValue _ "': one row for the new value, none for the repeated reads")
            }
            Set tLast = ..LastFallback(tMark, tKey)
            Do $$$AssertEquals($List(tLast, 1) _ "|" _ $List(tLast, 2) _ "|" _ $List(tLast, 3) _ "|" _ $List(tLast, 4), "notice|OcuRush.Engine.Config:Whole|config-default-used|" _ tKey, tKey _ "'s row is a notice with the source, the code and the key as its subject")
            Do $$$AssertTrue(($List(tLast, 5) [ tKey) && ($List(tLast, 5) [ (tLow _ " to " _ tHigh)) && ($List(tLast, 5) [ ("default " _ tDefault)), tKey _ "'s text names the key, the range and the default: " _ $List(tLast, 5))
            Set ^OcuRush.Config(tKey) = "x"
            Do $$$AssertEquals($ClassMethod("OcuRush.Engine.Config", tMethod), tDefault, tKey _ " stored as 'x' reads its default")
            Do $$$AssertEquals(..FallbackRows(tMark, tKey), tExpected + 1, tKey _ " stored as 'x' after '': one row, so the marker holds 'x' before the reads in range")
            Do $$$AssertTrue($List(..LastFallback(tMark, tKey), 5) [ ($Char(34) _ "x" _ $Char(34)), tKey _ "'s row names the value given, " _ $Char(34) _ "x" _ $Char(34))
            Set tBefore = ..FallbackRows(tMark, tKey)
            For tValue = tLow, tHigh {
                Set ^OcuRush.Config(tKey) = tValue
                Do $$$AssertEquals($ClassMethod("OcuRush.Engine.Config", tMethod), tValue, tKey _ " stored as " _ tValue _ ", inside its range, is read as stored")
                Do $$$AssertEquals(..FallbackRows(tMark, tKey) _ "|" _ $Data(^OcuRush.Config(tKey, "logged")), tBefore _ "|0", tKey _ " in range at " _ tValue _ " logs nothing and clears the marker")
            }
            Set ^OcuRush.Config(tKey) = "x"
            Do $$$AssertEquals($ClassMethod("OcuRush.Engine.Config", tMethod), tDefault, tKey _ " stored as 'x' again reads its default")
            Do $$$AssertEquals(..FallbackRows(tMark, tKey), tBefore + 1, tKey _ ": the earlier bad value 'x', which the marker held, logs again after a read in range")
            Kill ^OcuRush.Config(tKey)
            Set ^OcuRush.Config(tKey) = "x"
            Do $$$AssertEquals($ClassMethod("OcuRush.Engine.Config", tMethod), tDefault, tKey _ " stored as 'x' after a kill of the key reads its default")
            Do $$$AssertEquals(..FallbackRows(tMark, tKey), tBefore + 2, tKey _ ": a kill of the key cleared its marker, so the same value 'x' logs again")
            Kill ^OcuRush.Config(tKey)
        }
        Do ..LowBounds(tMark)
    } Catch ex {
        Set tError = ex.DisplayString()
    }
    Do ##class(OcuRush.Engine.Log).RemoveAfter(tMark)
    For tKey = "webPort" {
        Kill ^OcuRush.Config(tKey)
        If tSaved.%IsDefined(tKey) Set ^OcuRush.Config(tKey) = tSaved.%Get(tKey)
    }
    Do $$$AssertEquals(tError, "", "no error")
}

/// An empty stored value, or one that is not a whole number, is a value given even when it is the first bad value of a key that has no marker: it reads the default and the engine log gets one
/// row for it, none for the repeated reads, and a key with no stored value logs nothing. A second, different bad value logs one more row. The test removes its rows and the markers of its key.
Method TestAnEmptyOrNonNumericFirstValueIsLoggedOnce()
{
    Set tKey = "queueCap"
    Set tDefault = ##class(OcuRush.Engine.Config).#QUEUECAP
    Set tMark = ##class(OcuRush.Engine.Log).LastId()
    Set tError = ""
    Try {
        For tValue = "", "x", "1.5" {
            Kill ^OcuRush.Config(tKey)
            Set tBefore = ..FallbackRows(tMark, tKey)
            Do $$$AssertEquals(##class(OcuRush.Engine.Config).QueueCap(), tDefault, "queueCap with no stored value reads its default")
            Do $$$AssertEquals(..FallbackRows(tMark, tKey), tBefore, "and a key with no stored value logs nothing, after a kill of '" _ tValue _ "' as well")
            Set ^OcuRush.Config(tKey) = tValue
            For tRead = 1:1:3 {
                Do $$$AssertEquals(##class(OcuRush.Engine.Config).QueueCap(), tDefault, "queueCap stored as '" _ tValue _ "' as its first bad value reads its default")
            }
            Do $$$AssertEquals(..FallbackRows(tMark, tKey), tBefore + 1, "queueCap stored as '" _ tValue _ "' as its first bad value: one row, none for the repeated reads")
            Set tOther = $Select(tValue = "x": "y", 1: "x")
            Set ^OcuRush.Config(tKey) = tOther
            Do $$$AssertEquals(##class(OcuRush.Engine.Config).QueueCap(), tDefault, "queueCap stored as the different bad value '" _ tOther _ "' reads its default")
            Do $$$AssertEquals(..FallbackRows(tMark, tKey), tBefore + 2, "and the different bad value logs one more row")
        }
    } Catch ex {
        Set tError = ex.DisplayString()
    }
    Do ##class(OcuRush.Engine.Log).RemoveAfter(tMark)
    Kill ^OcuRush.Config(tKey)
    Do $$$AssertEquals(tError, "", "no error")
}

/// The three raised low bounds: 14 seconds for <b>queueIdleSeconds</b> and 39 for <b>seatIdleWaitingSeconds</b> and <b>seatIdleSeconds</b> read their defaults (120, 180, 1800) and log one row each;
/// 15, 40 and 40 are read as stored.
Method LowBounds(mark As %Integer)
{
    Set tCases = $ListBuild(
        $ListBuild("queueIdleSeconds", "QueueIdle", 14, 15, 120),
        $ListBuild("seatIdleWaitingSeconds", "SeatIdleWaiting", 39, 40, 180),
        $ListBuild("seatIdleSeconds", "SeatIdleAlone", 39, 40, 1800))
    For i = 1:1:$ListLength(tCases) {
        Set tCase = $List(tCases, i), tKey = $List(tCase, 1), tMethod = $List(tCase, 2)
        Kill ^OcuRush.Config(tKey)
        Set tBefore = ..FallbackRows(mark, tKey)
        Set ^OcuRush.Config(tKey) = $List(tCase, 3)
        Do $$$AssertEquals($ClassMethod("OcuRush.Engine.Config", tMethod), $List(tCase, 5), tKey _ " stored as " _ $List(tCase, 3) _ " reads its default " _ $List(tCase, 5))
        Do $$$AssertEquals(..FallbackRows(mark, tKey), tBefore + 1, tKey _ " stored as " _ $List(tCase, 3) _ " logs one row")
        Set ^OcuRush.Config(tKey) = $List(tCase, 4)
        Do $$$AssertEquals($ClassMethod("OcuRush.Engine.Config", tMethod), $List(tCase, 4), tKey _ " stored as " _ $List(tCase, 4) _ " is read as stored")
        Kill ^OcuRush.Config(tKey)
    }
}

/// The number of <b>config-default-used</b> rows for <var>key</var> with an id above <var>mark</var>.
ClassMethod FallbackRows(mark As %Integer, key As %String) As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Engine.Log WHERE ID > ? AND Code = ? AND Subject = ?", mark, "config-default-used", key)
    Return $Select(tRS.%Next(): +tRS.%GetData(1), 1: 0)
}

/// The latest <b>config-default-used</b> row for <var>key</var> above <var>mark</var> as a list of kind, source, code, subject and text.
ClassMethod LastFallback(mark As %Integer, key As %String) As %List
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 Kind, Source, Code, Subject, Text FROM OcuRush_Engine.Log WHERE ID > ? AND Code = ? AND Subject = ? ORDER BY ID DESC", mark, "config-default-used", key)
    If 'tRS.%Next() Return $ListBuild("", "", "", "", "")
    Return $ListBuild(tRS.%GetData(1), tRS.%GetData(2), tRS.%GetData(3), tRS.%GetData(4), tRS.%GetData(5))
}

/// The queue view is the season's start with nothing of the game: the seat as given, the active season at day 0 on its day-0 date, the phase <b>queue</b>, no scenes and
/// nothing else, also on an instance that stores a dashboard link, and its code reads no table of the game's store.
Method TestTheQueueViewHoldsNothingOfTheGame()
{
    Set tSeat = {"status": "queued", "position": 3}
    Set tLink = ##class(OcuRush.Engine.Config).DashboardLink()
    Do ##class(OcuRush.Engine.Config).StoreDashboard("local", "/a/link")
    Set tSC = ##class(OcuRush.Engine.Seat).QueueView(tSeat, .tState)
    Do ##class(OcuRush.Engine.Config).Put("dashboardLink", tLink)
    Do $$$AssertStatusOK(tSC, "the view is made")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the active season is read")
    Do $$$AssertEquals(tState.seat.%ToJSON(), tSeat.%ToJSON(), "its seat is the one given")
    Do $$$AssertEquals(tState.game.%ToJSON(), {"season": (##class(OcuRush.Season.Active).Id()), "day": 0, "date": (tSeason.dayZero), "phase": "queue"}.%ToJSON(), "its game is the season at day 0 in the phase queue")
    Do $$$AssertEquals(tState.scenes.%Size(), 0, "it has no scene")
    For tKey = "board", "result", "weather", "overnight", "dashboard" {
        Do $$$AssertEquals(tState.%GetTypeOf(tKey), "null", tKey _ " is null")
    }
    Set tKeys = ""
    Set tIter = tState.%GetIterator()
    While tIter.%GetNext(.tName) {
        Set tKeys = tKeys _ "," _ tName
    }
    Do $$$AssertEquals(tKeys, ",seat,game,scenes,board,result,weather,overnight,dashboard,teaser", "it has exactly the keys of the state")
    Do $$$AssertEquals(tState.%GetTypeOf("teaser"), $Select(##class(OcuRush.Engine.Config).TeaserLink() = "": "null", 1: "string"), "its teaser is the install's link, or null")
    Set tCode = ##class(%Dictionary.MethodDefinition).%OpenId("OcuRush.Engine.Seat||QueueView").Implementation
    Set tText = ""
    While 'tCode.AtEnd {
        Set tText = tText _ tCode.ReadLine()
    }
    Do $$$AssertEquals(tText [ "OcuRush.Store", 0, "the view's code names no class of the store")
}

/// Moves the clock of the seat and the place by <var>seconds</var>, in steps of at most 100 seconds, and after each step has the waiter poll and the holder send a heartbeat (a request with
/// no game action), so that the place and the seat stay alive under their own limits while the holder makes no game action.
Method Pass(seated As %String, waiter As %String, seconds As %Integer)
{
    While seconds > 0 {
        Set tStep = $Select(seconds > 100: 100, 1: seconds)
        Do ##class(OcuRush.Engine.Seat).Age(tStep)
        Set seconds = seconds - tStep
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Gate(waiter, .tW, .tDue), "the waiter polls")
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Gate(seated, .tS, .tDue, 0), "the holder sends a heartbeat")
    }
}

/// Brings the holder to the start of the idle notice: 299 seconds of heartbeats, then 2 seconds, and the holder's next request carries the notice with 60 seconds.
Method Begin(seated As %String, waiter As %String)
{
    Do ..Pass(seated, waiter, 299)
    Do ##class(OcuRush.Engine.Seat).Age(2)
    Do $$$AssertEquals(..Notice(seated), 60, "the notice begins with 60 seconds")
}

/// The idle notice of the holder's request, as <b>passesIn</b> or <b>none</b>, after the gate for <var>token</var> with <var>action</var> (1 for a game action).
Method Notice(token As %String, action As %Boolean = 0) As %String
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Gate(token, .tView, .tDue, action), "the gate is passed")
    Return $Select(tView.status '= "seated": "not-seated", $IsObject(tView.idleNotice): tView.idleNotice.passesIn, 1: "none")
}

/// While a place waits, a holder who sends only heartbeats is given the idle notice at 300 seconds without a game action and not at 299: the next request answers
/// <b>{passesIn: 60}</b> and the seat is still the holder's.
Method TestTheNoticeComesAfterFiveMinutesWithoutAGameActionWhileSomeoneWaits()
{
    Set tSeated = ..Seated(), tB = ..Join()
    Do ..Pass(tSeated, tB, 299)
    Do $$$AssertEquals(..Notice(tSeated), "none", "at 299 seconds there is no notice")
    Do ##class(OcuRush.Engine.Seat).Age(2)
    Do $$$AssertEquals(..Notice(tSeated), 60, "at 301 seconds the next request carries the notice with 60 seconds")
    Do $$$AssertEquals(..Show(tSeated), "seated|", "and the holder still has the seat")
    Do ##class(OcuRush.Engine.Seat).Age(10)
    Do $$$AssertEquals(..Notice(tSeated), 50, "the notice counts down from the request that began it")
}

/// With nobody waiting there is no notice and no pass, whatever the time since the last game action: 1,000 seconds of heartbeats, then the same with a waiter who leaves.
Method TestAloneThereIsNoNoticeAndNoPass()
{
    Set tSeated = ..Seated()
    For i = 1:1:10 {
        Do ##class(OcuRush.Engine.Seat).Age(100)
        Do $$$AssertEquals(..Notice(tSeated), "none", "no notice alone after " _ (i * 100) _ " seconds")
    }
    Do $$$AssertEquals(..Show(tSeated), "seated|", "and the seat is kept")
}

/// A game action clears the notice and starts the 300 seconds again: after it, the notice is absent at 299 seconds and back at 301; the waiter's leaving also clears it.
Method TestAGameActionClearsTheNoticeAndTheQueueEmptyingDoesToo()
{
    Set tSeated = ..Seated(), tB = ..Join()
    Do ..Begin(tSeated, tB)
    Do ##class(OcuRush.Engine.Seat).Age(30)
    Do $$$AssertEquals(..Gate(tB, .tDue), "queued|1", "the waiter polls")
    Do $$$AssertEquals(..Notice(tSeated, 1), "none", "a game action clears it")
    Do ..Pass(tSeated, tB, 299)
    Do $$$AssertEquals(..Notice(tSeated), "none", "299 seconds after the action there is none")
    Do ##class(OcuRush.Engine.Seat).Age(2)
    Do $$$AssertEquals(..Notice(tSeated), 60, "301 seconds after it the notice is back")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Leave(tB), "the waiter leaves")
    Do $$$AssertEquals(..Notice(tSeated), "none", "with nobody waiting the notice is cleared")
    Do $$$AssertEquals(..Show(tSeated), "seated|", "and the holder keeps the seat")
}

/// The 300 seconds count only while a place waits: a holder alone for 400 seconds without a game action, then joined by a waiter, is given no notice until 300 seconds after the join; and when
/// the queue empties during a notice, the clock starts again, so the next waiter's arrival brings no notice at once.
Method TestTheGameActionClockCountsOnlyWhileSomeoneWaits()
{
    Set tSeated = ..Seated()
    For i = 1:1:4 {
        Do ##class(OcuRush.Engine.Seat).Age(100)
        Do $$$AssertEquals(..Notice(tSeated), "none", "alone after " _ (i * 100) _ " seconds without a game action")
    }
    Set tB = ..Join()
    Do $$$AssertEquals(..Notice(tSeated), "none", "a waiter joins: the holder's next request carries no notice")
    Do ..Pass(tSeated, tB, 299)
    Do $$$AssertEquals(..Notice(tSeated), "none", "299 seconds after the join there is none")
    Do ##class(OcuRush.Engine.Seat).Age(2)
    Do $$$AssertEquals(..Notice(tSeated), 60, "301 seconds after the join the notice comes")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Seat).Leave(tB), "the waiter leaves")
    Do $$$AssertEquals(..Notice(tSeated), "none", "the queue is empty: the notice is cleared")
    Set tC = ..Join()
    Do $$$AssertEquals(..Notice(tSeated), "none", "the next waiter's arrival brings no notice: the clock started again")
    Do ..Pass(tSeated, tC, 299)
    Do $$$AssertEquals(..Notice(tSeated), "none", "nor 299 seconds later")
    Do $$$AssertEquals(..Show(tSeated), "seated|", "and the holder keeps the seat")
}

/// The seat passes 60 seconds after the notice began and not before: kept at 59 seconds, and ended by any request at 61, with a handover due for the waiter.
Method TestTheSeatPassesSixtySecondsAfterTheNoticeAndNotBefore()
{
    Set tSeated = ..Seated(), tB = ..Join()
    Do ..Begin(tSeated, tB)
    Do ##class(OcuRush.Engine.Seat).Age(59)
    Do $$$AssertEquals(..Gate(tB, .tDue), "queued|1", "the waiter polls at 59 seconds")
    Do $$$AssertEquals(tDue _ "|" _ ..Show(tSeated), "0|seated|", "at 59 seconds the seat is kept and no handover is due")
    Do ##class(OcuRush.Engine.Seat).Age(2)
    Do $$$AssertEquals(..Gate(tB, .tDue), "queued|1", "the waiter polls at 61 seconds")
    Do $$$AssertEquals(tDue _ "|" _ ..Show(tSeated), "1|none|", "at 61 seconds the seat has passed and a handover is due")
}

/// Heartbeats and state reads (requests that are no game action) never clear the notice: ten of them, 5 seconds apart, leave it running and counting down.
Method TestHeartbeatsAndStateReadsNeverClearTheNotice()
{
    Set tSeated = ..Seated(), tB = ..Join()
    Do ..Begin(tSeated, tB)
    For i = 1:1:10 {
        Do ##class(OcuRush.Engine.Seat).Age(4)
        Do $$$AssertEquals(..Notice(tSeated), 60 - (i * 4), "a request that is no game action leaves the notice running: " _ (i * 4) _ " seconds in")
    }
}

/// The seat and queue that <method>OcuRush.Engine.Seat.Status</method> (the health route's reading) reports, as <b>seat|queue</b>.
ClassMethod Status() As %String
{
    Set tStatus = ##class(OcuRush.Engine.Seat).Status()
    Return tStatus.seat _ "|" _ tStatus.queue
}

/// <method>OcuRush.Engine.Seat.Status</method> judges the seat by the idle rules and the places by their limit, and writes nothing: free with nobody there; taken alone until 1,800 seconds without
/// activity and free after; free after 180 seconds without activity while a live place waits; a place that has not been seen for more than 120 seconds is not counted, so the longer alone limit
/// applies; free once the notice's 60 seconds have run, while the seat's own row is still there.
Method TestTheStatusFollowsTheIdleRulesAndWritesNothing()
{
    Do $$$AssertEquals(..Status(), "free|0", "nobody there")
    Set tSeated = ..Seated()
    Do $$$AssertEquals(..Status(), "taken|0", "a holder alone")
    Do ##class(OcuRush.Engine.Seat).Age(1799)
    Do $$$AssertEquals(..Status(), "taken|0", "alone at 1799 seconds")
    Do ##class(OcuRush.Engine.Seat).Age(2)
    Do $$$AssertEquals(..Status(), "free|0", "alone at 1801 seconds")
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set tSeated = ..Seated(), tB = ..Join()
    Do ##class(OcuRush.Engine.Seat).Age(100)
    Do $$$AssertEquals(..Gate(tB, .tDue), "queued|1", "the waiter polls")
    Do $$$AssertEquals(..Status(), "taken|1", "a live place and a seat idle for 100 seconds")
    Do ##class(OcuRush.Engine.Seat).Age(90)
    Do $$$AssertEquals(..Status(), "free|1", "with a live place the seat is free after 180 seconds without activity")
    Do $$$AssertEquals(..Show(tSeated), "seated|", "the reading wrote nothing: the seat's row is still there")
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set tSeated = ..Seated(), tB = ..Join()
    Do ##class(OcuRush.Engine.Seat).Age(130)
    Do $$$AssertEquals(..Status(), "taken|0", "a place not seen for 130 seconds is not counted, and the longer limit applies")
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set tSeated = ..Seated(), tB = ..Join()
    Do ..Begin(tSeated, tB)
    Do ##class(OcuRush.Engine.Seat).Age(59)
    Do $$$AssertEquals(..Gate(tB, .tDue), "queued|1", "the waiter polls at 59 seconds")
    Do $$$AssertEquals(..Status(), "taken|1", "59 seconds into the notice")
    Do ##class(OcuRush.Engine.Seat).Age(2)
    Do $$$AssertEquals(..Gate(tB, .tDue), "queued|1", "the waiter polls at 61 seconds")
    Do $$$AssertEquals(..Status(), "free|1", "61 seconds into the notice")
}

/// The seat's clock is the elapsed-time counter of <method>OcuRush.Engine.Seat.Now</method>: a reading of <method>OcuRush.Engine.Seat.Clock</method> is not before an earlier reading of
/// <method>OcuRush.Engine.Seat.Now</method> and within a few seconds of it.
Method TestTheSeatClockIsTheNowCounter()
{
    Set tFirst = $ClassMethod("OcuRush.Engine.Seat", "Now")
    Set tSecond = ##class(OcuRush.Engine.Seat).Clock()
    Do $$$AssertTrue((tSecond >= tFirst) && (tSecond - tFirst < 5), "the clock reads the counter of Now")
}

}
