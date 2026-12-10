/// A double of <class>OcuRush.Engine.Reset</class> whose wait for the product's issue analyses (<method>SettleAnalyses</method>) starts one analysis on a game issue
/// itself, with a business process that does not exist, right before the engine's own wait runs, and notes how many analyses were unfinished when the wait began and when it ended
/// and how many seconds the engine's wait took (a call timing, AD-19), so that a test can show that the wait ran its loop and ended early because the analysis settled, however long
/// the reset's earlier steps take (the analysis settles about a second after it starts). Every
/// other step is the engine's own and runs for real, so a test uses it only on a throwaway stack. The note is <b>^OcuRush.Test.ResetSettle</b>, read by <method>Started</method>,
/// <method>Before</method>, <method>After</method> and <method>Seconds</method>. This class has no tests of its own.
Class OcuRush.Test.ResetSettleDouble Extends OcuRush.Engine.Reset
{

/// Starts the analysis (<method>OcuRush.Test.ResetLateDouble.StartOnAGameIssue</method>), notes its HTTP status and the unfinished count, runs the engine's wait, and notes the seconds it
/// took and the unfinished count after it.
ClassMethod SettleAnalyses() As %Status
{
    Do ##class(OcuRush.Test.ResetLateDouble).StartOnAGameIssue({"run": (..Run())}, .tHttp)
    Set ^OcuRush.Test.ResetSettle = tHttp
    Set ^OcuRush.Test.ResetSettle("before") = ##class(OcuRush.Product.Issues).UnsettledAnalysisCount()
    Set tStart = $ZHorolog
    Set tSC = ##super()
    Set ^OcuRush.Test.ResetSettle("seconds") = $ZHorolog - tStart
    Set ^OcuRush.Test.ResetSettle("after") = ##class(OcuRush.Product.Issues).UnsettledAnalysisCount()
    Return tSC
}

/// The HTTP status the analysis's start was answered since <method>Clear</method>, 0 when it was not started.
ClassMethod Started() As %Integer
{
    Return +$Get(^OcuRush.Test.ResetSettle)
}

/// The number of analyses the product held unfinished when the engine's wait began, -1 when the wait did not run since <method>Clear</method>.
ClassMethod Before() As %Integer
{
    Return $Get(^OcuRush.Test.ResetSettle("before"), -1)
}

/// The number of analyses the product held unfinished when the engine's wait ended, -1 when the wait did not run since <method>Clear</method>.
ClassMethod After() As %Integer
{
    Return $Get(^OcuRush.Test.ResetSettle("after"), -1)
}

/// The seconds the engine's wait took, -1 when the wait did not run since <method>Clear</method>.
ClassMethod Seconds() As %Numeric
{
    Return $Get(^OcuRush.Test.ResetSettle("seconds"), -1)
}

/// Forgets the note.
ClassMethod Clear()
{
    Kill ^OcuRush.Test.ResetSettle
}

}
