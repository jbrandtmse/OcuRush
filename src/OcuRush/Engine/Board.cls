/// The day's board and the season's result (Story 3.4b; AD-8, AD-14). <method>Close</method>, called by <class>OcuRush.Engine.Turn</class> after the day is settled and before
/// the state is read, makes the board of the game day once, when every scene of the day is <b>applied</b> or <b>failed</b>, and keeps it in
/// <class>OcuRush.Store.Board</class>; on the season's last day it makes the season's result in the same step. A later read of the state shows the kept
/// board and result and makes nothing.
/// <p>Making a board syncs the product's cubes and rebuilds the ledger cube (<method>OcuRush.Engine.Reset.SyncCubes</method>; on the season's last day also the cubes that only the dashboard reads, <method>Cubes</method>), then reads, through the gateway, the
/// business KPI <b>OcuRushLedger</b> (the total, expanded by <b>account</b> and expanded by <b>day</b>) and the task-1 KPI over all suppliers
/// (<method>OcuRush.Engine.Suppliers.Overall</method>), each with the run alone as the call context (<method>Read</method>), and composes the figures with their labels and
/// sources (<method>Compose</method>, pure). A failure to make or keep the board is counted for the run and day (<class>OcuRush.Store.BoardFailure</class>) and is not returned: the state then
/// shows <b>board</b> null, the next read tries again, and after <parameter>ATTEMPTS</parameter> failures the day is not tried again. Only the first failure of a run and day writes an
/// engine-log row (code <b>board-not-made</b>). Before the board is kept the run is checked again: when the game moved on while the board was made, nothing is kept or counted and
/// one <b>refusal</b> row says so (AD-5).</p>
/// <p><b>The board</b> is <b>{day, date, figures}</b>, <b>figures</b> being nine <b>{slot, label, value, text, source}</b> in this order: <b>today</b> (the sum of the day's ledger lines),
/// <b>sales</b>, <b>stock</b>, <b>fees</b> and <b>purchases</b> (each account's sum so far this game, 0 for an account with no line), <b>score</b>, and <b>share</b>,
/// <b>onTime</b> and <b>delivered</b> (the task-1 KPI over all suppliers: its value and its counts). <b>The result</b> is <b>{season, lines, figures}</b>: <b>lines</b> are the four
/// <b>{id, text}</b> of <method>Texts</method> filled from <b>figures</b>, and <b>figures</b> are <b>{slot, value, text, source}</b> for <b>days</b>, <b>first</b>, <b>last</b>, <b>start</b>,
/// <b>score</b>, <b>sales</b>, <b>stock</b>, <b>fees</b>, <b>purchases</b>, <b>share</b>, <b>onTime</b> and <b>delivered</b>.</p>
/// <p><b>The score rule</b> (<method>Score</method>, DW-108): the score is the season's starting score (<b>rules.score.start</b>, <class>OcuRush.Content.Score</class>) plus the sum of the
/// amounts of every ledger line of the game, which is the unexpanded value of <b>OcuRushLedger</b>. The class holds no figure of the score. The task-1 KPI is shown and is not part of the score.
/// A score and a starting score are written with commas between the thousands and no currency sign (<method>OcuRush.Engine.Composer.FormatScore</method>), money with <method>OcuRush.Engine.Composer.FormatDollars</method>.</p>
/// The class takes no lock of its own (the turn that calls it holds the turn lock, never the world lock, and a player's reset runs under that turn lock, so the run check before the keep needs none), reads no clock and writes nothing to the current device.
Class OcuRush.Engine.Board Extends %RegisteredObject
{

/// The task name of the ledger KPI in <class>OcuRush.Install.KpiDefinitions</class>.
Parameter TASK = "ledger";

/// The failures to make the board of a run and day after which <method>Close</method> tries no more.
Parameter ATTEMPTS = 3;

/// The <b>Source</b> of the engine log's rows of <method>Close</method>.
Parameter LOGSOURCE = "OcuRush.Engine.Board:Close";

/// The most characters of a result line.
Parameter LINEMAX = 512;

/// The account figures of the board and the result, in order, which are the accounts the ledger holds.
Parameter ACCOUNTS = "sales,stock,fees,purchases";

/// The cube a board rebuilds, besides the product's cubes it synchronizes.
Parameter CUBE = "OcuRushLedgerCube";

/// The labels of the board's figures, by slot, and the lines of the result, in order, each <b>{id, text}</b> with the slots in braces. Public text: plain US English, no digit; every figure is a slot.
XData Texts [ MimeType = application/json ]
{
{
  "labels": {
    "today": "Ledger total today",
    "sales": "Sales so far",
    "stock": "Stock change at cost so far",
    "fees": "Fees so far",
    "purchases": "Purchases so far",
    "score": "Score",
    "share": "Supply shipments on time",
    "onTime": "On-time supply shipments",
    "delivered": "Delivered supply shipments"
  },
  "lines": [
    {"id": "end", "text": "The season is over after {days} game days, from {first} to {last}."},
    {"id": "score", "text": "Your score is {score}."},
    {"id": "madeOf", "text": "It started at {start}, and every ledger line your choices wrote moved it: sales {sales}, stock change at cost {stock}, fees {fees} and purchases {purchases}."},
    {"id": "suppliers", "text": "By the product's on-time KPI, {share} of delivered supply shipments arrived on time, {onTime} of {delivered}."}
  ]
}
}

/// The texts of the XData block <b>Texts</b> as a dynamic object <b>{labels, lines}</b>. Throws a status when the block is missing.
ClassMethod Texts() As %DynamicObject
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Texts")
    If '$IsObject(tXData) $$$ThrowStatus($$$ERROR($$$GeneralError, "The texts XData is missing from " _ $CLASSNAME() _ "."))
    Return {}.%FromJSON(tXData.Data)
}

/// The score rule (DW-108): the starting score <var>start</var> plus the total <var>total</var> of the game's ledger lines, to the cent. Pure.
ClassMethod Score(start As %Numeric, total As %Numeric) As %Numeric
{
    Return $Number(start + total, 2)
}

/// Makes the board of the game day, and the result on the season's last day, and keeps them (<class>OcuRush.Store.Board</class>), unless there is nothing to do: it does nothing and
/// returns OK unless the game is <b>open</b>, the day is at least 1, every scene of the day is <b>applied</b> or <b>failed</b> (a day with no scene counts as settled), the day has
/// no board yet and fewer than <parameter>ATTEMPTS</parameter> failures are counted for the run and day. Otherwise it makes the board (<method>Compute</method>), checks that the run
/// is still the current one, and keeps the board. A failure to make or keep it is counted (<method>OcuRush.Store.BoardFailure.Add</method>), writes one <b>failure</b> row of the
/// engine log, code <b>board-not-made</b>, source <parameter>LOGSOURCE</parameter>, when it is the first of the run and day, and still returns OK. When a reset is under way or the run
/// changed, nothing is kept or counted, and one <b>refusal</b> row of the same source names the old run. A status of the log calls is dropped. Only an error of its reads of the game and the store (before the attempt: the game row, the run,
/// <method>OcuRush.Store.Board.Has</method> and the settled check; after it: the run check before the keep) or of <method>OcuRush.Store.BoardFailure.Count</method> or
/// <method>OcuRush.Store.BoardFailure.Add</method> is returned.
ClassMethod Close() As %Status
{
    Try {
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT TOP 1 Day, ""Date"", Status FROM OcuRush_Store.Game ORDER BY ID")
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the game row failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        If 'tRS.%Next() Return $$$OK
        Set tDay = +tRS.%GetData(1), tDate = tRS.%GetData(2), tStatus = tRS.%GetData(3)
        If (tStatus '= "open") || (tDay < 1) Return $$$OK
        Set tRun = ##class(OcuRush.Engine.Reset).Run()
        If ##class(OcuRush.Store.Board).Has(tRun, tDay) Return $$$OK
        If '..Settled(tRun, tDay) Return $$$OK
        If ##class(OcuRush.Store.BoardFailure).Count(tRun, tDay) >= ..#ATTEMPTS Return $$$OK
        Set tSC = ..Compute(tRun, tDay, tDate, .tBoard, .tResult)
        Set tStale = ..Stale(tRun)
        If tStale '= "" {
            Do ##class(OcuRush.Engine.Log).Refusal(..#LOGSOURCE, tStale, "The game moved on while the board of day " _ tDay _ " was made, so nothing was kept.", tRun, tDay)
            Return $$$OK
        }
        If $$$ISOK(tSC) {
            Try {
                Do ##class(OcuRush.Store.Board).Keep(tRun, tDay, tBoard, tResult)
            } Catch tKeep {
                Set tSC = tKeep.AsStatus()
            }
        }
        If $$$ISERR(tSC) {
            If ##class(OcuRush.Store.BoardFailure).Add(tRun, tDay) = 1 {
                Do ##class(OcuRush.Engine.Log).Failure(..#LOGSOURCE, "board-not-made", ##class(OcuRush.Engine.Log).StatusText(tSC), tRun, tDay)
            }
        }
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Makes the board of day <var>day</var> (dated <var>date</var>) of run <var>run</var> and, on the season's last day, the result: it synchronizes the product's cubes and rebuilds the ledger cube, reads
/// the KPIs with the run alone as the call context (<method>Read</method>), copies the active season and composes (<method>Compose</method>). The board and the result are in <var>board</var> and <var>result</var>, "" on an error,
/// which is returned. Keeps nothing.
ClassMethod Compute(run As %Integer, day As %Integer, date As %String, Output board, Output result) As %Status
{
    Set board = "", result = ""
    Try {
        $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
        $$$ThrowOnError(##class(OcuRush.Engine.Reset).SyncCubes(..Cubes(day >= tSeason.days.Count())))
        $$$ThrowOnError(..Read({"run": (run)}, .tAnswers))
        $$$ThrowOnError(..Compose(day, date, tAnswers, tSeason, .board, .result))
    } Catch ex {
        Set board = "", result = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The cubes a board rebuilds, as a dynamic array of names: <parameter>CUBE</parameter>, and on the season's last day (<var>last</var> 1) also the cubes that only the dashboard reads
/// (<method>OcuRush.Engine.Reset.DashboardCubes</method>), so that the dashboard the result screen links to is current at the season's end and no other day's board pays for it.
ClassMethod Cubes(last As %Boolean) As %DynamicArray [ Private ]
{
    Set tCubes = [(..#CUBE)]
    If last {
        Set tIter = ##class(OcuRush.Engine.Reset).DashboardCubes().%GetIterator()
        While tIter.%GetNext(, .tCube) {
            Do tCubes.%Push(tCube)
        }
    }
    Return tCubes
}

/// <b>resetting</b> while a reset or new game is under way, <b>stale-run</b> when the current run is not <var>run</var>, else "". Reads only.
ClassMethod Stale(run As %Integer) As %String [ Private ]
{
    If ##class(OcuRush.Engine.Reset).InProgress() Return "resetting"
    If ##class(OcuRush.Engine.Reset).Run() '= run Return "stale-run"
    Return ""
}

/// 1 when every scene of day <var>day</var> of run <var>run</var> is <b>applied</b> or <b>failed</b>, and when the day has no scene. Reads the store by SQL.
ClassMethod Settled(run As %Integer, day As %Integer) As %Boolean [ Private ]
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.Scene WHERE Run = ? AND Day = ? AND Status NOT IN ('applied', 'failed')", run, day)
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the scenes of day " _ day _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return $Select(tRS.%Next(): +tRS.%GetData(1) = 0, 1: 0)
}

/// The product's answers the board is made of, in <var>answers</var>: <b>{total, byAccount, byDay, suppliers}</b>. <b>total</b> is the unexpanded value of the ledger KPI
/// (<method>OcuRush.Product.Issues.KpiValue</method>), <b>byAccount</b> and <b>byDay</b> its answers expanded by <b>account</b> and by <b>day</b>
/// (<method>OcuRush.Product.Issues.KpiValues</method>, the dynamic arrays of <b>{label, value}</b> the product gives, "" when it gives none) and <b>suppliers</b> the task-1 KPI over all suppliers
/// (<method>OcuRush.Engine.Suppliers.Overall</method>). Every call carries <var>context</var>. The product's cube must be current: <method>Close</method> builds it first. An error, and "" in
/// <var>answers</var>, when a call fails or the ledger KPI has no unexpanded entry.
ClassMethod Read(context As %DynamicObject, Output answers As %DynamicObject) As %Status
{
    Set answers = ""
    Try {
        Set tName = ..LedgerName()
        $$$ThrowOnError(##class(OcuRush.Product.Issues).KpiValue(tName, .tTotal, context))
        If tTotal = "" {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The product's answer for " _ tName _ " holds no entry labeled 'kpi'."))
        }
        $$$ThrowOnError(##class(OcuRush.Product.Issues).KpiValues(tName, "account", .tByAccount, context))
        $$$ThrowOnError(##class(OcuRush.Product.Issues).KpiValues(tName, "day", .tByDay, context))
        $$$ThrowOnError(##class(OcuRush.Engine.Suppliers).Overall(.tSuppliers, context))
        Set answers = {"total": (tTotal), "byAccount": (tByAccount), "byDay": (tByDay), "suppliers": (tSuppliers)}
    } Catch ex {
        Set answers = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The name of the ledger KPI, from <class>OcuRush.Install.KpiDefinitions</class> (<method>OcuRush.Install.KpiDefinitions.Require</method>). Throws a status when the list has none.
ClassMethod LedgerName() As %String [ Private ]
{
    Return ##class(OcuRush.Install.KpiDefinitions).Require(..#TASK).name
}

/// The board of day <var>day</var> (dated <var>date</var>) in <var>board</var> and, when <var>day</var> is the season's last day, the result in <var>result</var> ("" otherwise), from
/// the product's <var>answers</var> (<method>Read</method>) and the season <var>season</var> (<class>OcuRush.Content.Season</class>): the figures, labels and sources described in the class
/// description. An expanded entry labeled "" is no entry (the product's answer for an empty ledger). <b>today</b> is the by-day entry whose number is the day, 0 when there is none. An account
/// the board has no label for, and an entry that is not a number, is an error that names it, with <var>board</var> and <var>result</var> "". Pure: it makes no call.
ClassMethod Compose(day As %Integer, date As %String, answers As %DynamicObject, season As %RegisteredObject, Output board As %DynamicObject, Output result) As %Status
{
    Set board = "", result = ""
    Try {
        Set tTexts = ..Texts()
        Set tName = ..LedgerName()
        Set tTotalPath = ##class(OcuRush.Product.Issues).KpiValuesPath(tName)
        Set tAccountPath = ##class(OcuRush.Product.Issues).KpiValuesPath(tName, "account")
        Set tDayPath = ##class(OcuRush.Product.Issues).KpiValuesPath(tName, "day")
        Set tSupplierPath = ##class(OcuRush.Engine.Suppliers).OverallPath()
        If '$IsObject(season.rules.score) $$$ThrowStatus($$$ERROR($$$GeneralError, "The season " _ season.id _ " has no score rule in rules.score."))
        Set tStart = season.rules.score.start
        Set tTotal = $Number(answers.total, 2)
        Set tScore = ..Score(tStart, tTotal)
        Kill tAccount
        Set tToday = 0
        $$$ThrowOnError(..Entries(answers.%Get("byAccount"), "account", .tAccounts))
        Set tIter = tAccounts.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            If '$ListFind($ListFromString(..#ACCOUNTS), tEntry.label) {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The product's ledger answer names the account '" _ tEntry.label _ "', which the board has no label for."))
            }
            Set tAccount(tEntry.label) = $Number(tEntry.value, 2)
        }
        $$$ThrowOnError(..Entries(answers.%Get("byDay"), "day", .tDays))
        Set tIter = tDays.%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            If +tEntry.label = day Set tToday = $Number(tEntry.value, 2)
        }
        Kill tBy
        Set tBy("today") = ##class(OcuRush.Engine.Composer).Figure("today", tToday, ##class(OcuRush.Engine.Composer).FormatDollars(tToday), ##class(OcuRush.Engine.Composer).Record(tDayPath, "value"), "number")
        For i = 1:1:$Length(..#ACCOUNTS, ",") {
            Set tSlot = $Piece(..#ACCOUNTS, ",", i)
            Set tValue = +$Get(tAccount(tSlot))
            Set tBy(tSlot) = ##class(OcuRush.Engine.Composer).Figure(tSlot, tValue, ##class(OcuRush.Engine.Composer).FormatDollars(tValue), ##class(OcuRush.Engine.Composer).Record(tAccountPath, "value"), "number")
        }
        Set tBy("score") = ##class(OcuRush.Engine.Composer).Figure("score", tScore, ##class(OcuRush.Engine.Composer).FormatScore(tScore), {"rule": "the season's score rule: its starting score plus the sum of the amounts of every ledger line of the game", "from": [(tTotalPath)]}, "number")
        Set tShare = answers.suppliers
        Set tBy("share") = ##class(OcuRush.Engine.Composer).Figure("share", tShare.value, ##class(OcuRush.Engine.Composer).FormatPercent(tShare.value), ##class(OcuRush.Engine.Composer).Record(tSupplierPath, "value"), "number")
        Set tBy("onTime") = ##class(OcuRush.Engine.Composer).Figure("onTime", tShare.onTime, ##class(OcuRush.Engine.Composer).FormatUnits(tShare.onTime), ##class(OcuRush.Engine.Composer).Record(tSupplierPath, "details.rawValue"), "number")
        Set tBy("delivered") = ##class(OcuRush.Engine.Composer).Figure("delivered", tShare.delivered, ##class(OcuRush.Engine.Composer).FormatUnits(tShare.delivered), ##class(OcuRush.Engine.Composer).Record(tSupplierPath, "details.baseValue"), "number")
        Set tFigures = []
        For tSlot = "today", "sales", "stock", "fees", "purchases", "score", "share", "onTime", "delivered" {
            Set tFigure = {"slot": (tSlot), "label": (tTexts.labels.%Get(tSlot))}
            Do tFigure.%Set("value", tBy(tSlot).value, tBy(tSlot).%GetTypeOf("value"))
            Set tFigure.text = tBy(tSlot).text
            Set tFigure.source = tBy(tSlot).source
            Do tFigures.%Push(tFigure)
        }
        Set board = {"day": (day), "date": (date), "figures": (tFigures)}
        If day >= season.days.Count() {
            Set result = ..Result(season, .tBy, tStart, tTexts)
        }
    } Catch ex {
        Set board = "", result = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The result of <var>season</var> as <b>{season, lines, figures}</b>: its figures are <b>days</b>, <b>first</b>, <b>last</b> and <b>start</b> and the board's <b>score</b>, <b>sales</b>,
/// <b>stock</b>, <b>fees</b>, <b>purchases</b>, <b>share</b>, <b>onTime</b> and <b>delivered</b> (the figures <var>by</var> holds by slot, without their labels), and each line of the texts
/// <var>texts</var> is filled from them (<method>OcuRush.Engine.Composer.Filled</method>, at most <parameter>LINEMAX</parameter> characters). <var>start</var> is the season's starting score.
ClassMethod Result(season As %RegisteredObject, ByRef by, start As %Numeric, texts As %DynamicObject) As %DynamicObject [ Private ]
{
    Set tDays = season.days.Count()
    Set tFirst = season.days.GetAt(1).date, tLast = season.days.GetAt(tDays).date
    Set by("days") = ##class(OcuRush.Engine.Composer).Figure("days", tDays, ##class(OcuRush.Engine.Composer).FormatUnits(tDays), {"rule": "the number of game days in the season's content", "from": []}, "number")
    Set by("first") = ##class(OcuRush.Engine.Composer).Figure("first", tFirst, ##class(OcuRush.Engine.Composer).FormatDate(tFirst), {"rule": "the date of the season's first game day, from its content", "from": []})
    Set by("last") = ##class(OcuRush.Engine.Composer).Figure("last", tLast, ##class(OcuRush.Engine.Composer).FormatDate(tLast), {"rule": "the date of the season's last game day, from its content", "from": []})
    Set by("start") = ##class(OcuRush.Engine.Composer).Figure("start", start, ##class(OcuRush.Engine.Composer).FormatScore(start), {"rule": "the season's starting score, a game rule from its content", "from": []}, "number")
    Kill tText, tKnown
    Set tFigures = []
    For tSlot = "days", "first", "last", "start", "score", "sales", "stock", "fees", "purchases", "share", "onTime", "delivered" {
        Do tFigures.%Push(by(tSlot))
        Set tText(tSlot) = by(tSlot).text
        Set tKnown(tSlot) = ""
    }
    Set tLines = []
    Set tIter = texts.lines.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        Do tLines.%Push({"id": (tLine.id), "text": (##class(OcuRush.Engine.Composer).Filled("result", tLine.id, tLine.text, .tText, .tKnown, ..#LINEMAX))})
    }
    Return {"season": (season.id), "lines": (tLines), "figures": (tFigures)}
}

/// The entries of the product's answer <var>values</var> (a dynamic array of <b>{label, value}</b>, or "") that are entries, in <var>entries</var>: an entry labeled "" is the product's answer for
/// an empty ledger and is dropped. An entry that is not an object with a numeric <b>value</b> is an error that names the dimension <var>dimension</var>.
ClassMethod Entries(values, dimension As %String, Output entries As %DynamicArray) As %Status [ Private ]
{
    Set entries = []
    If '$IsObject(values) Return $$$OK
    Set tIter = values.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If '$IsObject(tEntry) || ('tEntry.%IsDefined("value")) || (tEntry.%GetTypeOf("value") '= "number") {
            Return $$$ERROR($$$GeneralError, "The product's ledger answer expanded by " _ dimension _ " holds an entry with no numeric value.")
        }
        If tEntry.%Get("label") = "" Continue
        Do entries.%Push(tEntry)
    }
    Return $$$OK
}

}
