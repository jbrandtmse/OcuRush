/// Pins the seat, the queue and the token over real HTTP as the unprivileged web user (AD-10, AD-13; <class>OcuRush.Engine.Seat</class>,
/// <class>OcuRush.Engine.Turn</class> and <class>OcuRush.Api.Game</class>): the first visitor is seated with a 43-character token after a new game, a second
/// visitor is queued at 1 and is refused the three routes that change the game with 423 and its place, the queue view of a visitor without the seat
/// holds nothing of the game being played and is never answered busy, the 21st visitor is answered 503, joining again with a live token changes
/// nothing, a header that is not a token counts as none, giving up with a token that holds nothing is answered 200 <b>none</b>, the lots route stays public,
/// no answer carries a cross-origin header or a cookie, and no token or hash appears in any answer but the one that gives the token, in the engine log or in the call log.
/// The case holds the seat of the visitor <b>A</b> (<property>SeatToken</property>); every other visitor is made here with <method>Visitor</method>.
Class OcuRush.Test.Seat Extends OcuRush.Test.ApiCase
{

/// The words of the 423 answer.
Parameter NOTSEATED = "{""code"":""not-seated"",""message"":""You do not have the seat. Join the game to play.""";

/// The words of the 503 answer.
Parameter QUEUEFULL = "{""error"":{""code"":""queue-full"",""message"":""The queue is full. Try again later.""}}";

/// <b>POST /seat</b> with no token: <var>token</var> returns the new token ("" when none came), <var>status</var> the HTTP status; returns the answer.
Method Visitor(Output token As %String, Output status As %Integer) As %DynamicObject
{
    Set status = ..Post("/seat", .tBody, , , , "")
    Set token = $Select($IsObject(tBody): tBody.%Get("token"), 1: "")
    Return tBody
}

/// The visitor of <var>token</var> as <b>status|position</b> from <b>GET /state</b>.
Method SeatOf(token As %String) As %String
{
    Set tStatus = ..Get("/state", .tBody, , token)
    If (tStatus '= 200) || '$IsObject(tBody) || '$IsObject(tBody.%Get("seat")) Return tStatus
    Return tBody.seat.status _ "|" _ tBody.seat.position
}

/// The first visitor of an empty seat gets a token of 43 characters of the url-safe alphabet and the seat, after a new game (the run is one higher and the game is at day 0), and the
/// seat's global holds its hash and not the token. A second <b>POST /seat</b> with that token changes nothing.
Method TestTheFirstVisitorIsSeatedAfterANewGame()
{
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do ..ForgetSeat()
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tBody = ..Visitor(.tToken, .tStatus)
    Do $$$AssertEquals(tStatus, 200, "the join is answered 200")
    Do $$$AssertEquals(tBody.seat.status _ "|" _ tBody.seat.position, "seated|", "the visitor is seated, with no position")
    Do $$$AssertEquals($Length(tToken) _ "|" _ ##class(OcuRush.Engine.Seat).Valid(tToken), "43|1", "the token has 43 characters of the token alphabet")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "a new game was started before the seat was given")
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Do $$$AssertEquals(tGame.Status _ "|" _ tGame.Day, "ready|0", "the game is ready at day 0")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).View(tToken).status, "seated", "the store holds the seat for that token")
    Do $$$AssertEquals(..SeatOf(tToken), "seated|", "its state read is seated")
    Do $$$AssertEquals(..Post("/seat", .tAgain, , , , tToken), 200, "joining again with the token is answered 200")
    Do $$$AssertEquals(tAgain.%IsDefined("token") _ "|" _ tAgain.seat.status, "0|seated", "with no new token and the same seat")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).Run(), tRun + 1, "and no second new game")
}

/// A second visitor is queued at 1: its token is another, it has no game (the queue view), and its three requests that change the game (new game, advance and a choice)
/// are answered 423 <b>not-seated</b> with the words and <b>position</b> 1 and run nothing; the seated visitor's game is untouched.
Method TestASecondVisitorIsQueuedAndRefusedTheThreeRoutes()
{
    Set tState = ..State()
    Set tBody = ..Visitor(.tB, .tStatus)
    Do $$$AssertEquals(tStatus _ "|" _ tBody.seat.status _ "|" _ tBody.seat.position, "200|queued|1", "the second visitor is queued at 1")
    Do $$$AssertNotEquals(tB, ..SeatToken, "with a token of its own")
    Set tRefused = ""
    For tPath = "/game", "/day/advance", "/scenes/OCR-1-D1-expiry-1/choice" {
        Set tStatus = ..Post(tPath, .tAnswer, , $Select(tPath [ "choice": "{""option"":""x""}", 1: ""), , tB)
        Do $$$AssertEquals(tStatus, 423, "POST " _ tPath _ " is answered 423")
        Do $$$AssertEquals($Extract(tAnswer.error.%ToJSON(), 1, $Length(..#NOTSEATED)), ..#NOTSEATED, "with not-seated and its words")
        Do $$$AssertEquals(tAnswer.error.position, 1, "and the place 1")
    }
    Do $$$AssertEquals(..State(), tState, "nothing ran: the run, the game and the scenes are unchanged")
    Do $$$AssertEquals(..SeatOf(..SeatToken), "seated|", "the seated visitor is still seated")
    Do $$$AssertEquals(..SeatOf(tB), "queued|1", "and the second is still at 1")
}

/// The queue view while the seated game is at day 1: a visitor who does not hold the seat reads the queue phase, day 0, no scene and no board, result, weather or overnight,
/// and nothing of the seated game (none of its event ids); it fits the shape file and says the visitor's place. The seated visitor reads the day and is seated.
Method TestTheQueueViewHoldsNothingOfTheSeatedGame()
{
    Do ..AdvanceDay(.tAdvance)
    Do ..Visitor(.tB)
    Do ..Visitor(.tC)
    Set tSeated = ..Read(.tOwn)
    Do $$$AssertEquals(tOwn.game.day _ "|" _ tOwn.seat.status, "1|seated", "the seated visitor reads day 1 and is seated")
    Set tStatus = ..Get("/state", .tView, , tC)
    Do $$$AssertEquals(tStatus, 200, "a queued visitor's read is answered 200")
    Do ..AssertFits(tView)
    Do $$$AssertEquals(tView.game.phase _ "|" _ tView.game.day _ "|" _ tView.scenes.%Size(), "queue|0|0", "its phase is queue at day 0 with no scene")
    Do $$$AssertEquals(tView.seat.status _ "|" _ tView.seat.position, "queued|2", "and it is queued at 2")
    Do $$$AssertEquals(tView.game.season _ "|" _ tView.game.date, tOwn.game.season _ "|" _ ..DayZero(), "the season is the active one and the date is its day-0 date")
    For tKey = "board", "result", "weather", "overnight" {
        Do $$$AssertEquals(tView.%GetTypeOf(tKey), "null", tKey _ " is null")
    }
    Do $$$AssertEquals(tView.%ToJSON() [ "OCR-", 0, "no id of the seated game is in the queue view")
    Do $$$AssertEquals(tOwn.%ToJSON() [ "OCR-", 1, "while the seated visitor's state holds the day's ids")
    Set tNone = ..Get("/state", .tNoToken, , "")
    Do $$$AssertEquals(tNone _ "|" _ tNoToken.game.phase _ "|" _ tNoToken.seat.status _ "|" _ tNoToken.seat.position, "200|queue|none|", "a read with no token is the queue view with status none")
}

/// The day-0 date of the active season, for comparing the queue view.
ClassMethod DayZero() As %String
{
    Do ##class(OcuRush.Season.Active).Copy(.tSeason)
    Return tSeason.dayZero
}

/// While another process holds the turn, a visitor without the seat reads the queue view at once (200, it waits for nothing and is never answered busy), and the seated
/// visitor's read waits and is answered 409 busy.
Method TestTheQueueViewNeverWaitsForTheTurn()
{
    Do ..Visitor(.tB)
    Do $$$AssertStatusOK(##class(OcuRush.Test.WorldLock).StartHolder("OcuRush.Engine.TurnLock"), "another process holds the turn")
    If $Get(^OcuRush.Test.WorldLock) '= "held" Return
    Set tStatus = ..Get("/state", .tView, .tMs, tB)
    Do $$$AssertEquals(tStatus _ "|" _ tView.game.phase, "200|queue", "the queued visitor's read is the queue view")
    Do $$$AssertTrue(tMs < 2000, "answered without waiting for the turn: " _ tMs _ " ms")
    Set tStatus = ..Get("/state", .tOwn, .tMs)
    Do $$$AssertEquals(tStatus _ "|" _ tOwn.error.code, "409|busy", "the seated visitor's read waits and is answered busy")
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
}

/// The 21st visitor to wait is answered 503 <b>queue-full</b> with its words and holds no place; the 20 places are in order; a place that leaves lets another in.
Method TestTheTwentyFirstVisitorIsRefused()
{
    Set tFirst = "", tLast = ""
    For i = 1:1:20 {
        Set tBody = ..Visitor(.tToken, .tStatus)
        If (tStatus '= 200) || (tBody.seat.position '= i) Do $$$AssertEquals(tStatus _ "|" _ tBody.seat.position, "200|" _ i, "visitor " _ i _ " is queued at " _ i)
        If i = 1 Set tFirst = tToken
        Set tLast = tToken
    }
    Set tStatus = ..Post("/seat", .tFull, , , , "")
    Do $$$AssertEquals(tStatus, 503, "the 21st is answered 503")
    Do $$$AssertEquals(tFull.%ToJSON(), ..#QUEUEFULL, "with queue-full and its words")
    Do $$$AssertEquals(tFull.%IsDefined("token"), 0, "and no token")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Places(), 20, "no 21st place was made")
    Do $$$AssertEquals(..SeatOf(tLast), "queued|20", "the 20th is at 20")
    Do $$$AssertEquals(..Request("DELETE", ..#API _ "/seat", .tLeft, , , , tFirst), 200, "the first leaves")
    Do $$$AssertEquals(..SeatOf(tLast), "queued|19", "the 20th moves up to 19")
    Do ..Visitor(.tNew, .tStatus)
    Do $$$AssertEquals(tStatus _ "|" _ ..SeatOf(tNew), "200|queued|20", "and a new visitor is queued at 20")
}

/// Joining again with the token of a seat or of a place answers that seat or place and makes no token and no entry; a token that has ended joins as a new visitor.
Method TestJoiningAgainWithALiveTokenChangesNothing()
{
    Set tBody = ..Visitor(.tB)
    Do $$$AssertEquals(..Post("/seat", .tOwn, , , , ..SeatToken), 200, "the seated visitor joins again")
    Do $$$AssertEquals(tOwn.%IsDefined("token") _ "|" _ tOwn.seat.status, "0|seated", "it is answered seated with no token")
    Do $$$AssertEquals(..Post("/seat", .tQueued, , , , tB), 200, "the queued visitor joins again")
    Do $$$AssertEquals(tQueued.%IsDefined("token") _ "|" _ tQueued.seat.status _ "|" _ tQueued.seat.position, "0|queued|1", "it is answered queued at 1 with no token")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Places(), 1, "only one place exists")
    Do $$$AssertEquals(..Request("DELETE", ..#API _ "/seat", .tGone, , , , tB), 200, "the queued visitor leaves")
    Do $$$AssertEquals(..Post("/seat", .tAgain, , , , tB), 200, "and joins again with the same token")
    Do $$$AssertEquals(tAgain.%IsDefined("token") _ "|" _ tAgain.seat.status _ "|" _ tAgain.seat.position, "1|queued|1", "it is a new visitor: a new token and a place at 1")
    Do $$$AssertNotEquals(tAgain.token, tB, "and the token is not the ended one")
}

/// A header that is not a token (short, 44 characters, a character outside the alphabet) counts as no token and is never looked up: a request that changes the game is answered 423
/// with a null position, a state read is the queue view with status none, and a give-up with a token that is valid but unknown, with a bad one or with none is answered 200 <b>none</b>.
Method TestAHeaderThatIsNotATokenCountsAsNoToken()
{
    Set tState = ..State()
    Set tOther = ##class(OcuRush.Engine.Seat).NewToken()
    For tHeader = "x", ..SeatToken _ "A", $Extract(..SeatToken, 1, 42) _ "=", $Extract(..SeatToken, 1, 42) _ "+" {
        Set tStatus = ..Post("/day/advance", .tAnswer, , , , tHeader)
        Do $$$AssertEquals(tStatus _ "|" _ tAnswer.error.code _ "|" _ tAnswer.error.%GetTypeOf("position"), "423|not-seated|null", "a bad header on an advance is 423 with a null position")
        Do $$$AssertEquals(..SeatOf(tHeader), "none|", "and its state read is the queue view of a visitor with no place")
    }
    Do $$$AssertEquals(..Post("/day/advance", .tAnswer, , , , tOther), 423, "a valid token that names nothing is refused too")
    Do $$$AssertEquals(tAnswer.error.%GetTypeOf("position"), "null", "with a null position")
    For tHeader = "", "x", tOther {
        Set tStatus = ..Request("DELETE", ..#API _ "/seat", .tGone, , , , tHeader)
        Do $$$AssertEquals(tStatus _ "|" _ tGone.seat.status _ "|" _ tGone.seat.position, "200|none|", "a give-up with '" _ $Length(tHeader) _ "' characters is answered 200 none")
    }
    Do $$$AssertEquals(..State(), tState, "nothing changed")
    Do $$$AssertEquals(..SeatOf(..SeatToken), "seated|", "and the seated visitor is still seated")
}

/// The seated visitor's <b>DELETE /seat</b> is answered 200 <b>none</b> and the seat is free; a queued visitor's is answered the same and leaves the queue.
Method TestGivingUpAnsweredNone()
{
    Do ..Visitor(.tB)
    Do ..Visitor(.tC)
    Do $$$AssertEquals(..Request("DELETE", ..#API _ "/seat", .tGone, , , , tB), 200, "the first waiter leaves")
    Do $$$AssertEquals(tGone.seat.status _ "|" _ tGone.seat.position, "none|", "it is answered none")
    Do $$$AssertEquals(..SeatOf(tC), "queued|1", "the other moves up")
    Do $$$AssertEquals(..Request("DELETE", ..#API _ "/seat", .tGone, , , , ..SeatToken), 200, "the seated visitor gives up")
    Do $$$AssertEquals(tGone.seat.status _ "|" _ tGone.seat.position, "none|", "it is answered none")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).View(tC).status, "seated", "and the waiter was handed the seat before the answer")
    Do $$$AssertEquals(..SeatOf(tC), "seated|", "and reads the game as the seated visitor")
    Do $$$AssertEquals(..SeatOf(..SeatToken), "none|", "the one who gave up holds nothing")
}

/// <b>GET /lots/next/PART010</b> and <b>GET /health</b> need no seat and read none: they are answered 200 with no token, with the seat's token, with a waiting visitor's token and
/// with a bad header, and they do not count as activity (the stored times of the seat and of the place do not move).
Method TestTheLotsAndHealthRoutesStayPublic()
{
    Do ..Visitor(.tB)
    Set tBefore = $Get(^OcuRush.Seat("seat")) _ "|" _ $Get(^OcuRush.Seat("queue", +$Order(^OcuRush.Seat("queue", ""))))
    For tHeader = "", ..SeatToken, tB, "x" {
        Do $$$AssertEquals(..Get("/lots/next/PART010", .tLot, , tHeader), 200, "the next lot is answered 200 for a header of " _ $Length(tHeader) _ " characters")
        Do $$$AssertEquals($Select($IsObject(tLot.%Get("lot")): tLot.lot.productId, 1: ""), "PART010", "with the lot of the item")
        Do $$$AssertEquals(..Get("/health", .tHealth, , tHeader), 200, "health is answered 200")
    }
    Do $$$AssertEquals($Get(^OcuRush.Seat("seat")) _ "|" _ $Get(^OcuRush.Seat("queue", +$Order(^OcuRush.Seat("queue", "")))), tBefore, "and the stored times of the seat and of the place did not move")
}

/// No answer carries a cross-origin header (<b>Access-Control-*</b>) or a cookie: the joins, the 423, the state, the give-up and the game's own routes (the 503's headers are checked
/// by <b>tests/contract/seat.spec.js</b>).
Method TestNoAnswerCarriesACrossOriginHeaderOrACookie()
{
    Do ..Visitor(.tB)
    Set tChecked = 0, tBad = 0
    For i = 1:1:6 {
        Set tVerb = $Piece("POST,POST,GET,POST,DELETE,POST", ",", i)
        Set tPath = $Piece("/seat,/game,/state,/day/advance,/seat,/seat", ",", i)
        Set tToken = $Select(i = 1: "", i = 2: tB, i = 3: ..SeatToken, i = 4: ..SeatToken, i = 5: tB, 1: "")
        Do ..Exchange(tVerb, ..#API _ tPath, .tResponse, , , tToken)
        If '$IsObject(tResponse) Continue
        Set tChecked = tChecked + 1
        Set tName = ""
        For {
            Set tName = $Order(tResponse.Headers(tName))
            Quit:tName=""
            If ($Extract($ZConvert(tName, "U"), 1, 14) = "ACCESS-CONTROL") || ($ZConvert(tName, "U") = "SET-COOKIE") Set tBad = tBad + 1
        }
    }
    Do $$$AssertEquals(tChecked _ "|" _ tBad, "6|0", "six answers were read and none has a cross-origin header or a cookie")
}

/// No token and no hash appears in an answer other than the one that gives the token, in the engine log or in the call log: the answers of joins, refusals, reads and give-ups of
/// two visitors, a 500 recorded through the failing dispatch class, the engine log's rows after the mark and the call log's rows are searched for both visitors' tokens and hashes.
Method TestNoTokenAppearsOutsideItsOwnJoin()
{
    Set tBody = ..Visitor(.tB)
    Set tTokens = $ListBuild(..SeatToken, tB)
    Set tNeedles = ""
    For i = 1:1:2 {
        Set tNeedles = tNeedles _ $ListBuild($List(tTokens, i), ##class(OcuRush.Engine.Seat).Hash($List(tTokens, i)))
    }
    Set tText = ""
    For tPass = 1:1:2 {
        Set tHeader = $List(tTokens, tPass)
        Do ..Get("/state", .tA, , tHeader)
        Do ..Post("/seat", .tB2, , , , tHeader)
        Do ..Post("/game", .tC, , , , $Select(tPass = 2: tHeader, 1: ""))
        Do ..Post("/scenes/OCR-1-D1-expiry-1/choice", .tD, , "{""option"":""x""}", , tHeader)
        Set tText = tText _ $Select($IsObject(tA): tA.%ToJSON(), 1: "") _ $Select($IsObject(tB2): tB2.%ToJSON(), 1: "") _ $Select($IsObject(tC): tC.%ToJSON(), 1: "") _ $Select($IsObject(tD): tD.%ToJSON(), 1: "")
    }
    Do ..Request("POST", ..#API _ "/seat", .tNew, , , , "")
    Set tText = tText _ $Select($IsObject(tNew): tNew.seat.%ToJSON(), 1: "")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.FailingGame", .tChanged), "the failing dispatch class is set up like /ocurush/api")
    Do $$$AssertEquals(..Request("POST", ..#PROBEAPP _ "/seat", .tFailed, , , , tB), 500, "a join that fails is answered 500")
    Do $$$AssertEquals(..Request("DELETE", ..#PROBEAPP _ "/seat", .tFailed2, , , , tB), 500, "and so is a give-up")
    Set tText = tText _ $Select($IsObject(tFailed): tFailed.%ToJSON(), 1: "") _ $Select($IsObject(tFailed2): tFailed2.%ToJSON(), 1: "")
    Set tRows = ..LogRows()
    Do $$$AssertTrue(tRows.%Size() > 0, "the engine log has rows to search: " _ tRows.%Size())
    Set tLog = tRows.%ToJSON()
    Set tCalls = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Method, Path, EventUid FROM OcuRush_Store.CallLog")
    While tRS.%Next() {
        Set tCalls = tCalls _ tRS.%GetData(1) _ " " _ tRS.%GetData(2) _ " " _ tRS.%GetData(3) _ $Char(10)
    }
    Set tFound = ""
    For i = 1:1:$ListLength(tNeedles) {
        Set tNeedle = $List(tNeedles, i)
        If tText [ tNeedle Set tFound = tFound _ " answer" _ i
        If tLog [ tNeedle Set tFound = tFound _ " log" _ i
        If tCalls [ tNeedle Set tFound = tFound _ " calls" _ i
    }
    Do $$$AssertEquals(tFound, "", "no token or hash is in an answer, the engine log or the call log: " _ tFound)
    Do $$$AssertEquals(tBody.token, tB, "while the token is in its own join's answer")
}

}
