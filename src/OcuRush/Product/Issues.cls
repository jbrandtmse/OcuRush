/// The gateway's issue-raising KPIs and issues (AD-1, AD-2): the KPI definitions and values, the raise of a KPI's issues through the
/// documented REST call, and the in-process deletion and count of the issue analyses that a reset needs. The REST methods
/// need no exception letter; the two that read or delete the analysis tables name theirs.
Class OcuRush.Product.Issues Extends OcuRush.Product.Gateway
{

/// The path of the product's business intelligence API, which holds the KPI definitions and the raise of a KPI's issues.
Parameter BIPATH = "/api/SC/scbi/v1/";

/// The uid prefix of every row a game writes (AD-5), and so of every game issue's impacted object.
Parameter GAMEPREFIX = "OCR-";

/// Makes the KPI definition <var>definition</var> (a dynamic object in the shape of the definition API, see
/// <class>OcuRush.Install.KpiDefinitions</class>) exist as it says, through the documented REST API: it asks for the
/// definition by its <b>name</b>; when the product has none (HTTP 404) it posts the definition (<var>change</var>
/// <b>created</b>); when the product has one that differs from the definition in any key, nested keys included, it puts the
/// definition (<b>updated</b>; the product keeps the keys the put does not hold); otherwise it sends nothing more
/// (<b>unchanged</b>). Any other answer is returned as an error.
ClassMethod EnsureKpiDefinition(definition As %DynamicObject, Output change As %String) As %Status
{
    Set change = ""
    Set tPath = ..#BIPATH _ "kpi/definitions"
    Set tSC = ..KpiDefinition(definition.name, .tReply, , .tHttp)
    If $$$ISOK(tSC) {
        If '..Differs(definition, tReply) {
            Set change = "unchanged"
            Return $$$OK
        }
        Set tSC = ..Rest("PUT", tPath _ "/" _ definition.name, definition, .tReply)
        Set tChange = "updated"
    } ElseIf tHttp = 404 {
        Set tSC = ..Rest("POST", tPath, definition, .tReply)
        Set tChange = "created"
    } Else {
        Return tSC
    }
    If $$$ISERR(tSC) Return tSC
    If $IsObject(tReply) && tReply.%IsA("%Library.DynamicObject") && (tReply.%Get("Status") = "Error") {
        Return $$$ERROR($$$GeneralError, "The product did not accept the KPI definition " _ definition.name _ ": " _ ..Scrub(..ProductMessage(tReply.%Get("Message"))))
    }
    Set change = tChange
    Return $$$OK
}

/// Reads the KPI definition <var>name</var> through the documented REST call <b>GET /api/SC/scbi/v1/kpi/definitions/&lt;name&gt;</b>:
/// <var>definition</var> returns the product's answer (a dynamic object; "" on an error), <var>httpStatus</var> its HTTP status (404 when the
/// product holds no such definition, 0 when no answer came). <var>context</var> goes to <method>Rest</method> unchanged. An answer that is not
/// 2xx comes back as an error that names the call, the HTTP status and the product's text.
ClassMethod KpiDefinition(name As %String, Output definition, context As %DynamicObject = "", Output httpStatus As %Integer) As %Status
{
    Return ..Rest("GET", ..#BIPATH _ "kpi/definitions/" _ name, , .definition, context, .httpStatus)
}

/// Reads the current value of the KPI <var>name</var> through the documented REST call <b>GET /api/SC/scbi/v1/kpi/values/&lt;name&gt;</b>:
/// <var>value</var> returns the <b>value</b> of the entry of the answer's <b>values</b> labeled <b>kpi</b>, "" when the answer has no such
/// entry. <var>context</var> goes to <method>Rest</method> unchanged. An answer that is not 2xx comes back as an error that names the call, the
/// HTTP status and the product's text.
ClassMethod KpiValue(name As %String, Output value, context As %DynamicObject = "") As %Status
{
    Set value = ""
    Set tSC = ..KpiValues(name, "", .tValues, context)
    If $$$ISERR(tSC) Return tSC
    If '$IsObject(tValues) Return $$$OK
    Set tIter = tValues.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If $IsObject(tEntry) && (tEntry.%Get("label") = "kpi") {
            Set value = tEntry.%Get("value")
            Quit
        }
    }
    Return $$$OK
}

/// The path of the REST call <method>KpiValues</method> sends for the KPI <var>name</var>: <b>/api/SC/scbi/v1/kpi/values/&lt;name&gt;</b>, with the query
/// <b>?expandDimension=&lt;dimension&gt;</b> when <var>dimension</var> is not "". Makes no call.
ClassMethod KpiValuesPath(name As %String, dimension As %String = "") As %String
{
    Return ..#BIPATH _ "kpi/values/" _ name _ $Select(dimension = "": "", 1: "?expandDimension=" _ dimension)
}

/// Reads the KPI <var>name</var> through the documented REST call <b>GET /api/SC/scbi/v1/kpi/values/&lt;name&gt;</b>, with the query
/// <b>?expandDimension=&lt;dimension&gt;</b> when <var>dimension</var> is not "": <var>values</var> returns the answer's <b>values</b> array
/// (a dynamic array, one entry per label in the product's order), "" when the answer holds none. A <var>dimension</var> that is not
/// letters is refused and nothing is sent. <var>context</var> goes to <method>Rest</method> unchanged. An answer that is not 2xx comes back as an
/// error that names the call, the HTTP status and the product's text.
ClassMethod KpiValues(name As %String, dimension As %String, Output values, context As %DynamicObject = "") As %Status
{
    Set values = ""
    If (dimension '= "") && (dimension '? 1.A) {
        Return $$$ERROR($$$GeneralError, "A KPI is expanded by a dimension name of letters; it was given '" _ dimension _ "'. Nothing was sent.")
    }
    Set tSC = ..Rest("GET", ..KpiValuesPath(name, dimension), , .tReply, context)
    If $$$ISERR(tSC) Return tSC
    If '$IsObject(tReply) || 'tReply.%IsA("%Library.DynamicObject") || '$IsObject(tReply.%Get("values")) || 'tReply.values.%IsA("%Library.DynamicArray") Return $$$OK
    Set values = tReply.values
    Return $$$OK
}

/// 1 when a key of <var>wanted</var> (a dynamic object) is missing from <var>actual</var> or holds another value there; an
/// object is compared key by key, any other value by its text. Makes no product call.
ClassMethod Differs(wanted As %DynamicObject, actual) As %Boolean [ Private ]
{
    If '$IsObject(actual) || 'actual.%IsA("%Library.DynamicObject") Return 1
    Set tIter = wanted.%GetIterator()
    While tIter.%GetNext(.tKey, .tValue, .tType) {
        If 'actual.%IsDefined(tKey) Return 1
        If tType = "object" {
            If ..Differs(tValue, actual.%Get(tKey)) Return 1
        } ElseIf tType = "array" {
            If tValue.%ToJSON() '= $Select($IsObject(actual.%Get(tKey)): actual.%Get(tKey).%ToJSON(), 1: "") Return 1
        } ElseIf (tType = "boolean") || (tType = "number") {
            If +tValue '= +actual.%Get(tKey) Return 1
        } ElseIf tValue '= actual.%Get(tKey) {
            Return 1
        }
    }
    Return 0
}

/// Raises the issues of the KPI <var>kpiName</var> through the documented REST call
/// <b>POST /api/SC/scbi/v1/kpiissues</b> with the body <b>{"kpi": &lt;kpiName&gt;}</b>. <var>result</var> returns the
/// product's answer (<b>totalImpactedRecords</b>, <b>newIssue</b>, <b>existIssue</b>, <b>closedIssue</b>); <var>context</var>
/// goes to <method>Rest</method> unchanged. The product's own task raises the same issues every minute, so the answer's
/// <b>newIssue</b> says nothing about what the product holds: a caller reads the issues. An answer that is not 2xx comes back
/// as an error that names the call, the HTTP status and the product's text.
ClassMethod RaiseKpiIssues(kpiName As %String, Output result, context As %DynamicObject = "") As %Status
{
    Set result = ""
    Set tBody = {"kpi": (kpiName)}
    Return ..Rest("POST", ..#BIPATH _ "kpiissues", tBody, .result, context)
}

/// Starts the analysis of the issue <var>issueUid</var> with the business process <var>processName</var> through the
/// documented REST call <b>POST /api/SC/scbi/v1/runissueanalysis/&lt;issueUid&gt;</b> with the body
/// <b>{"processName": &lt;processName&gt;}</b>; <var>context</var> goes to <method>Rest</method> unchanged. The product answers 400
/// when it is given no process and the issue's KPI names none, so this method refuses an empty <var>processName</var> and
/// sends nothing. It also refuses an <var>issueUid</var> that is not letters, digits, dashes, underscores and dots. An answer
/// that is not 2xx comes back as an error that names the call, the HTTP status and the product's text; <var>httpStatus</var> returns
/// the HTTP status of the answer, 0 when nothing was sent or no answer came. The product answers 400 when the issue's last analysis is
/// still running (also while it is <b>created</b>), and starts a further analysis when the last one has ended.
ClassMethod StartAnalysis(issueUid As %String, processName As %String, context As %DynamicObject = "", Output httpStatus As %Integer) As %Status
{
    Set httpStatus = 0
    If (issueUid '? 1.(1AN,1"-",1"_",1".")) || (issueUid = ".") || (issueUid [ "..") {
        Return $$$ERROR($$$GeneralError, "An issue analysis starts for an issue uid of letters, digits, dashes, underscores and dots; it was given '" _ issueUid _ "'. Nothing was sent.")
    }
    If processName = "" {
        Return $$$ERROR($$$GeneralError, "The analysis of the issue " _ issueUid _ " needs a business process name, so nothing was sent.")
    }
    Return ..Rest("POST", ..#BIPATH _ "runissueanalysis/" _ issueUid, {"processName": (processName)}, , context, .httpStatus)
}

/// Completes the workflow of the issue <var>issueUid</var> with the option <var>option</var> (the option's letter, the product's
/// <b>selectedOption</b>) through the documented REST call <b>POST /api/SC/scbi/v1/completeissueworkflow/&lt;issueUid&gt;</b> with the body
/// <b>{"selectedOption": &lt;option&gt;}</b>; <var>context</var> goes to <method>Rest</method> unchanged. The product completes the
/// issue's workflow task within milliseconds and answers after about 5 seconds. It refuses an empty <var>option</var> and an
/// <var>issueUid</var> that is not letters, digits, dashes, underscores and dots, and sends nothing then. An answer that is not 2xx
/// comes back as an error that names the call, the HTTP status and the product's text; <var>httpStatus</var> returns the HTTP
/// status of the answer, 0 when nothing was sent or no answer came.
ClassMethod CompleteWorkflow(issueUid As %String, option As %String, context As %DynamicObject = "", Output httpStatus As %Integer) As %Status
{
    Set httpStatus = 0
    If (issueUid '? 1.(1AN,1"-",1"_",1".")) || (issueUid = ".") || (issueUid [ "..") {
        Return $$$ERROR($$$GeneralError, "A workflow completes for an issue uid of letters, digits, dashes, underscores and dots; it was given '" _ issueUid _ "'. Nothing was sent.")
    }
    If option = "" {
        Return $$$ERROR($$$GeneralError, "The workflow of the issue " _ issueUid _ " needs the selected option, so nothing was sent.")
    }
    Return ..Rest("POST", ..#BIPATH _ "completeissueworkflow/" _ issueUid, {"selectedOption": (option)}, , context, .httpStatus)
}

/// 1 when an issue whose impacted object is <var>impactedObjectId</var> and whose raising KPI is <var>triggerObjectId</var> is
/// a game issue (AD-5): its impacted object starts <parameter>GAMEPREFIX</parameter>, or it has no impacted object and was raised by
/// one of the KPIs named in <var>kpis</var> (a <b>$List</b> of KPI names; the product raises such an issue when it closes the issue of
/// an event row that was deleted while the event cube still counted it). An issue of another KPI, or with another impacted object,
/// is not a game issue. Pure: it reads no table and makes no product call.
ClassMethod IsGameIssue(impactedObjectId As %String, triggerObjectId As %String, kpis As %List = "") As %Boolean
{
    If $Extract(impactedObjectId, 1, $Length(..#GAMEPREFIX)) = ..#GAMEPREFIX Return 1
    Return (impactedObjectId = "") && (triggerObjectId '= "") && (kpis '= "") && ($ListFind(kpis, triggerObjectId) > 0)
}

/// Exception (g), reset's deletion of the game's issues, analyses and options: deletes every issue analysis whose issue is
/// a game issue (<method>IsGameIssue</method> holds for its <b>impactedObjectId</b> and <b>triggerObjectId</b>, <var>kpis</var> being the
/// KPI names it takes) or no longer exists, and each option
/// (<b>SC.Core.Data.Internal.ActionScenario</b>) the analysis lists, which deleting the analysis does not delete. An
/// analysis's options are deleted before the analysis, and an option that no longer exists is passed over, so a deletion
/// that stopped part-way is finished by the next call. <var>count</var> returns the number of analyses deleted. The
/// analyses are read before the issues, so an analysis whose issue the product raised after the first read is never taken
/// for an orphan; a failed read of either table deletes nothing. The issues themselves are deleted through the documented
/// REST API, which leaves their analyses behind.
ClassMethod DeleteGameAnalyses(Output count As %Integer, kpis As %List = "") As %Status
{
    Set count = 0
    Try {
        Kill tAnalyses, tKnown, tGame, tDelete
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID, issueId FROM SC_Core_Data_Internal.IssueAnalysis")
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the issue analyses failed, so none was deleted: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        While tRS.%Next() {
            Set tAnalyses(tRS.%GetData(1)) = tRS.%GetData(2)
        }
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the issue analyses failed, so none was deleted: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID, impactedObjectId, triggerObjectId FROM SC_Data.Issue")
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the issues failed, so no analysis was deleted: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        While tRS.%Next() {
            Set tKnown(tRS.%GetData(1)) = ""
            If ..IsGameIssue(tRS.%GetData(2), tRS.%GetData(3), kpis) Set tGame(tRS.%GetData(1)) = ""
        }
        If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the issues failed, so no analysis was deleted: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
        Set tId = ""
        For {
            Set tId = $Order(tAnalyses(tId), 1, tIssueId)
            Quit:tId=""
            If $Data(tGame(tIssueId)) || '$Data(tKnown(tIssueId)) Set tDelete(tId) = ""
        }
        Set tId = ""
        For {
            Set tId = $Order(tDelete(tId))
            Quit:tId=""
            Set tAnalysis = ##class(SC.Core.Data.Internal.IssueAnalysis).%OpenId(tId)
            If '$IsObject(tAnalysis) Continue
            Kill tOptions
            For i = 1:1:tAnalysis.scenarios.Count() {
                Set tOptions(i) = tAnalysis.scenarios.GetObjectIdAt(i)
            }
            Set tAnalysis = ""
            Set tOption = ""
            For {
                Set tOption = $Order(tOptions(tOption), 1, tOptionId)
                Quit:tOption=""
                If (tOptionId = "") || '##class(SC.Core.Data.Internal.ActionScenario).%ExistsId(tOptionId) Continue
                $$$ThrowOnError(##class(SC.Core.Data.Internal.ActionScenario).%DeleteId(tOptionId))
            }
            $$$ThrowOnError(##class(SC.Core.Data.Internal.IssueAnalysis).%DeleteId(tId))
            Set count = count + 1
        }
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Exception (g), the check of reset's deletion: the number of issue analyses the product holds (SQL table
/// <b>SC_Core_Data_Internal.IssueAnalysis</b>), every one of them, whatever issue it belongs to or whether that issue still
/// exists. Throws a status when the table cannot be read.
ClassMethod AnalysisCount() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM SC_Core_Data_Internal.IssueAnalysis")
    If (tRS.%SQLCODE < 0) || 'tRS.%Next() $$$ThrowStatus($$$ERROR($$$GeneralError, "Counting the issue analyses failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return +tRS.%GetData(1)
}

/// Exception (g), reset's wait for analyses the product has not started: the number of issue analyses (SQL table
/// <b>SC_Core_Data_Internal.IssueAnalysis</b>) whose status is <b>created</b>, <b>in progress</b>, <b>awaiting sam run</b> or <b>running sam</b>,
/// that is, queued in the product or running in its own engine, so that the product may still start or finish them and write options or move the issue.
/// The status <b>running custom bp</b> is not counted: an analysis that the product handed to OcuRush's scene process stays there until the status stamp
/// moves it on, and a reset has already stopped the scene processes. Throws a status when the table cannot be read.
ClassMethod UnsettledAnalysisCount() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM SC_Core_Data_Internal.IssueAnalysis WHERE status IN ('created', 'in progress', 'awaiting sam run', 'running sam')")
    If (tRS.%SQLCODE < 0) || 'tRS.%Next() $$$ThrowStatus($$$ERROR($$$GeneralError, "Counting the unfinished issue analyses failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return +tRS.%GetData(1)
}

/// Exception (g), the check of reset's deletion of options: the number of options the product holds (SQL table
/// <b>SC_Core_Data_Internal.ActionScenario</b>), every one of them, whatever analysis lists it. Throws a status when the table cannot
/// be read.
ClassMethod OptionCount() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM SC_Core_Data_Internal.ActionScenario")
    If (tRS.%SQLCODE < 0) || 'tRS.%Next() $$$ThrowStatus($$$ERROR($$$GeneralError, "Counting the options failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return +tRS.%GetData(1)
}

}
