/// The clock test (AD-19): no OcuRush class reads the real clock except in the members listed in the XData block
/// <b>Allowed</b>, each with its use (<b>provenance</b>, <b>call timing</b> or <b>seat timeout</b>) and only in the
/// ways its use allows (XData <b>Uses</b>), so that <method>OcuRush.Engine.Clock.Today</method> is the only "today" in
/// business logic. It scans the members of every class that <class>OcuRush.Test.Boundary</class>'s scan reads
/// (<method>Code</method>): the methods, in ObjectScript or Python, with their formal specs, the class queries,
/// triggers and compute code, each with its comments removed, the properties' initial expressions, the parameters
/// that are expressions and the XData blocks. The patterns that read the clock are in the XData block <b>Reads</b>;
/// the code samples that the scan must and must not flag are in <b>Samples</b>. The XData blocks named in
/// <parameter>PATTERNDATA</parameter> hold patterns and samples as data, and the scan leaves them out.
/// <method>Code</method> is shared with <class>OcuRush.Test.Generator</class> and <class>OcuRush.Test.Reset</class>.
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
      {"name": "$System.SYS.TimeStamp()", "expression": "(?i)\\bsys\\)?\\.timestamp\\s*\\("},
      {"name": "$System.SYS.Horolog()", "expression": "(?i)\\bsys\\)?\\.horolog\\s*\\("},
      {"name": "%UTC.NowUTC()", "expression": "(?i)\\bnow(?:utc|local)\\s*\\("},
      {"name": "%PosixTime.CurrentTimeStamp()", "expression": "(?i)\\bcurrent(?:utc)?timestamp\\s*\\("},
      {"name": "$$$timeUTC", "expression": "(?i)\\$\\$\\$time(?:utch?|local)(?![a-z0-9])"},
      {"name": "datetime.now()", "expression": "(?i)\\bdatetime\\.now\\s*\\("},
      {"name": "date.today()", "expression": "(?i)\\b(?:date|datetime)\\.today\\s*\\("},
      {"name": "utcnow()", "expression": "(?i)\\butcnow\\s*\\("},
      {"name": "time.time_ns()", "expression": "(?i)\\btime\\.(?:time_ns|localtime|gmtime|ctime|asctime|strftime)\\s*\\("},
      {"name": "time.time()", "expression": "(?i)\\btime\\.time\\s*\\("},
      {"name": "time.monotonic()", "expression": "(?i)\\btime\\.monotonic(?:_ns)?\\s*\\("},
      {"name": "perf_counter()", "expression": "(?i)\\bperf_counter(?:_ns)?\\s*\\("}
    ]
}

/// The members that may read the clock, each with its use.
XData Allowed [ MimeType = application/json ]
{
    [
      {"member": "OcuRush.Install.Installer:ActivateSeason", "use": "call timing"},
      {"member": "OcuRush.Engine.Advance:Now", "use": "call timing"},
      {"member": "OcuRush.Install.Installer:StepNewGame", "use": "call timing"},
      {"member": "OcuRush.Engine.Reset:SettleAnalyses", "use": "call timing"},
      {"member": "OcuRush.Engine.Log:Purge", "use": "provenance"},
      {"member": "OcuRush.Engine.Seat:Now", "use": "seat timeout"},
      {"member": "OcuRush.Install.Installer:StepWarm", "use": "call timing"},
      {"member": "OcuRush.Product.Analysis:ClearSceneWork", "use": "call timing"},
      {"member": "OcuRush.Product.Gateway:Rest", "use": "call timing"},
      {"member": "OcuRush.Product.Production:RestartProduction", "use": "call timing"},
      {"member": "OcuRush.Product.Production:RunningSettled", "use": "call timing"},
      {"member": "OcuRush.Store.CallLog:Stamp", "use": "provenance"},
      {"member": "OcuRush.Test.Advance:TimedAdvance", "use": "call timing"},
      {"member": "OcuRush.Test.ApiCase:Send", "use": "call timing"},
      {"member": "OcuRush.Test.CubeBuild:TestTheBoardsSyncDoesNotWaitOnAnotherProcesssUnfinishedRows", "use": "call timing"},
      {"member": "OcuRush.Test.CubeBuild:TestTheRetryPausesDoubleUpToTheCap", "use": "call timing"},
      {"member": "OcuRush.Test.CubeBuild:Timed", "use": "call timing"},
      {"member": "OcuRush.Test.CubeTaskDouble:StartWriter", "use": "call timing"},
      {"member": "OcuRush.Test.CubeTaskDouble:StopWriter", "use": "call timing"},
      {"member": "OcuRush.Test.CubeTaskDouble:Write", "use": "call timing"},
      {"member": "OcuRush.Test.CubeTaskDouble:WriteBuild", "use": "provenance"},
      {"member": "OcuRush.Test.EngineLog:TimedHandover", "use": "call timing"},
      {"member": "OcuRush.Test.GameCase:LogAgo", "use": "provenance"},
      {"member": "OcuRush.Test.GameCase:Timed", "use": "call timing"},
      {"member": "OcuRush.Test.ResetSettleDouble:SettleAnalyses", "use": "call timing"},
      {"member": "OcuRush.Test.SeatLate:TestASettleWaitThatEndsPartwayIsNotLogged", "use": "call timing"},
      {"member": "OcuRush.Test.Scene:Seconds", "use": "call timing"},
      {"member": "OcuRush.Test.SynchDouble:Hold", "use": "call timing"},
      {"member": "OcuRush.Test.SynchDouble:Start", "use": "call timing"},
      {"member": "OcuRush.Test.SynchDouble:Stop", "use": "call timing"},
      {"member": "OcuRush.Test.WorldLock:Seconds", "use": "call timing"}
    ]
}

/// The uses a member may name, each with the names of the <b>Reads</b> patterns that a member of that use may hold: a
/// call timing measures an elapsed time, so it reads only the elapsed-time counter; provenance stamps a real time on a
/// record; a seat timeout compares elapsed times, so it reads only the elapsed-time counter, as a call timing does.
XData Uses [ MimeType = application/json ]
{
    {
      "call timing": ["$ZH"],
      "provenance": ["$H", "$ZTS", "$System.SYS.TimeStamp()", "%UTC.NowUTC()", "%PosixTime.CurrentTimeStamp()", "$$$timeUTC", "datetime.now()", "utcnow()"],
      "seat timeout": ["$ZH"]
    }
}

/// The XData blocks, as <b>class:block</b>, that hold clock patterns or samples as data, not code; the scan leaves them out.
Parameter PATTERNDATA = "OcuRush.Test.Clock:Reads,OcuRush.Test.Clock:Uses,OcuRush.Test.Clock:Samples,OcuRush.Test.Generator:Clock";

/// An expression parameter, read by <method>TestTheScanReadsEveryKindOfMember</method>.
Parameter SAMPLEEXPRESSION As COSEXPRESSION = "1+1";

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
        {"name": "$System.SYS.TimeStamp()", "source": "Set t = ##class(%SYSTEM.SYS).TimeStamp()"},
        {"name": "$System.SYS.Horolog()", "source": "Set t = $System.SYS.Horolog()"},
        {"name": "$System.SYS.Horolog()", "source": "Set t = ##class(%SYSTEM.SYS).Horolog()"},
        {"name": "%UTC.NowUTC()", "source": "Set t = ##class(%Library.UTC).NowUTC()"},
        {"name": "%UTC.NowUTC()", "source": "Set t = ##class(%Library.UTC).NowLocal()"},
        {"name": "%PosixTime.CurrentTimeStamp()", "source": "Set t = ##class(%Library.PosixTime).CurrentTimeStamp()"},
        {"name": "%PosixTime.CurrentTimeStamp()", "source": "Set t = ##class(%Library.PosixTime).CurrentUTCTimeStamp()"},
        {"name": "$$$timeUTC", "source": "Set t = $$$timeUTC"},
        {"name": "$$$timeUTC", "source": "Set t = $$$timeLocal"},
        {"name": "perf_counter()", "language": "python", "source": "t = time.perf_counter_ns()"},
        {"name": "time.monotonic()", "language": "python", "source": "t = time.monotonic_ns()"},
        {"name": "time.time_ns()", "language": "python", "source": "t = time.strftime(\"%H\")"},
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
        {"name": "a word that ends in now", "source": "Set x = know(1)"},
        {"name": "a time conversion macro", "source": "Set t = $$$timeUTCtoUTCH(x)"}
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
/// <b>member</b> (<b>class:name</b>), <b>name</b> and <b>code</b>: each method (its own language, else its class's)
/// followed by its formal spec, which holds its default values; then each class query, trigger and compute code
/// (<method>OcuRush.Test.Boundary.OtherMembers</method>); then each property's initial expression, each parameter
/// that is an expression (type COSEXPRESSION, or a default in braces) and each XData block, as written.
ClassMethod Code(class As %String) As %DynamicArray
{
    Set tMembers = []
    Set tDef = ##class(%Dictionary.ClassDefinition).%OpenId(class)
    If '$IsObject(tDef) Return tMembers
    For i = 1:1:tDef.Methods.Count() {
        Set tMethod = tDef.Methods.GetAt(i)
        Set tSource = ##class(OcuRush.Test.Boundary).Text(tMethod.Implementation)
        Set tCode = ..Strip(tSource, ##class(OcuRush.Test.Boundary).MethodLanguage(tDef, tMethod)) _ $Char(10) _ tMethod.FormalSpec
        Do tMembers.%Push({"member": (class _ ":" _ tMethod.Name), "name": (tMethod.Name), "code": (tCode)})
    }
    Set tIter = ##class(OcuRush.Test.Boundary).OtherMembers(tDef).%GetIterator()
    While tIter.%GetNext(, .tMember) {
        Do tMembers.%Push({"member": (class _ ":" _ tMember.name), "name": (tMember.name), "code": (##class(OcuRush.Test.Boundary).StripComments(tMember.source))})
    }
    For i = 1:1:tDef.Properties.Count() {
        Set tProperty = tDef.Properties.GetAt(i)
        If tProperty.InitialExpression '= "" Do tMembers.%Push({"member": (class _ ":" _ tProperty.Name), "name": (tProperty.Name), "code": (tProperty.InitialExpression)})
    }
    For i = 1:1:tDef.Parameters.Count() {
        Set tParameter = tDef.Parameters.GetAt(i)
        If ($ZConvert(tParameter.Type, "U") = "COSEXPRESSION") || ($Extract(tParameter.Default) = "{") {
            Do tMembers.%Push({"member": (class _ ":" _ tParameter.Name), "name": (tParameter.Name), "code": (tParameter.Default)})
        }
    }
    For i = 1:1:tDef.XDatas.Count() {
        Set tXData = tDef.XDatas.GetAt(i)
        Do tMembers.%Push({"member": (class _ ":" _ tXData.Name), "name": (tXData.Name), "code": (##class(OcuRush.Test.Boundary).Text(tXData.Data))})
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
/// value is the array of pattern names they hold, leaving out the blocks of <parameter>PATTERNDATA</parameter>;
/// <var>members</var> returns how many members were read.
ClassMethod Reading(Output members As %Integer) As %DynamicObject
{
    Set tReading = {}, members = 0
    Set tSkip = $ListFromString(..#PATTERNDATA)
    Set tNames = ##class(OcuRush.Test.Boundary).ClassNames().%GetIterator()
    While tNames.%GetNext(, .tClass) {
        Set tIter = ..Code(tClass).%GetIterator()
        While tIter.%GetNext(, .tMember) {
            If $ListFind(tSkip, tMember.member) Continue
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

/// Every member that reads the clock is listed in <b>Allowed</b> with a known use and holds only the patterns its use
/// allows (XData <b>Uses</b>), every listed member still reads it (so the list holds no stale entry), and the scan read
/// the members of the gateway's REST call at least.
Method TestNoClassReadsTheClockOutsideTheAllowedUses()
{
    Set tReading = ..Reading(.tMembers)
    Do $$$AssertTrue(tMembers > 100, "the scan read the members of the classes: " _ tMembers)
    Do $$$AssertTrue(tReading.%IsDefined("OcuRush.Product.Gateway:Rest"), "the scan read the gateway's REST call, which reads the clock")
    Set tUses = ..Block("Uses")
    Kill tAllowed
    Set tIter = ..Block("Allowed").%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tAllowed(tEntry.member) = tEntry.use
        Do $$$AssertTrue(tUses.%IsDefined(tEntry.use), tEntry.member _ " names a known use: " _ tEntry.use)
        Do $$$AssertTrue(tReading.%IsDefined(tEntry.member), tEntry.member _ " is listed and still reads the clock")
        If tUses.%IsDefined(tEntry.use) && tReading.%IsDefined(tEntry.member) {
            Set tOutside = [], tFlags = tReading.%Get(tEntry.member).%GetIterator()
            While tFlags.%GetNext(, .tFlag) {
                If tUses.%Get(tEntry.use).%ToJSON() '[ ("""" _ tFlag _ """") Do tOutside.%Push(tFlag)
            }
            Do $$$AssertEquals(tOutside.%Size(), 0, tEntry.member _ " reads the clock only as a " _ tEntry.use _ " does: " _ tOutside.%ToJSON())
        }
    }
    Set tStray = []
    Set tIter = tReading.%GetIterator()
    While tIter.%GetNext(.tMember, .tFlags) {
        If '$Data(tAllowed(tMember)) Do tStray.%Push(tMember _ " " _ tFlags.%ToJSON())
    }
    Do $$$AssertEquals(tStray.%Size(), 0, "members that read the clock outside the allowed uses: " _ tStray.%ToJSON())
}

/// The scan reads the code that is not a method body too: a method's formal spec (its default values), a property's
/// initial expression, a parameter that is an expression and an XData block. The blocks of
/// <parameter>PATTERNDATA</parameter> exist, hold clock patterns, and are left out of the scan.
Method TestTheScanReadsEveryKindOfMember()
{
    Kill tCode
    For tClass = "OcuRush.Engine.Reset", "OcuRush.Test.Gateway", "OcuRush.Test.Clock", "OcuRush.Test.Generator" {
        Set tIter = ..Code(tClass).%GetIterator()
        While tIter.%GetNext(, .tMember) {
            Set tCode(tMember.member) = tMember.code
        }
    }
    Do $$$AssertTrue($Get(tCode("OcuRush.Engine.Reset:Reset")) [ "oldRegistry", "a method's formal spec is read")
    Do $$$AssertEquals($Get(tCode("OcuRush.Test.Gateway:Seq")), "0", "a property's initial expression is read")
    Do $$$AssertEquals($Get(tCode("OcuRush.Test.Clock:SAMPLEEXPRESSION")), "1+1", "an expression parameter is read")
    Do $$$AssertTrue($Get(tCode("OcuRush.Test.Clock:Allowed")) [ "OcuRush.Product.Gateway:Rest", "an XData block is read")
    Set tReading = ..Reading()
    Set tSkip = $ListFromString(..#PATTERNDATA)
    For i = 1:1:$ListLength(tSkip) {
        Set tBlock = $ListGet(tSkip, i)
        Do $$$AssertTrue(..Flags($Get(tCode(tBlock))).%Size() > 0, tBlock _ " exists and holds clock patterns")
        Do $$$AssertNotTrue(tReading.%IsDefined(tBlock), tBlock _ " is left out of the scan")
    }
}

}
