/// Pins task 2, the next-expiring-lot route (Story 3.2, AD-14, AD-9, AD-13, AD-19), over real unauthenticated HTTP to
/// <b>GET /ocurush/api/lots/next/&lt;itemId&gt;</b> (<class>OcuRush.Api.Game</class>, <class>OcuRush.Engine.Turn</class>,
/// <method>OcuRush.Engine.Lots.NextInStock</method>) on an installed instance whose active season is <b>fixture-3day</b>. At day 0 each of the
/// kit's 16 items answers the lot that <method>OcuRush.Test.SeasonActivation.Reference</method> computes from the kit's file, with the product's own
/// fields; after each of the first two advances the default answer carries the game date and the lot that
/// <method>OcuRush.Test.SeasonActivation.Figures</method> computes independently from the stock as the product holds it then, and an explicit
/// <b>asOf</b> overrides the date; every refusal (no good lot, an unknown item, bad input, a reset in progress, no game) has its exact status and words, writes what it
/// should and no more, and sets no cookie; and a request under an application set up like <b>/ocurush/api</b> holds the engine role for the one call
/// only. Each test starts from a reset game and, whatever happened, waits for the product's confirmations before the clean-up resets the game.
Class OcuRush.Test.NextLot Extends OcuRush.Test.SupplierSceneCase
{

/// The first day-0 item whose answers the tests name.
Parameter ITEM = "PART010";

/// The ruled body of 404 <b>not-found</b>.
Parameter NOTFOUND = "{""error"":{""code"":""not-found"",""message"":""No lot of this item in stock expires more than minDays days after the asOf date.""}}";

/// The ruled body of 400 <b>bad-request</b> for an item id.
Parameter BADITEM = "{""error"":{""code"":""bad-request"",""message"":""The item id must be 1 to 50 letters, digits, dots, hyphens or underscores.""}}";

/// The ruled body of 400 <b>bad-request</b> for an <b>asOf</b>.
Parameter BADASOF = "{""error"":{""code"":""bad-request"",""message"":""The asOf date must be a real date written YYYY-MM-DD, from 2000-01-01 to 2099-12-31.""}}";

/// The ruled body of 400 <b>bad-request</b> for a <b>minDays</b>.
Parameter BADMINDAYS = "{""error"":{""code"":""bad-request"",""message"":""The minDays value must be a whole number of days from 0 to 365.""}}";

/// The example answer of <b>docs/api.md</b>: <b>PART010</b> at day 0 of <b>fixture-3day</b>, with <b>asOf</b> the day-0 date and <b>minDays</b> 21.
Parameter EXAMPLE = "{""itemId"":""PART010"",""asOf"":""2026-12-11"",""minDays"":21,""lot"":{""uid"":""6742eed0-28ce-41d8-9e13-4f691b079fe2"",""productId"":""PART010"",""siteLocationId"":""LOC-WARE-001"",""quantity"":1804,""expirationDate"":""2027-01-03T11:24:00Z"",""daysLeft"":23}}";

/// The body of 409 <b>reset-in-progress</b>.
Parameter RESETTING = "{""error"":{""code"":""reset-in-progress"",""message"":""The game is being reset; try again when the reset has finished.""}}";

/// The body of 409 <b>no-game</b>.
Parameter NOGAME = "{""error"":{""code"":""no-game"",""message"":""There is no game yet.""}}";

/// The number of call log rows of the run <var>run</var> and the day <var>day</var> that name no event.
ClassMethod Answered(run As %Integer, day As %Integer) As %Integer
{
    Return [].%FromJSON(..CallRows(run, day, "")).%Size()
}

/// The reads of the stock (<b>GET</b> of the data API's <b>productinventories</b>, answered 200) that the call log holds after the id <var>id</var>
/// for the run <var>run</var>, as <b>public|day</b>: those with no day and no event uid, which neither call list of the state's <b>real</b> block
/// shows, and those with a day.
ClassMethod StockReads(id As %Integer, run As %Integer) As %String
{
    Set tSQL = "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE ID > ? AND Run = ? AND Method = 'GET' AND Status = 200 AND Path %STARTSWITH '" _ ..#DATAPATH _ ..#LOTAPI _ "' AND "
    Return ..Count(tSQL _ "Day IS NULL AND (EventUid IS NULL OR EventUid = '')", id, run) _ "|" _ ..Count(tSQL _ "Day IS NOT NULL", id, run)
}

/// The text of the answer <var>body</var>: its JSON, or the text itself when it did not parse.
ClassMethod Text(body) As %String
{
    Return $Select($IsObject(body): body.%ToJSON(), 1: body)
}

/// <b>GET</b> <var>path</var> under <b>/ocurush/api</b> with no credentials; <var>body</var> returns the parsed answer, <var>rows</var> the number of
/// call log rows the request wrote and <var>cookie</var> its <b>Set-Cookie</b> header. Returns the HTTP status.
Method Ask(path As %String, Output body, Output rows As %Integer, Output cookie As %String) As %Integer
{
    Set tMark = ..LastCall()
    Set tStatus = ..Request("GET", ..#API _ path, .body, , .cookie)
    Set rows = $Piece(..CallsAfter(tMark, ##class(OcuRush.Engine.Reset).Run()), "|", 1)
    Return tStatus
}

/// Asks <var>path</var> and asserts the status <var>status</var>, the exact body text <var>body</var>, the <var>rows</var> call log rows it wrote
/// and that it set no cookie.
Method Expect(path As %String, status As %Integer, body As %String, rows As %Integer)
{
    Set tStatus = ..Ask(path, .tBody, .tRows, .tCookie)
    Do $$$AssertEquals(tStatus, status, "GET " _ path _ " is answered " _ status)
    Do $$$AssertEquals(..Text(tBody), body, "GET " _ path _ " has its exact body")
    Do $$$AssertEquals(tRows, rows, "GET " _ path _ " wrote " _ rows _ " call log row(s)")
    Do $$$AssertEquals(tCookie, "", "GET " _ path _ " sets no cookie")
}

/// The kit reference (<method>OcuRush.Test.SeasonActivation.Reference</method>) at <var>date</var>, as a dynamic object.
ClassMethod Reference(date As %String) As %DynamicObject
{
    Return {}.%FromJSON(##class(OcuRush.Test.SeasonActivation).Reference(##class(OcuRush.Install.Kit).KitDir() _ "productInventory.csv", date))
}

/// The day-0 date of the active season.
ClassMethod DayZero() As %String
{
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    Return tSeason.dayZero
}

/// The whole days from the answer's <b>asOf</b> to the date its lot expires, computed from the answer's own fields.
ClassMethod DaysLeft(body As %DynamicObject) As %Integer
{
    Return $ZDateH($Extract(body.lot.expirationDate, 1, 10), 3) - $ZDateH(body.asOf, 3)
}

/// The product id, location, quantity and expiry of the lot <var>lot</var> (an answer's lot or a stock row), as one text.
ClassMethod Fields(lot As %DynamicObject) As %String
{
    Return lot.productId _ "|" _ lot.siteLocationId _ "|" _ lot.quantity _ "|" _ lot.expirationDate
}

/// The number of rows of each store table the game's state lives in, other than the call log: game, scene, decision and issue cache, as
/// <b>game|scene|decision|cache</b>.
ClassMethod StoreCounts() As %String
{
    Return ..Count("SELECT COUNT(*) FROM OcuRush_Store.Game") _ "|" _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.Scene") _ "|" _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.Decision") _ "|" _ ..Count("SELECT COUNT(*) FROM OcuRush_Store.IssueCache")
}

/// Asserts, for each of the kit's 16 items, the default answer and the answer for <b>asOf</b> the day-0 date against the stock as the
/// product holds it now, computed independently (<method>OcuRush.Test.SeasonActivation.Figures</method>): the default answer's <b>asOf</b> is
/// <var>gameDate</var> and its lot is the next good lot at that date (a 404 when there is none), the answer for the day-0 date is the next good lot at
/// that date, and that every 200 answer's <b>daysLeft</b> follows from its own <b>asOf</b> and expiry and its lot's product id, location, quantity
/// and expiry are the stock row's. Asserts that at least one item has another lot at the game date than at day 0, so that the date is what the test pins. Returns 1 when
/// every answer was as wanted.
Method AssertAnswers(gameDate As %String, label As %String) As %Boolean
{
    Set tZero = ..DayZero()
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords(..#LOTAPI, .tRows), label _ ": the stock is read as it stands now")
    If '$IsObject($Get(tRows)) Return 0
    Set tLots = tRows.%GetIterator()
    While tLots.%GetNext(, .tRow) {
        Set tStock(tRow.uid) = ..Fields(tRow)
    }
    Set tNow = ##class(OcuRush.Test.SeasonActivation).Figures(tRows, gameDate).next
    Set tThen = ##class(OcuRush.Test.SeasonActivation).Figures(tRows, tZero).next
    Set tFaults = 0, tDiffer = 0, tItems = 0
    Set tIter = ..Reference(tZero).next.%GetIterator()
    While tIter.%GetNext(.tItem) {
        Set tItems = tItems + 1
        Set tWant = tNow.%Get(tItem)
        Set tStatus = ..Get("/lots/next/" _ tItem, .tBody)
        If tStatus '= $Select(tWant = "": 404, 1: 200) Set tFaults = tFaults + 1
        If (tStatus = 200) && (tWant '= "") {
            If (tBody.asOf '= gameDate) || (tBody.lot.uid '= tWant) || (tBody.lot.daysLeft '= ..DaysLeft(tBody)) || (..Fields(tBody.lot) '= $Get(tStock(tWant))) Set tFaults = tFaults + 1
        }
        Set tWantThen = tThen.%Get(tItem)
        Set tStatus = ..Get("/lots/next/" _ tItem _ "?asOf=" _ tZero, .tBody)
        If tStatus '= $Select(tWantThen = "": 404, 1: 200) Set tFaults = tFaults + 1
        If (tStatus = 200) && (tWantThen '= "") {
            If (tBody.asOf '= tZero) || (tBody.lot.uid '= tWantThen) || (tBody.lot.daysLeft '= ..DaysLeft(tBody)) || (..Fields(tBody.lot) '= $Get(tStock(tWantThen))) Set tFaults = tFaults + 1
        }
        If tWant '= tWantThen Set tDiffer = tDiffer + 1
    }
    Do $$$AssertEquals(tItems, 16, label _ ": the kit has 16 items")
    Do $$$AssertEquals(tFaults, 0, label _ ": every default answer and every answer for the day-0 date is the next good lot of the stock now")
    Do $$$AssertTrue(tDiffer > 0, label _ ": the game date moves the answer of at least one item: " _ tDiffer)
    Return (tFaults = 0)
}

/// At day 0 each of the kit's 16 items answers 200 with the day-0 date as <b>asOf</b>, 21 as <b>minDays</b> and the lot the kit reference names; the lot's
/// product id, location, quantity (a number) and expiry are the record's as <method>OcuRush.Product.Dataset.GetRecord</method> reads it and
/// its <b>daysLeft</b> follows from them; <b>?asOf=&lt;day 0&gt;&amp;minDays=21</b> gives the same body text, for <b>PART010</b> the example of
/// <b>docs/api.md</b> (<parameter>EXAMPLE</parameter>); <b>minDays=0</b> gives the lot the reference names
/// for the date 21 days before at 21 days (the same rule). Each of the 48 answered requests wrote one read of the stock to the call log with the run,
/// no day and no event uid, and none of the day's rows, which the state's <b>real</b> block lists.
Method TestAtDayZeroEachItemsLotIsTheKitsReference()
{
    Set tZero = ..DayZero()
    Set tReference = ..Reference(tZero)
    Set tShorter = ..Reference($ZDate($ZDateH(tZero, 3) - 21, 3))
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tBefore = ..Answered(tRun, 0), tMark = ..LastCall()
    Set tItems = 0
    Set tIter = tReference.next.%GetIterator()
    While tIter.%GetNext(.tItem, .tUid) {
        Set tItems = tItems + 1
        Set tStatus = ..Get("/lots/next/" _ tItem, .tBody)
        Do $$$AssertEquals(tStatus, 200, tItem _ " is answered 200")
        If (tStatus '= 200) || '$IsObject(tBody) Continue
        Do $$$AssertEquals(tBody.itemId _ "|" _ tBody.asOf _ "|" _ tBody.minDays, tItem _ "|" _ tZero _ "|21", tItem _ ": the item, the date and the days")
        Do $$$AssertEquals(tBody.lot.uid, tUid, tItem _ ": the lot is the kit reference's")
        Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).GetRecord(..#LOTAPI, tUid, .tRecord), tItem _ ": the lot's record is read")
        If $IsObject($Get(tRecord)) {
            Do $$$AssertEquals(tBody.lot.productId _ "|" _ tBody.lot.siteLocationId _ "|" _ tBody.lot.quantity _ "|" _ tBody.lot.expirationDate, tRecord.productId _ "|" _ tRecord.siteLocationId _ "|" _ tRecord.quantity _ "|" _ tRecord.expirationDate, tItem _ ": the lot's fields are the product's")
            Do $$$AssertEquals(tBody.lot.daysLeft, $ZDateH($Extract(tRecord.expirationDate, 1, 10), 3) - $ZDateH(tZero, 3), tItem _ ": the days left follow from the expiry")
        }
        Do $$$AssertEquals(tBody.lot.%GetTypeOf("quantity") _ "|" _ tBody.%GetTypeOf("minDays"), "number|number", tItem _ ": the quantity and the days are numbers")
        Set tStatus = ..Get("/lots/next/" _ tItem _ "?asOf=" _ tZero _ "&minDays=21", .tExplicit)
        Do $$$AssertEquals(tStatus, 200, tItem _ " with its date and days written is answered 200")
        Do $$$AssertEquals(..Text(tExplicit), ..Text(tBody), tItem _ ": the same body text")
        If tItem = ..#ITEM Do $$$AssertEquals(..Text(tExplicit), ..#EXAMPLE, tItem _ ": the answer is the example of docs/api.md")
        Set tStatus = ..Get("/lots/next/" _ tItem _ "?asOf=" _ tZero _ "&minDays=0", .tShort)
        Do $$$AssertEquals(tStatus, 200, tItem _ " at 0 days is answered 200")
        If $IsObject(tShort) Do $$$AssertEquals(tShort.lot.uid _ "|" _ tShort.minDays, tShorter.next.%Get(tItem) _ "|0", tItem _ ": at 0 days the lot is the reference's 21 days earlier")
    }
    Do $$$AssertEquals(tItems, 16, "the kit has 16 items")
    Do $$$AssertEquals(..StockReads(tMark, tRun), "48|0", "the 48 answered requests wrote 48 reads of the stock with the run, no day and no event uid")
    Do $$$AssertEquals(..Answered(tRun, 0), tBefore, "and no row of day 0, which the state's real block lists")
}

/// After the first advance and again after the second, with no <b>asOf</b> the answer carries the game date (2026-12-14, then 2026-12-15) and
/// the next good lot of the stock as it stands then, computed independently from the product's rows; <b>asOf</b> of the day-0 date overrides the
/// default and follows the same stock. The test asserts no lot uid from the kit's planning figures, because packing and landings move the stock.
Method TestTheAnswerFollowsTheGameDateAcrossAdvances()
{
    If '..Advance(.tState) Return
    Do $$$AssertEquals(tState.game.date, "2026-12-14", "day 1 is dated 2026-12-14")
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tMark = ..LastCall()
    If '..AssertAnswers(tState.game.date, "day 1") Return
    Do $$$AssertEquals(..StockReads(tMark, tRun), "32|0", "the 32 day-1 requests each wrote a read of the stock with the run, no day and no event uid, and none with a day")
    If '..ChooseDay(tState, 0) Return
    If '..Advance(.tState) Return
    Do $$$AssertEquals(tState.game.date, "2026-12-15", "day 2 is dated 2026-12-15")
    Do ..AssertAnswers(tState.game.date, "day 2")
}

/// The public reads write no more call log rows than the cap (<method>OcuRush.Engine.Config.PublicCallCap</method>, 3 here) for a run, and every read is still answered 200 with its lot: of
/// 7 requests, 3 wrote their read of the stock and 4 wrote none, and the engine log holds one <b>call-log-full</b> row for the run. A new game forgets the count: its first read writes a row again. The
/// cap the instance stored is put back.
Method TestTheReadsPastTheCapAreAnsweredAndWriteNoCallLogRowAndOneMarker()
{
    Set tKept = $Get(^OcuRush.Config("publicCallCap"))
    Do ##class(OcuRush.Engine.Config).Put("publicCallCap", 3)
    Set tRun = ##class(OcuRush.Engine.Reset).Run(), tMark = ..LastCall()
    Set tAnswered = 0
    Try {
        For i = 1:1:7 {
            If ..Ask("/lots/next/" _ ..#ITEM, .tBody) = 200 Set tAnswered = tAnswered + 1
        }
        Do $$$AssertEquals(tAnswered, 7, "every one of the 7 reads is answered 200")
        Do $$$AssertEquals(..StockReads(tMark, tRun), "3|0", "only the first 3 wrote their read of the stock")
        Do $$$AssertEquals(..LogRows("OcuRush.Engine.Lots:NextInStock", "call-log-full").%Size(), 1, "and the engine log holds one call-log-full row for the run")
        Do $$$AssertEquals(+$Get(^OcuRush.PublicCalls(tRun)), 7, "the count of the run is 7")
        Set tOldRun = tRun
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(), "a new game starts")
        Set tRun = ##class(OcuRush.Engine.Reset).Run(), tMark = ..LastCall()
        Do $$$AssertEquals($Data(^OcuRush.PublicCalls(tOldRun)) _ "|" _ $Data(^OcuRush.PublicCalls(tRun)), "0|0", "it forgets the count of the run before")
        Do $$$AssertEquals(..Ask("/lots/next/" _ ..#ITEM, .tBody), 200, "a read in the new run is answered 200")
        Do $$$AssertEquals(..StockReads(tMark, tRun), "1|0", "and writes its row again")
    } Catch ex {
        Do $$$AssertEquals(ex.DisplayString(), "", "the test ran to its end")
    }
    If tKept = "" {
        Kill ^OcuRush.Config("publicCallCap")
    } Else {
        Set ^OcuRush.Config("publicCallCap") = tKept
    }
}

/// Every refusal of the route has its exact status and body. A lot-less answer (an asOf past every expiry, any item, an unknown item, an item id
/// of the wrong case, and the item ids of 50 characters and of dots, hyphens and underscores that are accepted) is 404 <b>not-found</b> with one call log
/// row and nothing logged; every bad input (an item id of 51 characters, with an encoded space or a non-ASCII letter, an <b>asOf</b> that is no real date or is
/// outside 2000-01-01 to 2099-12-31, a <b>minDays</b> that is no whole number from 0 to 365 or is written in other than ASCII digits) is 400
/// <b>bad-request</b> with its own words, the first bad field named (item id, then <b>asOf</b>, then <b>minDays</b>), no call log row and no cookie; the
/// bounds are accepted; a reset in progress is 409 <b>reset-in-progress</b> and reads nothing; with no game row the default date is the season's day-0 date,
/// and with no season either, no <b>asOf</b> is 409 <b>no-game</b> with no read, while an <b>asOf</b> is answered.
Method TestBadInputIsRefusedAndNoGoodLotIsNotFound()
{
    Set tZero = ..DayZero()
    Set tUid = ..Reference(tZero).next.%Get(..#ITEM)
    Set tItems = ..Reference(tZero).next.%GetIterator()
    While tItems.%GetNext(.tItem) {
        Do ..Expect("/lots/next/" _ tItem _ "?asOf=2099-12-31", 404, ..#NOTFOUND, 1)
    }
    Do ..Expect("/lots/next/NOSUCH", 404, ..#NOTFOUND, 1)
    Do ..Expect("/lots/next/part010", 404, ..#NOTFOUND, 1)
    Do ..Expect("/lots/next/P.A-R_T" _ $Translate($Justify("", 43), " ", "9"), 404, ..#NOTFOUND, 1)
    Do ..Expect("/lots/next/a.b-c_d", 404, ..#NOTFOUND, 1)
    Set tLong = $Translate($Justify("", 51), " ", "A")
    Do ..Expect("/lots/next/" _ tLong, 400, ..#BADITEM, 0)
    Do ..Expect("/lots/next/PART%20001", 400, ..#BADITEM, 0)
    Do ..Expect("/lots/next/PART%C3%A9", 400, ..#BADITEM, 0)
    For tAsOf = "2026-02-30", "2026-12-1", "20261211", "1999-12-31", "2100-01-01", "abc" {
        Do ..Expect("/lots/next/" _ ..#ITEM _ "?asOf=" _ tAsOf, 400, ..#BADASOF, 0)
    }
    For tAsOf = "2000-01-01", "2099-12-31" {
        Set tStatus = ..Ask("/lots/next/" _ ..#ITEM _ "?asOf=" _ tAsOf, .tBody, .tRows)
        Do $$$AssertEquals(tStatus _ "|" _ tRows, $Select(tAsOf = "2000-01-01": "200|1", 1: "404|1"), "the asOf bound " _ tAsOf _ " is accepted")
    }
    For tDays = "-1", "366", "1.5", "21x", "abc", "%D9%A2%D9%A1", "%EF%BC%92%EF%BC%91" {
        Do ..Expect("/lots/next/" _ ..#ITEM _ "?minDays=" _ tDays, 400, ..#BADMINDAYS, 0)
    }
    For tDays = 0, 365 {
        Set tStatus = ..Ask("/lots/next/" _ ..#ITEM _ "?minDays=" _ tDays, .tBody, .tRows)
        Do $$$AssertEquals((tStatus = 200) || (tStatus = 404), 1, "the minDays bound " _ tDays _ " is accepted: " _ tStatus)
    }
    Do ..Expect("/lots/next/PART%20001?asOf=2026-02-30&minDays=abc", 400, ..#BADITEM, 0)
    Do ..Expect("/lots/next/" _ ..#ITEM _ "?asOf=abc&minDays=abc", 400, ..#BADASOF, 0)
    Set tStatus = ..Ask("/lots/next/" _ ..#ITEM _ "?asOf=&minDays=", .tBody, .tRows)
    Do $$$AssertEquals(tStatus _ "|" _ tBody.asOf _ "|" _ tBody.minDays _ "|" _ tBody.lot.uid _ "|" _ tRows, "200|" _ tZero _ "|21|" _ tUid _ "|1", "empty values count as left out")
    Do $$$AssertEquals(..LogRows().%Size(), 0, "no refusal and no 404 wrote an engine log row")
    Do $$$AssertStatusNotOK(##class(OcuRush.Test.ResetDouble).Reset(), "a reset stops at the double's failing step")
    Do $$$AssertEquals(##class(OcuRush.Engine.Reset).InProgress(), 1, "the game is left resetting")
    Do ..Expect("/lots/next/" _ ..#ITEM, 409, ..#RESETTING, 0)
    Do $$$AssertEquals(..LogRows("OcuRush.Engine.Turn:nextlot").%Size(), 0, "the refusal is not logged")
    Do $$$AssertEquals(..Post("/game", .tNew), 200, "a new game ends the reset")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "DELETE FROM OcuRush_Store.Game")
    Do $$$AssertEquals(tRS.%SQLCODE, 0, "the game row is deleted")
    Do $$$AssertEquals($IsObject(##class(OcuRush.Store.Game).Current()), 0, "there is no game row")
    Set tStatus = ..Ask("/lots/next/" _ ..#ITEM, .tBody, .tRows)
    Do $$$AssertEquals(tStatus _ "|" _ tBody.asOf _ "|" _ tBody.lot.uid _ "|" _ tRows, "200|" _ tZero _ "|" _ tUid _ "|1", "with no game the default date is the season's day-0 date")
    Kill ^OcuRush.Season
    Do ..Expect("/lots/next/" _ ..#ITEM, 409, ..#NOGAME, 0)
    Set tStatus = ..Ask("/lots/next/" _ ..#ITEM _ "?asOf=" _ tZero, .tBody, .tRows)
    Do $$$AssertEquals(tStatus _ "|" _ tBody.lot.uid _ "|" _ tRows, "200|" _ tUid _ "|1", "with no game and no season an asOf is answered")
    Do $$$AssertEquals(..LogRows().%Size(), 0, "no refusal, 404 or no-game answer wrote an engine log row")
}

/// Under an application set up like <b>/ocurush/api</b> a read of the next lot through <class>OcuRush.Engine.Turn</class> names the reference's lot of
/// the item; the request holds the player role and not the engine role before the call, its roles are the same after it, it can neither write the
/// product's database nor read the credential database after it, and the player role still holds exactly <b>%DB_SC:R</b> (AD-13). Five default
/// requests of the route leave the fingerprint and the game as they were, write exactly 5 call log rows (one each, with the run, no day and no event
/// uid), no engine log row, add no row to the game, scene, decision or issue cache tables and remove no game row.
Method TestTheRouteReadsThroughTheEngineForThatCallOnly()
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Security).EnsureWebApplication(..#PROBEAPP, "OcuRush.Test.PlayerProbe", .tChanged), "the probe application is made like /ocurush/api")
    Set tUid = ..Reference(..DayZero()).next.%Get(..#ITEM)
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tBefore), "the fingerprint is read before")
    Set tState = ..State()
    Set tStatus = ..Request("GET", ..#PROBEAPP _ "/engine/lots/" _ ..#ITEM, .tAnswer)
    Do $$$AssertEquals(tStatus, 200, "the probe is answered 200")
    Do $$$AssertTrue($IsObject(tAnswer) && tAnswer.ok && (tAnswer.refusal = ""), "the next lot was read under the request: " _ $Select($IsObject(tAnswer): tAnswer.%ToJSON(), 1: ""))
    If '$IsObject(tAnswer) Return
    Do $$$AssertEquals(tAnswer.uid, tUid, "the lot is the reference's")
    Do $$$AssertTrue((","_tAnswer.rolesBefore_",") [ ",OcuRushPlayer,", "the request held the player role: " _ tAnswer.rolesBefore)
    Do $$$AssertNotTrue((","_tAnswer.rolesBefore_",") [ (","_##class(OcuRush.Product.Security).#ENGINEROLE_","), "and not the engine role: " _ tAnswer.rolesBefore)
    Do $$$AssertEquals(tAnswer.rolesAfter, tAnswer.rolesBefore, "its roles after the call are the roles before: " _ tAnswer.rolesAfter)
    Do $$$AssertEquals(tAnswer.canWriteAfter, 0, "it cannot write the product's database after the call")
    Do $$$AssertEquals(tAnswer.credentialAfter, 0, "it cannot read the credential database after the call")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).RoleResources(##class(OcuRush.Product.Security).#PLAYERROLE), "%DB_SC:R", "the player role still holds exactly %DB_SC:R")
    Set tCounts = ..StoreCounts(), tMark = ..LastCall()
    For i = 1:1:5 {
        Do $$$AssertEquals(..Get("/lots/next/" _ ..#ITEM, .tBody), 200, "default request " _ i _ " is answered 200")
    }
    Do $$$AssertEquals(..CallsAfter(tMark, ##class(OcuRush.Engine.Reset).Run()), "5|5", "the 5 requests wrote 5 call log rows, one each, with the run, no day and no event uid")
    Do $$$AssertEquals(..StoreCounts(), tCounts, "and added no game, scene, decision or issue cache row and removed no game row (rows per table)")
    Do $$$AssertEquals(..LogRows().%Size(), 0, "and no engine log row")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tAfter), "the fingerprint is read after")
    Do $$$AssertEquals(tAfter.%ToJSON(), tBefore.%ToJSON(), "the fingerprint is the same after the requests")
    Do $$$AssertEquals(..State(), tState, "and so are the run, the game row and the scenes")
}

}
