/// A double for the product's minute synch, used by <class>OcuRush.Test.CubeBuild</class>: a
/// background process that takes the lock the product's synch takes on a cube
/// (<b>^DeepSee.Build(</b>cube key<b>,"SYNC")</b>) and holds it, so a cube build in another process cannot
/// get its lock. <b>^OcuRush.Test.SynchDouble(</b>cube<b>)</b> reads "held" while the lock is taken and
/// "released" after it is let go; <b>^OcuRush.Test.SynchDouble(</b>cube<b>,"stop")</b> asks the holder to
/// let go. It reads the cube event log only through <method>OcuRush.Product.Cubes.LatestCubeBuild</method>.
/// This class has no tests of its own.
Class OcuRush.Test.SynchDouble Extends %RegisteredObject
{

/// Starts the holder for <var>cube</var> and waits up to 10 seconds until it holds the lock; an error
/// when it does not. The holder lets go when <method>Stop</method> asks, after <var>seconds</var>, or,
/// when <var>releaseAfterOneFailure</var> is 1, once a cube build that began after the holder started
/// has failed on the lock: its build row holds error 20005, or a later build's row follows it (a build saves its row before it
/// waits for the lock, so the next attempt's row can hide the failed one between two looks).
ClassMethod Start(cube As %String, releaseAfterOneFailure As %Boolean = 0, seconds As %Integer = 60) As %Status
{
    Kill ^OcuRush.Test.SynchDouble(cube)
    Job ##class(OcuRush.Test.SynchDouble).Hold(cube, releaseAfterOneFailure, seconds)::5
    If '$Test Return $$$ERROR($$$GeneralError, "The lock holder for " _ cube _ " did not start.")
    Set tEnd = $ZHorolog + 10
    While $ZHorolog < tEnd {
        If $Get(^OcuRush.Test.SynchDouble(cube)) '= "" Quit
        Hang 0.1
    }
    If $Get(^OcuRush.Test.SynchDouble(cube)) '= "held" {
        Return $$$ERROR($$$GeneralError, "The lock holder for " _ cube _ " did not take its lock within 10 seconds (state '" _ $Get(^OcuRush.Test.SynchDouble(cube)) _ "').")
    }
    Return $$$OK
}

/// The holder process: takes the lock, then lets go on the first of the three conditions
/// <method>Start</method> describes.
ClassMethod Hold(cube As %String, releaseAfterOneFailure As %Boolean, seconds As %Integer)
{
    Set tKey = $ZConvert(cube, "U")
    Set tNoted = ##class(OcuRush.Product.Cubes).LatestCubeBuild(cube).%Get("id", 0), tFirst = 0
    Lock +^DeepSee.Build(tKey, "SYNC"):8
    If '$Test {
        Set ^OcuRush.Test.SynchDouble(cube) = "failed"
        Quit
    }
    Set ^OcuRush.Test.SynchDouble(cube) = "held"
    Set tEnd = $ZHorolog + seconds
    While $ZHorolog < tEnd {
        If $Get(^OcuRush.Test.SynchDouble(cube, "stop")) Quit
        If releaseAfterOneFailure {
            Set tLatest = ##class(OcuRush.Product.Cubes).LatestCubeBuild(cube), tId = tLatest.%Get("id", 0)
            If tId > tNoted, ("," _ tLatest.codes _ ",") [ ",20005," Quit
            If 'tFirst, tId > tNoted Set tFirst = tId
            If tFirst, tId > tFirst Quit
        }
        Hang 0.1
    }
    Lock -^DeepSee.Build(tKey, "SYNC")
    Set ^OcuRush.Test.SynchDouble(cube) = "released"
}

/// Asks the holder for <var>cube</var> to let go, waits up to 10 seconds until it has, and clears the
/// double's globals. An error when it had not let go in time. Safe to call when none was started.
ClassMethod Stop(cube As %String) As %Status
{
    Set tSC = $$$OK
    If $Get(^OcuRush.Test.SynchDouble(cube)) = "held" {
        Set ^OcuRush.Test.SynchDouble(cube, "stop") = 1
        Set tEnd = $ZHorolog + 10
        While ($ZHorolog < tEnd) && ($Get(^OcuRush.Test.SynchDouble(cube)) '= "released") {
            Hang 0.1
        }
        If $Get(^OcuRush.Test.SynchDouble(cube)) '= "released" {
            Set tSC = $$$ERROR($$$GeneralError, "The lock holder for " _ cube _ " did not let go within 10 seconds.")
        }
    }
    Kill ^OcuRush.Test.SynchDouble(cube)
    Return tSC
}

}
