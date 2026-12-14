/// The base of OcuRush's test classes that need scratch folders: <method>NewDir</method> makes
/// one under the instance's manager directory, and every folder a test made is removed after
/// that test. A test that makes <class>OcuRush.Store.CallLog</class> rows calls
/// <method>MarkCallLog</method> first, and the rows made after the mark are removed after that
/// test. A test that changes the weather settings calls <method>KeepWeather</method> first, and the settings are put back after it.
/// A test that writes records through the product's documented data API removes them with
/// <method>DeleteRows</method>. <method>WriteFiles</method> writes files under a scratch folder and
/// <method>Bytes</method> reads one. Abstract, so the test manager does not run it.
Class OcuRush.Test.ScratchCase Extends %UnitTest.TestCase [ Abstract ]
{

/// The path of the product's documented data API, which tests write and delete records through.
Parameter DATAPATH = "/api/SC/scdata/v1/";

/// Scratch folders made by the running test, removed after it.
Property Dirs As %String [ MultiDimensional ];

/// The highest call log row id when <method>MarkCallLog</method> ran; "" when it did not.
Property CallLogMark As %Integer;

/// The weather settings <method>KeepWeather</method> found: the JSON of <b>{mode, url, point}</b>; "" when none were kept.
Property SavedWeather As %String(MAXLEN = "");

/// Keeps the weather settings (<method>OcuRush.Engine.Config.SetWeather</method>'s three values), so that the end of the test puts them back. A test that
/// stores other settings calls it first. A second call in the same test keeps what the first one kept.
Method KeepWeather()
{
    If ..SavedWeather '= "" Return
    Set ..SavedWeather = {"mode": (##class(OcuRush.Engine.Config).WeatherMode()), "url": (##class(OcuRush.Engine.Config).WeatherUrl()), "point": (##class(OcuRush.Engine.Config).WeatherPoint())}.%ToJSON()
}

/// Puts the weather settings back when <method>KeepWeather</method> kept them, removes the temporary files of the forecast stubs
/// (<method>OcuRush.Test.WeatherStub.Clean</method>), the scratch folders the test made and the call log rows made after the mark.
Method OnAfterOneTest(testname As %String) As %Status
{
    If ..SavedWeather '= "" {
        Set tSaved = {}.%FromJSON(..SavedWeather)
        Do ##class(OcuRush.Engine.Config).SetWeather(tSaved.mode, tSaved.url, tSaved.point)
        Set ..SavedWeather = ""
    }
    Do ##class(OcuRush.Test.WeatherStub).Clean()
    Do ..RemoveCallLogRows()
    Set tN = ""
    For {
        Set tN = $Order(i%Dirs(tN))
        Quit:tN=""
        Do ##class(%File).RemoveDirectoryTree(i%Dirs(tN))
    }
    Kill i%Dirs
    Return $$$OK
}

/// Notes the highest call log row id (0 when there is none); <method>CallLogRowsSince</method> and
/// the end of the test use it.
Method MarkCallLog()
{
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT MAX(ID) FROM OcuRush_Store.CallLog")
    Set ..CallLogMark = $Select(tRS.%Next(): +tRS.%GetData(1), 1: 0)
}

/// The ids of the call log rows made after <method>MarkCallLog</method>, in order, as a dynamic array.
Method CallLogRowsSince() As %DynamicArray
{
    Set tIds = []
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM OcuRush_Store.CallLog WHERE ID > ? ORDER BY ID", +..CallLogMark)
    While tRS.%Next() {
        Do tIds.%Push(+tRS.%GetData(1))
    }
    Return tIds
}

/// The product reads the call log holds since <method>MarkCallLog</method>, in order, each <b>GET &lt;api&gt;|&lt;run&gt;|&lt;day&gt;,</b>.
Method ReadsSince() As %String
{
    Set tReads = ""
    Set tIter = ..CallLogRowsSince().%GetIterator()
    While tIter.%GetNext(, .tId) {
        Set tCall = ##class(OcuRush.Store.CallLog).%OpenId(tId)
        Set tReads = tReads _ tCall.Method _ " " _ $Piece($Piece(tCall.Path, "/", *), "?", 1) _ "|" _ tCall.Run _ "|" _ tCall.Day _ ","
    }
    Return tReads
}

/// Deletes the call log rows made after <method>MarkCallLog</method>, then forgets the mark.
Method RemoveCallLogRows()
{
    If ..CallLogMark = "" Return
    Set tIds = ..CallLogRowsSince()
    Set tIter = tIds.%GetIterator()
    While tIter.%GetNext(, .tId) {
        Do ##class(OcuRush.Store.CallLog).%DeleteId(tId)
    }
    Set ..CallLogMark = ""
}

/// Deletes each record of <var>rows</var> through the data API (<parameter>DATAPATH</parameter>), as the service
/// user: <var>rows</var> is a dynamic array of objects with <b>path</b> (the object's data API path) and <b>body</b>
/// (holding the record's <b>uid</b>). A record that is not there is fine.
Method DeleteRows(rows As %DynamicArray)
{
    Set tIter = rows.%GetIterator()
    While tIter.%GetNext(, .tRow) {
        Do ##class(OcuRush.Product.Gateway).Rest("DELETE", ..#DATAPATH _ tRow.path _ "/" _ tRow.body.uid)
    }
}

/// A new empty scratch folder (name with a trailing separator).
Method NewDir() As %String
{
    Set tN = $Increment(i%Dirs)
    Set tDir = ##class(%File).NormalizeDirectory(##class(%File).ManagerDirectory() _ "ocurush-test-" _ $JOB _ "-" _ tN)
    Do ##class(%File).RemoveDirectoryTree(tDir)
    Do ##class(%File).CreateDirectoryChain(tDir)
    Set i%Dirs(tN) = tDir
    Return tDir
}

/// Writes each entry of <var>files</var> (a path relative to <var>dir</var> mapped to its content) under
/// <var>dir</var>: a string as it is, an object or an array as JSON; a <b>null</b> entry writes no file.
Method WriteFiles(dir As %String, files As %DynamicObject)
{
    Set tIter = files.%GetIterator()
    While tIter.%GetNext(.tRel, .tContent, .tType) {
        If tType = "null" Continue
        Set tName = ##class(%File).NormalizeFilename(tRel, dir)
        Do ##class(%File).CreateDirectoryChain(##class(%File).GetDirectory(tName))
        Set tStream = ##class(%Stream.FileCharacter).%New()
        Set tStream.TranslateTable = "UTF8"
        Do $$$AssertStatusOK(tStream.LinkToFile(tName), "linked " _ tRel)
        Do tStream.Write($Select(tType = "string": tContent, 1: tContent.%ToJSON()))
        Do $$$AssertStatusOK(tStream.%Save(), "wrote " _ tRel)
    }
}

/// The content of the file <var>path</var> as bytes in a string, or "" when there is no such file.
ClassMethod Bytes(path As %String) As %String
{
    If '##class(%File).Exists(path) Return ""
    Set tStream = ##class(%Stream.FileBinary).%New()
    Do tStream.LinkToFile(path)
    Return tStream.Read(3000000)
}

XData Names [ MimeType = application/json ]
{
    {"art": "art-ids.json", "season": "season.json"}
}

/// The names of the content files that <method>WriteContent</method> writes, as <b>{art, season}</b>.
ClassMethod ContentNames() As %DynamicObject
{
    Return {}.%FromJSON(##class(%Dictionary.CompiledXData).%OpenId("OcuRush.Test.ScratchCase||Names").Data)
}

/// The content folder of a scratch copy of the active season written to <var>dir</var>: its art id list, its
/// season file with <var>id</var> and the design change <var>quantity</var> (when not "") and <var>prefix</var>
/// (when not ""), and its scenes. The file names come from <method>ContentNames</method>.
Method WriteContent(dir As %String, id As %String, quantity As %Integer = "", prefix As %String = "")
{
    Set tNames = ..ContentNames()
    Do $$$AssertStatusOK(##class(OcuRush.Season.Active).Copy(.tSeason), "the accepted copy is read")
    Do $$$AssertStatusOK(tSeason.%JSONExportToString(.tJSON), "the season is exported")
    Set tObject = {}.%FromJSON(tJSON)
    Do tObject.%Set("id", id)
    If quantity '= "" Do tObject.design.forecasts.%Get(0).%Set("quantity", quantity)
    If prefix '= "" Do tObject.design.%Set("idPrefix", prefix)
    Set tFiles = {}, tArt = []
    Do tFiles.%Set(id _ "/" _ tNames.season, tObject)
    For i = 1:1:tSeason.sceneObjects.Count() {
        Set tScene = tSeason.sceneObjects.GetAt(i)
        Do $$$AssertStatusOK(tScene.%JSONExportToString(.tSceneJSON), "scene " _ tScene.id _ " is exported")
        Do tFiles.%Set(id _ "/scenes/" _ tScene.id _ ".json", {}.%FromJSON(tSceneJSON))
        If '$Data(tSeen(tScene.art)) Do tArt.%Push(tScene.art)
        Set tSeen(tScene.art) = ""
    }
    Do tFiles.%Set(tNames.art, tArt)
    Set tName = ""
    For {
        Set tSample = tSeason.sampleObjects.GetNext(.tName)
        Quit:tName=""
        Do $$$AssertStatusOK(tSample.%JSONExportToString(.tSampleJSON), "the sample " _ tName _ " is exported")
        Do tFiles.%Set("weather/" _ tName _ ".json", {}.%FromJSON(tSampleJSON))
    }
    Do ..WriteFiles(dir, tFiles)
}

/// Calls the class method <var>method</var> of <var>class</var> with <var>args</var> while the
/// current device points at a temporary file; returns the call's status and, in <var>text</var>,
/// what the call wrote to the device (up to 100000 characters).
Method CallText(class As %String, method As %String, Output text As %String, args...) As %Status
{
    Set text = "", tSC = $$$OK
    Set tFile = ##class(%File).TempFilename("txt")
    Set tIO = $IO
    Open tFile:"WS":5
    If '$Test Return $$$ERROR($$$GeneralError, "cannot open the capture file " _ tFile)
    Try {
        Use tFile
        Set tSC = $ClassMethod(class, method, args...)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Use tIO
    Close tFile
    Set tStream = ##class(%Stream.FileCharacter).%New()
    Do tStream.LinkToFile(tFile)
    Set text = tStream.Read(100000)
    Set tStream = ""
    Do ##class(%File).Delete(tFile)
    Return tSC
}

}
