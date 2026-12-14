/// The one world lock (Conventions, Concurrency): <b>^OcuRush.Lock("world")</b>, around every world mutation. The reset's
/// marking and finishing steps and the advance's phase 1 and its two day-status writes take and release it only through
/// <method>Take</method> and <method>Release</method>, and no holder of it calls the product, a cube or the production. A
/// test class may keep a lock helper of its own. The lock's name, wait and label are parameters, which
/// <class>OcuRush.Engine.TurnLock</class>, the lock of the engine's turn, sets for itself; <method>Take</method>,
/// <method>Release</method> and <method>Held</method> read them through the class they are called on.
Class OcuRush.Engine.WorldLock Extends %RegisteredObject
{

/// The seconds <method>Take</method> waits for the lock.
Parameter SECONDS = 10;

/// The name of the lock, as the lock table lists it.
Parameter NAME = "^OcuRush.Lock(""world"")";

/// What the lock is called in the text of the error <method>Take</method> returns.
Parameter LABEL = "world lock";

/// Takes the lock, waiting <var>seconds</var> when it is given (0 tries once and does not wait), else up to <parameter>SECONDS</parameter>.
/// Returns an error, holding nothing more than before, when it was not taken in time; its text names the wait used. Each successful
/// call is matched by one <method>Release</method>.
ClassMethod Take(seconds As %Numeric = "") As %Status
{
    Set tName = ..#NAME
    Set tWait = $Select(seconds = "": ..#SECONDS, 1: +seconds)
    Lock +@tName:(tWait)
    If '$Test {
        Return $$$ERROR($$$GeneralError, "The " _ ..#LABEL _ " was not taken within " _ tWait _ " seconds.")
    }
    Return $$$OK
}

/// Gives back one hold of the lock that <method>Take</method> took.
ClassMethod Release()
{
    Set tName = ..#NAME
    Lock -@tName
}

/// 1 when this process holds the lock, read from the lock table.
ClassMethod Held() As %Boolean
{
    Return $Get(^$LOCK(..#NAME, "OWNER")) = $Job
}

}
