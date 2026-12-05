/// Pins the engine log (<class>OcuRush.Engine.Log</class>, AD-5 and AD-18) on an installed instance whose active season is
/// <b>fixture-3day</b>: a record keeps every field, stamps a provenance time in ISO 8601 UTC with milliseconds and cuts a text at 4,000
/// characters and every other field at its bound; a record made while a transaction is open is held, survives the rollback, is written once by <b>Flush</b> and never twice, and
/// keeps its order against a record made later at level 0; a row made from a gateway error holds no password; and a new game keeps the rows. Each test reads only the rows after its own mark
/// (<method>OcuRush.Test.GameCase.LogRows</method>). It resets, so it runs only on a throwaway stack.
Class OcuRush.Test.EngineLog Extends OcuRush.Test.GameCase
{

/// The source every row of these tests names.
Parameter SOURCE = "OcuRush.Test.EngineLog:Test";

/// A record keeps its kind, code, source, run, day, subject and words; its time matches the provenance format; an <b>ERROR #n:</b>
/// prefix is not kept, also on the second line of a status of two errors; empty run, day and subject stay empty; and a text of 5,000
/// characters is kept as its first 4,000.
Method TestARecordHoldsItsFieldsAndAProvenanceTime()
{
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("refusal", ..#SOURCE, "stale-run", "The words of the refusal.", 7, 2, "OCR-7-D2-expiry-1"), "a record is saved at once at level 0")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("failure", ..#SOURCE, "server-error", "ERROR #5001: The words of the failure.", "", "", ""), "a failure with no run, day or subject is saved")
    Set tTwo = $System.Status.AppendStatus($$$ERROR($$$GeneralError, "The first error."), $$$ERROR($$$GeneralError, "The second error."))
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).StatusText(tTwo), "The first error." _ $Char(13, 10) _ "The second error.", "the text of a status of two errors holds both, each line without its prefix")
    Set tLong = $Translate($Justify("", 5000), " ", "x")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("failure", ..#SOURCE, "error", tLong), "a text of 5,000 characters is saved")
    Set tWideSubject = $Translate($Justify("", 300), " ", "s")
    Set tWideCode = $Translate($Justify("", 100), " ", "c")
    Set tWideSource = $Translate($Justify("", 300), " ", "o")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("failure", tWideSource, tWideCode, "Wide fields.", 1, 1, tWideSubject), "a 300-character subject, a 100-character code and a 300-character source are saved")
    Set tRows = ..LogRows($Extract(tWideSource, 1, 200))
    Do $$$AssertEquals(tRows.%Size(), 1, "the wide record is one row: " _ tRows.%Size())
    Set tWide = tRows.%Get(0)
    Do $$$AssertEquals(tWide.subject _ "|" _ tWide.code _ "|" _ tWide.source, $Extract(tWideSubject, 1, 200) _ "|" _ $Extract(tWideCode, 1, 64) _ "|" _ $Extract(tWideSource, 1, 200), "the wide fields are kept as their first 200, 64 and 200 characters")
    Set tRows = ..LogRows(..#SOURCE)
    Do $$$AssertEquals(tRows.%Size(), 3, "the three records of this source are three rows: " _ tRows.%Size())
    Set tFirst = tRows.%Get(0)
    Do $$$AssertEquals(tFirst.kind _ "|" _ tFirst.code _ "|" _ tFirst.source _ "|" _ tFirst.run _ "|" _ tFirst.day _ "|" _ tFirst.subject _ "|" _ tFirst.text, "refusal|stale-run|" _ ..#SOURCE _ "|7|2|OCR-7-D2-expiry-1|The words of the refusal.", "the first row holds every field as given")
    Set tSecond = tRows.%Get(1)
    Do $$$AssertEquals(tSecond.kind _ "|" _ tSecond.code _ "|" _ tSecond.run _ "|" _ tSecond.day _ "|" _ tSecond.subject _ "|" _ tSecond.text, "failure|server-error||||The words of the failure.", "the second row has no prefix and keeps run, day and subject empty")
    Set tThird = tRows.%Get(2)
    Do $$$AssertEquals($Length(tThird.text), 4000, "a long text is cut at 4,000 characters")
    Do $$$AssertEquals(tThird.text, $Extract(tLong, 1, 4000), "and is kept as its first 4,000")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT LoggedAt FROM OcuRush_Engine.Log WHERE ID > ? ORDER BY ID", +..EngineLogMark)
    Set tChecked = 0
    While tRS.%Next() {
        Set tChecked = tChecked + 1
        Do $$$AssertTrue($Match(tRS.%Get("LoggedAt"), "^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$"), "LoggedAt is UTC ISO 8601 with milliseconds and a Z: " _ tRS.%Get("LoggedAt"))
    }
    Do $$$AssertTrue(tChecked '< 4, "the time of each row was checked: " _ tChecked)
}

/// A refusal recorded inside a transaction that is rolled back is not a row until <b>Flush</b>, is then exactly one row, and a second
/// <b>Flush</b> writes none; a <b>Flush</b> inside the transaction writes nothing; and a record made at level 0 writes the held entries
/// first, so the rows keep the order of the records.
Method TestARecordInsideATransactionIsWrittenOnceAfterTheRollback()
{
    Do $$$AssertEquals($TLevel, 0, "the test starts outside a transaction")
    TStart
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("refusal", ..#SOURCE, "stale-run", "Held in the transaction.", 3, 1, "scene-a"), "a record inside a transaction is accepted")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Flush(), "a flush inside the transaction is accepted")
    Do $$$AssertEquals(..LogRows(..#SOURCE).%Size(), 0, "and writes nothing while the transaction is open")
    TRollback 1
    Do $$$AssertEquals($TLevel, 0, "the transaction is rolled back")
    Do $$$AssertEquals(..LogRows(..#SOURCE).%Size(), 0, "no row exists until the flush")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Flush(), "the flush after the rollback succeeds")
    Set tRows = ..LogRows(..#SOURCE)
    Do $$$AssertEquals(tRows.%Size(), 1, "exactly one row exists after it")
    Do $$$AssertEquals(tRows.%Get(0).text _ "|" _ tRows.%Get(0).subject, "Held in the transaction.|scene-a", "and it is the held refusal")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Flush(), "a second flush succeeds")
    Do $$$AssertEquals(..LogRows(..#SOURCE).%Size(), 1, "and writes no second row")
    TStart
    Do ##class(OcuRush.Engine.Log).Record("refusal", ..#SOURCE, "resetting", "Held first.")
    TRollback 1
    Do ##class(OcuRush.Engine.Log).Record("failure", ..#SOURCE, "error", "Recorded second.")
    Set tRows = ..LogRows(..#SOURCE)
    Do $$$AssertEquals(tRows.%Size(), 3, "a record at level 0 wrote the held entry and then its own")
    Do $$$AssertEquals(tRows.%Get(1).text _ "|" _ tRows.%Get(2).text, "Held first.|Recorded second.", "in the order of the records")
}

/// An error <method>OcuRush.Product.Gateway.Rest</method> returns never holds the password it signed in with, so the engine log row made
/// from it holds none (AD-13, U-9, the lead's ruling U-41): <class>OcuRush.Test.GatewaySecretDouble</class> signs in with a stand-in
/// password and fails in transport on a path that holds it; the error still names the call, holds the words of the withheld password
/// instead of it, and the row recorded from its text holds neither the stand-in nor the service password.
Method TestAGatewayErrorAndItsLogRowHoldNoPassword()
{
    Set tDouble = "OcuRush.Test.GatewaySecretDouble", tSecret = $Parameter(tDouble, "PASSWORD")
    Set tSC = $ClassMethod(tDouble, "Rest", "GET", "/api/SC/scdata/v1/issues/" _ tSecret, "", .tReply, "", .tHttp)
    Do $$$AssertStatusNotOK(tSC, "nothing listens on port 1, so the call fails")
    Set tText = ##class(OcuRush.Engine.Log).StatusText(tSC)
    Do $$$AssertTrue(tText [ "/api/SC/scdata/v1/issues/", "the error still names the call")
    Do $$$AssertEquals(tText [ tSecret, 0, "the error does not hold the password the gateway signed in with")
    Do $$$AssertTrue(tText [ "(the service password, withheld)", "it holds the words of the withheld password in its place")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(..#SOURCE, "error", tText), "the error is recorded")
    Set tRows = ..LogRows(..#SOURCE)
    Do $$$AssertEquals(tRows.%Size(), 1, "as one row")
    Do $$$AssertEquals(tRows.%ToJSON() [ tSecret, 0, "the row holds no password")
    Do ..AssertLogHoldsNoPassword("the gateway error: ")
}

/// Rows in the log are still there after a new game, and the start is clean.
Method TestANewGameKeepsTheLog()
{
    Do ##class(OcuRush.Engine.Log).Record("refusal", ..#SOURCE, "stale-run", "Before the new game.", 1, 0, "scene-b")
    Do ##class(OcuRush.Engine.Log).Record("failure", ..#SOURCE, "error", "Also before it.", 1, 0, "")
    Do $$$AssertEquals(..LogRows(..#SOURCE).%Size(), 2, "the log holds the two rows")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(), "a new game starts")
    Set tRows = ..LogRows(..#SOURCE)
    Do $$$AssertEquals(tRows.%Size(), 2, "the two rows are still there after it")
    Do $$$AssertEquals(tRows.%Get(0).text _ "|" _ tRows.%Get(1).text, "Before the new game.|Also before it.", "and are the same rows")
    Do $$$AssertEquals(..Unclean(), "", "the start is clean")
}

}
