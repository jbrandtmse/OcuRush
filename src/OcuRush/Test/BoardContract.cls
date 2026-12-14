/// Pins the written contract of the day's board and the season's result (Story 3.4b, QA; AD-6, AD-8, AD-9, AD-14) on an installed instance, without a running game: the business KPI <b>OcuRushLedger</b> is
/// listed exactly as ruled (name, label, a description of 100 characters, the cube, the measure, the two dimensions, no issue and no <b>kpiConditions</b> key), the product holds it as listed and a second ensure
/// writes nothing (a drifted description is stored and put back); and the shape file <b>tests/contract/state-shape.json</b>, as the install copied it, describes <b>board</b> and <b>result</b> in the ruled words,
/// requires their inner keys, accepts a board and a result that <class>OcuRush.Engine.Board</class> composes, and names each misfit with its JSON path. It reads the shape file and the product's KPI definition,
/// makes no game and keeps nothing: the call log rows its product calls make are removed after each test (<class>OcuRush.Test.ScratchCase</class>).
Class OcuRush.Test.BoardContract Extends OcuRush.Test.ScratchCase
{

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The ledger KPI's definition as the story rules it (Design Notes 1(a)), in the order the list gives its keys.
ClassMethod Ruled() As %DynamicObject
{
    Return {"name": "OcuRushLedger", "label": "OcuRush ledger", "description": "Sum of the signed dollar amounts of the ledger lines of an OcuRush game, by account and by game day.", "type": "DeepSee", "baseObject": "RushLedger", "status": "Active", "issueKpi": false, "deepseeKpiSpec": {"namespace": "SC", "cube": "OcuRushLedgerCube", "kpiMeasure": "Amount", "valueType": "raw", "kpiDimensions": [{"name": "account", "label": "Account", "cubeDimension": "[Account].[H1].[Account]"}, {"name": "day", "label": "Game day", "cubeDimension": "[Day].[H1].[Day]"}]}}
}

/// Notes the call log, so that the rows the test's product calls make are removed after it.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Do ..MarkCallLog()
    Return ##super(testname)
}

/// Puts the stored definition back as the list gives it, also after a failed test, then removes the call log rows made since the mark.
Method OnAfterOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Product.Issues).EnsureKpiDefinition(##class(OcuRush.Install.KpiDefinitions).ForTask("ledger"), .tChange)
    Set tDone = ##super(testname)
    Return $Select($$$ISERR(tSC): tSC, 1: tDone)
}

/// The list holds the ledger KPI exactly as ruled and not among the issue-raising KPIs, the description is 100 characters and the definition has no <b>kpiConditions</b> key (the product drops an empty list, so
/// a definition holding one would read <b>updated</b> on every activation); the product holds it as listed (<b>unchanged</b>), a drifted description is stored (<b>updated</b>) and put back by the installer step, and
/// a second run of that step writes nothing to the KPI (<b>unchanged</b>).
Method TestTheLedgerKpiIsDefinedAsRuled()
{
    Set tWant = ##class(OcuRush.Install.KpiDefinitions).ForTask("ledger")
    If '$$$AssertTrue($IsObject(tWant), "the list holds the ledger task's KPI") Return
    Do $$$AssertEquals(tWant.%ToJSON(), ..Ruled().%ToJSON(), "the definition is the ruled one, word for word")
    Do $$$AssertEquals($Length(tWant.description), 100, "its description is 100 characters")
    Do $$$AssertTrue('tWant.deepseeKpiSpec.%IsDefined("kpiConditions"), "it has no kpiConditions key")
    Set tIssueKpis = "", tIter = ##class(OcuRush.Install.KpiDefinitions).List().kpis.%GetIterator()
    While tIter.%GetNext(, .tKpi) {
        If tKpi.definition.name = "OcuRushLedger" Set tIssueKpis = tIssueKpis _ "x"
    }
    Do $$$AssertEquals(tIssueKpis, "", "it is not among the issue-raising KPIs")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tWant, .tChange), "the definition is made sure")
    Do $$$AssertEquals(tChange, "unchanged", "the product holds the definition as the list gives it")
    Set tDrifted = {}.%FromJSON(tWant.%ToJSON())
    Set tDrifted.description = "drifted"
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tDrifted, .tChange), "the stored definition is drifted")
    Do $$$AssertEquals(tChange, "updated", "the drift is stored")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Do $$$AssertStatusOK(##class(OcuRush.Install.Installer).EnsureKpis(tSeason), "the KPIs are made sure by the installer step")
    Do $$$AssertStatusOK(##class(OcuRush.Product.Issues).EnsureKpiDefinition(tWant, .tChange), "the definition is read again")
    Do $$$AssertEquals(tChange, "unchanged", "the installer step put the KPI back as the list gives it")
}

/// The shape file describes the two members in the ruled words and keeps their type (<b>object</b> or <b>null</b>) and their required inner keys: <b>board</b> requires <b>day</b>, <b>date</b> and <b>figures</b>, each
/// of its figures <b>slot</b>, <b>label</b>, <b>value</b>, <b>text</b> and <b>source</b>; <b>result</b> requires <b>season</b>, <b>lines</b> and <b>figures</b>, each line <b>id</b> and <b>text</b>, each figure <b>slot</b>,
/// <b>value</b>, <b>text</b> and <b>source</b> and no label. A board and a result composed by <method>OcuRush.Engine.Board.Compose</method> fit it; a board with a figure with no source, a board with no figures, a figure with no
/// label, and a result with a line with no text or a figure with no value each misfit, and the fault names the JSON path and the key.
Method TestTheShapeFileDescribesTheBoardAndTheResult()
{
    Do $$$AssertStatusOK(##class(OcuRush.Test.Shape).LoadState(.tSchema), "the shape file is read")
    If '$IsObject($Get(tSchema)) Return
    Set tBoard = tSchema.properties.board, tResult = tSchema.properties.result
    Do $$$AssertEquals(tBoard.description, "The day's board: null until every scene of the day is settled; its figures come from the product's KPIs and the season's score rule.", "the board's description is the ruled one")
    Do $$$AssertEquals(tResult.description, "The season's result: null until the season's last day is settled.", "the result's description is the ruled one")
    Do $$$AssertEquals(tBoard.type.%ToJSON() _ "|" _ tResult.type.%ToJSON(), "[""object"",""null""]|[""object"",""null""]", "both stay an object or null")
    Do $$$AssertEquals(tBoard.required.%ToJSON() _ "|" _ tBoard.properties.figures.items.required.%ToJSON(), "[""day"",""date"",""figures""]|[""slot"",""label"",""value"",""text"",""source""]", "the board and its figures require their keys")
    Do $$$AssertEquals(tResult.required.%ToJSON() _ "|" _ tResult.properties.lines.items.required.%ToJSON() _ "|" _ tResult.properties.figures.items.required.%ToJSON(), "[""season"",""lines"",""figures""]|[""id"",""text""]|[""slot"",""value"",""text"",""source""]", "the result, its lines and its figures require their keys")
    Set tSeason = ##class(OcuRush.Test.BoardRule).Season(100000, ##class(OcuRush.Test.BoardRule).ThreeDays())
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Board).Compose(3, "2026-12-16", ##class(OcuRush.Test.BoardRule).Answers(), tSeason, .tMadeBoard, .tMadeResult), "a board and a result are composed")
    Set tState = ##class(OcuRush.Test.StateRule).DayZero()
    Set tState.game = {"season": "fixture-3day", "day": 3, "date": "2026-12-16", "phase": "seasonEnd"}
    Set tState.board = tMadeBoard, tState.result = tMadeResult
    Do $$$AssertEquals(##class(OcuRush.Test.Shape).Check(tState, tSchema, .tList), 0, "a state with the composed board and result fits the shape file: " _ tList.%ToJSON())
    Set tBad = {}.%FromJSON(tState.%ToJSON())
    Do tBad.board.figures.%Get(0).%Remove("source")
    Do $$$AssertEquals(..Misfits(tBad, tSchema), "$.board.figures[0]: the key 'source' is missing.", "a board figure with no source misfits at its path")
    Set tBad = {}.%FromJSON(tState.%ToJSON())
    Do tBad.board.figures.%Get(5).%Remove("label")
    Do $$$AssertEquals(..Misfits(tBad, tSchema), "$.board.figures[5]: the key 'label' is missing.", "a board figure with no label misfits at its path")
    Set tBad = {}.%FromJSON(tState.%ToJSON())
    Do tBad.board.%Remove("figures")
    Do $$$AssertEquals(..Misfits(tBad, tSchema), "$.board: the key 'figures' is missing.", "a board with no figures misfits at its path")
    Set tBad = {}.%FromJSON(tState.%ToJSON())
    Do tBad.result.lines.%Get(2).%Remove("text")
    Do $$$AssertEquals(..Misfits(tBad, tSchema), "$.result.lines[2]: the key 'text' is missing.", "a result line with no text misfits at its path")
    Set tBad = {}.%FromJSON(tState.%ToJSON())
    Do tBad.result.figures.%Get(4).%Remove("value")
    Do $$$AssertEquals(..Misfits(tBad, tSchema), "$.result.figures[4]: the key 'value' is missing.", "a result figure with no value misfits at its path")
    Set tBad = {}.%FromJSON(tState.%ToJSON())
    Set tBad.board.day = "3"
    Do $$$AssertEquals(..Misfits(tBad, tSchema), "$.board.day: expected integer, found string.", "a board day that is not a number misfits at its path")
}

/// The faults of <var>state</var> against <var>schema</var>, one sentence each, separated by a space.
ClassMethod Misfits(state As %DynamicObject, schema As %DynamicObject) As %String
{
    Do ##class(OcuRush.Test.Shape).Check(state, schema, .tFaults)
    Set tPaths = "", tIter = tFaults.%GetIterator()
    While tIter.%GetNext(, .tFault) {
        Set tPaths = tPaths _ $Select(tPaths = "": "", 1: " ") _ tFault
    }
    Return tPaths
}

}
