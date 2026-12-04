/// The base of the test classes that run on an installed instance whose active season is <b>fixture-3day</b> and whose
/// starting snapshot matches it and that make game rows, issues and analyses: before each test it resets the game and
/// checks that the fingerprint is the starting one, and after each test, also a failed one, it puts back the snapshot and
/// the season record it found and the kit lots the test deleted, deletes the stray lot the test wrote and resets the game
/// again, so that a test leaves a game at day 0 with the starting fingerprint. A subclass makes and removes its own rows. It
/// resets, so it runs only on a throwaway stack. Abstract, with no test of its own, so the test manager does not run it.
Class OcuRush.Test.GameCase Extends OcuRush.Test.ScratchCase [ Abstract ]
{

/// The id of the season every test expects to be active.
Parameter SEASON = "fixture-3day";

/// The data API name of the kit lots and of the game's lot.
Parameter LOTAPI = "productinventories";

/// The starting snapshot as the running test found it; put back after the test.
Property Snap As %String [ MultiDimensional ];

/// The active season's record (<b>^OcuRush.Season</b>) as the running test found it; put back after the test.
Property Season As %String [ MultiDimensional ];

/// The JSON text of the kit lots the running test deleted, as a dynamic array; posted back after the test.
Property DeletedLots As %String(MAXLEN = "");

/// The uid of a lot the running test wrote that is neither a game row nor in the snapshot; deleted after the test.
Property StrayUid As %String;

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The tests reset the game to the starting snapshot; an instance without the fixture or a matching snapshot stops
/// here with a message that says what is missing.
Method OnBeforeAllTests() As %Status
{
    If ##class(OcuRush.Season.Active).Id() '= ..#SEASON {
        Return $$$ERROR($$$GeneralError, ..%ClassName(1) _ " needs an installed instance whose active season is " _ ..#SEASON _ "; the active season is '" _ ##class(OcuRush.Season.Active).Id() _ "'.")
    }
    If '##class(OcuRush.Engine.Snapshot).Matches(##class(OcuRush.Season.Active).Dataset()) {
        Return $$$ERROR($$$GeneralError, ..%ClassName(1) _ " needs the starting snapshot of the active season; run the installer again.")
    }
    Return $$$OK
}

/// Starts the test from the starting snapshot whatever ran before it: resets the game and checks that the fingerprint is
/// the starting one, and stops the test with the reason otherwise. Then marks the call log and keeps the starting
/// snapshot and the season record as they are.
Method OnBeforeOneTest(testname As %String) As %Status
{
    Set tSC = ##class(OcuRush.Engine.Reset).Reset()
    If $$$ISOK(tSC) Set tSC = ##class(OcuRush.Engine.Snapshot).Fingerprint(.tFingerprint)
    If $$$ISERR(tSC) {
        Return $$$ERROR($$$GeneralError, ..%ClassName(1) _ " starts " _ testname _ " from the starting snapshot, and the reset before it failed: " _ $System.Status.GetOneStatusText(tSC))
    }
    If tFingerprint.%ToJSON() '= ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON() {
        Return $$$ERROR($$$GeneralError, ..%ClassName(1) _ " starts " _ testname _ " from the starting snapshot, and after a reset the fingerprint is " _ tFingerprint.%ToJSON() _ ", not the starting " _ ##class(OcuRush.Engine.Snapshot).Starting().%ToJSON())
    }
    Do ..MarkCallLog()
    Kill i%Snap
    Merge i%Snap = ^OcuRush.Snapshot
    Kill i%Season
    Merge i%Season = ^OcuRush.Season
    Set ..DeletedLots = "", ..StrayUid = ""
    Return $$$OK
}

/// Best effort, also after a failed test: puts back the snapshot, posts back the lots the test deleted, deletes the stray
/// lot it wrote and resets the game; then the base class removes the call log rows made after the mark.
Method OnAfterOneTest(testname As %String) As %Status
{
    Try {
        Kill ^OcuRush.Snapshot
        Merge ^OcuRush.Snapshot = i%Snap
        Kill i%Snap
        Kill ^OcuRush.Season
        Merge ^OcuRush.Season = i%Season
        Kill i%Season
        If ..DeletedLots '= "" {
            Set tIter = {}.%FromJSON("{""lots"":" _ ..DeletedLots _ "}").lots.%GetIterator()
            While tIter.%GetNext(, .tLot) {
                Do ..PostBack(tLot)
            }
        }
        If ..StrayUid '= "" Do ##class(OcuRush.Product.Gateway).Rest("DELETE", ..#DATAPATH _ ..#LOTAPI _ "/" _ ..StrayUid)
        Do ##class(OcuRush.Engine.Reset).Reset()
    } Catch ex {
    }
    Return ##super(testname)
}

/// The product's row <var>lot</var> (a GET record) written again: the same record without the two times the product
/// sets itself.
Method PostBack(lot As %DynamicObject) As %Status
{
    Set tBody = {}.%FromJSON(lot.%ToJSON())
    Do tBody.%Remove("recordCreatedTime")
    Do tBody.%Remove("lastUpdatedTime")
    Return ##class(OcuRush.Product.Gateway).Rest("POST", ..#DATAPATH _ ..#LOTAPI, tBody)
}

/// The seconds <method>OcuRush.Engine.Reset.Reset</method> takes; <var>status</var> returns its status.
Method Timed(Output status As %Status) As %Numeric
{
    Set tStart = $ZHorolog
    Set status = ##class(OcuRush.Engine.Reset).Reset()
    Return $ZHorolog - tStart
}

/// The number of call log rows that carry no run.
ClassMethod RunlessRows() As %Integer
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Store.CallLog WHERE Run IS NULL")
    Do tRS.%Next()
    Return +tRS.%GetData(1)
}

}
