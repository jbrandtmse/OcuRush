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

/// The writer drops a header line of <b>Authorization</b>, <b>Proxy-Authorization</b>, <b>Cookie</b> or <b>Set-Cookie</b> (any case, any
/// indent, a space before the colon), keeps the lines around it, keeps a line that only mentions the words, withholds the value of an
/// <b>Authorization</b> header anywhere else (mid-line, a JSON member, an <b>authorization=</b> field), and does the same to
/// <b>Text</b> and <b>Subject</b> of a row (the lead's ruling U-42). Pure rule, shown with stand-in values; no assertion holds a text.
Method TestTheWriterDropsAuthorizationAndCookieHeaderLines()
{
    Set tCRLF = $Char(13, 10), tLog = "OcuRush.Engine.Log"
    Set tText = "Rejected." _ tCRLF _ "Authorization: Basic b2NydXNlcjpwdw==" _ tCRLF _ "Cookie: sid=1; t=2" _ tCRLF _ "Set-Cookie: x=1" _ tCRLF _ "Proxy-Authorization: Bearer z" _ tCRLF _ "Done."
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", tText), "Rejected." _ tCRLF _ "Done.", "the four header lines are dropped and the lines around them kept")
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "a" _ $Char(10) _ "  AUTHORIZATION : Digest q" _ $Char(10) _ "cookie:z" _ $Char(10) _ "b"), "a" _ $Char(10) _ "b", "in any case, with an indent, a space before the colon or none, and a bare line feed")
    Set tLast = $ClassMethod(tLog, "Redact", "Rejected." _ $Char(10) _ "Cookie: a=b")
    Do $$$AssertTrue(($Extract(tLast, 1, 9) = "Rejected.") && (tLast '[ "a=b"), "a header on the last line, with no line end, is dropped")
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "Authorization: Bearer q"), "", "a text that is only a header becomes empty")
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "Rejected. Authorization: Basic b2NyOnB3"), "Rejected. Authorization: (withheld)", "a header value mid-line is withheld")
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "{""Authorization"":""Basic b2NyOnB3""}"), "{""Authorization"":(withheld)", "a JSON member named Authorization is withheld")
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "sent authorization=Bearer q"), "sent authorization=(withheld)", "an authorization= field is withheld")
    For tKeep = "The Authorization header was missing.", "Cookie jar is empty", "no cookie: here is kept mid-line is not a header line", "Authorized by the engine" {
        Do $$$AssertEquals($ClassMethod(tLog, "Redact", tKeep), tKeep, "a line that only mentions the words is kept: " _ $Extract(tKeep, 1, 30))
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("failure", ..#SOURCE, "error", tText, "", "", "Cookie: s=1" _ tCRLF _ "GET /x"), "a record with header lines in its text and subject is saved")
    Set tRows = ..LogRows(..#SOURCE)
    Do $$$AssertEquals(tRows.%Size(), 1, "as one row")
    Do $$$AssertEquals(tRows.%Get(0).text, "Rejected." _ tCRLF _ "Done.", "its text has no header line")
    Do $$$AssertEquals(tRows.%Get(0).subject, "GET /x", "and its subject has none")
}

/// The writer removes the <b>user:password@</b> of a URL from <b>Text</b> and <b>Subject</b>, with an <b>@</b> in the password, with no user
/// name, in every URL of the text and for any scheme; and keeps a URL with no login, with only a user name or with a port.
Method TestTheWriterStripsALoginFromAnyUrl()
{
    Set tLog = "OcuRush.Engine.Log"
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "GET http://ocruser:p%40ss@127.0.0.1:52773/api/SC/x failed"), "GET http://127.0.0.1:52773/api/SC/x failed", "the login is removed and the host, port and path kept")
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "see https://u:pa@ss@host/x and ftp://a:b@h and amqp://:pw@q"), "see https://host/x and ftp://h and amqp://q", "an @ in the password, a second URL, another scheme and no user name")
    For tKeep = "http://127.0.0.1:52773/api/SC/x", "ftp://user@host/x", "http://host:8080/a@b", "mail me at a:b@c without a scheme" {
        Do $$$AssertEquals($ClassMethod(tLog, "Redact", tKeep), tKeep, "a URL with no login is kept: " _ $Extract(tKeep, 1, 30))
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("failure", ..#SOURCE, "error", "Failed at http://ocruser:ocrStandIn@h/x.", "", "", "GET http://ocruser:ocrStandIn@h/y"), "a record with a login in its text and subject is saved")
    Set tRows = ..LogRows(..#SOURCE)
    Do $$$AssertEquals(tRows.%Get(0).text _ "|" _ tRows.%Get(0).subject, "Failed at http://h/x.|GET http://h/y", "its text and subject have no login")
}

/// The writer empties the value of a JSON field or a form field named <b>password</b>, <b>secret</b>, <b>token</b> or <b>key</b>, or whose
/// name ends in one of them after a non-letter, in any case, whatever the value (a string with an escaped quote, a number, a literal, a quoted
/// form value), and keeps every other field and every other name that only holds one of the four (the lead's ruling U-42).
Method TestTheWriterBlanksTheValuesOfSecretFields()
{
    Set tLog = "OcuRush.Engine.Log", tQ = $Char(34)
    Set tJson = "{""user"":""bob"",""Password"":""a\""b c"",""SECRET"":12345,""token"" : ""t"",""key"":true,""other"":""kept""}"
    Set tExpect = "{""user"":""bob"",""Password"":"""",""SECRET"":"""",""token"" : """",""key"":"""",""other"":""kept""}"
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", tJson), tExpect, "each of the four JSON fields is emptied, in any case, whatever its value, and the others kept")
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "grant=password&Password=hunter2&client_secret=abc&TOKEN = t&x=1&key=k"), "grant=password&Password=&client_secret=&TOKEN = &x=1&key=", "each of the four form fields is emptied, also after an underscore, and the others kept")
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "GET /x?pageSize=5&key=abc def"), "GET /x?pageSize=5&key= def", "a query field is emptied up to the next space")
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "{""access_token"":""a"",""Client-Secret"":""b"",""api_key"":""c"",""apiKey"":""kept""}"), "{""access_token"":"""",""Client-Secret"":"""",""api_key"":"""",""apiKey"":""kept""}", "a JSON name that ends in one of the four after a non-letter is emptied, as a form name is")
    Do $$$AssertEquals($ClassMethod(tLog, "Redact", "password=""a b""&token='c d'&x=1"), "password=&token=&x=1", "a quoted form value is emptied whole")
    For tKeep = "{""keyword"":""x"",""passwords"":""y"",""monkey"":""z""}", "monkey=1 and keyword=2 and mykey=3", "the key is kept; password is not a field here", "{""user"":""bob""}" {
        Do $$$AssertEquals($ClassMethod(tLog, "Redact", tKeep), tKeep, "a name that only holds one of the four, or a mention with no value, is kept: " _ $Extract(tKeep, 1, 30))
    }
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("failure", ..#SOURCE, "error", "Body {""password"":""ocrStandIn""} and token=ocrStandIn2", "", "", "POST /x?key=ocrStandIn3"), "a record with secret fields in its text and subject is saved")
    Set tRows = ..LogRows(..#SOURCE)
    Do $$$AssertEquals(tRows.%Get(0).text _ "|" _ tRows.%Get(0).subject, "Body {""password"":""""} and token=|POST /x?key=", "its text and subject have no value of a secret field")
}

/// <b>Text</b> and <b>Subject</b> are redacted before they are cut, and a row made inside a transaction is redacted when it is held, so the
/// copy the process keeps and the row that is written later are the same: a text whose URL login straddles the cut at 4,000 characters keeps
/// no part of the password (a cut before the redaction would leave its first characters), and a secret in a held entry is gone from the
/// row <b>Flush</b> writes.
Method TestTheWriterCapsTheLengthAfterRedactionAndRedactsAHeldEntry()
{
    Set tLog = "OcuRush.Engine.Log"
    Set tFill = $Translate($Justify("", 3980), " ", "x"), tLogin = " http://u:ocrStandInSecretValue@h/x"
    Do $$$AssertEquals($Length($ClassMethod(tLog, "Redact", tFill _ tLogin, 50)), 50, "Redact cuts at the length it is given")
    Do $$$AssertEquals($Length($ClassMethod(tLog, "Redact", tFill _ tLogin)), 3980 + 11, "and with no length it does not cut, after the login was removed")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("failure", ..#SOURCE, "error", tFill _ tLogin), "a long text whose URL login straddles the cut is saved")
    Set tRows = ..LogRows(..#SOURCE)
    Do $$$AssertEquals(tRows.%Get(0).text, tFill _ " http://h/x", "the row holds the text with the login removed before the cut")
    Do $$$AssertEquals(tRows.%Get(0).text [ "ocrStand", 0, "and no first characters of the password")
    TStart
    Do ##class(OcuRush.Engine.Log).Record("failure", ..#SOURCE, "held", "Held with Cookie" _ $Char(10) _ "Cookie: sid=ocrStandIn" _ $Char(10) _ "and token=ocrStandIn done", "", "", "http://u:ocrStandIn@h/x")
    TRollback 1
    Do $$$AssertEquals($Data(^||OcuRush.Engine.Log) > 0, 1, "the held entry is in the process's global")
    Do $$$AssertEquals($Get(^||OcuRush.Engine.Log(1)) [ "ocrStandIn", 0, "and holds none of the stand-in secret")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Flush(), "it is flushed")
    Set tRows = ..LogRows(..#SOURCE)
    Do $$$AssertEquals(tRows.%Size(), 2, "as the second row")
    Do $$$AssertEquals(tRows.%Get(1).text _ "|" _ tRows.%Get(1).subject, "Held with Cookie" _ $Char(10) _ "and token= done|http://h/x", "which holds the redacted text and subject")
}

/// The writer reads no credential and calls no class of the product (the lead's ruling U-42, U-8, U-9): no method of
/// <class>OcuRush.Engine.Log</class> names the gateway, a credential, a secret search, a role or the security classes, in any case, and the
/// scan reads the code of the methods it is meant to (<b>Record</b> names <b>Redact</b>).
Method TestTheWriterReadsNoCredential()
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Name FROM %Dictionary.MethodDefinition WHERE parent = ?", "OcuRush.Engine.Log")
    Set tMethods = 0, tFound = "", tRecord = ""
    While tRS.%Next() {
        Set tName = tRS.%Get("Name"), tMethods = tMethods + 1
        Set tCode = ##class(%Dictionary.MethodDefinition).%OpenId("OcuRush.Engine.Log||" _ tName).Implementation.Read(1000000)
        If tName = "Record" Set tRecord = tCode
        For tWord = "OcuRush.Product", "Credential", "SecretIn", "AddRoles", "$ROLES", "Security.", "Ens." {
            If $ZConvert(tCode, "U") [ $ZConvert(tWord, "U") Set tFound = tFound _$Select(tFound = "": "", 1: ",") _ tName _ ":" _ tWord
        }
    }
    Do $$$AssertTrue(tMethods '< 8, "the scan covered the methods of the class: " _ tMethods)
    Do $$$AssertTrue(tRecord [ "Redact", "and it reads the code of Record, which redacts")
    Do $$$AssertEquals(tFound, "", "no method of the writer names a gateway, a credential, a secret search, a role or a security class: " _ tFound)
}

/// <method>OcuRush.Engine.Log.RemoveAfter</method> deletes the rows above its mark and gives their ids back: the greatest id is the mark again, and the next row made
/// gets the mark plus 1, so the log has no gap where the deleted rows were and its row count, the span of its ids, is not too high.
Method TestRemoveAfterGivesTheIdsBack()
{
    Set tMark = ##class(OcuRush.Engine.Log).LastId()
    For i = 1:1:3 {
        Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("refusal", ..#SOURCE, "stale-run", "A row to remove.", 1, 0, "scene-r" _ i), "row " _ i _ " is saved")
    }
    Do $$$AssertTrue(##class(OcuRush.Engine.Log).LastId() > tMark, "the three rows took ids after the mark")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).RemoveAfter(tMark), "the rows after the mark are removed")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).LastId(), tMark, "the greatest id is the mark again")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Record("refusal", ..#SOURCE, "stale-run", "The row after the removal.", 1, 0, "scene-n"), "the next row is saved")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).LastId(), tMark + 1, "the next row's id is the mark plus 1")
    Do $$$AssertEquals(..LogRows(..#SOURCE).%Size(), 1, "and it is the only row of the test")
}

/// Puts the rows a test set aside back, also when it failed, then the base class's clean-up.
Method OnAfterOneTest(testname As %String) As %Status
{
    Do ..PutLogBack()
    Return ##super(testname)
}

/// Fills the log with <var>count</var> rows of the time <var>loggedAt</var> by SQL.
Method Fill(count As %Integer, loggedAt As %String)
{
    Set tInsert = ##class(%SQL.Statement).%New()
    Do $$$AssertStatusOK(tInsert.%Prepare("INSERT INTO OcuRush_Engine.Log (LoggedAt, Kind, Code, Source, Run, Day, Subject, Text) VALUES (?, 'refusal', 'filler', ?, 0, 0, '', 'a row that fills the log')"), "the filler row is prepared")
    For i = 1:1:count {
        Set tRS = tInsert.%Execute(loggedAt, ..#SOURCE)
        If tRS.%SQLCODE '= 0 Quit
    }
}

/// The texts of the rows now in the log, in id order, joined by "|".
Method Texts() As %String
{
    Set tTexts = "", tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Text FROM OcuRush_Engine.Log ORDER BY ID")
    While tRS.%Next() {
        Set tTexts = tTexts _ $Select(tTexts = "": "", 1: "|") _ tRS.%GetData(1)
    }
    Return tTexts
}

/// <method>OcuRush.Engine.Log.Purge</method> deletes the rows older than the kept days from the first id and stops at the first row that is not older: of five rows, two old, one kept, one old
/// that follows the kept one and one new, the first two go and the last three stay, in order. Rows exactly inside the kept days are kept.
Method TestThePurgeRemovesTheOldRowsOldestFirstAndStopsAtTheFirstNewerRow()
{
    Do ..SetLogAside()
    Do ..PutLogRow(..LogAgo(5), "old one")
    Do ..PutLogRow(..LogAgo(4), "old two")
    Do ..PutLogRow(..LogAgo(2), "kept")
    Do ..PutLogRow(..LogAgo(10), "old but after a newer row")
    Do ..PutLogRow(..LogAgo(0), "new")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Purge(3), "the purge runs")
    Do $$$AssertEquals(..Texts(), "kept|old but after a newer row|new", "the two oldest rows went; the purge stopped at the first newer row")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Purge(3), "a second purge runs")
    Do $$$AssertEquals(..Texts(), "kept|old but after a newer row|new", "and removes nothing more")
    Do $$$AssertEquals(##class(OcuRush.Engine.Config).LogKeptDays(), 3, "the kept days are 3")
}

/// A log at its cap holds a <b>log-full</b> marker and writes no more rows (<method>OcuRush.Engine.Log.Full</method>). When the purge removes old rows so that the log is below the cap it
/// removes the marker too, health's <b>logFull</b> is false and a new row is written again.
Method TestThePurgeRemovesTheMarkerAndRowsAreWrittenAgain()
{
    Set tMax = ##class(OcuRush.Engine.Log).#ROWMAX
    Do ..SetLogAside()
    Do ..Fill(tMax, ..LogAgo(5))
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).Full(), 0, "a log at the cap with no marker is not yet full")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(..#SOURCE, "after-the-cap", "The first entry kept out."), "an entry at the cap is accepted")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).Full(), 1, "it wrote the marker, so the log is full")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(..#SOURCE, "after-the-marker", "Kept out."), "a later entry is accepted")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).LastId(), tMax + 1, "and writes no row: the log holds the cap and the marker")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Purge(3), "the purge runs")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).Full(), 0, "the log is not full after it")
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT COUNT(*) FROM OcuRush_Engine.Log")
    Do tRS.%Next()
    Do $$$AssertEquals(tRS.%GetData(1), 0, "the old rows and the marker are gone")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(..#SOURCE, "written-again", "A row after the purge."), "an entry is accepted")
    Do $$$AssertEquals(..Texts(), "A row after the purge.", "and is written")
}

/// A log at its cap whose rows are all within the kept days stays full: the purge removes nothing, keeps the marker, and still no row is written.
Method TestAFullLogWithinTheKeptDaysStaysFull()
{
    Set tMax = ##class(OcuRush.Engine.Log).#ROWMAX
    Do ..SetLogAside()
    Do ..Fill(tMax, ..LogAgo(1))
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(..#SOURCE, "after-the-cap", "The first entry kept out."), "an entry at the cap is accepted")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).Full(), 1, "the log is full")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Purge(3), "the purge runs")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).Full(), 1, "the log is still full: no row is older than the kept days")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).LastId(), tMax + 1, "and no row was removed")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(..#SOURCE, "still-kept-out", "Kept out."), "a later entry is accepted")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).LastId(), tMax + 1, "and writes no row")
}

/// A new game purges the log as the start duty does (<method>OcuRush.Engine.Reset.NewGame</method>, <method>OcuRush.Engine.Log.Purge</method>): of a log at its cap with a marker, the rows older than the kept days
/// and the marker go, the row inside the kept days stays, health's <b>logFull</b> reads false and a row is written again.
Method TestANewGamePurgesTheRowsOlderThanTheKeptDays()
{
    Set tMax = ##class(OcuRush.Engine.Log).#ROWMAX
    Do ..SetLogAside()
    Do ..Fill(tMax - 1, ..LogAgo(5))
    Do ..PutLogRow(..LogAgo(1), "inside the kept days", "kept")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(..#SOURCE, "after-the-cap", "The first entry kept out."), "an entry at the cap is accepted")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).Full(), 1, "the log is full")
    Do $$$AssertEquals(..LogCount("filler"), tMax - 1, "and holds the old rows")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Reset).NewGame(), "a new game starts")
    Do $$$AssertEquals(..LogCount("filler"), 0, "the rows older than the kept days are gone")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).Full(), 0, "the marker is gone, so the log is not full")
    Do $$$AssertEquals(..LogCount("kept"), 1, "the row inside the kept days stays")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(..#SOURCE, "written-again", "A row after the new game."), "an entry is accepted")
    Do $$$AssertEquals(..LogCount("written-again"), 1, "and is written")
}

/// Empties the log and fills it with <parameter>ROWMAX</parameter> rows dated 5 days back (older than the kept days), then writes one entry, which the cap turns into the <b>log-full</b> marker.
/// The rows the test set aside are not touched.
Method FillAgedLog()
{
    Kill ^OcuRush.Engine.LogD, ^OcuRush.Engine.LogI
    Set tMax = ##class(OcuRush.Engine.Log).#ROWMAX
    Do ..Fill(tMax, ..LogAgo(5))
    Do $$$AssertStatusOK(##class(OcuRush.Engine.Log).Failure(..#SOURCE, "after-the-cap", "The first entry kept out."), "an entry at the cap is accepted")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).Full(), 1, "the log is full")
    Do $$$AssertEquals(..LogCount("filler"), tMax, "and holds the aged rows")
}

/// The seconds <method>OcuRush.Engine.Seat.Handover</method> takes, less the settle wait that is not counted (<b>^||OcuRush.Settled</b>); <var>done</var>, <var>message</var> and <var>status</var> return its answers.
/// The caller holds the turn.
Method TimedHandover(Output done, Output message, Output status) As %Numeric
{
    Kill ^||OcuRush.Settled
    Set tBegun = $ZHorolog
    Set status = ##class(OcuRush.Engine.Seat).Handover(.done, .message)
    Set tSeconds = $ZHorolog - tBegun
    Set tSettled = +$Get(^||OcuRush.Settled)
    Return $Select(tSeconds > tSettled: tSeconds - tSettled, 1: 0)
}

/// A new game and a handover over a log of <parameter>ROWMAX</parameter> rows that are all older than the kept days, with its marker, delete every aged row and the marker, and take at most 2 seconds
/// (AD-17's limit for a reset, less the settle wait that is not counted). The new game is <method>OcuRush.Engine.PlayThrough.Reset</method>'s measure, <b>resetSeconds</b>; the handover is
/// <method>OcuRush.Engine.Seat.Handover</method> with the seat empty and one place waiting, which runs the same reset and admits the place. The seat is emptied and the log put back after the test.
Method TestAResetOverAFullAgedLogTakesAtMostTwoSeconds()
{
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do ..SetLogAside()
    Do ..FillAgedLog()
    Set tRecord = {}
    Set tFault = ##class(OcuRush.Engine.PlayThrough).Reset(tRecord)
    Do $$$AssertEquals(tFault, "", "the new game over the aged log starts clean")
    Do $$$AssertEquals(..LogCount("filler"), 0, "every aged row is gone after the new game")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).Full(), 0, "and so is the marker")
    Do $$$AssertTrue(tRecord.resetSeconds '> 2, "the new game took " _ tRecord.resetSeconds _ " s less the settle wait; the limit is 2 s")
    Do ..FillAgedLog()
    Do ##class(OcuRush.Engine.Seat).Clear()
    Set tToken = ..Queued()
    Do $$$AssertNotEquals(tToken, "", "one place waits")
    Do $$$AssertEquals(##class(OcuRush.Engine.Seat).Places(), 1, "and the seat is empty")
    Do $$$AssertStatusOK(##class(OcuRush.Engine.TurnLock).Take(), "the turn is taken")
    Set tCounted = ..TimedHandover(.tDone, .tMessage, .tSC)
    Do ##class(OcuRush.Engine.TurnLock).Release()
    Do $$$AssertStatusOK(tSC, "the handover returns OK")
    Do $$$AssertEquals(tDone _ "|" _ tMessage, "1|", "it admitted the place and has no message")
    Do $$$AssertEquals(..LogCount("filler"), 0, "every aged row is gone after the handover")
    Do $$$AssertEquals(##class(OcuRush.Engine.Log).Full(), 0, "and so is the marker")
    Do $$$AssertTrue(tCounted '> 2, "the handover took " _ $FNumber(tCounted, "", 3) _ " s less the settle wait; the limit is 2 s")
    Do ##class(OcuRush.Engine.Seat).Clear()
    Do ..PutLogBack()
}

/// A bad stored config value that a full log refused to record is not marked as logged: it reads its default and leaves no marker, and the next read, once the log has room, writes its row.
/// The test clears the key, and so any marker under it, before it stores the bad value; the key's stored value and the rows the test set aside are put back after the test.
Method TestAConfigFallbackTheFullLogRefusedIsLoggedByALaterRead()
{
    Set tKey = "queueIdleSeconds"
    Set tHad = $Data(^OcuRush.Config(tKey)) # 2, tWas = $Get(^OcuRush.Config(tKey))
    Set tDefault = ##class(OcuRush.Engine.Config).#QUEUEIDLE
    Set tError = ""
    Try {
        Do ..SetLogAside()
        Do ..FillAgedLog()
        Kill ^OcuRush.Config(tKey)
        Set ^OcuRush.Config(tKey) = "x"
        Do $$$AssertEquals(##class(OcuRush.Engine.Config).QueueIdle(), tDefault, "a bad value reads its default over a full log")
        Do $$$AssertEquals(..LogCount("config-default-used"), 0, "the full log took no config row")
        Do $$$AssertEquals($Data(^OcuRush.Config(tKey, "logged")), 0, "and no marker says the value was logged")
        Kill ^OcuRush.Engine.LogD, ^OcuRush.Engine.LogI
        Do $$$AssertEquals(##class(OcuRush.Engine.Config).QueueIdle(), tDefault, "the next read reads the default again")
        Do $$$AssertEquals(..LogCount("config-default-used"), 1, "and, with room in the log, writes the row")
    } Catch ex {
        Set tError = ex.DisplayString()
    }
    Kill ^OcuRush.Config(tKey)
    If tHad Set ^OcuRush.Config(tKey) = tWas
    Do $$$AssertEquals(tError, "", "no error")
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
