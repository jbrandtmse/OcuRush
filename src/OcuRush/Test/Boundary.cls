/// The letter test (AD-1): only the classes of the <b>OcuRush.Product</b> package (the gateway) may reach into the
/// product in-process, and each such method names its exception letter (a) to (i) in its description. The
/// scan reads every OcuRush class's own methods (generated classes included, except the fact, listing and star
/// classes of a cube of ours), class queries, triggers and SQL compute code (comments removed first) and flags a call of a class in SC.*,
/// Ens* or Security.*, a $ClassMethod or $Method that names one (by a literal or a class parameter), a class
/// query of one run by name, SQL on a table of any schema named <b>SC_</b> and a word (SC_Data, but also
/// SC_Core_Data_Internal, whose tables hold the issue analyses) or of an interoperability schema (<b>Ens</b>, or <b>Ens_</b> or
/// <b>EnsLib_</b> and a word, such as Ens.MessageHeader and EnsLib_Workflow.TaskResponse) in embedded SQL or in the text of a %ExecDirect,
/// %ExecDirectNoPriv, Prepare, %Prepare or $SYSTEM.SQL.Execute call, or in any other double-quoted string literal of ObjectScript that holds
/// SELECT, INSERT, UPDATE or DELETE as a word (a helper's argument, a variable's value; a literal inside a call already flagged is not counted
/// twice), a reference to an ^Ens or ^SC. global (also an
/// extended one), and in Python iris.cls calls of such a class, iris.gref of such a global and iris.sql calls on such a
/// table.
/// A method with no language of its own takes its class's. A flagged method in OcuRush.Product needs a letter; a
/// flagged method anywhere else, test classes included, is a finding. A Product method marked
/// <b>test support</b> carries only (h) or (i), and no class outside OcuRush.Test calls one. Only the gateway's
/// credential read and the engine's turn add a role (AD-13). The fixtures that pin the detector and the rules are in the XData block
/// <b>Fixtures</b>, which the scan does not read.
Class OcuRush.Test.Boundary Extends %UnitTest.TestCase
{

/// The class names the product owns, as a regular expression.
Parameter PRODUCT = "(?:SC\.|Ens|Security\.)";

/// The table names the product owns in SQL text, as a regular expression: a schema named SC_ and a word, or an interoperability
/// schema (Ens, or Ens_ or EnsLib_ and a word), then the dot before the table.
Parameter SQLSCHEMA = "\b(?:SC_[A-Za-z]\w*|Ens(?:Lib)?(?:_[A-Za-z]\w*)?)\.";

/// The package whose methods may call the product.
Parameter PRODUCTPACKAGE = "OcuRush.Product.";

/// The package of the test classes: they get no exemption from the scan.
Parameter TESTPACKAGE = "OcuRush.Test.";

/// The text in a doc comment that marks a test-support method.
Parameter MARKER = "<b>test support</b>";

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

XData Fixtures [ MimeType = application/json ]
{
    {
      "flagged": [
        {"name": "class call of SC", "source": "Set x = ##class(SC.Core.X).Y()"},
        {"name": "class call of Ens", "source": "Do ##class(Ens.Director).Z()"},
        {"name": "class call of EnsLib", "source": "Return ''##class(EnsLib.Workflow.RoleDefinition).%ExistsId(name)"},
        {"name": "class call of Security", "source": "Set sc = ##class(Security.Users).Get(\"a\", .p)"},
        {"name": "class call with spaces and upper case", "source": "Do ##CLASS( Ens.Director ).Z()"},
        {"name": "$ClassMethod with a class parameter", "source": "Set sc = $ClassMethod(..#P, \"LoadX\", dir)", "params": {"P": "SC.Core.Util.DataLoader"}},
        {"name": "$ClassMethod with a literal", "source": "Set sc = $ClassMethod(\"SC.Core.X\", \"Y\")"},
        {"name": "$Method with a class parameter", "source": "Set sc = $Method(..#P, \"Y\")", "params": {"P": "Ens.Director"}},
        {"name": "embedded SQL on SC_Data", "source": "&sql(SELECT COUNT(*) INTO :n FROM SC_Data.Carrier)"},
        {"name": "embedded SQL on several lines", "source": "&sql(SELECT MIN(ID)\n    INTO :id\n    FROM SC_Data.Carrier)"},
        {"name": "%ExecDirect on SC_Data", "source": "Set rs = ##class(%SQL.Statement).%ExecDirect(, \"SELECT COUNT(*) FROM SC_Data.X\")"},
        {"name": "%Prepare on SC_Data", "source": "Set sc = tStmt.%Prepare(\"SELECT ID FROM SC_Data.X\")"},
        {"name": "an Ens global", "source": "Return $Get(^Ens.Configuration(\"csp\", \"Activity\"))"},
        {"name": "an SC. global", "source": "Kill ^SC.Core.Data(1)"},
        {"name": "python iris.cls of Ens", "language": "python", "source": "return iris.cls(\"Ens.Director\").IsProductionRunning()"},
        {"name": "python iris.cls of SC", "language": "python", "source": "x = iris.cls('SC.Core.X')"},
        {"name": "a // inside a string does not hide a call", "source": "Set u = \"http://127.0.0.1\" _ ##class(SC.Core.X).Y()"},
        {"name": "a class query of Ens run by name", "source": "Set rs = ##class(%ResultSet).%New(\"Ens.Job:Enumerate\")"},
        {"name": "a class query of SC prepared by name", "source": "Set sc = tStmt.%PrepareClassQuery(\"SC.Core.X\", \"Q\")"},
        {"name": "%ExecDirectNoPriv on SC_Data", "source": "Set rs = ##class(%SQL.Statement).%ExecDirectNoPriv(, \"SELECT ID FROM SC_Data.X\")"},
        {"name": "a result set prepared on SC_Data", "source": "Set sc = rs.Prepare(\"SELECT ID FROM SC_Data.X\")"},
        {"name": "$SYSTEM.SQL.Execute on SC_Data", "source": "Set rs = $SYSTEM.SQL.Execute(\"SELECT ID FROM SC_Data.X\")"},
        {"name": "an extended reference to an Ens global", "source": "Set x = $Get(^|\"SC\"|Ens.Configuration(\"csp\"))"},
        {"name": "python SQL on SC_Data", "language": "python", "source": "rs = iris.sql.exec(\"SELECT ID FROM SC_Data.X\")"},
        {"name": "embedded SQL on an SC_ schema outside SC_Data", "source": "&sql(SELECT COUNT(*) INTO :n FROM SC_Core_Data_Internal.IssueAnalysis)"},
        {"name": "%ExecDirect on an SC_ schema outside SC_Data", "source": "Set rs = ##class(%SQL.Statement).%ExecDirect(, \"SELECT COUNT(*) FROM SC_Core_Data_Internal.IssueAnalysis\")"},
        {"name": "python SQL on an SC_ schema outside SC_Data", "language": "python", "source": "rs = iris.sql.exec(\"SELECT COUNT(*) FROM SC_Core_Data_Internal.IssueAnalysis\")"},
        {"name": "python global of Ens", "language": "python", "source": "g = iris.gref(\"^Ens.Configuration\")"},
        {"name": "%ExecDirect on an Ens table", "source": "Set rs = ##class(%SQL.Statement).%ExecDirect(, \"SELECT COUNT(*) FROM Ens.MessageHeader WHERE Status = 2\")"},
        {"name": "embedded SQL on an EnsLib_ schema", "source": "&sql(SELECT COUNT(*) INTO :n FROM EnsLib_Workflow.TaskResponse)"},
        {"name": "python SQL on an Ens_ schema", "language": "python", "source": "rs = iris.sql.exec(\"SELECT ID FROM Ens_Config.Item\")"},
        {"name": "SQL on an Ens table passed to a helper", "source": "Do ..Count(\"SELECT COUNT(*) FROM Ens.MessageHeader WHERE Status = 9\")"},
        {"name": "SQL on an SC_ table held in a variable", "source": "Set tSQL = \"select ID from SC_Data.Issue\""},
        {"name": "SQL with a percent column on an EnsLib_ table passed to a method call", "source": "Set t = ..Text(\"SELECT %Status FROM EnsLib_Workflow.TaskResponse\", x)"},
        {"name": "an escaped quote inside the literal does not end it", "source": "Set tSQL = \"DELETE FROM SC_Data.Issue WHERE Name = \"\"x\"\"\""},
        {"name": "the keyword and the table lie on opposite sides of an escaped quote", "source": "Set t = \"SELECT \"\"a\"\" FROM SC_Data.Issue\""}
      ],
      "notCalls": [
        {"name": "a subscript that names a table", "source": "Set counts(\"SC_Data.Carrier\") = 3"},
        {"name": "a // comment", "source": "// ##class(SC.Core.X).Y()\nSet x = 1"},
        {"name": "a /// comment", "source": "/// ##class(SC.Core.X).Y()\nSet x = 1"},
        {"name": "a ; comment after code", "source": "Set x = 1 ; ##class(Ens.X).Y()"},
        {"name": "a #; comment", "source": "#; ##class(Ens.X).Y()\nSet x = 1"},
        {"name": "a block comment", "source": "/* ##class(SC.Core.X).Y()\n   &sql(SELECT 1 FROM SC_Data.X) */ Set x = 1"},
        {"name": "the system SQL class", "source": "Set rs = ##class(%SQL.Statement).%New()"},
        {"name": "a class of OcuRush", "source": "Do ##class(OcuRush.Install.Kit).Report()"},
        {"name": "a variable class", "source": "Set sc = $ClassMethod(class, \"Y\")"},
        {"name": "a class parameter that is not a product class", "source": "Set sc = $ClassMethod(..#Q, \"Y\")", "params": {"Q": "OcuRush.Foo"}},
        {"name": "a statement text without SC_Data", "source": "Set rs = ##class(%SQL.Statement).%ExecDirect(, \"SELECT ID FROM OcuRush_Store.CallLog\")"},
        {"name": "python without a product class", "language": "python", "source": "return iris.cls(\"OcuRush.Foo\").Bar()"},
        {"name": "a user global", "source": "Set ^OcuRush.Config(\"a\") = 1"},
        {"name": "a class query of the system run by name", "source": "Set rs = ##class(%ResultSet).%New(\"%File:FileSet\")"},
        {"name": "python SQL without SC_Data", "language": "python", "source": "rs = iris.sql.exec(\"SELECT ID FROM OcuRush_Store.CallLog\")"},
        {"name": "a statement text that holds SC_ but names no schema of it", "source": "Set rs = ##class(%SQL.Statement).%ExecDirect(, \"SELECT ID FROM OcuRush_Store.CallLog WHERE Path = 'SC_x'\")"},
        {"name": "a table whose schema only ends in SC_ and a word", "source": "Set rs = ##class(%SQL.Statement).%ExecDirect(, \"SELECT ID FROM OcuRush_SC_Data.X\")"},
        {"name": "a table whose schema only ends in Ens", "source": "Set rs = ##class(%SQL.Statement).%ExecDirect(, \"SELECT ID FROM OcuRush_Ens.X\")"},
        {"name": "a count on a table of OcuRush passed to a helper", "source": "Do ..Count(\"SELECT COUNT(*) FROM OcuRush_Store.Decision\")"},
        {"name": "words that name a product class and no statement", "source": "Set t = \"Ens.Config.Production is the class\""},
        {"name": "words that name a product table and no statement", "source": "Set t = \"the SC_Data.Issue table\""},
        {"name": "a statement word that is part of another word", "source": "Set t = \"selects from SC_Data.Issue\""}
      ],
      "rules": [
        {"name": "a Product method with no letter", "class": "OcuRush.Product.Gateway", "method": "Plain", "description": "Reads a thing.", "source": "Set x = ##class(SC.Core.X).Y()", "findings": 1},
        {"name": "a Product method with its letter", "class": "OcuRush.Product.Gateway", "method": "Lettered", "description": "Exception (c), the load.", "source": "Set x = ##class(SC.Core.X).Y()", "findings": 0},
        {"name": "a Product method that calls nothing needs no letter", "class": "OcuRush.Product.Gateway", "method": "Quiet", "description": "Reads a thing.", "source": "Set x = 1", "findings": 0},
        {"name": "a method of another Product class with no letter", "class": "OcuRush.Product.Production", "method": "Plain", "description": "Reads a thing.", "source": "Do ##class(Ens.Director).Z()", "findings": 1},
        {"name": "a method of another Product class with its letter", "class": "OcuRush.Product.Production", "method": "Lettered", "description": "Exception (h), the items.", "source": "Do ##class(Ens.Director).Z()", "findings": 0},
        {"name": "another class with a call, even with a letter in its description", "class": "OcuRush.Install.Kit", "method": "Stray", "description": "Exception (c), the load.", "source": "Set x = ##class(SC.Core.X).Y()", "findings": 1},
        {"name": "a test class with a call", "class": "OcuRush.Test.Kit", "method": "TestStray", "description": "", "source": "&sql(SELECT COUNT(*) INTO :n FROM SC_Data.Carrier)", "findings": 1},
        {"name": "a test class with an SQL text on SC_Data", "class": "OcuRush.Test.Kit", "method": "TestStray", "description": "", "source": "Set rs = ##class(%SQL.Statement).%ExecDirect(, \"DELETE FROM SC_Data.Carrier\")", "findings": 1},
        {"name": "a test class with an SQL text on an interoperability table", "class": "OcuRush.Test.Kit", "method": "TestStray", "description": "", "source": "Set rs = ##class(%SQL.Statement).%ExecDirect(, \"SELECT %Actions FROM EnsLib_Workflow.TaskResponse\")", "findings": 1},
        {"name": "test support with (h)", "class": "OcuRush.Product.Gateway", "method": "Support", "description": "Exception (h), <b>test support</b>: reads.", "source": "Set x = ##class(Ens.Director).Y()", "findings": 0},
        {"name": "test support with (i)", "class": "OcuRush.Product.Gateway", "method": "Support", "description": "Exception (i), <b>test support</b>: reads.", "source": "Set x = ##class(Security.Users).Y()", "findings": 0},
        {"name": "test support with (c)", "class": "OcuRush.Product.Gateway", "method": "Support", "description": "Exception (c), <b>test support</b>: reads.", "source": "Set x = ##class(SC.Core.X).Y()", "findings": 1},
        {"name": "test support with (h) and (c)", "class": "OcuRush.Product.Gateway", "method": "Support", "description": "Exceptions (h) and (c), <b>test support</b>: reads.", "source": "Set x = ##class(Ens.Director).Y()", "findings": 1},
        {"name": "test support of another Product class with (c)", "class": "OcuRush.Product.Security", "method": "Support", "description": "Exception (c), <b>test support</b>: reads.", "source": "Set x = ##class(Security.Users).Y()", "findings": 1},
        {"name": "test support with no letter", "class": "OcuRush.Product.Gateway", "method": "Support", "description": "<b>test support</b>: reads.", "source": "Set x = 1", "findings": 1},
        {"name": "a test method passing SQL on an Ens table to a helper", "class": "OcuRush.Test.Kit", "method": "TestStray", "description": "", "source": "Set n = ..Count(\"SELECT COUNT(*) FROM Ens.MessageHeader WHERE Status = 9\")", "findings": 1}
      ],
      "queries": [
        {"name": "a class query over an SC_ table", "sql": "SELECT ID FROM SC_Data.Carrier"}
      ],
      "callers": [
        {"name": "a non-test class calls a test-support method", "class": "OcuRush.Install.Installer", "method": "StepX", "source": "Set x = ##class(OcuRush.Product.Production).HostJobs(\"a\")", "names": ["HostJobs"], "findings": 1},
        {"name": "a class calls it from inside its own class", "class": "OcuRush.Product.Gateway", "method": "Other", "source": "Set x = ..HostJobs(\"a\")", "names": ["HostJobs"], "findings": 1},
        {"name": "a Product class calls it from another Product class", "class": "OcuRush.Product.Security", "method": "Other", "source": "Set x = ##class(OcuRush.Product.Production).HostJobs(\"a\")", "names": ["HostJobs"], "findings": 1},
        {"name": "a call by a name in a string", "class": "OcuRush.Install.Installer", "method": "StepX", "source": "Set x = $ClassMethod(class, \"HostJobs\", \"a\")", "names": ["HostJobs"], "findings": 1},
        {"name": "a method with another name", "class": "OcuRush.Install.Installer", "method": "StepX", "source": "Set x = ##class(OcuRush.Install.ProductionItems).List()", "names": ["ProductionItems"], "findings": 0},
        {"name": "a comment that names it", "class": "OcuRush.Install.Installer", "method": "StepX", "source": "// ..HostJobs(\"a\")\nSet x = 1", "names": ["HostJobs"], "findings": 0},
        {"name": "a call without parentheses", "class": "OcuRush.Install.Installer", "method": "StepX", "source": "Do ..RestartProduction\nSet x = 1", "names": ["RestartProduction"], "findings": 1},
        {"name": "a longer name that starts the same", "class": "OcuRush.Install.Installer", "method": "StepX", "source": "Set x = tItem.HostJobsCount", "names": ["HostJobs"], "findings": 0}
      ],
      "issueObject": [
        {"name": "the open of the issue by its uid is found", "source": "Set tIssue = ##class(SC.Data.Issue).uidIndexOpen(tUid)", "opens": 1},
        {"name": "the sync of the latest analysis is found", "source": "Do tIssue.syncLatestAnalysisToIssue()", "opens": 1},
        {"name": "the read of the impacted object is found", "source": "Set tObject = tIssue.getImpactedObject()", "opens": 1},
        {"name": "the open of the issue by name is found", "source": "Set tIssue = $ClassMethod(\"SC.Data.Issue\", \"%OpenId\", 1)", "opens": 1},
        {"name": "the open of an analysis is not the issue", "source": "Set tAnalysis = ##class(SC.Core.Data.Internal.IssueAnalysis).%OpenId(1)", "opens": 0},
        {"name": "a comment is not code", "source": "Set x = 1 // ##class(SC.Data.Issue).uidIndexOpen(tUid)", "opens": 0}
      ]
    }
}

/// The fixture group <var>group</var> of the XData block <b>Fixtures</b>, as a dynamic array.
ClassMethod Fixtures(group As %String) As %DynamicArray
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Fixtures")
    Return {}.%FromJSON(tXData.Data).%Get(group)
}

/// The parameter map of a fixture (its <b>params</b> object) as the local array <var>params</var>.
ClassMethod FixtureParams(fixture As %DynamicObject, Output params)
{
    Kill params
    If 'fixture.%IsDefined("params") Return
    Set tIter = fixture.params.%GetIterator()
    While tIter.%GetNext(.tName, .tValue) {
        Set params(tName) = tValue
    }
}

/// <var>text</var> without its comments: <b>//</b>, <b>;</b> and <b>#;</b> to the end of the line, and
/// <b>/* */</b>. A comment sign inside a double-quoted string is text.
ClassMethod StripComments(text As %String) As %String
{
    Set tOut = "", tLen = $Length(text), i = 1, tInString = 0
    While i <= tLen {
        Set c = $Extract(text, i), tTwo = $Extract(text, i, i + 1)
        If tInString {
            Set tOut = tOut _ c
            If c = """" {
                If $Extract(text, i + 1) = """" {
                    Set tOut = tOut _ """", i = i + 1
                } Else {
                    Set tInString = 0
                }
            }
            Set i = i + 1
            Continue
        }
        If c = """" {
            Set tInString = 1, tOut = tOut _ c, i = i + 1
            Continue
        }
        If tTwo = "/*" {
            Set j = $Find(text, "*/", i + 2)
            Set i = $Select(j = 0: tLen + 1, 1: j)
            Continue
        }
        If (tTwo = "//") || (tTwo = "#;") || (c = ";") {
            Set j = $Find(text, $Char(10), i)
            Set i = $Select(j = 0: tLen + 1, 1: j - 1)
            Continue
        }
        Set tOut = tOut _ c, i = i + 1
    }
    Return tOut
}

/// The double-quoted string literals of <var>text</var> (ObjectScript, comments already removed; <b>""</b> inside a literal is a quote),
/// as a dynamic array of <b>{start, text}</b>: <b>start</b> is the position of the literal's opening quote and <b>text</b> what
/// lies between its quotes, each <b>""</b> read as one quote.
ClassMethod Literals(text As %String) As %DynamicArray
{
    Set tList = [], tLen = $Length(text), i = 1
    While i <= tLen {
        If $Extract(text, i) '= """" {
            Set i = i + 1
            Continue
        }
        Set tStart = i, tValue = "", i = i + 1
        While i <= tLen {
            Set c = $Extract(text, i)
            If c = """" {
                If $Extract(text, i + 1) '= """" Quit
                Set tValue = tValue _ """", i = i + 2
                Continue
            }
            Set tValue = tValue _ c, i = i + 1
        }
        Do tList.%Push({"start": (tStart), "text": (tValue)})
        Set i = i + 1
    }
    Return tList
}

/// The text between the parenthesis that opens at position <var>start</var> - 1 of <var>text</var> and its
/// closing parenthesis (double-quoted strings skipped); the rest of the text when it never closes.
ClassMethod Balanced(text As %String, start As %Integer) As %String
{
    Set tDepth = 1, tInString = 0, i = start, tLen = $Length(text)
    While i <= tLen {
        Set c = $Extract(text, i)
        If c = """" {
            Set tInString = 'tInString
        } ElseIf 'tInString {
            If c = "(" Set tDepth = tDepth + 1
            If c = ")" {
                Set tDepth = tDepth - 1
                If tDepth = 0 Return $Extract(text, start, i - 1)
            }
        }
        Set i = i + 1
    }
    Return $Extract(text, start, tLen)
}

/// What in <var>source</var> reaches into the product, as a dynamic array of plain-words entries (empty
/// when nothing does). <var>language</var> is the method's language; <var>params</var> maps class
/// parameter names to their values, for a $ClassMethod that names its class by <b>..#NAME</b>.
ClassMethod Flags(source As %String, language As %String = "objectscript", ByRef params) As %DynamicArray
{
    Set tFlags = []
    If $ZConvert(language, "L") = "python" {
        Set tMatcher = ##class(%Regex.Matcher).%New("(?i)\biris\.cls\(\s*[""'](" _ ..#PRODUCT _ "[\w.]*)", source)
        While tMatcher.Locate() {
            Do tFlags.%Push("calls " _ tMatcher.Group(1) _ " from Python")
        }
        Set tMatcher = ##class(%Regex.Matcher).%New("(?i)\biris\.gref\(\s*[""']\^?(Ens[\w.]*|SC\.[\w.]+)", source)
        While tMatcher.Locate() {
            Do tFlags.%Push("reads the global ^" _ tMatcher.Group(1) _ " from Python")
        }
        Set tMatcher = ##class(%Regex.Matcher).%New("(?i)\biris\.sql\.\w+\(", source)
        While tMatcher.Locate() {
            If $Match(..Balanced(source, tMatcher.End), "(?is).*" _ ..#SQLSCHEMA _ ".*") Do tFlags.%Push("SQL on a product schema from Python")
        }
        Return tFlags
    }
    Set tCode = ..StripComments(source)
    Set tMatcher = ##class(%Regex.Matcher).%New("(?i)##class\(\s*(" _ ..#PRODUCT _ "[\w.]*)", tCode)
    While tMatcher.Locate() {
        Do tFlags.%Push("calls the class " _ tMatcher.Group(1))
    }
    Set tMatcher = ##class(%Regex.Matcher).%New("(?i)\$(?:ZObj)?(?:Class)?Method\(\s*(?:""([^""]*)""|\.\.#(\w+))", tCode)
    While tMatcher.Locate() {
        Set tName = tMatcher.Group(1)
        If tName = "" Set tName = $Get(params(tMatcher.Group(2)))
        If $Match(tName, "(?i)" _ ..#PRODUCT _ ".*") Do tFlags.%Push("calls the class " _ tName _ " by name")
    }
    Set tMatcher = ##class(%Regex.Matcher).%New("(?i)&sql\(", tCode)
    While tMatcher.Locate() {
        Set tArgs = ..Balanced(tCode, tMatcher.End)
        If $Match(tArgs, "(?is).*" _ ..#SQLSCHEMA _ ".*") {
            Do tFlags.%Push("embedded SQL on a product schema")
            Set tCovered($Increment(tCovered)) = $ListBuild(tMatcher.End, tMatcher.End + $Length(tArgs))
        }
    }
    Set tMatcher = ##class(%Regex.Matcher).%New("(?i)(?:%ExecDirect(?:NoPriv)?|%?Prepare|\$SYSTEM\.SQL\.Execute)\s*\(", tCode)
    While tMatcher.Locate() {
        Set tArgs = ..Balanced(tCode, tMatcher.End)
        If $Match(tArgs, "(?is).*" _ ..#SQLSCHEMA _ ".*") {
            Do tFlags.%Push("SQL text on a product schema")
            Set tCovered($Increment(tCovered)) = $ListBuild(tMatcher.End, tMatcher.End + $Length(tArgs))
        }
    }
    Set tLiterals = ..Literals(tCode)
    Set tIter = tLiterals.%GetIterator()
    While tIter.%GetNext(, .tLiteral) {
        If '$Match(tLiteral.text, "(?is).*\b(?:select|insert|update|delete)\b.*") || '$Match(tLiteral.text, "(?is).*" _ ..#SQLSCHEMA _ ".*") Continue
        Set tInside = 0
        For tN = 1:1:+$Get(tCovered) {
            If (tLiteral.start >= $List(tCovered(tN), 1)) && (tLiteral.start <= $List(tCovered(tN), 2)) Set tInside = 1
        }
        If 'tInside Do tFlags.%Push("a string literal that holds SQL on a product schema")
    }
    Set tMatcher = ##class(%Regex.Matcher).%New("(?i)(?:%(?:Library\.)?ResultSet\)\.%New|%PrepareClassQuery)\s*\(", tCode)
    While tMatcher.Locate() {
        If $Match(..Balanced(tCode, tMatcher.End), "(?is)\s*""" _ ..#PRODUCT _ ".*") Do tFlags.%Push("runs a class query of the product by name")
    }
    Set tMatcher = ##class(%Regex.Matcher).%New("(?i)\^(?:\|[^|]*\||\[[^\]]*\])?(Ens[A-Za-z0-9.]*|SC\.[A-Za-z0-9.]+)", tCode)
    While tMatcher.Locate() {
        Do tFlags.%Push("reads the global ^" _ tMatcher.Group(1))
    }
    Return tFlags
}

/// The exception letters (a) to (i) that <var>description</var> names, comma separated, each once.
ClassMethod Letters(description As %String) As %String
{
    Set tLetters = ""
    Set tMatcher = ##class(%Regex.Matcher).%New("\(([a-i])\)", description)
    While tMatcher.Locate() {
        If (","_tLetters_",") '[ (","_tMatcher.Group(1)_",") Set tLetters = tLetters _ $Select(tLetters = "": "", 1: ",") _ tMatcher.Group(1)
    }
    Return tLetters
}

/// The findings for one method (a dynamic array of plain-words entries naming class and method): a flagged
/// method outside <parameter>PRODUCTPACKAGE</parameter>, a flagged Product method whose description names no
/// letter, and a Product method marked <parameter>MARKER</parameter> whose letters are not only (h) or (i).
ClassMethod MethodFindings(class As %String, method As %String, description As %String, source As %String, language As %String = "objectscript", ByRef params) As %DynamicArray
{
    Set tFindings = [], tName = class _ ":" _ method
    Set tFlags = ..Flags(source, language, .params)
    Set tLetters = ..Letters(description)
    Set tProduct = ($Extract(class, 1, $Length(..#PRODUCTPACKAGE)) = ..#PRODUCTPACKAGE)
    If tFlags.%Size() {
        Set tReasons = "", tIter = tFlags.%GetIterator()
        While tIter.%GetNext(, .tFlag) {
            Set tReasons = tReasons _ $Select(tReasons = "": "", 1: "; ") _ tFlag
        }
        If 'tProduct {
            Do tFindings.%Push(tName _ " reaches into the product outside " _ ..#PRODUCTPACKAGE _ ": " _ tReasons)
        } ElseIf tLetters = "" {
            Do tFindings.%Push(tName _ " reaches into the product (" _ tReasons _ ") and its description names no exception letter (a) to (i)")
        }
    }
    If tProduct, description [ ..#MARKER {
        Set tWrong = (tLetters = "")
        For i = 1:1:$Length(tLetters, ",") {
            If '$ListFind($ListBuild("h", "i"), $Piece(tLetters, ",", i)) Set tWrong = 1
        }
        If tWrong Do tFindings.%Push(tName _ " is test support and names the letters '" _ tLetters _ "'; it must name (h) or (i) and no other")
    }
    Return tFindings
}

/// The findings for one method of a class outside the test package: a call of a test-support method named in
/// <var>names</var> (a dynamic array of method names), as <b>.Name</b> with or without arguments (not followed
/// by a letter, digit, dot, quote or closing parenthesis, as a class name in <b>##class( )</b> is) or as the
/// string <b>"Name"</b>.
ClassMethod CallerFindings(class As %String, method As %String, source As %String, names As %DynamicArray) As %DynamicArray
{
    Set tFindings = [], tCode = ..StripComments(source)
    Set tIter = names.%GetIterator()
    While tIter.%GetNext(, .tSupport) {
        If $Match(tCode, "(?s).*\." _ tSupport _ "(?![\w.)""]).*") || (tCode [ ("""" _ tSupport _ """")) {
            Do tFindings.%Push(class _ ":" _ method _ " calls the test-support method " _ tSupport)
        }
    }
    Return tFindings
}

/// The compiled class parameters of <var>class</var> as the local array <var>params</var> (name to value).
ClassMethod ClassParams(class As %String, Output params)
{
    Kill params
    Set tClass = ##class(%Dictionary.CompiledClass).%OpenId(class)
    If '$IsObject(tClass) Return
    For i = 1:1:tClass.Parameters.Count() {
        Set tParam = tClass.Parameters.GetAt(i)
        Set params(tParam.Name) = tParam.Default
    }
}

/// The text of the stream <var>stream</var> (or <var>stream</var> itself when it is a string).
ClassMethod Text(stream) As %String
{
    If '$IsObject(stream) Return stream
    Do stream.Rewind()
    Set tText = ""
    While 'stream.AtEnd {
        Set tText = tText _ stream.Read(32000)
    }
    Return tText
}

/// The names of every OcuRush class the scan reads, sorted: every class except those the compiler generates for
/// a cube of ours (<method>CubeGenerated</method>) and the stubs (Deployed 2) it makes for the collections of a
/// generated class, which have no code and do not open. Every other generated class is read, such as the context
/// and thread classes a BPL process compiles into, which hold the process's own code.
ClassMethod ClassNames() As %DynamicArray
{
    Set tNames = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Name, GeneratedBy, Deployed FROM %Dictionary.ClassDefinition WHERE Name %STARTSWITH 'OcuRush.' ORDER BY Name")
    While tRS.%Next() {
        If (tRS.%GetData(3) = 2) || ..CubeGenerated(tRS.%GetData(1), tRS.%GetData(2)) Continue
        Do tNames.%Push(tRS.%GetData(1))
    }
    Return tNames
}

/// 1 when the class <var>name</var>, whose GeneratedBy keyword is <var>generatedBy</var>, is one the compiler
/// generates for a cube of ours: the generator (<b>&lt;class&gt;.CLS</b>) is a compiled OcuRush class that extends
/// %DeepSee.CubeDefinition, and <var>name</var> is the generator's name with one more part (its fact, listing and
/// star classes). Else 0.
ClassMethod CubeGenerated(name As %String, generatedBy As %String) As %Boolean
{
    If $ZConvert($Piece(generatedBy, ".", *), "U") '= "CLS" Return 0
    Set tCube = $Piece(generatedBy, ".", 1, *-1)
    If ($Extract(tCube, 1, 8) '= "OcuRush.") || ($Piece(name, ".", 1, *-1) '= tCube) Return 0
    Set tDef = ##class(%Dictionary.CompiledClass).%OpenId(tCube)
    Return $IsObject(tDef) && (tDef.PrimarySuper [ "~%DeepSee.CubeDefinition~")
}

/// The findings of the whole tree: <var>scanned</var> returns a dynamic object with <b>classes</b>,
/// <b>methods</b>, <b>flagged</b> (methods that reach into the product) and <b>testSupport</b> (the names
/// of the marked methods).
ClassMethod TreeFindings(Output scanned As %DynamicObject) As %DynamicArray
{
    Set tFindings = [], tNames = ..ClassNames(), tSupport = []
    Set scanned = {"classes": (tNames.%Size()), "methods": 0, "members": 0, "flagged": 0, "testSupport": (tSupport)}
    Set tIter = tNames.%GetIterator()
    While tIter.%GetNext(, .tClass) {
        If $Extract(tClass, 1, $Length(..#PRODUCTPACKAGE)) '= ..#PRODUCTPACKAGE Continue
        Set tDef = ##class(%Dictionary.ClassDefinition).%OpenId(tClass)
        For i = 1:1:tDef.Methods.Count() {
            Set tMethod = tDef.Methods.GetAt(i)
            If ..Text(tMethod.Description) [ ..#MARKER Do tSupport.%Push(tMethod.Name)
        }
    }
    Set tIter = tNames.%GetIterator()
    While tIter.%GetNext(, .tClass) {
        Set tDef = ##class(%Dictionary.ClassDefinition).%OpenId(tClass)
        Do ..ClassParams(tClass, .tParams)
        For i = 1:1:tDef.Methods.Count() {
            Set tMethod = tDef.Methods.GetAt(i)
            Set tSource = ..Text(tMethod.Implementation), tDescription = ..Text(tMethod.Description)
            Set tLanguage = ..MethodLanguage(tDef, tMethod)
            Set scanned.methods = scanned.methods + 1
            If ..Flags(tSource, tLanguage, .tParams).%Size() Set scanned.flagged = scanned.flagged + 1
            Set tOwn = ..MethodFindings(tClass, tMethod.Name, tDescription, tSource, tLanguage, .tParams)
            Do ..Append(tFindings, tOwn)
            If $Extract(tClass, 1, $Length(..#TESTPACKAGE)) '= ..#TESTPACKAGE {
                Do ..Append(tFindings, ..CallerFindings(tClass, tMethod.Name, tSource, tSupport))
            }
        }
        Set tOther = ..OtherMembers(tDef).%GetIterator()
        While tOther.%GetNext(, .tMember) {
            Set scanned.members = scanned.members + 1
            Do ..Append(tFindings, ..MethodFindings(tClass, tMember.name, "", tMember.source, "objectscript", .tParams))
        }
    }
    Return tFindings
}

/// The code of the class members other than methods that run SQL or code: each class query (its SQL as an
/// embedded statement), each trigger and each property's SQL compute code, as a dynamic array of objects with
/// <b>name</b> and <b>source</b>. <var>def</var> is a <class>%Dictionary.ClassDefinition</class>.
ClassMethod OtherMembers(def As %Dictionary.ClassDefinition) As %DynamicArray
{
    Set tMembers = []
    For i = 1:1:def.Queries.Count() {
        Set tQuery = def.Queries.GetAt(i)
        Do tMembers.%Push({"name": (tQuery.Name), "source": ("&sql(" _ ..Text(tQuery.SqlQuery) _ ")")})
    }
    For i = 1:1:def.Triggers.Count() {
        Set tTrigger = def.Triggers.GetAt(i)
        Do tMembers.%Push({"name": (tTrigger.Name), "source": (..Text(tTrigger.Code))})
    }
    For i = 1:1:def.Properties.Count() {
        Set tProperty = def.Properties.GetAt(i)
        If tProperty.SqlComputeCode '= "" Do tMembers.%Push({"name": (tProperty.Name), "source": (..Text(tProperty.SqlComputeCode))})
    }
    Return tMembers
}

/// The language the method <var>method</var> of the class <var>def</var> is written in: its own, else its
/// class's, else ObjectScript. <var>def</var> and <var>method</var> are dictionary definitions.
ClassMethod MethodLanguage(def As %Dictionary.ClassDefinition, method As %Dictionary.MethodDefinition) As %String
{
    If method.Language '= "" Return method.Language
    If def.Language '= "" Return def.Language
    Return "objectscript"
}

/// The methods of every OcuRush class whose code calls $SYSTEM.Security.AddRoles, as class:method entries.
ClassMethod RoleAdders() As %DynamicArray
{
    Set tAdders = [], tIter = ..ClassNames().%GetIterator()
    While tIter.%GetNext(, .tClass) {
        Set tDef = ##class(%Dictionary.ClassDefinition).%OpenId(tClass)
        For i = 1:1:tDef.Methods.Count() {
            Set tMethod = tDef.Methods.GetAt(i)
            If $Match(..StripComments(..Text(tMethod.Implementation)), "(?is).*\$SYSTEM\.Security\.AddRoles\s*\(.*") Do tAdders.%Push(tClass _ ":" _ tMethod.Name)
        }
    }
    Return tAdders
}

/// Pushes every entry of <var>more</var> onto <var>list</var>.
ClassMethod Append(list As %DynamicArray, more As %DynamicArray)
{
    Set tIter = more.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Do list.%Push(tEntry)
    }
}

Method TestDetectorFlagsEveryCallForm()
{
    Set tIter = ..Fixtures("flagged").%GetIterator()
    While tIter.%GetNext(, .tFixture) {
        Do ..FixtureParams(tFixture, .tParams)
        Set tFlags = ..Flags(tFixture.source, tFixture.%Get("language", "objectscript"), .tParams)
        Do $$$AssertTrue(tFlags.%Size() > 0, "flagged: " _ tFixture.name)
    }
}

Method TestDetectorIgnoresWhatIsNotACall()
{
    Set tIter = ..Fixtures("notCalls").%GetIterator()
    While tIter.%GetNext(, .tFixture) {
        Do ..FixtureParams(tFixture, .tParams)
        Set tFlags = ..Flags(tFixture.source, tFixture.%Get("language", "objectscript"), .tParams)
        Do $$$AssertEquals(tFlags.%Size(), 0, "not flagged: " _ tFixture.name _ " " _ tFlags.%ToJSON())
    }
}

Method TestLetterRules()
{
    Set tIter = ..Fixtures("rules").%GetIterator()
    While tIter.%GetNext(, .tFixture) {
        Do ..FixtureParams(tFixture, .tParams)
        Set tFindings = ..MethodFindings(tFixture.class, tFixture.method, tFixture.description, tFixture.source, tFixture.%Get("language", "objectscript"), .tParams)
        Do $$$AssertEquals(tFindings.%Size(), tFixture.findings, tFixture.name _ ": " _ tFindings.%ToJSON())
        If tFixture.findings {
            Do $$$AssertTrue(tFindings.%Get(0) [ (tFixture.class _ ":" _ tFixture.method), "the finding names the class and method: " _ tFixture.name)
        }
    }
}

Method TestTestSupportMethodsAreCalledOnlyByTests()
{
    Set tIter = ..Fixtures("callers").%GetIterator()
    While tIter.%GetNext(, .tFixture) {
        Set tFindings = ..CallerFindings(tFixture.class, tFixture.method, tFixture.source, tFixture.names)
        Do $$$AssertEquals(tFindings.%Size(), tFixture.findings, tFixture.name _ ": " _ tFindings.%ToJSON())
    }
}

Method TestQueriesTriggersAndComputeCodeAreScanned()
{
    Set tDef = ##class(%Dictionary.ClassDefinition).%New()
    Set tDef.Name = "OcuRush.Install.Fixture"
    Set tQuery = ##class(%Dictionary.QueryDefinition).%New()
    Set tQuery.Name = "ByCarrier", tQuery.SqlQuery = ..Fixtures("queries").%Get(0).sql
    Do tDef.Queries.Insert(tQuery)
    Set tTrigger = ##class(%Dictionary.TriggerDefinition).%New()
    Set tTrigger.Name = "AfterSave", tTrigger.Code = " Do ##class(" _ "Ens.Director).Z()"
    Do tDef.Triggers.Insert(tTrigger)
    Set tProperty = ##class(%Dictionary.PropertyDefinition).%New()
    Set tProperty.Name = "Computed", tProperty.SqlComputeCode = "Set {Computed} = $Get(^" _ "Ens.Configuration)"
    Do tDef.Properties.Insert(tProperty)
    Set tQuiet = ##class(%Dictionary.PropertyDefinition).%New()
    Set tQuiet.Name = "Plain"
    Do tDef.Properties.Insert(tQuiet)
    Set tMembers = ..OtherMembers(tDef)
    Do $$$AssertEquals(tMembers.%Size(), 3, "the query, the trigger and the compute code are members to scan: " _ tMembers.%ToJSON())
    Set tIter = tMembers.%GetIterator()
    While tIter.%GetNext(, .tMember) {
        Set tFindings = ..MethodFindings(tDef.Name, tMember.name, "", tMember.source)
        Do $$$AssertEquals(tFindings.%Size(), 1, tMember.name _ " is flagged outside the Product package: " _ tFindings.%ToJSON())
    }
}

/// A method takes its class's language when it names none, so the Python of a Python class is scanned as Python.
Method TestAMethodTakesItsClassLanguage()
{
    Set tDef = ##class(%Dictionary.ClassDefinition).%New()
    Set tDef.Name = "OcuRush.Install.Fixture", tDef.Language = "python"
    Set tMethod = ##class(%Dictionary.MethodDefinition).%New()
    Set tMethod.Name = "Run"
    Do tMethod.Implementation.Write("return iris.cls(""Ens.Director"").IsProductionRunning()")
    Do $$$AssertEquals(..MethodLanguage(tDef, tMethod), "python", "a method with no language of its own takes its class's")
    Do $$$AssertEquals(..MethodFindings(tDef.Name, tMethod.Name, "", ..Text(tMethod.Implementation), ..MethodLanguage(tDef, tMethod)).%Size(), 1, "its Python call of the product is a finding")
    Set tMethod.Language = "objectscript"
    Do $$$AssertEquals(..MethodLanguage(tDef, tMethod), "objectscript", "a method's own language wins")
    Set tDef.Language = ""
    Set tMethod.Language = ""
    Do $$$AssertEquals(..MethodLanguage(tDef, tMethod), "objectscript", "with neither, ObjectScript")
}

/// AD-13: only the gateway's credential read and the engine's turn add a role, so the role of a privileged routine
/// application is held for that one read or that one turn and nowhere else.
Method TestOnlyTheCredentialReadAndTheEngineTurnAddARole()
{
    Do $$$AssertEquals(..RoleAdders().%ToJSON(), "[""OcuRush.Engine.Turn:Serve"",""OcuRush.Product.Gateway:ServiceCredential""]", "the OcuRush methods that add a role")
}

/// The scan lists a cube class of ours and leaves out the classes the compiler generates from it.
Method TestGeneratedClassesAreNotScanned()
{
    If '##class(%Dictionary.CompiledClass).%ExistsId("OcuRush.BI.Late.EventCube") {
        Do $$$AssertSkipped("the late cube classes are not compiled on this instance")
        Return
    }
    Set tNames = ..ClassNames().%ToJSON()
    Do $$$AssertTrue(##class(%Dictionary.ClassDefinition).%ExistsId("OcuRush.BI.Late.EventCube.Fact"), "the cube's generated fact class exists")
    Do $$$AssertTrue(tNames [ """OcuRush.BI.Late.EventCube""", "the cube class itself is scanned")
    Do $$$AssertTrue(tNames '[ "OcuRush.BI.Late.EventCube.Fact", "the generated fact class is not scanned")
}

/// Of the generated classes, only a cube's are left out of the scan: a class that a BPL compile generates holds the
/// process's own code and is scanned, and so is a class whose generator is not a cube of ours or that is not named
/// under the cube. Saves a class definition with a generator and deletes it again.
Method TestOnlyACubesGeneratedClassesAreLeftOut()
{
    Do $$$AssertNotTrue(..CubeGenerated("OcuRush.Production.Scene.Thread1", "Ens.BPL.Compiler.CLS"), "a BPL's thread class is scanned")
    Do $$$AssertNotTrue(..CubeGenerated("OcuRush.Product.Gateway.Fact", "OcuRush.Product.Gateway.CLS"), "a class whose generator is not a cube is scanned")
    Do $$$AssertNotTrue(..CubeGenerated("OcuRush.Engine.Fact", "OcuRush.BI.Late.EventCube.CLS"), "a class not named under the cube is scanned")
    Do $$$AssertNotTrue(..CubeGenerated("OcuRush.Engine.Day", ""), "a class nothing generated is scanned")
    Set tName = "OcuRush.Test.ScratchGenerated"
    Do $System.OBJ.Delete(tName, "-d")
    Set tDef = ##class(%Dictionary.ClassDefinition).%New(tName)
    Set tDef.GeneratedBy = "Ens.BPL.Compiler.CLS"
    Set tSC = tDef.%Save()
    Set tListed = ..ClassNames().%ToJSON() [ ("""" _ tName _ """")
    Do $System.OBJ.Delete(tName, "-d")
    Do $$$AssertStatusOK(tSC, "a class definition with a generator is saved")
    Do $$$AssertTrue(tListed, "the scan lists a class that a BPL compile generated")
    Do $$$AssertNotTrue(##class(%Dictionary.ClassDefinition).%ExistsId(tName), "the class definition is deleted again")
    If ##class(%Dictionary.CompiledClass).%ExistsId("OcuRush.BI.Late.EventCube") {
        Do $$$AssertTrue(..CubeGenerated("OcuRush.BI.Late.EventCube.Fact", "OcuRush.BI.Late.EventCube.CLS"), "a cube's fact class is left out")
    }
}

/// Every class with a source file under src/OcuRush/ is scanned, so no class of ours leaves the scan by naming a
/// generator. The late cube classes count when they are compiled on this instance.
Method TestEverySourceClassIsScanned()
{
    Set tNames = ..ClassNames().%ToJSON(), tRoot = ##class(OcuRush.Engine.Config).Root()
    Set tFiles = 0, tMissing = ""
    For tLate = 0, 1 {
        If tLate, '##class(%Dictionary.CompiledClass).%ExistsId("OcuRush.BI.Late.EventCube") Continue
        Do ##class(OcuRush.Install.Installer).ClassFiles(tRoot, .tList, tLate)
        For i = 1:1:tList {
            Set tFiles = tFiles + 1
            Set tClass = "OcuRush." _ $Translate($Piece(tList(i), ".", 1, *-1), "/", ".")
            If tNames '[ ("""" _ tClass _ """") Set tMissing = tMissing _ " " _ tClass
        }
    }
    Do $$$AssertTrue(tFiles > 10, "the source tree was read: " _ tFiles _ " class files under " _ tRoot)
    Do $$$AssertEquals(tMissing, "", "every source class is scanned")
}

/// The allowed members of <class>OcuRush.Install</class> for code outside it and the tests (AD-15): the data lists, which run no install step and call no product. An entry is
/// <b>Class.Member</b> (a class method, or a parameter written with <b>#</b>); the one class allowed as a whole is <parameter>INSTALLSUPER</parameter>, as a superclass only.
Parameter INSTALLLISTS = "KpiDefinitions.List,KpiDefinitions.ForKind,KpiDefinitions.Require,CustomObjects.List,ProductionItems.List,ProductionItems.SCENEITEM,KitManifest.Get,Kit.Tables";

/// The class of <class>OcuRush.Install</class> that a class outside it and the tests may extend, and use in no other way.
Parameter INSTALLSUPER = "ListData";

/// The uses of <class>OcuRush.Install</class> in <var>source</var> (code, comments already removed, or a superclass list or a parameter's value), as a $List of <b>Class</b> and
/// <b>Class.Member</b> entries in the order found: <b>Class.Member</b> for <b>OcuRush.Install.Class).Member</b> and <b>OcuRush.Install.Class).#Member</b> (a call or a parameter), else <b>Class</b>. Pure.
ClassMethod InstallUses(source As %String) As %List
{
    Set tUses = "", tMatcher = ##class(%Regex.Matcher).%New("OcuRush\.Install\.([A-Za-z0-9]+)(\)\.#?([A-Za-z0-9]+))?", source)
    While tMatcher.Locate() {
        Set tUses = tUses _ $ListBuild(tMatcher.Group(1) _ $Select(tMatcher.Group(3) '= "": "." _ tMatcher.Group(3), 1: ""))
    }
    Return tUses
}

/// The uses in <var>source</var> (<method>InstallUses</method>) that <parameter>INSTALLLISTS</parameter> does not allow, as one text of entries, each after a space ("" when none).
/// With <var>super</var> 1, <var>source</var> is a superclass list, where <parameter>INSTALLSUPER</parameter> is allowed too.
ClassMethod InstallBreaches(source As %String, super As %Boolean = 0) As %String
{
    Set tText = "", tList = ..InstallUses(source), tPointer = 0
    Set tAllowed = $ListFromString(..#INSTALLLISTS) _ $Select(super: $ListBuild(..#INSTALLSUPER), 1: "")
    While $ListNext(tList, tPointer, tUse) {
        If '$ListFind(tAllowed, tUse) Set tText = tText _ " " _ tUse
    }
    Return tText
}

/// AD-15 and the dependency direction (Story 4.0, retro A2): code outside <class>OcuRush.Install</class> and the tests reads only Install's data lists, which run no install step and call no
/// product (<parameter>INSTALLLISTS</parameter>). The detector finds a call of another member (an install step), another class and a use through a parameter, and lets the allowed members and the
/// allowed superclass pass, in a superclass list only; then every class of the tree outside the packages <b>OcuRush.Install</b> and <b>OcuRush.Test</b> is scanned, in its superclasses, its parameters' values, its
/// properties' types and initial values, its methods' arguments, return types and code (comments removed), its projections' types and its queries, triggers and compute code, and none uses another member.
Method TestOnlyTheInstallListsAreReadOutsideInstall()
{
    Set tFixtures = [
        {"name": "an install step", "source": "Set sc = ##class(OcuRush.Install.Installer).Check()", "breaches": " Installer.Check"},
        {"name": "a kit step", "source": "Set s = ##class(OcuRush.Install.Kit).State()", "breaches": " Kit.State"},
        {"name": "the task lookup that returns nothing", "source": "Set d = ##class(OcuRush.Install.KpiDefinitions).ForTask(task)", "breaches": " KpiDefinitions.ForTask"},
        {"name": "a class named by a string", "source": ("Set c = " _ $Char(34) _ "OcuRush.Install.Installer" _ $Char(34)), "breaches": " Installer"},
        {"name": "a parameter that is not allowed", "source": "Set x = ##class(OcuRush.Install.ProductionItems).#OTHER", "breaches": " ProductionItems.OTHER"},
        {"name": "the allowed lists", "source": "Set a = ##class(OcuRush.Install.KpiDefinitions).Require(t) Set b = ##class(OcuRush.Install.KpiDefinitions).ForKind(k) Set c = ##class(OcuRush.Install.CustomObjects).List() Set d = ##class(OcuRush.Install.ProductionItems).#SCENEITEM Set e = ##class(OcuRush.Install.KitManifest).Get() Set f = ##class(OcuRush.Install.Kit).Tables()", "breaches": ""},
        {"name": "the allowed superclass", "source": "OcuRush.Install.ListData", "super": 1, "breaches": ""},
        {"name": "the allowed superclass used as a class", "source": "Set o = ##class(OcuRush.Install.ListData).%New()", "breaches": " ListData"},
        {"name": "another superclass", "source": "%RegisteredObject,OcuRush.Install.Kit", "super": 1, "breaches": " Kit"},
        {"name": "no use", "source": "Set x = ##class(OcuRush.Engine.Reset).Run()", "breaches": ""}
    ]
    Set tIter = tFixtures.%GetIterator()
    While tIter.%GetNext(, .tFixture) {
        Do $$$AssertEquals(..InstallBreaches(tFixture.source, +tFixture.%Get("super")), tFixture.breaches, tFixture.name)
    }
    Set tFound = "", tScanned = 0, tNames = ..ClassNames().%GetIterator()
    While tNames.%GetNext(, .tClass) {
        If ($Extract(tClass, 1, 16) = "OcuRush.Install.") || ($Extract(tClass, 1, 13) = "OcuRush.Test.") Continue
        Set tDef = ##class(%Dictionary.ClassDefinition).%OpenId(tClass)
        If '$IsObject(tDef) Continue
        Set tScanned = tScanned + 1
        Set tSource = ""
        For i = 1:1:tDef.Parameters.Count() {
            Set tSource = tSource _ " " _ tDef.Parameters.GetAt(i).Default
        }
        For i = 1:1:tDef.Properties.Count() {
            Set tProperty = tDef.Properties.GetAt(i)
            Set tSource = tSource _ " " _ tProperty.Type _ " " _ tProperty.InitialExpression
        }
        For i = 1:1:tDef.Methods.Count() {
            Set tMethod = tDef.Methods.GetAt(i)
            Set tSource = tSource _ " " _ tMethod.FormalSpec _ " " _ tMethod.ReturnType _ " " _ ..StripComments(..Text(tMethod.Implementation))
        }
        For i = 1:1:tDef.Projections.Count() {
            Set tSource = tSource _ " " _ tDef.Projections.GetAt(i).Type
        }
        Set tOthers = ..OtherMembers(tDef).%GetIterator()
        While tOthers.%GetNext(, .tMember) {
            Set tSource = tSource _ " " _ tMember.source
        }
        Set tBreaches = ..InstallBreaches(tDef.Super, 1) _ ..InstallBreaches(tSource)
        If tBreaches '= "" Set tFound = tFound _ " " _ tClass _ ":" _ $Translate($Extract(tBreaches, 2, *), " ", ",")
    }
    Do $$$AssertTrue(tScanned > 60, "the scan read the classes outside Install and the tests: " _ tScanned)
    Do $$$AssertEquals(tFound, "", "no class outside Install and the tests uses more than its data lists")
}

/// The texts that a class parameter whose name ends in <b>TEXT</b> holds, in every class of <b>OcuRush.Engine</b>, the labels and lines of <class>OcuRush.Engine.Board</class>'s <b>Texts</b> and the figure labels and game rules of <class>OcuRush.Engine.Composer</class>'s,
/// as a dynamic array of <b>{name, text}</b>.
ClassMethod EngineTexts() As %DynamicArray
{
    Set tTexts = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT Name FROM %Dictionary.CompiledClass WHERE Name %STARTSWITH 'OcuRush.Engine.' ORDER BY Name")
    While tRS.%Next() {
        Set tClass = ##class(%Dictionary.CompiledClass).%OpenId(tRS.%GetData(1))
        For i = 1:1:tClass.Parameters.Count() {
            Set tParam = tClass.Parameters.GetAt(i)
            If $Extract(tParam.Name, *-3, *) = "TEXT" Do tTexts.%Push({"name": (tClass.Name _ "." _ tParam.Name), "text": (tParam.Default)})
        }
    }
    Set tBoard = ##class(OcuRush.Engine.Board).Texts()
    Set tIter = tBoard.labels.%GetIterator()
    While tIter.%GetNext(.tSlot, .tLabel) {
        Do tTexts.%Push({"name": ("OcuRush.Engine.Board.Texts.labels." _ tSlot), "text": (tLabel)})
    }
    Set tIter = tBoard.lines.%GetIterator()
    While tIter.%GetNext(, .tLine) {
        Do tTexts.%Push({"name": ("OcuRush.Engine.Board.Texts.lines." _ tLine.id), "text": (tLine.text)})
    }
    Set tComposer = ##class(OcuRush.Engine.Composer).Texts()
    Set tKinds = tComposer.labels.%GetIterator()
    While tKinds.%GetNext(.tKind, .tLabels) {
        Set tIter = tLabels.%GetIterator()
        While tIter.%GetNext(.tSlot, .tLabel) {
            Do tTexts.%Push({"name": ("OcuRush.Engine.Composer.Texts.labels." _ tKind _ "." _ tSlot), "text": (tLabel)})
        }
    }
    Set tIter = tComposer.rules.%GetIterator()
    While tIter.%GetNext(, .tRule) {
        Do tTexts.%Push({"name": ("OcuRush.Engine.Composer.Texts.rules." _ tRule.id), "text": (tRule.text)})
    }
    Return tTexts
}

/// The names of the texts of <var>texts</var> (<method>EngineTexts</method>) that hold a digit outside a <b>{slot}</b> (<method>OcuRush.Content.Loader.HoldsDigit</method>), each after a space ("" when none).
ClassMethod DigitTexts(texts As %DynamicArray) As %String
{
    Set tFound = "", tIter = texts.%GetIterator()
    While tIter.%GetNext(, .tText) {
        If ##class(OcuRush.Content.Loader).HoldsDigit(tText.text) Set tFound = tFound _ " " _ tText.name
    }
    Return tFound
}

/// AD-8 and the digit rule (Story 4.0, DW-159): no text of the engine holds a figure. The check is the loader's (<method>OcuRush.Content.Loader.HoldsDigit</method>), shown on a text with a digit, a text
/// whose only digit is in a slot's name, and a text with none; then every <b>*TEXT</b> parameter of every class of <b>OcuRush.Engine</b> and the labels and lines of the board's texts are checked, and none holds a digit
/// outside a slot. The texts of <class>OcuRush.Api.Game</class> state input limits and are not in the scope.
Method TestNoEngineTextHoldsADigit()
{
    Set tFixture = [
        {"name": "OcuRush.Fixture.WITHDIGIT", "text": "The product did not take up this scene's issue within 10 seconds."},
        {"name": "OcuRush.Fixture.INSLOT", "text": "The product did not take up this scene's issue within {seconds} seconds."},
        {"name": "OcuRush.Fixture.SLOTNAME", "text": "Lot {lot1} stayed."},
        {"name": "OcuRush.Fixture.OUTSIDE", "text": "Lot {lot1} stayed 2 days."}
    ]
    Do $$$AssertEquals(..DigitTexts(tFixture), " OcuRush.Fixture.WITHDIGIT OcuRush.Fixture.OUTSIDE", "a digit outside a slot is found, and a digit in a slot's name is not")
    Set tTexts = ..EngineTexts()
    Do $$$AssertTrue(tTexts.%Size() > 15, "the engine's texts were read: " _ tTexts.%Size())
    Set tRules = 0, tLabels = 0, tIter = tTexts.%GetIterator()
    While tIter.%GetNext(, .tText) {
        If tText.name [ "OcuRush.Engine.Composer.Texts.rules." Set tRules = tRules + 1
        If tText.name [ "OcuRush.Engine.Composer.Texts.labels." Set tLabels = tLabels + 1
    }
    Do $$$AssertTrue((tRules = 6) && (tLabels = 29), "the composer's six game rules and 29 figure labels are among them: " _ tRules _ " and " _ tLabels)
    Do $$$AssertEquals(..DigitTexts(tTexts), "", "no engine text holds a digit outside a slot")
}

/// The patterns, as one regular expression, of code that opens the product's issue object (<b>SC.Data.Issue</b>) or calls the
/// methods that open it for its impacted object or its latest analysis.
Parameter ISSUEOBJECT = "(?i)SC\.Data\.Issue\b|\buidIndexOpen\b|\bgetImpactedObject\b|\bsyncLatestAnalysisToIssue\b";

/// 1 when <var>source</var> (the code of a method) opens the issue object or calls what does, comments removed.
ClassMethod OpensIssueObject(source As %String) As %Boolean
{
    Return ##class(%Regex.Matcher).%New(..#ISSUEOBJECT, ..StripComments(source)).Locate()
}

/// The methods of the classes <var>classes</var> (a $List of class names) whose code, comments removed, matches the regular expression
/// <var>pattern</var>, as one text of <i>class</i>:<i>method</i> entries, each after a space ("" when none). <var>scanned</var> returns the
/// number of methods read and <var>process</var> 1 when the scan read the scene process's <b>OnRequest</b>. A class that is not on the
/// instance is a failed assertion.
Method ScanSceneClasses(classes As %List, pattern As %String, Output scanned As %Integer, Output process As %Boolean) As %String
{
    Set scanned = 0, process = 0, tFound = ""
    For c = 1:1:$ListLength(classes) {
        Set tClass = $List(classes, c)
        Set tDef = ##class(%Dictionary.ClassDefinition).%OpenId(tClass)
        Do $$$AssertTrue($IsObject(tDef), tClass _ " is on the instance")
        If '$IsObject(tDef) Continue
        For i = 1:1:tDef.Methods.Count() {
            Set tMethod = tDef.Methods.GetAt(i)
            Set scanned = scanned + 1
            If (tClass = "OcuRush.Production.SceneProcess") && (tMethod.Name = "OnRequest") && ($Length(..Text(tMethod.Implementation)) > 200) Set process = 1
            If ##class(%Regex.Matcher).%New(pattern, ..StripComments(..Text(tMethod.Implementation))).Locate() Set tFound = tFound _ " " _ tClass _ ":" _ tMethod.Name
        }
    }
    Return tFound
}

/// AD-2: the scene process and the classes it calls to read, compose, carry out and write a scene never open the issue object: no method of
/// <class>OcuRush.Production.SceneProcess</class>, <class>OcuRush.Engine.Composer</class>, <class>OcuRush.Engine.Choice</class>,
/// <class>OcuRush.Engine.EffectVerb</class>, <class>OcuRush.Engine.Effect.SellLot</class>, <class>OcuRush.Engine.Effect.WriteOffLot</class>,
/// <class>OcuRush.Engine.Effect.DryLot</class>, <class>OcuRush.Engine.Effect.SellDampLot</class>, <class>OcuRush.Engine.Humidity</class>,
/// <class>OcuRush.Engine.Later</class>, <class>OcuRush.Store.Consequence</class>, <class>OcuRush.Engine.Board</class>, <class>OcuRush.Store.Board</class>, <class>OcuRush.Product.Analysis</class> or <class>OcuRush.Product.Dataset</class> names <b>SC.Data.Issue</b>, <b>uidIndexOpen</b>,
/// <b>getImpactedObject</b> or <b>syncLatestAnalysisToIssue</b>. The detector is shown on code that does and code that does not, and the scan shows it read the process's
/// own methods.
Method TestTheSceneProcessNeverOpensTheIssueObject()
{
    Set tIter = ..Fixtures("issueObject").%GetIterator()
    While tIter.%GetNext(, .tFixture) {
        Do $$$AssertEquals(..OpensIssueObject(tFixture.source), tFixture.opens, tFixture.name)
    }
    Set tFound = ..ScanSceneClasses($ListBuild("OcuRush.Production.SceneProcess", "OcuRush.Engine.Composer", "OcuRush.Engine.Choice", "OcuRush.Engine.EffectVerb", "OcuRush.Engine.Effect.SellLot", "OcuRush.Engine.Effect.WriteOffLot", "OcuRush.Engine.Effect.DryLot", "OcuRush.Engine.Effect.SellDampLot", "OcuRush.Engine.Humidity", "OcuRush.Engine.Later", "OcuRush.Store.Consequence", "OcuRush.Engine.Board", "OcuRush.Store.Board", "OcuRush.Product.Analysis", "OcuRush.Product.Dataset"), ..#ISSUEOBJECT, .tScanned, .tProcess)
    Do $$$AssertTrue(tProcess, "the scan read the process's OnRequest")
    Do $$$AssertTrue(tScanned > 50, "the scan read the methods of the fifteen classes, more than the four classes before Story 2.6b hold alone: " _ tScanned)
    Do $$$AssertEquals(tFound, "", "no method opens the issue object")
}

/// The patterns, as one regular expression, of code that takes or names a lock of the engine: the world lock, the turn lock or the lock's
/// global.
Parameter LOCKS = "(?i)\bWorldLock\b|\bTurnLock\b|\^OcuRush\.Lock\b";

/// The scene process, the classes it calls to read, compose and write a scene, the state's reader and the hosts of a choice with the claim
/// they call take no lock of the engine: no method of <class>OcuRush.Production.SceneProcess</class>, <class>OcuRush.Engine.Composer</class>,
/// <class>OcuRush.Product.Analysis</class>, <class>OcuRush.Engine.State</class>, <class>OcuRush.Production.ChoiceOperation</class>,
/// <class>OcuRush.Production.EntryService</class>, <class>OcuRush.Production.DecisionAdapter</class>, <class>OcuRush.Store.Decision</class>,
/// <class>OcuRush.Store.IssueCache</class>, <class>OcuRush.Production.WeatherOperation</class>, <class>OcuRush.Store.WeatherCall</class>, <class>OcuRush.Store.Queue</class>, <class>OcuRush.Engine.Board</class>, <class>OcuRush.Store.Board</class> or <class>OcuRush.Store.BoardFailure</class>
/// names the world lock, the turn lock or the lock's global (the weather item takes the world lock only through
/// <method>OcuRush.Engine.Weather.Take</method>, around its insert, and <method>OcuRush.Engine.Weather.Prefetch</method>, around its keep;
/// <b>Prefetch</b> also holds the forecast lock around its fetch). The scene process takes the world lock only through
/// <method>OcuRush.Engine.Choice.Apply</method>, whose <b>Carry</b> holds it: no method of the process names it. The detector is shown on
/// code that takes a lock and code that does not.
Method TestTheSceneProcessTakesNoLock()
{
    Do $$$AssertTrue(##class(%Regex.Matcher).%New(..#LOCKS, "Do ##class(OcuRush.Engine.WorldLock).Take()").Locate(), "the world lock is found")
    Do $$$AssertTrue(##class(%Regex.Matcher).%New(..#LOCKS, "Set tSC = ##class(OcuRush.Engine.TurnLock).Take()").Locate(), "the turn lock is found")
    Do $$$AssertTrue(##class(%Regex.Matcher).%New(..#LOCKS, "Lock +^OcuRush.Lock(""world"")").Locate(), "the lock's global is found")
    Do $$$AssertNotTrue(##class(%Regex.Matcher).%New(..#LOCKS, "Set tRun = ##class(OcuRush.Engine.Reset).Run()").Locate(), "a call of another class is not")
    Set tFound = ..ScanSceneClasses($ListBuild("OcuRush.Production.SceneProcess", "OcuRush.Engine.Composer", "OcuRush.Product.Analysis", "OcuRush.Engine.State", "OcuRush.Production.ChoiceOperation", "OcuRush.Production.EntryService", "OcuRush.Production.DecisionAdapter", "OcuRush.Store.Decision", "OcuRush.Store.IssueCache", "OcuRush.Production.WeatherOperation", "OcuRush.Store.WeatherCall", "OcuRush.Engine.Board", "OcuRush.Store.Board", "OcuRush.Store.BoardFailure", "OcuRush.Store.Queue"), ..#LOCKS, .tScanned, .tProcess)
    Do $$$AssertTrue(tProcess, "the scan read the process's OnRequest")
    Do $$$AssertTrue(tScanned > 15, "the scan read the methods of the classes: " _ tScanned)
    Do $$$AssertEquals(tFound, "", "no method takes or names a lock")
}

/// The patterns, as one regular expression, of code that opens a transaction or takes a lock of its own: <b>TSTART</b>, or <b>Lock</b> on a
/// global.
Parameter TRANSACTIONS = "(?i)\bTSTART\b|\bLock\s+\+?\^";

/// The five hosts of the production (<class>OcuRush.Production.SceneProcess</class>, <class>OcuRush.Production.EntryService</class>,
/// <class>OcuRush.Production.DecisionAdapter</class>, <class>OcuRush.Production.ChoiceOperation</class> and
/// <class>OcuRush.Production.WeatherOperation</class>), the claim and the product
/// status writes of <class>OcuRush.Store.Decision</class> (its <b>MarkProduct</b>), the claim both queues share (<class>OcuRush.Store.Queue</class>: <b>Unsent</b> and <b>Claim</b>), the status write of
/// <class>OcuRush.Store.IssueCache</class> (<b>Note</b>) and every method of the weather calls (<class>OcuRush.Store.WeatherCall</class>: <b>Arm</b>,
/// <b>Finish</b>, <b>Ahead</b>, <b>Unclaim</b>, <b>Keep</b>, <b>Forecasts</b>) open no transaction and take no lock on a global: the polling
/// job holds nothing a reset or a turn needs (AD-3, AD-5). The scene process's transaction for a carried-out choice is
/// <method>OcuRush.Engine.Choice.Carry</method>'s, reached through <b>Apply</b>: no method of the process opens one. The detector is shown on
/// code that opens a transaction and on code that takes a lock, and not on code that does neither.
Method TestTheProductionHostsOpenNoTransaction()
{
    Do $$$AssertTrue(##class(%Regex.Matcher).%New(..#TRANSACTIONS, "TStart").Locate(), "a transaction is found")
    Do $$$AssertTrue(##class(%Regex.Matcher).%New(..#TRANSACTIONS, "    Lock +^X(1)").Locate(), "a lock on a global is found")
    Do $$$AssertNotTrue(##class(%Regex.Matcher).%New(..#TRANSACTIONS, "    Set x = 1").Locate(), "code that does neither is not")
    Set tFound = ..ScanSceneClasses($ListBuild("OcuRush.Production.SceneProcess", "OcuRush.Production.EntryService", "OcuRush.Production.DecisionAdapter", "OcuRush.Production.ChoiceOperation", "OcuRush.Store.Decision", "OcuRush.Store.IssueCache", "OcuRush.Production.WeatherOperation", "OcuRush.Store.WeatherCall", "OcuRush.Store.Queue"), ..#TRANSACTIONS, .tScanned, .tProcess)
    Do $$$AssertTrue(tProcess, "the scan read the process's OnRequest")
    Do $$$AssertTrue(tScanned >= 8, "the scan read the methods of the hosts and the claim: " _ tScanned)
    Do $$$AssertEquals(tFound, "", "no method opens a transaction or takes a lock on a global")
}

/// AD-7 and the Concurrency convention: the play-through (<class>OcuRush.Engine.PlayThrough</class>) takes no lock and opens no
/// transaction of its own; each turn it plays is <class>OcuRush.Engine.Turn</class>'s. No method of it names the world lock, the turn lock or
/// the lock's global (<parameter>LOCKS</parameter>), opens a transaction or takes a lock on a global (<parameter>TRANSACTIONS</parameter>).
Method TestThePlayThroughTakesNoLockAndOpensNoTransaction()
{
    Set tFound = ..ScanSceneClasses($ListBuild("OcuRush.Engine.PlayThrough"), ..#LOCKS, .tScanned, .tProcess)
    Do $$$AssertTrue(tScanned > 15, "the scan read the methods of the play-through: " _ tScanned)
    Do $$$AssertEquals(tFound, "", "no method of the play-through takes or names a lock")
    Set tFound = ..ScanSceneClasses($ListBuild("OcuRush.Engine.PlayThrough"), ..#TRANSACTIONS, .tScanned, .tProcess)
    Do $$$AssertEquals(tFound, "", "no method of the play-through opens a transaction or takes a lock on a global")
}

/// DW-26 and AC 4: no OcuRush class reaches into the product except lettered Product methods, and nothing
/// outside the test package calls a test-support method. The counts show the scan saw the tree.
Method TestRealTreeHasNoFindings()
{
    Set tFindings = ..TreeFindings(.tScanned)
    Do $$$AssertTrue(tScanned.classes > 10, "the scan saw the OcuRush classes: " _ tScanned.classes)
    Do $$$AssertTrue(tScanned.flagged > 10, "the scan found the gateway's product calls: " _ tScanned.flagged)
    Do $$$AssertTrue(tScanned.testSupport.%Size() > 10, "the scan found the test-support methods: " _ tScanned.testSupport.%Size())
    Do $$$AssertEquals(tFindings.%Size(), 0, "findings: " _ tFindings.%ToJSON())
}

/// The code of the method <var>method</var> of the class <var>class</var>, comments removed; "" when the class or the method is not on the instance.
ClassMethod MethodCode(class As %String, method As %String) As %String
{
    Set tDef = ##class(%Dictionary.MethodDefinition).%OpenId(class _ "||" _ method)
    If '$IsObject(tDef) Return ""
    Return ..StripComments(..Text(tDef.Implementation))
}

/// The pattern, as one regular expression, of a number typed in code: a slot of a game rule set to a literal number, bare or in quotes, or a whole number other than 0 and 1 outside a name,
/// also in quotes.
Parameter TYPEDNUMBER = "(?i)\bby\(""[a-z]+""\)\s*=\s*""?-?[0-9]|(?<![A-Za-z0-9_.#$])([2-9]|[1-9][0-9]+)(?![A-Za-z0-9_])";

/// U-147: no figure, threshold or day count is typed in a game rule: the code that fills the rules' slots (<method>OcuRush.Engine.Composer.RuleSlots</method> and <method>OcuRush.Engine.Composer.Rules</method>) holds no typed number,
/// and reads the days of good stock from <parameter>OcuRush.Engine.Lots.MINDAYS</parameter>. A typed value equal to the season's or the engine's own would pass every test of the filled texts, so this scan is what fails when one is typed.
/// The detector is shown on code that types a slot, code that types a number and code that does neither.
Method TestNoGameRuleSlotHoldsATypedNumber()
{
    Set tPattern = ..#TYPEDNUMBER
    Do $$$AssertTrue(##class(%Regex.Matcher).%New(tPattern, "Set by(""days"") = 21").Locate(), "a slot set to a number is found")
    Do $$$AssertTrue(##class(%Regex.Matcher).%New(tPattern, "Set by(""days"") = 1").Locate(), "also when the number is 1")
    Do $$$AssertTrue(##class(%Regex.Matcher).%New(tPattern, "Set by(""days"") = ""1""").Locate(), "also when the number is typed as a string")
    Do $$$AssertTrue(##class(%Regex.Matcher).%New(tPattern, "Set tDays = ""21"", by(""days"") = tDays").Locate(), "and when a quoted number is set aside first")
    Do $$$AssertTrue(##class(%Regex.Matcher).%New(tPattern, "If x > 88 Return 0").Locate(), "a typed threshold is found")
    Do $$$AssertNotTrue(##class(%Regex.Matcher).%New(tPattern, "Set by(""days"") = ##class(OcuRush.Engine.Lots).#MINDAYS").Locate(), "a parameter is not")
    Do $$$AssertNotTrue(##class(%Regex.Matcher).%New(tPattern, "Set by(""threshold"") = rules.slip.threshold If 'tHolds Return 0 Return 1").Locate(), "a season's value, 0 and 1 are not")
    Set tSlots = ..MethodCode("OcuRush.Engine.Composer", "RuleSlots"), tRules = ..MethodCode("OcuRush.Engine.Composer", "Rules")
    Do $$$AssertTrue(($Length(tSlots) > 200) && ($Length(tRules) > 200), "the scan read both methods: " _ $Length(tSlots) _ " and " _ $Length(tRules) _ " characters")
    Do $$$AssertNotTrue(##class(%Regex.Matcher).%New(tPattern, tSlots).Locate(), "RuleSlots types no number")
    Do $$$AssertNotTrue(##class(%Regex.Matcher).%New(tPattern, tRules).Locate(), "Rules types no number")
    Do $$$AssertTrue(tSlots [ "OcuRush.Engine.Lots).#MINDAYS", "the days of good stock are the engine's parameter")
}

/// Wiring of <b>asOf</b> (the real date of a value the product computes from its clock): no entry of <class>OcuRush.Install.KpiDefinitions</class> is marked <b>realClock</b> today, so the date shows on no value of a game, and
/// only a read of the code can tell that the two places that build a value still ask the mark: <method>OcuRush.Engine.Composer.Figures</method> passes each figure through <method>OcuRush.Engine.Composer.Dated</method> with the definitions' list,
/// and the KPI of <method>OcuRush.Engine.State.Kpi</method> is dated from <method>OcuRush.Engine.Composer.ClockMarked</method> of its values path and <method>OcuRush.Engine.Composer.RealDate</method>.
Method TestTheRealClockMarkIsAskedWhereAFigureAndAKpiAreBuilt()
{
    Set tFigures = ..MethodCode("OcuRush.Engine.Composer", "Figures"), tKpi = ..MethodCode("OcuRush.Engine.State", "Kpi")
    Do $$$AssertTrue(($Length(tFigures) > 200) && ($Length(tKpi) > 200), "the scan read both methods: " _ $Length(tFigures) _ " and " _ $Length(tKpi) _ " characters")
    Do $$$AssertTrue(##class(%Regex.Matcher).%New("\.\.Dated\(\s*tFigure\s*,\s*tMarks\s*\)", tFigures).Locate(), "each figure goes through Dated with the marks")
    Do $$$AssertTrue(tFigures [ "OcuRush.Install.KpiDefinitions).List()", "the marks are the definitions' list")
    Do $$$AssertTrue(##class(%Regex.Matcher).%New("ClockMarked\(\s*##class\(OcuRush\.Product\.Issues\)\.KpiValuesPath\(name\)\s*\)", tKpi).Locate(), "the KPI asks the mark of its values path")
    Do $$$AssertTrue(##class(%Regex.Matcher).%New("tKpi\.asOf\s*=\s*##class\(OcuRush\.Engine\.Composer\)\.RealDate\(\)", tKpi).Locate(), "and takes the real date when it is marked")
}

}
