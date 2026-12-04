/// The clock test (AD-19): no OcuRush class reads the real clock except in the members listed in the XData block
/// <b>Allowed</b>, each with its use (<b>provenance</b>, <b>call timing</b> or <b>seat timeout</b>), so that
/// <method>OcuRush.Engine.Clock.Today</method> is the only "today" in business logic. It scans the members of every
/// class that <class>OcuRush.Test.Boundary</class>'s scan reads (<method>Code</method>): the methods, in ObjectScript
/// or Python, and the class queries, triggers and compute code, each with its comments removed. The patterns that
/// read the clock are in the XData block <b>Reads</b>; the code samples that the scan must and must not flag are in
/// <b>Samples</b>, which the scan does not read. <method>Code</method> is shared with
/// <class>OcuRush.Test.Generator</class>.
Class OcuRush.Test.Clock Extends %UnitTest.TestCase
{

/// The patterns of a clock read: each has a <b>name</b> and a case-insensitive regular <b>expression</b>.
XData Reads [ MimeType = application/json ]
{
    [
      {"name": "$H", "expression": "(?i)\\$h(?:orolog)?(?![a-z0-9])"},
      {"name": "$ZH", "expression": "(?i)\\$zh(?:orolog)?(?![a-z0-9])"},
      {"name": "$ZTS", "expression": "(?i)\\$zt(?:s|imestamp)(?![a-z0-9])"},
      {"name": "NOW()", "expression": "(?i)\\bnow\\s*\\("},
      {"name": "GETDATE()", "expression": "(?i)\\bgetdate\\s*\\("},
      {"name": "CURRENT_TIMESTAMP", "expression": "(?i)\\bcurrent_timestamp\\b"},
      {"name": "CURRENT_DATE", "expression": "(?i)\\bcurrent_(?:date|time)\\b"},
      {"name": "GETUTCDATE()", "expression": "(?i)\\b(?:(?:getutcdate|curdate|curtime)\\s*\\(|sysdate\\b)"},
      {"name": "$System.SYS.TimeStamp()", "expression": "(?i)\\$system\\.sys\\.timestamp\\s*\\("},
      {"name": "datetime.now()", "expression": "(?i)\\bdatetime\\.now\\s*\\("},
      {"name": "date.today()", "expression": "(?i)\\b(?:date|datetime)\\.today\\s*\\("},
      {"name": "utcnow()", "expression": "(?i)\\butcnow\\s*\\("},
      {"name": "time.time_ns()", "expression": "(?i)\\btime\\.(?:time_ns|localtime|gmtime|ctime)\\s*\\("},
      {"name": "time.time()", "expression": "(?i)\\btime\\.time\\s*\\("},
      {"name": "time.monotonic()", "expression": "(?i)\\btime\\.monotonic\\s*\\("},
      {"name": "perf_counter()", "expression": "(?i)\\bperf_counter\\s*\\("}
    ]
}

/// The members that may read the clock, each with its use.
XData Allowed [ MimeType = application/json ]
{
    [
      {"member": "OcuRush.Install.Installer:ActivateSeason", "use": "call timing"},
      {"member": "OcuRush.Install.Installer:StepNewGame", "use": "call timing"},
      {"member": "OcuRush.Product.Gateway:Rest", "use": "call timing"},
      {"member": "OcuRush.Product.Production:RestartProduction", "use": "call timing"},
      {"member": "OcuRush.Store.CallLog:Record", "use": "provenance"},
      {"member": "OcuRush.Test.CubeTaskDouble:WriteBuild", "use": "provenance"},
      {"member": "OcuRush.Test.Reset:Timed", "use": "call timing"},
      {"member": "OcuRush.Test.SynchDouble:Hold", "use": "call timing"},
      {"member": "OcuRush.Test.SynchDouble:Start", "use": "call timing"},
      {"member": "OcuRush.Test.SynchDouble:Stop", "use": "call timing"}
    ]
}

/// The uses a member may name.
Parameter USES = "provenance,call timing,seat timeout";

/// Code that the scan must flag, each with the <b>name</b> of the pattern it must find, and code that it must not.
XData Samples [ MimeType = application/json ]
{
    {
      "flagged": [
        {"name": "$H", "source": "Set d = $H"},
        {"name": "$H", "source": "Set d = $Horolog"},
        {"name": "$ZH", "source": "Set t = $ZH"},
        {"name": "$ZH", "source": "Set t = $ZHorolog"},
        {"name": "$ZTS", "source": "Set t = $ZTS"},
        {"name": "$ZTS", "source": "Set t = $ZTimeStamp"},
        {"name": "NOW()", "source": "&sql(SELECT NOW() INTO :t)"},
        {"name": "GETDATE()", "source": "&sql(SELECT GETDATE() INTO :t)"},
        {"name": "CURRENT_TIMESTAMP", "source": "&sql(SELECT CURRENT_TIMESTAMP INTO :t)"},
        {"name": "CURRENT_DATE", "source": "&sql(SELECT CURRENT_DATE INTO :t)"},
        {"name": "GETUTCDATE()", "source": "&sql(SELECT GETUTCDATE() INTO :t)"},
        {"name": "GETUTCDATE()", "source": "&sql(SELECT SYSDATE INTO :t)"},
        {"name": "$System.SYS.TimeStamp()", "source": "Set t = $System.SYS.TimeStamp()"},
        {"name": "utcnow()", "language": "python", "source": "t = datetime.utcnow()"},
        {"name": "date.today()", "language": "python", "source": "t = datetime.today()"},
        {"name": "time.time_ns()", "language": "python", "source": "t = time.time_ns()"},
        {"name": "time.time_ns()", "language": "python", "source": "t = time.localtime()"},
        {"name": "datetime.now()", "language": "python", "source": "stamp = datetime.now()"},
        {"name": "date.today()", "language": "python", "source": "day = date.today()"},
        {"name": "time.time()", "language": "python", "source": "t = time.time()"},
        {"name": "time.monotonic()", "language": "python", "source": "t = time.monotonic()"},
        {"name": "perf_counter()", "language": "python", "source": "t = perf_counter()"},
        {"name": "datetime.now()", "language": "python", "source": "stamp = datetime.datetime.now(tz)"}
      ],
      "notFlagged": [
        {"name": "$ZHex", "source": "Set h = $ZHex(255)"},
        {"name": "datetime.date.fromisoformat", "language": "python", "source": "d = datetime.date.fromisoformat(text)"},
        {"name": "timedelta", "language": "python", "source": "e = d + timedelta(days=21)"},
        {"name": "a comment that holds $H", "source": "// $H and $ZTS\nSet x = 1"},
        {"name": "a Python comment that holds time.time()", "language": "python", "source": "# time.time()\nx = 1"},
        {"name": "a word that ends in now", "source": "Set x = know(1)"}
      ]
    }
}

/// The XData block <var>block</var> of this class, parsed.
ClassMethod Block(block As %String) As %DynamicAbstractObject
{
    Return {}.%FromJSON(##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||" _ block).Data)
}

/// <var>source</var> without its comments: the Python ones for <var>language</var> python, else the ObjectScript ones.
ClassMethod Strip(source As %String, language As %String = "objectscript") As %String
{
    If $ZConvert(language, "L") = "python" Return ##class(OcuRush.Test.ContentReaders).StripPython(source)
    Return ##class(OcuRush.Test.Boundary).StripComments(source)
}

/// The members of the class <var>class</var> with their code, comments removed, as a dynamic array of objects with
/// <b>member</b> (<b>class:name</b>), <b>name</b> and <b>code</b>: each method (its own language, else its class's),
/// then each class query, trigger and compute code (<method>OcuRush.Test.Boundary.OtherMembers</method>).
ClassMethod Code(class As %String) As %DynamicArray
{
    Set tMembers = []
    Set tDef = ##class(%Dictionary.ClassDefinition).%OpenId(class)
    If '$IsObject(tDef) Return tMembers
    For i = 1:1:tDef.Methods.Count() {
        Set tMethod = tDef.Methods.GetAt(i)
        Set tSource = ##class(OcuRush.Test.Boundary).Text(tMethod.Implementation)
        Set tCode = ..Strip(tSource, ##class(OcuRush.Test.Boundary).MethodLanguage(tDef, tMethod))
        Do tMembers.%Push({"member": (class _ ":" _ tMethod.Name), "name": (tMethod.Name), "code": (tCode)})
    }
    Set tIter = ##class(OcuRush.Test.Boundary).OtherMembers(tDef).%GetIterator()
    While tIter.%GetNext(, .tMember) {
        Do tMembers.%Push({"member": (class _ ":" _ tMember.name), "name": (tMember.name), "code": (##class(OcuRush.Test.Boundary).StripComments(tMember.source))})
    }
    Return tMembers
}

/// The names of the patterns that <var>code</var> (comments already removed) holds, as a dynamic array.
ClassMethod Flags(code As %String) As %DynamicArray
{
    Set tFlags = []
    Set tIter = ..Block("Reads").%GetIterator()
    While tIter.%GetNext(, .tRead) {
        If ##class(%Regex.Matcher).%New(tRead.expression, code).Locate() Do tFlags.%Push(tRead.name)
    }
    Return tFlags
}

/// The members of every scanned class that read the clock, as a dynamic object keyed by <b>class:member</b> whose
/// value is the array of pattern names they hold; <var>members</var> returns how many members were read.
ClassMethod Reading(Output members As %Integer) As %DynamicObject
{
    Set tReading = {}, members = 0
    Set tNames = ##class(OcuRush.Test.Boundary).ClassNames().%GetIterator()
    While tNames.%GetNext(, .tClass) {
        Set tIter = ..Code(tClass).%GetIterator()
        While tIter.%GetNext(, .tMember) {
            Set members = members + 1
            Set tFlags = ..Flags(tMember.code)
            If tFlags.%Size() Do tReading.%Set(tMember.member, tFlags)
        }
    }
    Return tReading
}

/// Every sample of the XData block <b>Samples</b> is flagged, or not, as it says: a flagged sample by the pattern it
/// names, and no other pattern is needed for it.
Method TestTheScanFindsEveryForm()
{
    Set tIter = ..Block("Samples").flagged.%GetIterator()
    While tIter.%GetNext(, .tSample) {
        Set tFlags = ..Flags(..Strip(tSample.source, tSample.%Get("language", "objectscript")))
        Do $$$AssertTrue(tFlags.%ToJSON() [ ("""" _ tSample.name _ """"), "flagged as " _ tSample.name _ ": " _ tSample.source _ " -> " _ tFlags.%ToJSON())
    }
    Set tIter = ..Block("Samples").notFlagged.%GetIterator()
    While tIter.%GetNext(, .tSample) {
        Set tFlags = ..Flags(..Strip(tSample.source, tSample.%Get("language", "objectscript")))
        Do $$$AssertEquals(tFlags.%Size(), 0, "not flagged (" _ tSample.name _ "): " _ tSample.source _ " -> " _ tFlags.%ToJSON())
    }
}

/// Every member that reads the clock is listed in <b>Allowed</b> with a known use, every listed member still reads it
/// (so the list holds no stale entry), and the scan read the members of the gateway's REST call at least.
Method TestNoClassReadsTheClockOutsideTheAllowedUses()
{
    Set tReading = ..Reading(.tMembers)
    Do $$$AssertTrue(tMembers > 100, "the scan read the members of the classes: " _ tMembers)
    Do $$$AssertTrue(tReading.%IsDefined("OcuRush.Product.Gateway:Rest"), "the scan read the gateway's REST call, which reads the clock")
    Kill tAllowed
    Set tIter = ..Block("Allowed").%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tAllowed(tEntry.member) = tEntry.use
        Do $$$AssertTrue($ListFind($ListFromString(..#USES), tEntry.use) > 0, tEntry.member _ " names a known use: " _ tEntry.use)
        Do $$$AssertTrue(tReading.%IsDefined(tEntry.member), tEntry.member _ " is listed and still reads the clock")
    }
    Set tStray = []
    Set tIter = tReading.%GetIterator()
    While tIter.%GetNext(.tMember, .tFlags) {
        If '$Data(tAllowed(tMember)) Do tStray.%Push(tMember _ " " _ tFlags.%ToJSON())
    }
    Do $$$AssertEquals(tStray.%Size(), 0, "members that read the clock outside the allowed uses: " _ tStray.%ToJSON())
}

}
