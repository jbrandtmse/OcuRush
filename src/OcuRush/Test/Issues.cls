/// Pins the product raise of an event's issue and the reset that removes it (AD-2, AD-5) on an installed instance whose
/// active season is <b>fixture-3day</b>: activation makes the KPI definition of each event kind its scenes use, repeats
/// it without a write and puts a drifted one back; the documented <b>kpiissues</b> call as the service user raises one issue
/// for an expiry event row and none for the row of a kind that no KPI raises; every issue-raising KPI's description fits the product's issue field; a reset deletes the game's issues and analyses (no test here makes an
/// option) and its fingerprint, which counts analyses, is the starting one within a second; an analysis whose issue was deleted earlier goes
/// too, and an issue that is not the game's stays with its analysis; a kind with no KPI definition is an error that sends nothing. Each test writes its own event rows with its own
/// uids (<b>OCR-&lt;run&gt;-D1-&lt;kind&gt;-&lt;n&gt;</b>, a new <b>n</b> every time), and the rows, issues and analyses it
/// made are gone after it. It resets and raises issues, so it runs only on a throwaway stack.
Class OcuRush.Test.Issues Extends OcuRush.Test.GameCase
{

/// The KPI of the expiry event kind.
Parameter KPI = "OcuRushExpiry";

/// The KPI of the supplier event kind.
Parameter SUPPLIERKPI = "OcuRushSupplierLate";

/// The most characters of the product's issue field <b>description</b>, which an issue-raising KPI's description fills.
Parameter DESCRIPTIONMAX = 128;

/// The path of the KPI definition of <parameter>KPI</parameter>.
Parameter KPIPATH = "/api/SC/scbi/v1/kpi/definitions/OcuRushExpiry";

/// The name of the analysis process the tests ask for; the product has none by that name, and a request for it makes a
/// failed analysis, which is all a test needs to count.
Parameter NOPROCESS = "OcuRush No Such Process";

/// The number the next event uid of this class's tests holds; it only goes up.
Property Seq As %Integer [ InitialExpression = 0 ];

/// The uids of the event rows the running test wrote, as a dynamic array; deleted after the test.
Property Events As %DynamicArray;

/// The uids (a space between two) of the issues that are not the game's, if the running test made any; deleted after the test.
Property OtherIssue As %String;

Method OnBeforeOneTest(testname As %String) As %Status
{
    Set ..Events = [], ..OtherIssue = ""
    Return ##super(testname)
}

/// Puts the expiry KPI definition back as the list gives it (a test may leave it changed), deletes the issue that is not the
/// game's (which leaves its analysis without an issue) and the event rows the test wrote, then the base class puts the game
/// back at day 0 (which deletes the game's issues and every analysis of a game issue or of no issue) and removes the call log
/// rows.
Method OnAfterOneTest(testname As %String) As %Status
{
    Try {
        Do ##class(OcuRush.Product.Issues).EnsureKpiDefinition(##class(OcuRush.Install.KpiDefinitions).ForKind("expiry"))
        Do ##class(OcuRush.Product.Issues).EnsureKpiDefinition(##class(OcuRush.Install.KpiDefinitions).ForKind("supplier"))
        Do ##class(OcuRush.Product.Security).EnsureKpiListingAccess("OcuRushHumidityCube")
        If $$$ISOK(##class(OcuRush.Season.Active).Copy(.tActive)) Do ##class(OcuRush.Product.Issues).EnsureKpiDefinition(##class(OcuRush.Install.KpiDefinitions).ForKind("humidity", tActive.rules))
        For i = 1:1:$Length(..OtherIssue, " ") {
            If $Piece(..OtherIssue, " ", i) '= "" Do ##class(OcuRush.Product.Dataset).DeleteRecord("issues", $Piece(..OtherIssue, " ", i))
        }
        If $IsObject(..Events) {
            Set tIter = ..Events.%GetIterator()
            While tIter.%GetNext(, .tUid) {
                Do ##class(OcuRush.Product.Dataset).DeleteRecord("rushevents", tUid)
            }
        }
    } Catch ex {
    }
    Return ##super(testname)
}

/// Writes one event row of the kind <var>kind</var> for day 1 with the next uid, notes it for the clean-up and returns
/// its uid.
Method WriteEvent(kind As %String) As %String
{
    Set tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tUid = "OCR-" _ tRun _ "-D1-" _ kind _ "-" _ $Increment(i%Seq)
    Set tBody = {"uid": (tUid), "run": (tRun), "day": 1, "gameDate": "2026-12-14", "kind": (kind), "payload": "{}"}
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ "rushevents", tBody, , {"run": (tRun)}), "the " _ kind _ " event row " _ tUid _ " is written")
    Do ..Events.%Push(tUid)
    Return tUid
}

/// Rebuilds OcuRush's cubes, so that the event cube holds the rows written, and raises the issues of
/// <parameter>KPI</parameter>; <var>result</var> returns the product's answer.
Method Raise(Output result)
{
    Set tContext = {"run": (##class(OcuRush.Engine.Reset).Run())}
    Do $$$AssertStatusOK(##class(OcuRush.Product.Cubes).BuildOwnCubes(##class(OcuRush.Install.CustomObjects).List().cubes), "the cubes are built with the event rows")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).RaiseKpiIssues(..#KPI, .result, tContext), "the KPI's issues are raised")
}

/// The issues the product holds whose impacted object is <var>uid</var>, as a dynamic array.
ClassMethod IssuesOf(uid As %String) As %DynamicArray
{
    $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues))
    Set tFound = []
    Set tIter = tIssues.%GetIterator()
    While tIter.%GetNext(, .tIssue) {
        If tIssue.impactedObjectId = uid Do tFound.%Push(tIssue)
    }
    Return tFound
}

/// Starts an analysis of the issue <var>issueUid</var> with a process the product does not have, which makes one failed
/// analysis through the documented call.
Method Analyze(issueUid As %String)
{
    Set tSC = ##class(OcuRush.Product.Issues).StartAnalysis(issueUid, ..#NOPROCESS, {"run": (##class(OcuRush.Engine.Reset).Run())})
    Do $$$AssertStatusOK(tSC, "an analysis of the issue " _ issueUid _ " is made")
}

/// The fingerprint now, as a dynamic object.
ClassMethod Fingerprint() As %DynamicObject
{
    $$$ThrowOnError(##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint))
    Return tFingerprint
}

/// The call log rows made since the mark as a text of one <b>METHOD path</b> per line.
Method CallsSince() As %String
{
    Set tText = ""
    Set tIter = ..CallLogRowsSince().%GetIterator()
    While tIter.%GetNext(, .tId) {
        Set tRow = ##class(OcuRush.Store.CallLog).%OpenId(tId)
        Set tText = tText _ tRow.Method _ " " _ tRow.Path _ $Char(10)
    }
    Return tText
}

/// The number of lines of <var>text</var> that start with <var>prefix</var>.
ClassMethod LinesWith(text As %String, prefix As %String) As %Integer
{
    Set tCount = 0
    For i = 1:1:$Length(text, $Char(10)) {
        If $Extract($Piece(text, $Char(10), i), 1, $Length(prefix)) = prefix Set tCount = tCount + 1
    }
    Return tCount
}

/// An activation leaves the KPI definition of the expiry kind as the list gives it: after the test's own activation it is
/// there with the issue flag and the cube; the same activation again asks for the definition and writes nothing; after a
/// change of its label through the product's call, the next activation puts one PUT right and the label back. The
/// <b>Season:</b> line is the one an activation of the active season prints.
Method TestActivationDefinesTheKpiOfEachSceneKind()
{
    Set tWant = ##class(OcuRush.Install.KpiDefinitions).ForKind("expiry")
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the season is activated: " _ tText)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("GET", ..#KPIPATH, , .tDefinition, , .tHttp), "the definition is read")
    Do $$$AssertEquals(tHttp, 200, "the product holds the definition")
    Do $$$AssertEquals(tDefinition.issueKpi, 1, "it raises issues")
    Do $$$AssertEquals(tDefinition.deepseeKpiSpec.cube, "OcuRushEventCube", "over the event cube")
    Do $$$AssertEquals(tDefinition.%Get("name"), ..#KPI, "under its name")
    Do $$$AssertEquals(tDefinition.analysisService, "OcuRush Scene", "with the scene process as its analysis service")
    Set tWantSupplier = ##class(OcuRush.Install.KpiDefinitions).ForKind("supplier")
    Set tSupplierPath = "/api/SC/scbi/v1/kpi/definitions/" _ ..#SUPPLIERKPI
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("GET", tSupplierPath, , .tSupplierDefinition, , .tHttp), "the supplier definition is read")
    Do $$$AssertEquals(tHttp, 200, "the product holds the supplier definition")
    Do $$$AssertEquals(tSupplierDefinition.issueKpi _ "|" _ tSupplierDefinition.deepseeKpiSpec.cube _ "|" _ tSupplierDefinition.%Get("name") _ "|" _ tSupplierDefinition.analysisService, "1|OcuRushEventCube|" _ ..#SUPPLIERKPI _ "|OcuRush Scene", "it raises issues over the event cube, under its name, with the scene process as its analysis service")
    Do ..MarkCallLog()
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the season is activated again: " _ tText)
    Set tHash = $Extract(##class(OcuRush.Season.Active).Dataset(), 1, 12)
    Do $$$AssertTrue(tText [ ("Season: " _ ..#SEASON _ " active; dataset " _ tHash _ " already loaded"), "the season line is the same: " _ tText)
    Set tCalls = ..CallsSince()
    Do $$$AssertEquals(..LinesWith(tCalls, "GET " _ ..#KPIPATH), 1, "the definition was asked for once: " _ tCalls)
    Do $$$AssertEquals(..LinesWith(tCalls, "GET " _ tSupplierPath), 1, "the supplier definition was asked for once")
    Do $$$AssertEquals(..LinesWith(tCalls, "POST /api/SC/scbi/v1/kpi/definitions") + ..LinesWith(tCalls, "PUT /api/SC/scbi/v1/kpi/definitions"), 0, "nothing was written to the definitions: " _ tCalls)
    Set tDrift = {}.%FromJSON(tWant.%ToJSON())
    Set tDrift.label = "OcuRush drifted label"
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("PUT", ..#KPIPATH, tDrift), "the label is changed through the product's call")
    Set tDriftSupplier = {}.%FromJSON(tWantSupplier.%ToJSON())
    Set tDriftSupplier.label = "OcuRush drifted label"
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("PUT", tSupplierPath, tDriftSupplier), "the supplier label is changed through the product's call")
    Do ..MarkCallLog()
    Set tSC = ..CallText("OcuRush.Install.Installer", "ActivateSeason", .tText, ..#SEASON)
    Do $$$AssertStatusOK(tSC, "the season is activated after the change: " _ tText)
    Set tCalls = ..CallsSince()
    Do $$$AssertEquals(..LinesWith(tCalls, "PUT " _ ..#KPIPATH), 1, "one PUT put the definition right: " _ tCalls)
    Do $$$AssertEquals(..LinesWith(tCalls, "PUT " _ tSupplierPath), 1, "one PUT put the supplier definition right")
    Do $$$AssertEquals(..LinesWith(tCalls, "POST /api/SC/scbi/v1/kpi/definitions"), 0, "no POST was needed: " _ tCalls)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("GET", ..#KPIPATH, , .tAfter), "the definition is read again")
    Do $$$AssertEquals(tAfter.label, tWant.label, "the label is back")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Gateway).Rest("GET", tSupplierPath, , .tAfterSupplier), "the supplier definition is read again")
    Do $$$AssertEquals(tAfterSupplier.label, tWantSupplier.label, "the supplier label is back")
}

/// An expiry event row and an event row of a kind that no KPI raises (<b>unraised</b>), the event cube rebuilt and the documented call sent as the service user:
/// the product holds exactly one issue, for the expiry row, raised by the expiry KPI over an object of the type RushEvent,
/// and none for the other row. (A row of the kind <b>supplier</b> is not the control, since the supplier KPI raises an issue for it.) The product's own task may raise the same issue first, so the test reads the issues
/// held and not what the call says is new.
Method TestAnExpiryEventRaisesOneIssue()
{
    Set tExpiry = ..WriteEvent("expiry"), tOther = ..WriteEvent("unraised")
    Do ..Raise(.tResult)
    Do $$$AssertTrue($IsObject(tResult) && (tResult.%Get("totalImpactedRecords") >= 1), "the call counted the expiry row: " _ $Select($IsObject(tResult): tResult.%ToJSON(), 1: "no answer"))
    Set tIssues = ..IssuesOf(tExpiry)
    Do $$$AssertEquals(tIssues.%Size(), 1, "exactly one issue for the expiry row")
    If tIssues.%Size() = 1 {
        Do $$$AssertEquals(tIssues.%Get(0).triggerObjectId, ..#KPI, "it was raised by the expiry KPI")
        Do $$$AssertEquals(tIssues.%Get(0).impactedObjectType, "RushEvent", "its impacted object is a RushEvent")
    }
    Do $$$AssertEquals(..IssuesOf(tOther).%Size(), 0, "no issue for the row of a kind no KPI raises")
    Do $$$AssertEquals(..Fingerprint().issues, 1, "the product holds that one issue and no other")
}

/// A game issue with an analysis: the fingerprint counts one issue and one analysis, and a reset takes at most a second,
/// leaves no call log row without a run (its own calls carry the run) and returns the starting fingerprint.
Method TestResetDeletesTheGameIssuesAndAnalyses()
{
    Set tUid = ..WriteEvent("expiry")
    Do ..Raise()
    Set tIssues = ..IssuesOf(tUid)
    Do $$$AssertEquals(tIssues.%Size(), 1, "the game issue is raised")
    If tIssues.%Size() '= 1 Return
    Do ..Analyze(tIssues.%Get(0).uid)
    Set tBefore = ..Fingerprint()
    Do $$$AssertEquals(tBefore.issues _ "|" _ tBefore.analyses, "1|1", "before the reset: one issue and one analysis: " _ tBefore.%ToJSON())
    Set tRunless = ..RunlessRows()
    Set tSeconds = ..Timed(.tSC)
    Do $$$AssertStatusOK(tSC, "the reset succeeds")
    Do $$$AssertTrue(tSeconds <= 1, "the reset takes at most 1 s: " _ tSeconds)
    Do $$$AssertEquals(..RunlessRows(), tRunless, "the reset's own calls carry the run, so it adds no call log row without one")
    Set tAfter = ..Fingerprint()
    Do $$$AssertEquals(tAfter.issues _ "|" _ tAfter.analyses, "0|0", "after the reset: no issue and no analysis: " _ tAfter.%ToJSON())
    Do $$$AssertEquals(tAfter.%ToJSON(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), "the fingerprint is the starting fingerprint")
    Do $$$AssertEquals(..IssuesOf(tUid).%Size(), 0, "the game issue is gone")
}

/// An analysis whose issue was deleted through the documented call stays behind (the product leaves it), and a reset removes
/// it: the fingerprint counts it before and does not after.
Method TestResetDeletesAnOrphanAnalysis()
{
    Set tUid = ..WriteEvent("expiry")
    Do ..Raise()
    Set tIssues = ..IssuesOf(tUid)
    Do $$$AssertEquals(tIssues.%Size(), 1, "the game issue is raised")
    If tIssues.%Size() '= 1 Return
    Do ..Analyze(tIssues.%Get(0).uid)
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("issues", tIssues.%Get(0).uid, {"run": (##class(OcuRush.Engine.Reset).Run())}), "the issue is deleted through the documented call")
    Set tBefore = ..Fingerprint()
    Do $$$AssertEquals(tBefore.issues _ "|" _ tBefore.analyses, "0|1", "before the reset: no issue, and its analysis is left: " _ tBefore.%ToJSON())
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the reset succeeds")
    Set tAfter = ..Fingerprint()
    Do $$$AssertEquals(tAfter.analyses, 0, "the orphan analysis is gone")
    Do $$$AssertEquals(tAfter.%ToJSON(), ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON(), "the fingerprint is the starting fingerprint")
}

/// Makes an issue whose impacted object is a kit lot, which is not a game row, through the documented data API; notes it
/// for the clean-up and returns its uid.
Method WriteOtherIssue() As %String
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords(..#LOTAPI, .tLots), "the kit lots are listed")
    Set tUid = $System.Util.CreateGUID()
    Set tBody = {"uid": (tUid), "triggerType": "KPI", "triggerObjectId": "OcuRushOther", "impactedObjectType": "ProductInventory", "impactedObjectId": (tLots.%Get(0).uid), "status": "open", "severity": 2}
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ "issues", tBody), "an issue for a kit lot is written")
    Set ..OtherIssue = tUid
    Return tUid
}

/// A reset deletes the game's issues and analyses only: next to a game issue, an issue of a kit lot with an analysis of
/// its own is still there after the reset, with its analysis, and the game issue is gone.
Method TestResetLeavesAnIssueThatIsNotTheGames()
{
    Set tEvent = ..WriteEvent("expiry")
    Do ..Raise()
    Set tGame = ..IssuesOf(tEvent)
    Do $$$AssertEquals(tGame.%Size(), 1, "the game issue is raised")
    Set tOther = ..WriteOtherIssue()
    Do ..Analyze(tOther)
    Set tBefore = ..Fingerprint()
    Do $$$AssertEquals(tBefore.issues _ "|" _ tBefore.analyses, "2|1", "before the reset: two issues and the other issue's analysis: " _ tBefore.%ToJSON())
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the reset succeeds")
    Do $$$AssertEquals(..IssuesOf(tEvent).%Size(), 0, "the game issue is gone")
    Set tAfter = ..Fingerprint()
    Do $$$AssertEquals(tAfter.issues _ "|" _ tAfter.analyses, "1|1", "after the reset: the other issue and its analysis are left: " _ tAfter.%ToJSON())
}

/// The reset's issue deletion (the engine's prefix) and its analysis deletion (the product's prefix) tell a game issue by
/// one value.
Method TestTheIssuePrefixIsTheSnapshotPrefix()
{
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).#GAMEPREFIX, ##class(OcuRush.Engine.Snapshot).#GAMEPREFIX, "the product's game prefix is the engine's")
}

/// An issue the product raised by one of OcuRush's KPIs with no impacted object (DW-81) is a game issue: day 1 is ready, its event row is
/// deleted over the data API while the event cube still counts it, and the KPI's raise then closes the row's issue (<b>noLongerValid</b>)
/// and raises a new open issue with no <b>impactedObjectId</b>. A new game leaves no issue of the KPI and the starting fingerprint. The pure
/// rule <method>OcuRush.Product.Issues.IsGameIssue</method> says: an <b>OCR-</b> impacted object, or none with a listed KPI, is the game's; none
/// with another KPI, and a kit lot's uid with a listed KPI, are not.
Method TestAStrayIssueOfAGameKpiIsDeletedByTheReset()
{
    Set tKpis = $ListBuild(..#KPI)
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).IsGameIssue("OCR-3-D1-expiry-1", "OcuRushOther", tKpis), 1, "an OCR- impacted object is the game's whatever the KPI")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).IsGameIssue("", ..#KPI, tKpis), 1, "no impacted object and a listed KPI is the game's")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).IsGameIssue("", "OcuRushOther", tKpis), 0, "no impacted object and another KPI is not")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).IsGameIssue("LOT-0001", ..#KPI, tKpis), 0, "a kit lot's uid with a listed KPI is not")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).IsGameIssue("", ..#KPI), 0, "no listed KPI, no stray rule")
    Do $$$AssertEquals(##class(OcuRush.Product.Issues).IsGameIssue("", "", tKpis), 0, "no impacted object and no KPI is not")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).NewGame(), "a new game starts")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Turn).Advance(.tAdvance), "day 1 is advanced")
    Do $$$AssertTrue($IsObject(tAdvance) && $IsObject(tAdvance.events) && tAdvance.events.%Size(), "day 1 raised an event")
    If '$IsObject(tAdvance) || '$IsObject(tAdvance.events) || ('tAdvance.events.%Size()) Return
    Set tSceneId = tAdvance.events.%Get(0).id, tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tReady = 0
    For i = 1:1:300 {
        Do ##class(OcuRush.Engine.Turn).State(.tState)
        If $IsObject(tState.state) && (tState.state.game.phase = "scenes") {
            Set tReady = 1
            Quit
        }
        Hang 0.05
    }
    Do $$$AssertTrue(tReady, "the day's scene is ready")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).DeleteRecord("rushevents", tSceneId, {"run": (tRun)}), "the event row is deleted over the data API")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).RaiseKpiIssues(..#KPI, .tResult, {"run": (tRun)}), "the KPI's issues are raised again before the event cube is synchronized")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues), "the issues are listed")
    Set tStray = 0
    Set tIter = tIssues.%GetIterator()
    While tIter.%GetNext(, .tIssue) {
        If (tIssue.%Get("impactedObjectId") = "") && (tIssue.%Get("triggerObjectId") = ..#KPI) && (tIssue.%Get("status") = "open") Set tStray = tStray + 1
    }
    Do $$$AssertEquals(tStray, 1, "the product raised one open issue of the KPI with no impacted object: " _ tIssues.%ToJSON())
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(), "a new game starts again")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tAfter), "the issues are listed after the new game")
    Set tLeft = 0
    Set tIter = tAfter.%GetIterator()
    While tIter.%GetNext(, .tIssue) {
        If tIssue.%Get("triggerObjectId") = ..#KPI Set tLeft = tLeft + 1
    }
    Do $$$AssertEquals(tLeft, 0, "no issue of the KPI is left: " _ tAfter.%ToJSON())
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

/// Makes an issue with no impacted object, as the product leaves one when it closes the issue of a deleted event row (DW-81): the data API
/// refuses to write such an issue, so it is written for a kit lot and its impacted object is then cleared with a PATCH. <var>kpi</var> raised
/// it. It is noted for the clean-up; returns its uid.
Method WriteStrayIssue(kpi As %String) As %String
{
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords(..#LOTAPI, .tLots), "the kit lots are listed")
    Set tUid = $System.Util.CreateGUID()
    Set tBody = {"uid": (tUid), "triggerType": "KPI", "triggerObjectId": (kpi), "impactedObjectType": "ProductInventory", "impactedObjectId": (tLots.%Get(0).uid), "status": "open", "severity": 2}
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("POST", ..#DATAPATH _ "issues", tBody), "an issue of " _ kpi _ " is written")
    Set ..OtherIssue = ..OtherIssue _ " " _ tUid
    Do $$$AssertStatusOK(##class(OcuRush.Test.GatewayOpenDouble).Rest("PATCH", ..#DATAPATH _ "issues/" _ tUid, {"impactedObjectId": ""}), "its impacted object is cleared")
    Return tUid
}

/// The stray-issue rule of the reset (DW-81) is limited to OcuRush's own KPIs: an issue with no impacted object that another KPI raised
/// (<b>OcuRushOther</b>), with an analysis of its own, is still there after a reset, with its analysis, next to a game issue that
/// the reset deletes; and a stray issue of OcuRush's own KPI, made the same way and with an analysis of its own, is deleted with its analysis.
Method TestAStrayIssueOfAnotherKpiIsLeftByTheReset()
{
    Set tEvent = ..WriteEvent("expiry")
    Do ..Raise()
    Set tGame = ..IssuesOf(tEvent)
    Do $$$AssertEquals(tGame.%Size(), 1, "the game issue is raised")
    Set tUid = ..WriteStrayIssue("OcuRushOther"), tOwn = ..WriteStrayIssue(..#KPI)
    Do ..Analyze(tUid)
    Do ..Analyze(tOwn)
    Set tBefore = ..Fingerprint()
    Do $$$AssertEquals(tBefore.issues _ "|" _ tBefore.analyses, "3|2", "before the reset: three issues and the analyses of the two stray issues: " _ tBefore.%ToJSON())
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).Reset(), "the reset succeeds")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tAfter), "the issues are listed after the reset")
    Set tOther = 0, tMine = 0
    Set tIter = tAfter.%GetIterator()
    While tIter.%GetNext(, .tIssue) {
        If tIssue.uid = tUid Set tOther = tOther + 1
        If tIssue.uid = tOwn Set tMine = tMine + 1
    }
    Do $$$AssertEquals(tOther, 1, "the issue of another KPI is still there: " _ tAfter.%ToJSON())
    Do $$$AssertEquals(tMine, 0, "the stray issue of OcuRush's KPI is gone")
    Do $$$AssertEquals(..IssuesOf(tEvent).%Size(), 0, "the game issue is gone")
    Set tFinal = ..Fingerprint()
    Do $$$AssertEquals(tFinal.issues _ "|" _ tFinal.analyses, "1|1", "after the reset: the other issue and its analysis are left: " _ tFinal.%ToJSON())
}

/// <method>OcuRush.Product.Issues.CompleteWorkflow</method> refuses an issue uid with a slash and an empty option, and says that nothing was
/// sent: the error is the method's own, not an answer of the product or the gateway.
Method TestCompleteWorkflowRefusesABadUidAndAnEmptyOption()
{
    Set tSC = ##class(OcuRush.Product.Issues).CompleteWorkflow("a/b", "A", , .tStatus)
    Do $$$AssertStatusNotOK(tSC, "an issue uid with a slash is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "Nothing was sent", "and nothing was sent: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(tStatus, 0, "no HTTP status came back")
    Set tSC = ##class(OcuRush.Product.Issues).CompleteWorkflow("OCR-x-issue", "", , .tStatus)
    Do $$$AssertStatusNotOK(tSC, "an empty option is refused")
    Do $$$AssertTrue($System.Status.GetOneStatusText(tSC) [ "needs the selected option", "with the method's own words: " _ $System.Status.GetOneStatusText(tSC))
    Do $$$AssertEquals(tStatus, 0, "and no HTTP status came back")
}

/// A season whose scenes use a kind that has no KPI definition is an error that names the kind, and nothing is sent to the product for the kind
/// that has one: the definition's call log rows since the mark are none. The season is built in memory, with a scene of the kind <b>unraised</b>, which the loader would
/// refuse and which no definition lists; every kind of the vocabulary has its definition.
Method TestTheSecondKindNeedsItsOwnDefinition()
{
    Set tKinds = ##class(OcuRush.Content.Vocabulary).Get().kinds
    For i = 0:1:tKinds.%Size() - 1 {
        Do $$$AssertTrue(##class(OcuRush.Install.KpiDefinitions).ForKind(tKinds.%Get(i)) '= "", "the kind " _ tKinds.%Get(i) _ " has a KPI definition")
    }
    Set tSeason = ##class(OcuRush.Content.Season).%New()
    Set tSeason.id = "scratch-unraised"
    For tKind = "expiry", "unraised" {
        Set tScene = ##class(OcuRush.Content.Scene).%New()
        Set tScene.trigger = ##class(OcuRush.Content.Trigger).%New()
        Set tScene.trigger.kind = tKind
        Do tSeason.sceneObjects.Insert(tScene)
    }
    Do ..MarkCallLog()
    Set tSC = ##class(OcuRush.Install.Installer).EnsureKpis(tSeason)
    Do $$$AssertStatusNotOK(tSC, "a kind with no definition is an error")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue(tText [ "unraised", "the error names the kind")
    Do $$$AssertTrue(tText '[ "expiry", "it does not name the kind that has a definition: " _ tText)
    Set tCalls = ..CallsSince()
    Do $$$AssertEquals(tCalls [ "kpi/definitions", 0, "nothing was sent to the definitions: " _ tCalls)
    Do $$$AssertEquals(tCalls, "", "nothing was sent at all: " _ tCalls)
}

/// The condition of the humidity KPI as the product holds it, "" when it cannot be read.
ClassMethod HumidityCondition() As %String
{
    If $$$ISERR(##class(OcuRush.Product.Issues).KpiDefinition("OcuRushHumidity", .tDefinition)) || '$IsObject(tDefinition) Return ""
    Return tDefinition.deepseeKpiSpec.kpiConditions.%Get(0)
}

/// AC 5: activation keeps the humidity KPI at the season's damp-air line, and grants the KPI role the humidity cube's listing. With the active season's copy changed to the line 90,
/// <b>EnsureKpis</b>, the step of <b>ActivateSeason</b> that makes the KPIs, changes the product's condition from the members of 88 to the members of 90; with the real season it puts the members
/// of 88 back. With the role's privilege on the listing revoked, it grants it again.
Method TestActivationKeepsTheHumidityKpiAtTheSeasonsLine()
{
    Set tAt88 = ..HumidityCondition()
    Do $$$AssertEquals(tAt88, ##class(OcuRush.Engine.Humidity).Condition(88), "the product's humidity KPI holds the members of the season's line, 88")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the active season is copied")
    Set tSeason.rules.humidity.threshold = 90
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).EnsureKpis(tSeason), "the KPIs are made for a season whose line is 90")
    Set tAt90 = ..HumidityCondition()
    Do $$$AssertEquals(tAt90, ##class(OcuRush.Engine.Humidity).Condition(90), "the product's humidity KPI holds the members of 90")
    Do $$$AssertTrue((tAt90 '= tAt88) && (tAt90 '[ "&[88]") && (tAt90 [ "&[90]"), "and no longer those of 88")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tReal), "the active season is copied again")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).EnsureKpis(tReal), "the KPIs are made for the real season")
    Do $$$AssertEquals(..HumidityCondition(), tAt88, "the product's humidity KPI holds the members of 88 again")
    Set tTable = ##class(%Dictionary.CompiledClass).%OpenId(##class(%DeepSee.Utils).%GetCubeClass("OcuRushHumidityCube") _ ".Listing").SqlQualifiedNameQ
    Set tRevoke = ##class(%SQL.Statement).%ExecDirect(, "REVOKE SELECT ON " _ tTable _ " FROM " _ ##class(OcuRush.Product.Security).#KPIROLE)
    Do $$$AssertTrue(tRevoke.%SQLCODE >= 0, "the role's read of the humidity listing is revoked: " _ tRevoke.%SQLCODE)
    Do $$$AssertEquals(##class(OcuRush.Product.Security).KpiRoleState("OcuRushHumidityCube").listingSelect, 0, "the role no longer reads it")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).EnsureKpis(tReal), "the KPIs are made again")
    Do $$$AssertEquals(##class(OcuRush.Product.Security).KpiRoleState("OcuRushHumidityCube").listingSelect, 1, "and the role reads the humidity listing: the step granted it")
}

/// Every issue-raising KPI of <class>OcuRush.Install.KpiDefinitions</class> (its <b>kpis</b> list, one for each event kind) has a description of 1 to
/// <parameter>DESCRIPTIONMAX</parameter> characters: the product accepts a longer one, but then raises no issue and reports no error. The list holds the expiry
/// and the supplier KPI at least. Pure: it reads only the list.
Method TestEveryIssueKpiDescriptionFitsTheIssueField()
{
    Set tKpis = ##class(OcuRush.Install.KpiDefinitions).List().kpis
    Do $$$AssertTrue(tKpis.%Size() >= 2, "the list holds at least the expiry and the supplier KPI: " _ tKpis.%Size())
    Set tBad = ""
    Set tIter = tKpis.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tLength = $Length(tEntry.definition.%Get("description"))
        If (tLength < 1) || (tLength > ..#DESCRIPTIONMAX) Set tBad = tBad _ $Select(tBad = "": "", 1: ",") _ tEntry.kind _ "=" _ tLength
    }
    Do $$$AssertEquals(tBad, "", "every description is 1 to " _ ..#DESCRIPTIONMAX _ " characters; the ones that are not (kind=length): " _ tBad)
}

}
