/// The starting snapshot (AD-5): what reset puts the product's tables back to, taken by
/// <method>OcuRush.Install.Installer.ActivateSeason</method> for the active season's dataset and kept in
/// <b>^OcuRush.Snapshot</b>, outside <b>OcuRush.Store.*</b>, so a reset keeps it. It holds, for each table of
/// <class>OcuRush.Engine.ResetRegistry</class> that lists columns, each row's listed columns as JSON text, the
/// starting fingerprint (<method>Fingerprint</method>) and the registry's signature. The layout:
/// <ul>
/// <li><b>("dataset")</b>: the hash of the dataset it was taken for, written last, so a take that stopped is no snapshot;</li>
/// <li><b>("signature")</b>: <method>OcuRush.Engine.ResetRegistry.Signature</method> when it was taken;</li>
/// <li><b>("fingerprint")</b>: the starting fingerprint, as JSON text;</li>
/// <li><b>("rows", &lt;table&gt;, &lt;uid&gt;)</b>: the row's listed columns, as JSON text; a table with a registry <b>scope</b> holds
/// only the rows in the scope.</li>
/// </ul>
/// Everything is read through the documented data API and the cube event log.
Class OcuRush.Engine.Snapshot Extends %RegisteredObject
{

/// The prefix of the uid of every row a game inserts (AD-5).
Parameter GAMEPREFIX = "OCR-";

/// Takes the snapshot for <var>dataset</var> (the active season's dataset hash) of the tables as they are now.
/// Refuses, and writes nothing, when a registry table holds a row whose uid starts <b>OCR-</b> (a game's state is
/// never the target of a reset), when a table cannot be read or when <var>dataset</var> is empty. Otherwise replaces
/// the snapshot, and writes the dataset last.
ClassMethod Take(dataset As %String) As %Status
{
    Try {
        If dataset = "" Return $$$ERROR($$$GeneralError, "A starting snapshot is taken for a dataset, and no dataset was given.")
        Kill tRows
        Set tIter = ##class(OcuRush.Engine.ResetRegistry).Tables().%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords(tEntry.api, .tList, 1000, "", tEntry.%Get("scope")))
            Set tRowIter = tList.%GetIterator()
            While tRowIter.%GetNext(, .tRow) {
                If $Extract(tRow.uid, 1, $Length(..#GAMEPREFIX)) = ..#GAMEPREFIX {
                    Return $$$ERROR($$$GeneralError, "The starting snapshot was not taken: " _ tEntry.table _ " holds the game row " _ tRow.uid _ ". Reset the game first.")
                }
                If tEntry.columns.%Size() Set tRows(tEntry.table, tRow.uid) = ..Kept(tEntry, tRow).%ToJSON()
            }
        }
        $$$ThrowOnError(..Fingerprint(.tFingerprint))
        Kill ^OcuRush.Snapshot
        Merge ^OcuRush.Snapshot("rows") = tRows
        Set ^OcuRush.Snapshot("fingerprint") = tFingerprint.%ToJSON()
        Set ^OcuRush.Snapshot("signature") = ##class(OcuRush.Engine.ResetRegistry).Signature()
        Set ^OcuRush.Snapshot("dataset") = dataset
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The listed columns of <var>row</var> (a record of the data API) of the registry <var>entry</var>, as a dynamic
/// object. A listed column that the record lacks is kept as JSON <b>null</b> (the data API leaves out a column that holds
/// no value, such as the arrival time of a shipment in transit).
ClassMethod Kept(entry As %DynamicObject, row As %DynamicObject) As %DynamicObject [ Private ]
{
    Set tKept = {}
    Set tIter = entry.columns.%GetIterator()
    While tIter.%GetNext(, .tColumn) {
        If row.%IsDefined(tColumn) {
            Do tKept.%Set(tColumn, row.%Get(tColumn), row.%GetTypeOf(tColumn))
        } Else {
            Do tKept.%Set(tColumn, "", "null")
        }
    }
    Return tKept
}

/// The hash of the dataset the snapshot was taken for, or "" when there is no snapshot.
ClassMethod Dataset() As %String
{
    Return $Get(^OcuRush.Snapshot("dataset"))
}

/// Why the snapshot is not the one to reset to for <var>dataset</var>, in plain words, or "" when it is: there is
/// none, it is for another dataset, or it was taken for another registry (its signature differs from
/// <method>OcuRush.Engine.ResetRegistry.Signature</method>).
ClassMethod Problem(dataset As %String) As %String
{
    Set tHave = ..Dataset()
    If tHave = "" Return "There is no starting snapshot"
    If tHave '= dataset {
        Return "The starting snapshot is for the dataset " _ $Extract(tHave, 1, 12) _ ", not the active season's " _ $Extract(dataset, 1, 12)
    }
    If $Get(^OcuRush.Snapshot("signature")) '= ##class(OcuRush.Engine.ResetRegistry).Signature() {
        Return "The starting snapshot was taken for another reset registry"
    }
    Return ""
}

/// 1 when the snapshot is for <var>dataset</var> and for the current registry (<method>Problem</method> finds
/// nothing), else 0.
ClassMethod Matches(dataset As %String) As %Boolean
{
    Return ..Problem(dataset) = ""
}

/// The kept columns of the row <var>uid</var> of <var>table</var> as a dynamic object, or "" when the snapshot
/// holds no such row.
ClassMethod Row(table As %String, uid As %String) As %DynamicObject
{
    Set tText = $Get(^OcuRush.Snapshot("rows", table, uid))
    If tText = "" Return ""
    Return {}.%FromJSON(tText)
}

/// The uids of the rows the snapshot holds for <var>table</var>, as a dynamic array.
ClassMethod Uids(table As %String) As %DynamicArray
{
    Set tUids = [], tUid = ""
    For {
        Set tUid = $Order(^OcuRush.Snapshot("rows", table, tUid))
        Quit:tUid=""
        Do tUids.%Push(tUid)
    }
    Return tUids
}

/// <var>byTable</var>, subscripted by table name, returns the number of rows the snapshot holds for each table that
/// has any.
ClassMethod RowCounts(Output byTable)
{
    Kill byTable
    Set tTable = ""
    For {
        Set tTable = $Order(^OcuRush.Snapshot("rows", tTable))
        Quit:tTable=""
        Set tCount = 0, tUid = ""
        For {
            Set tUid = $Order(^OcuRush.Snapshot("rows", tTable, tUid))
            Quit:tUid=""
            Set tCount = tCount + 1
        }
        Set byTable(tTable) = tCount
    }
}

/// The starting fingerprint the snapshot holds, as a dynamic object, or "" when there is none.
ClassMethod Starting() As %DynamicObject
{
    Set tText = $Get(^OcuRush.Snapshot("fingerprint"))
    If tText = "" Return ""
    Return {}.%FromJSON(tText)
}

/// The fingerprint of the tables as they are now, in <var>fingerprint</var>, a dynamic object read through the
/// documented data API and the cube event log: <b>tables</b>, an object keyed by table name in registry order with
/// <b>rows</b> and, where the registry names the columns, <b>units</b> and <b>dollars</b> as sums of those columns (a table with a
/// <b>scope</b> counts only the rows in the scope, which are listed with its filter);
/// <b>ledgerCubeFacts</b>, the fact count of the latest build of the ledger cube; <b>issues</b>, the number of
/// issues; <b>analyses</b>, the number of issue analyses, those of issues that no longer exist included
/// (<method>OcuRush.Product.Issues.AnalysisCount</method>); <b>tasks</b>, the number of workflow tasks of the role
/// <b>OcuRush Workflow</b> (<method>OcuRush.Product.Analysis.TaskCount</method>); and <b>processes</b>, the number of waiting
/// OcuRush processes (<method>OcuRush.Product.Analysis.WaitingProcessCount</method>); and <b>supplierOnTime</b>, each supplier's share and
/// counts (<method>OcuRush.Engine.Suppliers.OnTime</method>). It does not count options. Two fingerprints
/// are equal when their <b>%ToJSON()</b> texts are.
ClassMethod Fingerprint(Output fingerprint As %DynamicObject) As %Status
{
    Set fingerprint = ""
    Try {
        Set tTables = {}
        Set tIter = ##class(OcuRush.Engine.ResetRegistry).Tables().%GetIterator()
        While tIter.%GetNext(, .tEntry) {
            $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords(tEntry.api, .tList, 1000, "", tEntry.%Get("scope")))
            Set tFigures = {"rows": (tList.%Size())}
            If tEntry.%IsDefined("units") Do tFigures.%Set("units", ..Sum(tList, tEntry.units))
            If tEntry.%IsDefined("dollars") Do tFigures.%Set("dollars", ..Sum(tList, tEntry.dollars))
            Do tTables.%Set(tEntry.table, tFigures)
        }
        $$$ThrowOnError(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues))
        $$$ThrowOnError(##class(OcuRush.Engine.Suppliers).OnTime(.tShares))
        Set fingerprint = {"tables": (tTables), "ledgerCubeFacts": (+##class(OcuRush.Product.Cubes).LatestCubeBuild("OcuRushLedgerCube").size), "issues": (tIssues.%Size()), "analyses": (##class(OcuRush.Product.Issues).AnalysisCount()), "tasks": (##class(OcuRush.Product.Analysis).TaskCount()), "processes": (##class(OcuRush.Product.Analysis).WaitingProcessCount()), "supplierOnTime": (tShares)}
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The keys in which the fingerprint <var>now</var> differs from <var>starting</var>, comma separated, each table as its name and each
/// count (ledger cube facts, issues, analyses, workflow tasks, waiting processes) with its value, and <b>supplierOnTime</b> when the shares
/// differ; when the issue
/// count differs, each issue the product holds follows as <b>uid (trigger object, impacted object, status)</b>, read through
/// <method>OcuRush.Product.Dataset.ListRecords</method>. "" when the two are equal.
ClassMethod Differences(now As %DynamicObject, starting As %DynamicObject) As %String
{
    Set tKeys = ""
    Set tIter = starting.tables.%GetIterator()
    While tIter.%GetNext(.tTable, .tFigures) {
        If tFigures.%ToJSON() '= now.tables.%Get(tTable).%ToJSON() Set tKeys = tKeys _ $Select(tKeys = "": "", 1: ", ") _ tTable
    }
    For tKey = "ledgerCubeFacts", "issues", "analyses", "tasks", "processes" {
        If now.%Get(tKey) '= starting.%Get(tKey) Set tKeys = tKeys _ $Select(tKeys = "": "", 1: ", ") _ tKey _ " " _ now.%Get(tKey) _ " (not " _ starting.%Get(tKey) _ ")"
    }
    If ..ShareText(now) '= ..ShareText(starting) Set tKeys = tKeys _ $Select(tKeys = "": "", 1: ", ") _ "supplierOnTime"
    If now.issues '= starting.issues {
        Set tText = ""
        If $$$ISOK(##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues)) {
            Set tIter = tIssues.%GetIterator()
            While tIter.%GetNext(, .tIssue) {
                Set tText = tText _ $Select(tText = "": "", 1: "; ") _ tIssue.uid _ " (" _ tIssue.triggerObjectId _ ", " _ tIssue.impactedObjectId _ ", " _ tIssue.status _ ")"
            }
        }
        Set tKeys = tKeys _ "; the product holds these issues: " _ tText
    }
    Return tKeys
}

/// The JSON text of the <b>supplierOnTime</b> of the fingerprint <var>fingerprint</var>, "" when it holds none.
ClassMethod ShareText(fingerprint As %DynamicObject) As %String [ Private ]
{
    Set tShares = fingerprint.%Get("supplierOnTime")
    Return $Select($IsObject(tShares): tShares.%ToJSON(), 1: "")
}

/// The sum of the column <var>column</var> over <var>rows</var> (a dynamic array of data API records).
ClassMethod Sum(rows As %DynamicArray, column As %String) As %Numeric [ Private ]
{
    Set tSum = 0
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Set tSum = tSum + tRow.%Get(column)
    }
    Return tSum
}

}
