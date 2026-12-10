/// A double of <class>OcuRush.Engine.Reset</class> that starts an issue analysis after the reset's first deletion of the game's analyses and before it deletes the
/// game's issues (<method>DeleteIssues</method>), the window in which the product's queue can still hand a late analysis to a game issue. The analysis names a business
/// process that does not exist. <method>Started</method> returns the HTTP status the start was answered, so that a test can show that the start reached the product; the reset's second
/// deletion of the game's analyses must leave none. Every other step is the engine's own and runs for real, so a test uses it only on a throwaway stack.
/// <method>StartOnAGameIssue</method> and <method>DeleteAnalyses</method> are public for the tests that make the same state without a reset. This class has no tests of its own.
Class OcuRush.Test.ResetLateDouble Extends OcuRush.Engine.Reset
{

/// The business process name the late analysis is started with.
Parameter PROCESS = "No Such Process";

/// Starts an analysis, with <parameter>PROCESS</parameter>, on the first game issue that the product's data API lists (<method>OcuRush.Product.Issues.IsGameIssue</method>), with
/// <var>context</var> on every REST call; <var>httpStatus</var> returns the HTTP status of the start, 0 when nothing was sent. Returns an error when the issues cannot be read, when the
/// product lists no game issue or when the start fails.
ClassMethod StartOnAGameIssue(context As %DynamicObject = "", Output httpStatus As %Integer) As %Status
{
    Set httpStatus = 0
    Set tKpis = ..KpiNames()
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords("issues", .tIssues, 1000, context)
    If $$$ISERR(tSC) Return tSC
    Set tIter = tIssues.%GetIterator()
    While tIter.%GetNext(, .tIssue) {
        If '##class(OcuRush.Product.Issues).IsGameIssue(tIssue.impactedObjectId, tIssue.triggerObjectId, tKpis) Continue
        Return ##class(OcuRush.Product.Issues).StartAnalysis(tIssue.uid, ..#PROCESS, context, .httpStatus)
    }
    Return $$$ERROR($$$GeneralError, "The product lists no game issue to start an analysis on.")
}

/// Deletes the game's issue analyses and options, as the reset's first deletion does.
ClassMethod DeleteAnalyses() As %Status
{
    Return ##class(OcuRush.Product.Issues).DeleteGameAnalyses(, ..KpiNames())
}

/// Starts the late analysis (<method>StartOnAGameIssue</method>), notes its HTTP status for <method>Started</method>, then deletes the issues as the engine does.
ClassMethod DeleteIssues(context As %DynamicObject, kpis As %List) As %Status [ Private ]
{
    Do ..StartOnAGameIssue(context, .tHttp)
    Set ^OcuRush.Test.ResetLate = tHttp
    Return ##super(context, kpis)
}

/// The HTTP status the late analysis's start was answered since <method>Clear</method>, 0 when it was not started.
ClassMethod Started() As %Integer
{
    Return +$Get(^OcuRush.Test.ResetLate)
}

/// Forgets the note.
ClassMethod Clear()
{
    Kill ^OcuRush.Test.ResetLate
}

}
