/// The reader test (AD-6): only <class>OcuRush.Content.Loader</class> reads content files. It scans each OcuRush
/// class's own members as its class definition holds them, with the comments removed: the methods (ObjectScript or
/// Python), the class queries, triggers and compute code, and the default of each of its own class parameters.
/// Inherited and generated members are not read. It looks for four tokens: a call of
/// the file reader of the JSON classes, the literal file name of a season, the literal file name of the art id list,
/// and a Python call that loads a JSON file. It reuses the scan helpers of <class>OcuRush.Test.Boundary</class>
/// (class names, comment removal, text, the members other than methods) and does not copy them. XData blocks are not
/// read, so the fixtures that pin the detector, in the XData block <b>Fixtures</b>, may name the tokens.
Class OcuRush.Test.ContentReaders Extends %UnitTest.TestCase
{

/// The class that may read content files.
Parameter LOADER = "OcuRush.Content.Loader";

XData Fixtures [ MimeType = application/json ]
{
    {
      "flagged": [
        {"name": "a file reader call", "source": "Set x = {}.%FromJSONFile(path)", "token": "%FromJSONFile"},
        {"name": "a file reader call with a space", "source": "Set x = {}.%FromJSONFile (path)", "token": "%FromJSONFile"},
        {"name": "the season file name", "source": "Set f = dir _ \"season.json\"", "token": "season file"},
        {"name": "the art id list name", "source": "Set f = dir _ \"art-ids.json\"", "token": "art id list"},
        {"name": "a Python load", "language": "python", "source": "data = json.load(f)", "token": "json.load"},
        {"name": "a Python load after a comment line", "language": "python", "source": "# reads\ndata = json.load(f)", "token": "json.load"},
        {"name": "a Python single-quoted file name", "language": "python", "source": "f = open('season.json')", "token": "season file"}
      ],
      "definition": {
        "method": "Set x = {}.%FromJSONFile(path)",
        "query": "SELECT Name FROM Season WHERE File = 'art-ids.json'",
        "quiet": "Set x = {}.%FromJSON(text)"
      },
      "notFlagged": [
        {"name": "a parse of text", "source": "Set x = {}.%FromJSON(text)"},
        {"name": "a Python parse of text", "language": "python", "source": "data = json.loads(text)"},
        {"name": "a route", "source": "Set r = \"/scenes/:sceneId/choice\""},
        {"name": "tokens in a // comment", "source": "// {}.%FromJSONFile(path) and \"season.json\" and \"art-ids.json\"\nSet x = 1"},
        {"name": "tokens in a Python comment", "language": "python", "source": "# json.load(f) and 'season.json'\nx = 1"},
        {"name": "a file name inside a longer name", "source": "Set f = \"my-season.json.bak\""}
      ]
    }
}

/// The fixture group <var>group</var> of the XData block <b>Fixtures</b>, as a dynamic array.
ClassMethod Fixtures(group As %String) As %DynamicArray
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Fixtures")
    Return {}.%FromJSON(tXData.Data).%Get(group)
}

/// The tokens: a dynamic array of objects with the <b>name</b> that a finding reports and the regular
/// <b>expression</b> that finds it.
ClassMethod Tokens() As %DynamicArray
{
    Return [
        {"name": "%FromJSONFile", "expression": "%FromJSONFile\\s*\\("},
        {"name": "season file", "expression": "[\"']season\\.json[\"']"},
        {"name": "art id list", "expression": "[\"']art-ids\\.json[\"']"},
        {"name": "json.load", "expression": "\\bjson\\.load\\s*\\("}
    ]
}

/// <var>text</var> without its Python comments: <b>#</b> to the end of the line, outside quoted strings.
ClassMethod StripPython(text As %String) As %String
{
    Set tOut = "", tQuote = "", i = 1, tLen = $Length(text)
    While i <= tLen {
        Set c = $Extract(text, i)
        If tQuote '= "" {
            If c = tQuote Set tQuote = ""
        } ElseIf (c = """") || (c = "'") {
            Set tQuote = c
        } ElseIf c = "#" {
            Set j = $Find(text, $Char(10), i)
            Set i = $Select(j = 0: tLen + 1, 1: j - 1)
            Continue
        }
        Set tOut = tOut _ c, i = i + 1
    }
    Return tOut
}

/// The names of the tokens that <var>source</var> holds, as a dynamic array: Python source without its
/// <b>#</b> comments, other source without its ObjectScript comments (<method>OcuRush.Test.Boundary.StripComments</method>).
ClassMethod Flags(source As %String, language As %String = "objectscript") As %DynamicArray
{
    Set tCode = $Select($ZConvert(language, "L") = "python": ..StripPython(source), 1: ##class(OcuRush.Test.Boundary).StripComments(source))
    Set tFlags = []
    Set tIter = ..Tokens().%GetIterator()
    While tIter.%GetNext(, .tToken) {
        If ##class(%Regex.Matcher).%New(tToken.expression, tCode).Locate() Do tFlags.%Push(tToken.name)
    }
    Return tFlags
}

/// The findings of the class <var>class</var> as a dynamic array of entries naming the class, the member and the
/// token: its methods, its class queries, triggers and compute code, and the default of each of its own class
/// parameters (written in double quotes, as the source holds a string).
ClassMethod Findings(class As %String) As %DynamicArray
{
    Return ..DefinitionFindings(##class(%Dictionary.ClassDefinition).%OpenId(class))
}

/// The findings of the class definition <var>def</var>, as <method>Findings</method> returns them for its class.
ClassMethod DefinitionFindings(def As %Dictionary.ClassDefinition) As %DynamicArray
{
    Set tFindings = [], tDef = def, class = def.Name
    For i = 1:1:tDef.Methods.Count() {
        Set tMethod = tDef.Methods.GetAt(i)
        Set tSource = ##class(OcuRush.Test.Boundary).Text(tMethod.Implementation)
        Do ..Add(tFindings, class _ ":" _ tMethod.Name, ..Flags(tSource, ##class(OcuRush.Test.Boundary).MethodLanguage(tDef, tMethod)))
    }
    Set tIter = ##class(OcuRush.Test.Boundary).OtherMembers(tDef).%GetIterator()
    While tIter.%GetNext(, .tMember) {
        Do ..Add(tFindings, class _ ":" _ tMember.name, ..Flags(tMember.source))
    }
    For i = 1:1:tDef.Parameters.Count() {
        Set tParam = tDef.Parameters.GetAt(i)
        Do ..Add(tFindings, class _ ":" _ tParam.Name, ..Flags("""" _ tParam.Default _ """"))
    }
    Return tFindings
}

/// Pushes onto <var>findings</var> one entry for each token of <var>flags</var>, naming <var>member</var>.
ClassMethod Add(findings As %DynamicArray, member As %String, flags As %DynamicArray)
{
    Set tIter = flags.%GetIterator()
    While tIter.%GetNext(, .tFlag) {
        Do findings.%Push(member _ " holds " _ tFlag)
    }
}

/// The detector flags each token form of the fixtures, and none of the near misses.
Method TestDetector()
{
    Set tIter = ..Fixtures("flagged").%GetIterator()
    While tIter.%GetNext(, .tFixture) {
        Set tFlags = ..Flags(tFixture.source, tFixture.%Get("language", "objectscript"))
        Do $$$AssertEquals(tFlags.%ToJSON(), "[""" _ tFixture.token _ """]", "flagged: " _ tFixture.name)
    }
    Set tIter = ..Fixtures("notFlagged").%GetIterator()
    While tIter.%GetNext(, .tFixture) {
        Set tFlags = ..Flags(tFixture.source, tFixture.%Get("language", "objectscript"))
        Do $$$AssertEquals(tFlags.%Size(), 0, "not flagged: " _ tFixture.name _ " " _ tFlags.%ToJSON())
    }
}

/// A token in a method body and another in a class query are findings that name the class, the member and the
/// token; a definition with no token has none. The definitions are built in memory and never saved.
Method TestFindingsReadMethodBodiesAndOtherMembers()
{
    Set tFixture = ..Fixtures("definition")
    Set tDef = ##class(%Dictionary.ClassDefinition).%New()
    Set tDef.Name = "OcuRush.Fixture.Reader"
    Set tMethod = ##class(%Dictionary.MethodDefinition).%New()
    Set tMethod.Name = "Read"
    Do tMethod.Implementation.Write(tFixture.method)
    Do tDef.Methods.Insert(tMethod)
    Set tQuery = ##class(%Dictionary.QueryDefinition).%New()
    Set tQuery.Name = "ByFile", tQuery.SqlQuery = tFixture.query
    Do tDef.Queries.Insert(tQuery)
    Do $$$AssertEquals(..DefinitionFindings(tDef).%ToJSON(), "[""OcuRush.Fixture.Reader:Read holds %FromJSONFile"",""OcuRush.Fixture.Reader:ByFile holds art id list""]", "the method body and the class query are flagged by name")
    Set tClean = ##class(%Dictionary.ClassDefinition).%New()
    Set tClean.Name = "OcuRush.Fixture.Quiet"
    Set tQuiet = ##class(%Dictionary.MethodDefinition).%New()
    Set tQuiet.Name = "Parse"
    Do tQuiet.Implementation.Write(tFixture.quiet)
    Do tClean.Methods.Insert(tQuiet)
    Do $$$AssertEquals(..DefinitionFindings(tClean).%Size(), 0, "a definition with no token has no finding")
}

/// AC 4: no class except the loader reads a content file, and the scan does read the loader.
Method TestOnlyTheLoaderReadsContentFiles()
{
    Set tNames = ##class(OcuRush.Test.Boundary).ClassNames(), tFindings = [], tScanned = 0
    Set tIter = tNames.%GetIterator()
    While tIter.%GetNext(, .tClass) {
        If tClass = ..#LOADER Continue
        Set tScanned = tScanned + 1
        Set tOwn = ..Findings(tClass)
        Set tEach = tOwn.%GetIterator()
        While tEach.%GetNext(, .tEntry) {
            Do tFindings.%Push(tEntry)
        }
    }
    Do $$$AssertTrue(tScanned > 10, "the scan saw the OcuRush classes: " _ tScanned)
    Do $$$AssertEquals(tFindings.%Size(), 0, "no other class reads a content file: " _ tFindings.%ToJSON())
    Do $$$AssertTrue(..Findings(..#LOADER).%Size() > 0, "the scan reads the loader: it holds a token")
}

}
