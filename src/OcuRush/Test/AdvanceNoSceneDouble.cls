/// A double of <class>OcuRush.Engine.Advance</class> whose analysis process is the one the product does not have
/// (<parameter>OcuRush.Test.Issues.NOPROCESS</parameter>), so that phase 2 starts one analysis that fails and no scene is ever written into
/// the issue, and whose <parameter>SCENESECONDS</parameter> is the engine's own, 10: a test that needs an issue the product never takes
/// into its workflow uses it, and times the 10 seconds for real. Every other step is the engine's own and runs for real, so a test uses
/// it only on a throwaway stack. This class has no tests of its own.
Class OcuRush.Test.AdvanceNoSceneDouble Extends OcuRush.Engine.Advance
{

/// The analysis process the product does not have.
ClassMethod AnalysisService(kind As %String) As %String
{
    Return ##class(OcuRush.Test.Issues).#NOPROCESS
}

}
