/// A double of <class>OcuRush.Engine.Turn</class> whose handover step (<method>HandOver</method>) always throws a status, so that an in-process test can show what
/// <method>OcuRush.Engine.Turn.Join</method> does when a step fails after the visitor's place was stored. It is for in-process tests on a throwaway stack: every other
/// step is the engine's own and runs for real. <method>Seen</method> says which token the failing step was last called with since <method>Clear</method>, so that a test can look
/// for it. This class has no tests of its own.
Class OcuRush.Test.TurnHandOverDouble Extends OcuRush.Engine.Turn
{

/// The text of the error the failing step throws.
Parameter FAILURE = "The double's handover failed on purpose.";

/// Notes <var>token</var> and throws <parameter>FAILURE</parameter> as an error status.
ClassMethod HandOver(token As %String) As %DynamicObject [ Private ]
{
    Set ^||OcuRush.Test.TurnHandOverDouble = token
    $$$ThrowStatus($$$ERROR($$$GeneralError, ..#FAILURE))
}

/// The token the failing step was last called with since <method>Clear</method>, "" when it did not run.
ClassMethod Seen() As %String
{
    Return $Get(^||OcuRush.Test.TurnHandOverDouble)
}

/// Forgets the token.
ClassMethod Clear()
{
    Kill ^||OcuRush.Test.TurnHandOverDouble
}

}
