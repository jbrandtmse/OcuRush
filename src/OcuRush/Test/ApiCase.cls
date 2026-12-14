/// The base of the test classes that send real HTTP requests to the game's routes (<class>OcuRush.Api.Game</class>, under
/// <b>/ocurush/api</b>) on an installed instance whose active season is <b>fixture-3day</b>: <method>Request</method> sends a request to
/// the instance's web server with no credentials, as a player's page does, and <method>Post</method> and <method>Get</method> send one
/// to a route of the game and time it. After each test it stops the holder job the test may have started, deletes the probe web
/// application it may have made and puts the production's items back as the list gives them for the active season (a test may have
/// disabled the scene item), then the base class's clean-up. It also holds what the tests of the state and of the choice share: the checked read
/// of the state (<method>Read</method>, <method>ReadUntilScenes</method>, <method>ReadUntilApplied</method> and <method>ReadyScene</method>, with <method>AssertFits</method>) and
/// the reads of the call log (<method>CallRows</method>, <method>LastCall</method> and <method>CallsAfter</method>). Abstract, with no test of
/// its own, so the test manager does not run it.
/// <p>Every request carries the seat token the case holds (<property>SeatToken</property>, the header <b>X-OcuRush-Seat</b>): <method>OnBeforeOneTest</method> takes the seat before the
/// base class resets the game (<method>TakeSeat</method>: the seat and the queue are emptied in this process, then <b>POST /seat</b> over HTTP seats this case after the new
/// game its handover runs), and <method>OnAfterOneTest</method> empties them again. A test that needs no token, another token or an empty seat passes <var>seat</var> to
/// <method>Request</method> or <method>Send</method>, or calls <method>ForgetSeat</method>; <method>Send</method> then takes a seat again for the next call that carries the default.</p>
Class OcuRush.Test.ApiCase Extends OcuRush.Test.GameCase [ Abstract ]
{

/// The name of the probe web application, set up exactly like <b>/ocurush/api</b>.
Parameter PROBEAPP = "/ocurush-test-probe";

/// The path of the game's routes on the instance's web server.
Parameter API = "/ocurush/api";

/// The seat token this case sends with every request; "" when it holds none.
Property SeatToken As %String;

/// Empties the seat and the queue and takes the seat for this case (<method>TakeSeat</method>), then the base class's start, which resets the game.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Set tSC = ..TakeSeat()
    If $$$ISERR(tSC) Return tSC
    Return ##super(testname)
}

/// Empties this process's view of the seat in the store and the case's token, stops the holder job a test may have started, deletes the probe application and puts the production's items back as the list gives
/// them for the active season (a test may have disabled the scene item), then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do ..ForgetSeat()
    Do ##class(OcuRush.Test.WorldLock).StopHolder()
    Set tSC = ##class(OcuRush.Product.Security).DeleteTestApplication(..#PROBEAPP)
    Set tSC = $$$ADDSC(tSC, ##class(OcuRush.Product.Production).EnsureProductionItems(##class(OcuRush.Install.ProductionItems).ForActiveSeason(), .tChanges))
    Return $$$ADDSC(tSC, ##super(testname))
}

/// Empties the seat, the queue and the token index in this process, then joins over HTTP with no token (<b>POST /seat</b>): the case gets the seat after
/// the new game the handover runs, and <property>SeatToken</property> holds the token the answer gave. Returns an error when the join was not answered 200 with a seated visitor and a token.
Method TakeSeat() As %Status
{
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set ..SeatToken = ""
    Set tStatus = ..Request("POST", ..#API _ "/seat", .tBody, , , 90, "")
    If (tStatus '= 200) || '$IsObject(tBody) || (tBody.%Get("token") = "") || '$IsObject(tBody.%Get("seat")) || (tBody.seat.status '= "seated") {
        Return $$$ERROR($$$GeneralError, ..%ClassName(1) _ " could not take the seat: POST /seat answered " _ tStatus _ ".")
    }
    Set ..SeatToken = tBody.token
    Return $$$OK
}

/// Lets go of the token the case holds, without ending the seat in the store: the next request that carries the default sends none and <method>Send</method> takes a seat again for it.
Method ForgetSeat()
{
    Set ..SeatToken = ""
}

/// Sends the request <var>verb</var> <var>location</var> to the instance's web server with no credentials, with the text
/// <var>entity</var> as its JSON body when that is not ""; <var>response</var> returns the whole answer (<class>%Net.HttpResponse</class>). It waits at most <var>timeout</var> seconds for
/// the answer. <var>seat</var> is the seat token to send in <b>X-OcuRush-Seat</b>: "*" (the default) sends the token the case holds (<property>SeatToken</property>) when it holds one, any other
/// string is sent as it is, and "" sends no header. Returns the status of the send, asserted OK.
Method Exchange(verb As %String, location As %String, Output response As %Net.HttpResponse, entity As %String = "", timeout As %Integer = 30, seat As %String = "*") As %Status
{
    Set response = ""
    Set tToken = $Select(seat = "*": ..SeatToken, 1: seat)
    Set tRequest = ##class(%Net.HttpRequest).%New()
    If tToken '= "" Do tRequest.SetHeader("X-OcuRush-Seat", tToken)
    Set tRequest.Server = ##class(OcuRush.Product.Gateway).#HOST
    Set tRequest.Port = ##class(OcuRush.Engine.Config).WebPort()
    Set tRequest.Timeout = timeout
    If entity '= "" {
        Do tRequest.EntityBody.Write(entity)
        Set tRequest.ContentType = "application/json"
    }
    Set tSC = tRequest.Send(verb, location)
    Do $$$AssertStatusOK(tSC, verb _ " " _ location _ " is answered")
    If $$$ISOK(tSC) Set response = tRequest.HttpResponse
    Return tSC
}

/// Sends the request <var>verb</var> <var>location</var> as <method>Exchange</method> does; <var>body</var> returns the parsed JSON answer ("" when it is not JSON)
/// and <var>cookie</var> the answer's <b>Set-Cookie</b> header ("" when it has none). <var>seat</var> is as for <method>Exchange</method>. Returns the HTTP status, 0 when no answer came.
Method Request(verb As %String, location As %String, Output body, entity As %String = "", Output cookie As %String, timeout As %Integer = 30, seat As %String = "*") As %Integer
{
    Set body = "", cookie = ""
    If $$$ISERR(..Exchange(verb, location, .tResponse, entity, timeout, seat)) Return 0
    Set cookie = tResponse.GetHeader("SET-COOKIE")
    Try {
        Set body = {}.%FromJSON(tResponse.Data)
    } Catch ex {
        Set body = ""
    }
    Return tResponse.StatusCode
}

/// Sends <var>verb</var> <var>path</var> under <b>/ocurush/api</b> with no credentials and with the text <var>entity</var> as its JSON body
/// when that is not ""; <var>body</var> returns the parsed answer and <var>ms</var> the milliseconds the request took (a call timing).
/// It waits at most <var>timeout</var> seconds for the answer. <var>seat</var> is as for <method>Request</method>; with the default "*" and no token held, a seat is taken first (<method>TakeSeat</method>), outside the timing. Returns the HTTP status. The only clock read of the route tests.
Method Send(verb As %String, path As %String, Output body, Output ms As %Numeric, entity As %String = "", timeout As %Integer = 30, seat As %String = "*") As %Integer
{
    If (seat = "*") && (..SeatToken = "") && (path '[ "/seat") && (path '[ "/lots/") && (path '[ "/health") Do $$$AssertStatusOK(..TakeSeat(), "a seat is taken for the call")
    Set tStart = $ZHorolog
    Set tStatus = ..Request(verb, ..#API _ path, .body, entity, , timeout, seat)
    Set ms = ($ZHorolog - tStart) * 1000
    Return tStatus
}

/// 1 when no process holds the engine's turn (<class>OcuRush.Engine.TurnLock</class>). A request served over HTTP takes the turn in a job
/// of the web server, which <method>OcuRush.Engine.TurnLock.Held</method> does not see: it answers for the calling process only.
ClassMethod TurnFree() As %Boolean
{
    Return $Get(^$LOCK(##class(OcuRush.Engine.TurnLock).#NAME, "OWNER")) = ""
}

/// <b>POST</b> <var>path</var> under <b>/ocurush/api</b>, with the JSON body <var>entity</var> when that is not ""; see <method>Send</method>.
Method Post(path As %String, Output body, Output ms As %Numeric, entity As %String = "", timeout As %Integer = 30, seat As %String = "*") As %Integer
{
    Return ..Send("POST", path, .body, .ms, entity, timeout, seat)
}

/// <b>POST /scenes/&lt;sceneId&gt;/choice</b> with the body <b>{"option": <var>option</var>}</b>; <var>body</var> returns the parsed answer and
/// <var>ms</var> the milliseconds the request took. Returns the HTTP status.
Method Choose(sceneId As %String, option As %String, Output body, Output ms As %Numeric) As %Integer
{
    Return ..Post("/scenes/" _ sceneId _ "/choice", .body, .ms, {"option": (option)}.%ToJSON())
}

/// <b>POST /scenes/&lt;id&gt;/choice</b> of the option <b>damp-air-wait</b> in the humidity scene of day <var>day</var> of the current run, the scene that day 1 of the fixture has beside its
/// expiry scene and that a test which plays the day to its end has to choose too (the option has no effect). Returns the scene's id; the answer is asserted 202.
Method ChooseDamp(day As %Integer = 1) As %String
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D" _ day _ "-humidity-1"
    Do $$$AssertEquals(..Choose(tUid, "damp-air-wait", .tBody), 202, "the humidity scene of day " _ day _ " is chosen: wait")
    Return tUid
}

/// <b>GET</b> <var>path</var> under <b>/ocurush/api</b>; see <method>Send</method>.
Method Get(path As %String, Output body, Output ms As %Numeric, seat As %String = "*") As %Integer
{
    Return ..Send("GET", path, .body, .ms, , , seat)
}

/// <b>POST /day/advance</b> as <method>Post</method> sends it, with the answer checked to be 200. When it is not, the description of the
/// failed assertion carries the answer, the game and run as the store holds them, the last call log rows, the product's issues of the game (an
/// issue the reset should have deleted would show here) and the live jobs of the scene item (a test may have disabled it just before), so a
/// failure that does not repeat leaves its cause in the report; a report that cannot be finished says why. It waits at most <var>timeout</var>
/// seconds for the answer. Returns the HTTP status.
Method AdvanceDay(Output body, Output ms As %Numeric, timeout As %Integer = 30) As %Integer
{
    Set tStatus = ..Post("/day/advance", .body, .ms, , timeout)
    Set tNote = ""
    If tStatus '= 200 {
        Try {
            Set tNote = ": the answer " _ $Select($IsObject(body): body.%ToJSON(), 1: "'" _ body _ "'") _ "; the game " _ ..State() _ "; the last calls " _ ..LastCalls(6) _ "; the product's issues of the game " _ ..GameIssues() _ "; the scene item's live jobs '" _ ##class(OcuRush.Product.Production).HostJobs("OcuRush Scene") _ "'"
        } Catch ex {
            Set tNote = tNote _ " (the report stopped: " _ ex.DisplayString() _ ")"
        }
    }
    Do $$$AssertEquals(tStatus, 200, "the advance is answered 200" _ tNote)
    Return tStatus
}

/// The last <var>count</var> call log rows, newest first, each as <b>run/day/event uid method path status</b>; for a failure report only.
ClassMethod LastCalls(count As %Integer) As %String
{
    Set tText = ""
    Try {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP " _ +count _ " Run, Day, EventUid, Method, Path, Status FROM OcuRush_Store.CallLog ORDER BY ID DESC")
        While tRS.%Next() {
            Set tText = tText _ "[" _ tRS.%GetData(1) _ "/" _ tRS.%GetData(2) _ "/" _ tRS.%GetData(3) _ " " _ tRS.%GetData(4) _ " " _ tRS.%GetData(5) _ " " _ tRS.%GetData(6) _ "]"
        }
    } Catch ex {
        Set tText = "(unreadable: " _ ex.DisplayString() _ ")"
    }
    Return tText
}

/// The product's issues whose impacted object is a game event, each as <b>impactedObjectId/status</b>; for a failure report only.
ClassMethod GameIssues() As %String
{
    Set tText = ""
    Try {
        Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("issues", .tFound, 1000)
        If $$$ISERR(tSC) Return "(unreadable: " _ $System.Status.GetOneStatusText(tSC) _ ")"
        Set tIter = tFound.%GetIterator()
        While tIter.%GetNext(, .tIssue) {
            If $Extract(tIssue.impactedObjectId, 1, 4) = "OCR-" Set tText = tText _ "[" _ tIssue.impactedObjectId _ "/" _ tIssue.status _ "]"
        }
    } Catch ex {
        Set tText = "(unreadable: " _ ex.DisplayString() _ ")"
    }
    Return tText
}

/// Asserts that the world reads the starting fingerprint (<method>OcuRush.Engine.Snapshot.Differences</method> is "").
Method AssertStarting(label As %String)
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Snapshot).Fingerprint(.tNow), label _ ": the fingerprint is read")
    Set tDifferences = ##class(OcuRush.Engine.Snapshot).Differences(tNow, ##class(OcuRush.Engine.Snapshot).Starting())
    Do $$$AssertEquals(tDifferences, "", label _ ": the world reads the starting fingerprint: " _ tDifferences)
}

/// Checks that the answer <var>body</var> fits the shape file as the install copied it.
Method AssertFits(body)
{
    $$$ThrowOnError(##class(OcuRush.Test.Shape).LoadState(.tSchema))
    Set tFaults = ##class(OcuRush.Test.Shape).Check(body, tSchema, .tList)
    Do $$$AssertEquals(tFaults, 0, "the state fits the shape file: " _ tList.%ToJSON())
}

/// <b>GET /state</b> as <method>Get</method> sends it, with the answer checked to be 200 and to fit the shape file; <var>body</var> returns
/// the parsed answer. Returns the HTTP status.
Method Read(Output body, Output ms As %Numeric) As %Integer
{
    Set tStatus = ..Get("/state", .body, .ms)
    Do $$$AssertEquals(tStatus, 200, "GET /state is answered 200")
    If tStatus = 200 Do ..AssertFits(body)
    Return tStatus
}

/// Reads the state every 0.25 second until its phase is <b>scenes</b> (at most 40 times); <var>body</var> returns the last answer.
Method ReadUntilScenes(Output body)
{
    For i = 1:1:40 {
        Do ..Read(.body)
        If $IsObject(body) && $IsObject(body.%Get("game")) && (body.game.phase = "scenes") Quit
        Hang 0.25
    }
}

/// Reads the state (<method>Read</method>) every <var>pause</var> second (0.02 by default), at most <var>rounds</var> times (150 by default), until
/// its first scene's decision has the status <var>status</var> (<b>applied</b> by default; for <b>applied</b> the scene must be <b>applied</b>
/// too) and, when <var>productStatus</var> is not "", that product status. The decision is the last write of the transaction that carries the
/// choice out, and a read may see that transaction's earlier writes before it commits; <var>body</var> returns the last answer and <var>ms</var>
/// the milliseconds those reads and waits took (a sum of the reads' own timings and of the rounds' pauses). Returns 1 when the wanted statuses
/// were read.
Method ReadUntilApplied(Output body, Output ms As %Numeric, status As %String = "applied", productStatus As %String = "", rounds As %Integer = 150, pause As %Numeric = 0.02) As %Boolean
{
    Set ms = 0, tDone = 0
    For i = 1:1:rounds {
        Do ..Read(.body, .tReadMs)
        Set ms = ms + tReadMs
        Set tDone = $IsObject(body) && $IsObject(body.%Get("scenes")) && (body.scenes.%Size() > 0)
        Set tDone = tDone && ((status '= "applied") || (body.scenes.%Get(0).status = "applied"))
        Set tDone = tDone && $IsObject(body.scenes.%Get(0).%Get("decision")) && (body.scenes.%Get(0).decision.%Get("status") = status)
        Set tDone = tDone && ((productStatus = "") || (body.scenes.%Get(0).decision.%Get("productStatus") = productStatus))
        If tDone Quit
        Hang pause
        Set ms = ms + (pause * 1000)
    }
    Return tDone
}

/// Puts the humidity scene of the day of the expiry scene <var>expiryUid</var> to <b>failed</b> in the store (with the words of <parameter>OcuRush.Engine.Advance.FAILEDTEXT</parameter>), so that
/// the expiry scene alone decides whether the day can go on, for a test that is about that scene only. The scene's own process is not touched. Returns the humidity scene's id.
Method FailDamp(expiryUid As %String) As %String
{
    Set tUid = $Replace(expiryUid, "-expiry-", "-humidity-")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE OcuRush_Store.Scene SET Status = 'failed', Message = ? WHERE SceneId = ?", ##class(OcuRush.Engine.Advance).Words(##class(OcuRush.Engine.Advance).#FAILEDTEXT), tUid)
    Do $$$AssertEquals(tRS.%ROWCOUNT, 1, "the day's humidity scene is put failed, so that the expiry scene alone holds the day")
    Return tUid
}

/// Reads the state (<method>Read</method>) every <var>pause</var> second, at most <var>rounds</var> times, until every scene of the day is <b>applied</b> with its decision <b>applied</b>;
/// <var>body</var> returns the last answer and <var>ms</var> the milliseconds those reads and waits took. Returns 1 when they are.
Method ReadUntilAllApplied(Output body, Output ms As %Numeric, rounds As %Integer = 150, pause As %Numeric = 0.02) As %Boolean
{
    Set ms = 0, tDone = 0
    For i = 1:1:rounds {
        Do ..Read(.body, .tReadMs)
        Set ms = ms + tReadMs
        Set tDone = $IsObject(body) && $IsObject(body.%Get("scenes")) && (body.scenes.%Size() > 0)
        If tDone {
            Set tIter = body.scenes.%GetIterator()
            While tIter.%GetNext(, .tScene) {
                If (tScene.status '= "applied") || '$IsObject(tScene.%Get("decision")) || (tScene.decision.%Get("status") '= "applied") Set tDone = 0
            }
        }
        If tDone Quit
        Hang pause
        Set ms = ms + (pause * 1000)
    }
    Return tDone
}

/// A day advanced through the route and read until its scene is ready; returns the scene's id and, in <var>body</var>, the last state.
Method ReadyScene(Output body) As %String
{
    Set tUid = "OCR-" _ ##class(OcuRush.Engine.Reset).Run() _ "-D1-expiry-1"
    Do ..AdvanceDay(.tAdvance)
    Do ..ReadUntilScenes(.body)
    Do $$$AssertEquals(body.game.phase, "scenes", "the state reaches the phase scenes")
    Return tUid
}

/// The call log rows of run <var>run</var> and day <var>day</var> whose event uid is <var>eventUid</var> ("" for none), as the JSON text of
/// an array of <b>{method, path, status, ms}</b> in the order they were written. With <var>noScene</var> 1, <var>eventUid</var> is not used and the rows are those that
/// belong to no scene of that day, as the state's <b>dayCalls</b> lists them: an empty event uid, or one that is not the id of a scene of that run and day.
ClassMethod CallRows(run As %Integer, day As %Integer, eventUid As %String, noScene As %Boolean = 0) As %String
{
    Set tRows = []
    If noScene {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT SceneId FROM OcuRush_Store.Scene WHERE Run = ? AND Day = ?", run, day)
        While tRS.%Next() {
            Set tScene(tRS.%GetData(1)) = ""
        }
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Method, Path, Status, Ms, EventUid FROM OcuRush_Store.CallLog WHERE Run = ? AND Day = ? ORDER BY ID", run, day)
    While tRS.%Next() {
        Set tUid = tRS.%GetData(5)
        If noScene {
            If (tUid '= "") && $Data(tScene(tUid)) Continue
        } ElseIf tUid '= eventUid {
            Continue
        }
        Do tRows.%Push({"method": (tRS.%GetData(1)), "path": (tRS.%GetData(2)), "status": (+tRS.%GetData(3)), "ms": (+tRS.%GetData(4))})
    }
    Return tRows.%ToJSON()
}

/// The largest id of the call log.
ClassMethod LastCall() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MAX(ID) FROM OcuRush_Store.CallLog")
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

/// The number of call log rows after <var>id</var>, and how many of those carry the run <var>run</var>, no day and no event uid, as
/// <b>total|those</b>.
ClassMethod CallsAfter(id As %Integer, run As %Integer) As %String
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*), SUM(CASE WHEN Run = ? AND Day IS NULL AND (EventUid IS NULL OR EventUid = '') THEN 1 ELSE 0 END) FROM OcuRush_Store.CallLog WHERE ID > ?", run, id)
    Do tRS.%Next()
    Return +tRS.%GetData(1) _ "|" _ +tRS.%GetData(2)
}

/// The game's state as one string: the run, the game row and the number of scene rows.
ClassMethod State() As %String
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Scene")
    Do tRS.%Next()
    Return ##class(OcuRush.Engine.Reset).Run() _ "|" _ $Select($IsObject(tGame): tGame.Season _ "|" _ tGame.Day _ "|" _ tGame.Date _ "|" _ tGame.Status, 1: "none") _ "|" _ tRS.%GetData(1)
}

}
