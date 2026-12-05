/// A double of <class>OcuRush.Engine.Reset</class> whose step that deletes the game's issues and analyses
/// (<method>ClearIssues</method>) always fails, so that a test can show that an error there stops the reset with the game
/// still <b>resetting</b>. Every other step is the engine's own and runs for real, so a test uses it only on a throwaway
/// stack. <method>Ran</method> says how many times the failing step was reached since <method>Clear</method>. This class has
/// no tests of its own.
Class OcuRush.Test.ResetDouble Extends OcuRush.Engine.Reset
{

/// The text of the error the failing step returns.
Parameter FAILURE = "The double's issue clearing failed on purpose.";

/// Does nothing but count the call and return <parameter>FAILURE</parameter> as an error.
ClassMethod ClearIssues(context As %DynamicObject) As %Status [ Private ]
{
    Set ^||OcuRush.Test.ResetDouble = $Get(^||OcuRush.Test.ResetDouble) + 1
    Return $$$ERROR($$$GeneralError, ..#FAILURE)
}

/// The number of times the failing step ran since <method>Clear</method>.
ClassMethod Ran() As %Integer
{
    Return +$Get(^||OcuRush.Test.ResetDouble)
}

/// Forgets the count.
ClassMethod Clear()
{
    Kill ^||OcuRush.Test.ResetDouble
}

}
