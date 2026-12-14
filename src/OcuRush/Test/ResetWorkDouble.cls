/// A double of <class>OcuRush.Engine.Reset</class> that notes each time the reset clears the work the scenes left
/// (<method>ClearWork</method>), each time it synchronizes the cubes (<method>SyncCubes</method>), each time it clears the game's issues
/// (<method>ClearIssues</method>) and each time it synchronizes the product's issue cube (<method>SyncIssueCube</method>), in the order they happen, and
/// with each clearing of work whether the game is <b>resetting</b> and how many issue analyses the product holds at that moment. Every
/// step still runs as the engine's own, so a test uses it only on a throwaway stack. <method>Steps</method> returns the notes since
/// <method>Clear</method>. This class has no tests of its own.
Class OcuRush.Test.ResetWorkDouble Extends OcuRush.Engine.Reset
{

/// Notes the clearing of work, then runs it.
ClassMethod ClearWork() As %Status
{
    Do ..Note("work " _ $Select(..InProgress(): "resetting", 1: "not resetting") _ " " _ ##class(OcuRush.Product.Issues).AnalysisCount() _ " analyses")
    Return ##super()
}

/// Notes the synchronization of the cubes (<b>cubes</b>), then runs it.
ClassMethod SyncCubes(cubes As %DynamicArray = "", Output probe) As %Status
{
    Do ..Note("cubes")
    Return ##super(cubes, .probe)
}

/// Notes the clearing of the issues, then runs it.
ClassMethod ClearIssues(context As %DynamicObject) As %Status [ Private ]
{
    Do ..Note("issues")
    Return ##super(context)
}

/// Notes the synchronization of the product's issue cube (<b>issuecube</b>), then runs it.
ClassMethod SyncIssueCube() As %Status [ Private ]
{
    Do ..Note("issuecube")
    Return ##super()
}

/// Adds <var>text</var> to the notes.
ClassMethod Note(text As %String) [ Private ]
{
    Set ^||OcuRush.Test.ResetWorkDouble($Increment(^||OcuRush.Test.ResetWorkDouble)) = text
}

/// The notes since <method>Clear</method>, in order, joined by <b>|</b>.
ClassMethod Steps() As %String
{
    Set tText = ""
    For i = 1:1:+$Get(^||OcuRush.Test.ResetWorkDouble) {
        Set tText = tText _ $Select(tText = "": "", 1: "|") _ ^||OcuRush.Test.ResetWorkDouble(i)
    }
    Return tText
}

/// Forgets the notes.
ClassMethod Clear()
{
    Kill ^||OcuRush.Test.ResetWorkDouble
}

}
