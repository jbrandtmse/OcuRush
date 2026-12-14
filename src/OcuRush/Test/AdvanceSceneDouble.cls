/// A double of <class>OcuRush.Test.AdvanceDouble</class> whose analysis process is the engine's own (the scene process, through the
/// kind's KPI definition), for a test that stops phase 2 before it opens the day (<method>OcuRush.Test.AdvanceDouble.Fail</method>) after
/// the scene process was started. Every other step is that double's, so a test uses it only on a throwaway stack. This class has no
/// tests of its own.
Class OcuRush.Test.AdvanceSceneDouble Extends OcuRush.Test.AdvanceDouble
{

/// The engine's own analysis process of the kind <var>kind</var>.
ClassMethod AnalysisService(kind As %String) As %String
{
    Return ##class(OcuRush.Engine.Advance).AnalysisService(kind)
}

}
