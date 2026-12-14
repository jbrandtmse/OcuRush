/// A double of <class>OcuRush.Engine.Reset</class> whose product issues come from <class>OcuRush.Test.DatasetPageDouble</class> (a script of pages, no request sent), so that a test
/// can show how the reset's deletion of the game's issues reads a list longer than one page. <method>DeleteGameIssues</method> runs the engine's own <b>DeleteIssues</b>. This class has no
/// tests of its own; <class>OcuRush.Test.Reset</class> uses it.
Class OcuRush.Test.ResetPagedDouble Extends OcuRush.Engine.Reset
{

Parameter DATASET = "OcuRush.Test.DatasetPageDouble";

/// Runs the reset's step that lists the product's issues and deletes the game's, with the run 1 as the call context, and returns its status.
ClassMethod DeleteGameIssues() As %Status
{
    Return ..DeleteIssues({"run": 1}, ..KpiNames())
}

}
