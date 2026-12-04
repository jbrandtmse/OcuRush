/// The one world lock (Conventions, Concurrency): <b>^OcuRush.Lock("world")</b>, around every world mutation. The reset's
/// marking and finishing steps and the advance's phase 1 and its two day-status writes take and release it only through
/// <method>Take</method> and <method>Release</method>, and no holder of it calls the product, a cube or the production. A
/// test class may keep a lock helper of its own.
Class OcuRush.Engine.WorldLock Extends %RegisteredObject
{

/// The seconds <method>Take</method> waits for the lock.
Parameter SECONDS = 10;

/// The name of the lock, as the lock table lists it.
Parameter NAME = "^OcuRush.Lock(""world"")";

/// Takes the lock, waiting up to <parameter>SECONDS</parameter>. Returns an error, holding nothing more than before, when
/// it was not taken in time. Each successful call is matched by one <method>Release</method>.
ClassMethod Take() As %Status
{
    Lock +^OcuRush.Lock("world"):(..#SECONDS)
    If '$Test {
        Return $$$ERROR($$$GeneralError, "The world lock was not taken within " _ ..#SECONDS _ " seconds.")
    }
    Return $$$OK
}

/// Gives back one hold of the lock that <method>Take</method> took.
ClassMethod Release()
{
    Lock -^OcuRush.Lock("world")
}

/// 1 when this process holds the lock, read from the lock table.
ClassMethod Held() As %Boolean
{
    Return $Get(^$LOCK(..#NAME, "OWNER")) = $Job
}

}
