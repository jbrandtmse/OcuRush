/// The one reader of content files (AD-6). <method>Load</method> walks the art id list and a season folder
/// itself, checks every file against the schema classes of <b>OcuRush.Content</b> and the closed vocabularies
/// of <class>OcuRush.Content.Vocabulary</class>, and collects every fault with its file and JSON path, because
/// <b>%JSONImport</b> stops at the first error and gives no path. It returns the loaded copy only when there is
/// no fault. It reads no clock, writes no persistent global and nothing to the current device, and <method>Load</method> changes no
/// file. Content depends on nothing of ours, so this class reads no engine setting: the caller names the folder.
/// <method>Hash</method> gives a season folder's SHA-256 (AD-7), <method>Inputs</method> and <method>FilesHash</method> give the SHA-256 of the
/// content files outside the folder that the season is played with, and <method>WriteReport</method> writes the play-through report into
/// the season folder, so the loader stays the one class that touches content files. Every method but <method>Load</method>,
/// <method>Hash</method>, <method>TreeHash</method>, <method>Inputs</method>, <method>FilesHash</method>, <method>WriteReport</method> and the pure text check <method>HoldsDigit</method> is private, so no other class reads a content file through it.
/// <p>The checks, each fault reported once, in a fixed order:</p>
/// <ol>
/// <li>Files: the season folder and its season file; each listed scene has its file; every file of the scene
/// folder is listed and is a JSON file; nothing else is in the season folder except the play-through report and
/// names that start with a dot; each file holds a JSON object (the art id list, an array of unique kebab-case
/// strings).</li>
/// <li>Shape, read from the compiled schema classes: unknown field, missing required field, wrong JSON type,
/// null, empty required string, string over its maximum length, integer outside its range.</li>
/// <li>Ids: lowercase kebab-case; the season id equals its folder name and a scene id its file name; scene and
/// option ids are unique in the season.</li>
/// <li>Dates are real ISO dates, the days are not empty and strictly ascend after the date of day 0.</li>
/// <li>The id prefix is two to four uppercase letters and not OCR; each designed forecast starts on a real date
/// later than the date of day 0, and so does each designed truck's <b>eta</b> and each designed lot's <b>expires</b>; no late truck is listed twice, and one whose uid is of the
/// form <b>&lt;prefix&gt;-SS-&lt;nnn&gt;</b> numbers a designed truck; late trucks need a slip rule; each day-0 exception names a figure of the vocabulary once
/// (<method>CheckDesignedRows</method>); the slip range of the design names both ends or neither, the least not above the most; the damp-air rule lists at least one part, a scene of the kind
/// <b>humidity</b> needs the damp-air rule, and the damp-air rule needs at least one scene of that kind; a season that lists scenes needs the score rule
/// <b>rules.score</b> (<method>CheckScoreRule</method>).</li>
/// <li>Each scene has two or three options.</li>
/// <li>Vocabulary: event kind, mood and art id are listed; each condition is allowed for the kind, holds the <b>value</b> or the
/// <b>option</b> its vocabulary entry says it takes (and not the other), and an option names an option id of the season
/// (<method>CheckConditionArguments</method>); each verb exists and allows the kind; an effect has exactly its verb's parameters, each valid for its type.</li>
/// <li>Text: a <b>{slot}</b> is a slot of the kind (or of every kind) where the class allows slots, and a brace
/// is a fault where it does not; braces balance; no ASCII digit outside a slot unless the object is marked
/// <b>literal</b>.</li>
/// <li>No day can produce more scenes than <b>maxScenesPerDay</b>, counting one scene per event kind.</li>
/// <li>On each day, each kind that has a scene on that day has one whose only conditions are day conditions. A kind with no scene on a day is not checked: an event of that kind on that day stops its advance (<class>OcuRush.Engine.Advance</class>). The exception is the kind <b>humidity</b> in a designed week (a slip range) with a damp-air rule: it needs a scene whose only conditions are day conditions on every day (<method>CheckDays</method>).</li>
/// <li>Later effects: on the latest day a scene can occur (read from its day conditions alone), each later effect falls due on or before the
/// season's last day (<method>CheckLaterInSeason</method>).</li>
/// <li>Weather: each entry of <b>design.weather</b> is a day of the season, no day has two, each day has one when the list is not
/// empty, and each sample name is kebab-case and has a file <b>weather/&lt;name&gt;.json</b>. That file is read once, checked
/// against the schema classes, and its source, fetch time, coordinates, hourly periods, times and unit are checked
/// (<method>CheckSample</method>). The samples live in <b>weather/</b>, outside the season folder, and so outside
/// <method>Hash</method>.</li>
/// </ol>
Class OcuRush.Content.Loader Extends %RegisteredObject
{

/// The name of a season's main file.
Parameter SEASONFILE = "season.json";

/// The name of the art id list, in the content folder.
Parameter ARTFILE = "art-ids.json";

/// The name of the play-through report a season folder may hold.
Parameter REPORTFILE = "playthrough.json";

/// The folder of a season's scene files.
Parameter SCENEDIR = "scenes";

/// The folder of the recorded weather samples, in the content folder.
Parameter WEATHERDIR = "weather";

/// The start of the address of a weather sample's source.
Parameter WEATHERHOST = "https://api.weather.gov/";

/// The unit of a weather sample's humidity values.
Parameter WEATHERUNIT = "wmoUnit:percent";

/// The fewest hourly periods a weather sample holds.
Parameter SAMPLEHOURS = 24;

/// The package of the schema classes.
Parameter SCHEMA = "OcuRush.Content.";

/// The content folder, with its trailing separator.
Property Dir As %String;

/// The id of the season being loaded.
Property SeasonId As %String;

/// The faults found so far, as a dynamic array of objects with <b>file</b>, <b>path</b> and <b>message</b>.
Property Faults As %DynamicArray;

/// The vocabulary.
Property Vocab As %DynamicObject;

/// The art ids as a dynamic array, or "" when the list could not be read.
Property ArtIds As %DynamicArray;

/// The parsed season file, or "" when it could not be read.
Property SeasonObj As %DynamicObject;

/// The relative name of the season file.
Property SeasonRel As %String;

/// The scenes that parsed, in the season's declared order: objects with <b>id</b>, <b>file</b> and <b>obj</b>.
Property Parsed As %DynamicArray;

/// The weather samples that parsed, each once, in the order the design first names them: objects with <b>name</b>, <b>file</b>
/// and <b>obj</b>.
Property Samples As %DynamicArray;

/// The faults seen, by file, path and message, so that none is reported twice.
Property Seen As %String [ MultiDimensional ];

/// The schema of each class that was walked: the number of its properties, and each as a $List of JSON name,
/// type, collection, required, maximum length, minimum and maximum value.
Property Schema As %String [ MultiDimensional ];

/// The property number of each JSON field name of each walked class.
Property SchemaIdx As %String [ MultiDimensional ];

/// The option ids met so far.
Property OptionIds As %String [ MultiDimensional ];

/// Loads the season <var>seasonId</var> from the content folder <var>contentDir</var> (the folder that holds
/// <b>art-ids.json</b> and the season folders). With no fault it returns <b>$$$OK</b>, <var>season</var> is the
/// loaded <class>OcuRush.Content.Season</class> with its scenes in <b>sceneObjects</b>, and <var>faults</var> is an
/// empty array. With any fault it returns an error status, <var>season</var> is empty and <var>faults</var> lists
/// every fault as an object with <b>file</b> (relative to <var>contentDir</var>, with <b>/</b> separators),
/// <b>path</b> (a JSON path from <b>$</b> with 0-based indexes) and <b>message</b> (plain words).
ClassMethod Load(contentDir As %String, seasonId As %String, Output season, Output faults As %DynamicArray) As %Status
{
    Set season = "", tSeason = ""
    Set tLoader = ..%New()
    Set tLoader.Dir = ##class(%File).NormalizeDirectory(contentDir)
    Set tLoader.SeasonId = seasonId
    Try {
        Do tLoader.Run()
        If 'tLoader.Faults.%Size() Do tLoader.Import(.tSeason)
    } Catch tEx {
        Set tSeason = ""
        Do tLoader.Fault(seasonId _ "/" _ ..#SEASONFILE, "$", ..StatusText(tEx.AsStatus()))
    }
    Set faults = tLoader.Faults
    If faults.%Size() {
        Return $$$ERROR($$$GeneralError, "The season " _ seasonId _ " was not accepted: " _ faults.%Size() _ $Select(faults.%Size() = 1: " fault", 1: " faults") _ ".")
    }
    Set season = tSeason
    Return $$$OK
}

/// The SHA-256 of the season folder <var>seasonId</var> of the content folder <var>contentDir</var> (AD-7), as 64 lowercase hex
/// digits in <var>hash</var>: <method>TreeHash</method> of the season folder, leaving out the report <b>playthrough.json</b> of its top level
/// (<parameter>REPORTFILE</parameter>). <b>ci/season-hash.sh</b> gives the same value on the host. An error status, and <var>hash</var> "",
/// when the season folder is missing or a file cannot be read.
ClassMethod Hash(contentDir As %String, seasonId As %String, Output hash As %String) As %Status
{
    Set hash = ""
    Set tDir = ##class(%File).NormalizeDirectory(contentDir)
    If '..IsKebab(seasonId) || '##class(%File).DirectoryExists(tDir _ seasonId) {
        Return $$$ERROR($$$GeneralError, "There is no season folder " _ seasonId _ " to hash.")
    }
    Return ..TreeHash(tDir _ seasonId, ..#REPORTFILE, .hash)
}

/// The SHA-256 of the folder <var>dir</var> as 64 lowercase hex digits in <var>hash</var>: the hash of the text made of one line
/// <b>&lt;sha256 of the file's bytes&gt;  &lt;path&gt;</b> and a line feed for every regular file under the folder, except the entry of the folder's top
/// level named <var>skip</var> ("" skips none) and every path that has a segment starting with a dot. A path is relative to the folder, written with <b>/</b>,
/// and the lines are in byte order of the path (the format of <b>sha256sum</b>, so <b>ci/season-hash.sh</b> gives the same value on the host). An error status,
/// and <var>hash</var> "", when the folder is missing or a file cannot be read.
ClassMethod TreeHash(dir As %String, skip As %String, Output hash As %String) As %Status
{
    Set hash = ""
    Set tDir = ##class(%File).NormalizeDirectory(dir)
    If '##class(%File).DirectoryExists(tDir) {
        Return $$$ERROR($$$GeneralError, "There is no folder " _ dir _ " to hash.")
    }
    Try {
        Kill tFiles
        Do ..Tree(tDir, "", skip, .tFiles)
        Do ..ManifestHash(.tFiles, .hash)
    } Catch tEx {
        Set hash = ""
        Return tEx.AsStatus()
    }
    Return $$$OK
}

/// The paths, relative to the content folder, of the files outside the season folder that <var>season</var> is played with, as a dynamic array of
/// strings: the art id list <b>art-ids.json</b>, then <b>weather/&lt;name&gt;.json</b> for each distinct sample <b>design.weather</b> names, in the order first named.
/// Pure: it reads no file.
ClassMethod Inputs(season As OcuRush.Content.Season) As %DynamicArray
{
    Set tPaths = [], tName = ""
    Do tPaths.%Push(..#ARTFILE)
    For i = 1:1:season.design.weather.Count() {
        Set tName = season.design.weather.GetAt(i).sample
        If $Data(tSeen(tName)) Continue
        Set tSeen(tName) = ""
        Do tPaths.%Push(..SampleRel(tName))
    }
    Return tPaths
}

/// The SHA-256 of the files <var>files</var> (a dynamic array of paths relative to the content folder <var>contentDir</var>, as <method>Inputs</method> gives them)
/// as 64 lowercase hex digits in <var>hash</var>: the manifest hash of <method>TreeHash</method> (one line <b>&lt;sha256&gt;  &lt;path&gt;</b> per file, in byte order of
/// the path), so <b>ci/season-hash.sh --inputs</b> gives the same value on the host. An error status naming the first file that is missing or cannot be read, and
/// <var>hash</var> "".
ClassMethod FilesHash(contentDir As %String, files As %DynamicArray, Output hash As %String) As %Status
{
    Set hash = ""
    Set tDir = ##class(%File).NormalizeDirectory(contentDir)
    Try {
        Kill tFiles
        For i = 0:1:files.%Size() - 1 {
            Set tPath = files.%Get(i)
            Set tName = ##class(%File).NormalizeFilename(tPath, tDir)
            If '##class(%File).Exists(tName) {
                $$$ThrowStatus($$$ERROR($$$GeneralError, "The input file " _ tPath _ " is missing."))
            }
            Set tFiles("p" _ tPath) = ..FileHex(tName, tPath)
        }
        Do ..ManifestHash(.tFiles, .hash)
    } Catch tEx {
        Set hash = ""
        Return tEx.AsStatus()
    }
    Return $$$OK
}

/// The hex SHA-256 of the bytes of the file <var>name</var>; an exception that names <var>path</var> and the reason when it cannot be read.
ClassMethod FileHex(name As %String, path As %String) As %String [ Private ]
{
    Set tStream = ##class(%Stream.FileBinary).%New()
    Set tSC = tStream.LinkToFile(name)
    If $$$ISOK(tSC) Set tRaw = $System.Encryption.SHAHashStream(256, tStream, .tSC)
    If $$$ISERR(tSC) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The file " _ path _ " cannot be read: " _ ..StatusText(tSC)))
    }
    Return ..Hex(tRaw)
}

/// The hex SHA-256 in <var>hash</var> of the manifest of <var>files</var>, each subscripted by <b>p</b> and its path and holding the hex SHA-256 of the file: one line
/// <b>&lt;hex&gt;  &lt;path&gt;</b> and a line feed in the order of the subscripts.
ClassMethod ManifestHash(ByRef files, Output hash As %String) [ Private ]
{
    Set tManifest = "", tKey = ""
    For {
        Set tKey = $Order(files(tKey), 1, tHex)
        Quit:tKey=""
        Set tManifest = tManifest _ tHex _ "  " _ $Extract(tKey, 2, *) _ $Char(10)
    }
    Set hash = ..Hex($System.Encryption.SHAHash(256, $ZConvert(tManifest, "O", "UTF8")))
}

/// Writes <var>report</var> (a dynamic object) as indented UTF-8 JSON with line feeds to <b>playthrough.json</b> in the season folder
/// <var>seasonId</var> of <var>contentDir</var>, replacing the file that is there. An error status when the season folder is missing or
/// the file cannot be written.
ClassMethod WriteReport(contentDir As %String, seasonId As %String, report As %DynamicObject) As %Status
{
    Set tDir = ##class(%File).NormalizeDirectory(contentDir)
    If '..IsKebab(seasonId) || '##class(%File).DirectoryExists(tDir _ seasonId) {
        Return $$$ERROR($$$GeneralError, "There is no season folder " _ seasonId _ " to write the report to.")
    }
    Set tName = ##class(%File).NormalizeFilename(seasonId _ "/" _ ..#REPORTFILE, tDir)
    Try {
        Set tFormatter = ##class(%JSON.Formatter).%New()
        Set tFormatter.LineTerminator = $Char(10)
        $$$ThrowOnError(tFormatter.FormatToString(report.%ToJSON(), .tText))
        If ##class(%File).Exists(tName) $$$ThrowOnError($Select(##class(%File).Delete(tName): $$$OK, 1: $$$ERROR($$$GeneralError, "The old report " _ tName _ " could not be removed.")))
        Set tStream = ##class(%Stream.FileCharacter).%New()
        Set tStream.TranslateTable = "UTF8"
        $$$ThrowOnError(tStream.LinkToFile(tName))
        $$$ThrowOnError(tStream.Write(tText _ $Char(10)))
        $$$ThrowOnError(tStream.%Save())
    } Catch tEx {
        Return tEx.AsStatus()
    }
    Return $$$OK
}

/// Collects the files of the folder <var>root</var> plus <var>prefix</var> and below it into <var>files</var>, subscripted by <b>p</b>
/// and the file's path relative to <var>root</var> (<var>prefix</var> is that path of the folder being read, "" or ending in <b>/</b>), each holding the
/// hex SHA-256 of the file's bytes. Names that start with a dot and the top-level entry named <var>skip</var> are left out.
ClassMethod Tree(root As %String, prefix As %String, skip As %String, ByRef files) [ Private ]
{
    Do ..Entries(##class(%File).NormalizeDirectory(prefix, root), .tEntries)
    For i = 1:1:tEntries {
        Set tName = $List(tEntries(i), 1), tType = $List(tEntries(i), 2)
        If $Extract(tName) = "." Continue
        If (prefix = "") && (skip '= "") && (tName = skip) Continue
        If tType = "D" {
            Do ..Tree(root, prefix _ tName _ "/", skip, .files)
            Continue
        }
        Set files("p" _ prefix _ tName) = ..FileHex(##class(%File).NormalizeFilename(prefix _ tName, root), prefix _ tName)
    }
}

/// The lowercase hex text of the bytes of <var>raw</var>.
ClassMethod Hex(raw As %String) As %String [ Private ]
{
    Set tHex = ""
    For i = 1:1:$Length(raw) {
        Set tHex = tHex _ $ZConvert($Extract("0" _ $ZHex($Ascii(raw, i)), *-1, *), "L")
    }
    Return tHex
}

Method %OnNew() As %Status
{
    Set ..Faults = [], ..Parsed = [], ..Samples = [], ..ArtIds = "", ..SeasonObj = "", ..Vocab = ##class(OcuRush.Content.Vocabulary).Get()
    Return $$$OK
}

/// Reads and checks everything, collecting the faults.
Method Run() [ Private ]
{
    Set tSeasonId = ..SeasonId
    Set ..SeasonRel = tSeasonId _ "/" _ ..#SEASONFILE
    If '..IsKebab(tSeasonId) || '##class(%File).DirectoryExists(..Dir _ tSeasonId) || '##class(%File).Exists(..FullName(..SeasonRel)) {
        Do ..Fault(..SeasonRel, "$", "There is no season folder with a season file for this id.")
        Return
    }
    Do ..ReadArtIds()
    Set tSeason = ..ReadObject(..SeasonRel)
    If tSeason = "" Return
    Set ..SeasonObj = tSeason
    Do ..WalkObject(tSeason, ..#SCHEMA _ "Season", ..SeasonRel, "$")
    Do ..CheckSeason(tSeason)
    Kill tListed
    Set tScenes = tSeason.%Get("scenes")
    If tSeason.%GetTypeOf("scenes") = "array" {
        Set tIter = tScenes.%GetIterator()
        While tIter.%GetNext(.tIndex, .tId, .tType) {
            If (tType '= "string") || (tId = "") || $Data(tListed(tId)) Continue
            Set tListed(tId) = ""
            If '..IsKebab(tId) Continue
            Set tRel = ..SceneRel(tId)
            If '##class(%File).Exists(..FullName(tRel)) {
                Do ..Fault(..SeasonRel, "$.scenes[" _ tIndex _ "]", "The scene " _ tId _ " has no file " _ ..#SCENEDIR _ "/" _ tId _ ".json.")
                Continue
            }
            Set tScene = ..ReadObject(tRel)
            If tScene = "" Continue
            Do ..WalkObject(tScene, ..#SCHEMA _ "Scene", tRel, "$")
            Do ..CheckScene(tScene, tRel, tId)
            Do ..Parsed.%Push({"id": (tId), "file": (tRel), "obj": (tScene)})
        }
    }
    Do ..CheckConditionArguments()
    Do ..CheckDampScenes(tSeason)
    Do ..CheckScoreRule(tSeason)
    Do ..ReadSamples(tSeason)
    Do ..CheckFolder(.tListed)
    Do ..CheckDays(tSeason)
    Do ..CheckLaterInSeason(tSeason)
}

/// What each condition of each read scene holds besides its name (run once every scene is read, so that an option id of a later scene is known): a
/// condition that takes an option holds <b>option</b>, an id of an option of the season, and no <b>value</b>; every other condition holds a <b>value</b> and no
/// <b>option</b>. A condition the vocabulary does not list is left to <method>CheckScene</method>.
Method CheckConditionArguments() [ Private ]
{
    Set tIter = ..Parsed.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tWhenIter = ..Arr(..Obj(tEntry.obj, "on"), "when").%GetIterator()
        While tWhenIter.%GetNext(.tIndex, .tCondition, .tType) {
            If tType '= "object" Continue
            Set tName = ..Str(tCondition, "condition")
            If (tName = "") || (..Vocab.conditions.%GetTypeOf(tName) '= "object") Continue
            Set tPath = "$.on.when[" _ tIndex _ "]"
            If ..Vocab.conditions.%Get(tName).%Get("takes", "value") = "option" {
                If tCondition.%IsDefined("value") Do ..Fault(tEntry.file, tPath _ ".value", "The condition " _ tName _ " takes an option, not a value.")
                If 'tCondition.%IsDefined("option") || ((tCondition.%GetTypeOf("option") = "string") && (tCondition.%Get("option") = "")) {
                    Do ..Fault(tEntry.file, tPath _ ".option", "The condition " _ tName _ " needs an option.")
                } ElseIf tCondition.%GetTypeOf("option") = "string" {
                    Set tOption = tCondition.%Get("option")
                    If '$Data(i%OptionIds(tOption)) Do ..Fault(tEntry.file, tPath _ ".option", "The option " _ tOption _ " is not an option of this season.")
                }
            } Else {
                If tCondition.%IsDefined("option") Do ..Fault(tEntry.file, tPath _ ".option", "The condition " _ tName _ " takes a value, not an option.")
                If 'tCondition.%IsDefined("value") Do ..Fault(tEntry.file, tPath _ ".value", "The condition " _ tName _ " needs a value.")
            }
        }
    }
}

/// A damp-air rule needs at least one read scene of the kind <b>humidity</b>, so that a damp day always has a scene to match.
Method CheckDampScenes(season As %DynamicObject) [ Private ]
{
    If '$IsObject(..Obj(..Obj(season, "rules"), "humidity")) Return
    If ..AnyHumiditySceneRead() Return
    Do ..Fault(..SeasonRel, "$.rules.humidity", "A damp-air rule in $.rules.humidity needs at least one humidity scene.")
}

/// A season that lists at least one scene needs the score rule in <b>$.rules.score</b>, which the board and the result count up from (Story 3.4b); a season with no scene needs none.
/// The range of its <b>start</b> is the schema's own check.
Method CheckScoreRule(season As %DynamicObject) [ Private ]
{
    If (season.%GetTypeOf("scenes") '= "array") || 'season.scenes.%Size() Return
    If $IsObject(..Obj(..Obj(season, "rules"), "score")) Return
    Do ..Fault(..SeasonRel, "$.rules.score", "A season with scenes needs a score rule in $.rules.score.")
}

/// Imports the accepted files into the schema classes; an import error is a fault at <b>$</b> of its file.
/// <var>season</var> returns the season, or "" when a fault was found.
Method Import(Output season) [ Private ]
{
    Set season = ""
    Set tSeason = ##class(OcuRush.Content.Season).%New()
    Set tSC = tSeason.%JSONImport(..SeasonObj)
    If $$$ISERR(tSC) Do ..Fault(..SeasonRel, "$", ..StatusText(tSC))
    Set tIter = ..Parsed.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tScene = ##class(OcuRush.Content.Scene).%New()
        Set tSC = tScene.%JSONImport(tEntry.obj)
        If $$$ISERR(tSC) {
            Do ..Fault(tEntry.file, "$", ..StatusText(tSC))
            Continue
        }
        Do tSeason.sceneObjects.Insert(tScene)
    }
    Set tIter = ..Samples.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tSample = ##class(OcuRush.Content.WeatherSample).%New()
        Set tSC = tSample.%JSONImport(tEntry.obj)
        If $$$ISERR(tSC) {
            Do ..Fault(tEntry.file, "$", ..StatusText(tSC))
            Continue
        }
        Do tSeason.sampleObjects.SetAt(tSample, tEntry.name)
    }
    If '..Faults.%Size() Set season = tSeason
}

/// Records a fault unless the same one is already recorded.
Method Fault(file As %String, path As %String, message As %String) [ Private ]
{
    If $Data(i%Seen(file, path, message)) Return
    Set i%Seen(file, path, message) = ""
    Do ..Faults.%Push({"file": (file), "path": (path), "message": (message)})
}

/// The path of the file <var>rel</var> (relative to the content folder).
Method FullName(rel As %String) As %String [ Private ]
{
    Return ##class(%File).NormalizeFilename(rel, ..Dir)
}

/// The relative name of the scene file of the scene <var>id</var>.
Method SceneRel(id As %String) As %String [ Private ]
{
    Return ..SeasonId _ "/" _ ..#SCENEDIR _ "/" _ id _ ".json"
}

/// 1 when <var>text</var> is a lowercase kebab-case id, else 0.
ClassMethod IsKebab(text As %String) As %Boolean [ Private ]
{
    Return $Match(text, "[a-z][a-z0-9]*(-[a-z0-9]+)*")
}

/// The error text of <var>status</var> without its <b>ERROR #n:</b> prefix.
ClassMethod StatusText(status As %Status) As %String [ Private ]
{
    Set tText = $System.Status.GetErrorText(status)
    If $Match(tText, "(?s)ERROR #\d+: .*") Set tText = $Piece(tText, ": ", 2, *)
    Return tText
}

/// The string at <var>key</var> of the dynamic object <var>obj</var>, or "" when there is none or it is not a string.
ClassMethod Str(obj, key As %String) As %String [ Private ]
{
    If $IsObject(obj) && (obj.%GetTypeOf(key) = "string") Return obj.%Get(key)
    Return ""
}

/// The object at <var>key</var> of <var>obj</var>, or "" when there is none or it is not an object.
ClassMethod Obj(obj, key As %String) As %DynamicObject [ Private ]
{
    If $IsObject(obj) && (obj.%GetTypeOf(key) = "object") Return obj.%Get(key)
    Return ""
}

/// The array at <var>key</var> of <var>obj</var>, or an empty array when there is none or it is not an array.
ClassMethod Arr(obj, key As %String) As %DynamicArray [ Private ]
{
    If $IsObject(obj) && (obj.%GetTypeOf(key) = "array") Return obj.%Get(key)
    Return []
}

/// 1 when the dynamic array <var>list</var> holds the string <var>value</var>, else 0.
ClassMethod InList(list As %DynamicArray, value As %String) As %Boolean [ Private ]
{
    Set tIter = list.%GetIterator()
    While tIter.%GetNext(, .tItem) {
        If tItem = value Return 1
    }
    Return 0
}

/// 1 when <var>value</var> is a number with no fractional part, else 0.
ClassMethod IsInteger(value) As %Boolean [ Private ]
{
    Return $IsValidNum(value) && (value = (value \ 1))
}

/// The horolog date of the ISO date <var>text</var>, or -1 when it is not a real date written YYYY-MM-DD.
ClassMethod DateH(text As %String) As %Integer [ Private ]
{
    If '$Match(text, "\d{4}-\d{2}-\d{2}") Return -1
    Return $ZDateH(text, 3, , , , , , , -1)
}

/// Reads the JSON file <var>rel</var> (relative to the content folder, UTF-8). <var>ok</var> is 1 with the value
/// when it parsed; otherwise a fault is recorded and the value is "".
Method ReadJSON(rel As %String, Output ok As %Boolean) As %DynamicAbstractObject [ Private ]
{
    Set ok = 0, tValue = ""
    Set tName = ..FullName(rel)
    If '##class(%File).Exists(tName) {
        Do ..Fault(rel, "$", "The file does not exist.")
        Return ""
    }
    Set tStream = ##class(%Stream.FileCharacter).%New()
    Set tStream.TranslateTable = "UTF8"
    Set tSC = tStream.LinkToFile(tName)
    If $$$ISOK(tSC) {
        Try {
            Set tValue = {}.%FromJSON(tStream), ok = 1
        } Catch tEx {
            Set tSC = tEx.AsStatus()
        }
    }
    If 'ok {
        Do ..Fault(rel, "$", "The file cannot be read as JSON: " _ ..StatusText(tSC))
        Return ""
    }
    Return tValue
}

/// Reads the JSON file <var>rel</var> that must hold an object; "" with a fault recorded when it does not.
Method ReadObject(rel As %String) As %DynamicObject [ Private ]
{
    Set tValue = ..ReadJSON(rel, .tOk)
    If 'tOk Return ""
    If '$IsObject(tValue) || 'tValue.%IsA("%Library.DynamicObject") {
        Do ..Fault(rel, "$", "The file must hold a JSON object.")
        Return ""
    }
    Return tValue
}

/// Reads the art id list: <b>ArtIds</b> holds its valid ids, or "" when the file cannot be used.
Method ReadArtIds() [ Private ]
{
    Set tValue = ..ReadJSON(..#ARTFILE, .tOk)
    If 'tOk Return
    If '$IsObject(tValue) || 'tValue.%IsA("%Library.DynamicArray") {
        Do ..Fault(..#ARTFILE, "$", "The file must hold a JSON array of art ids.")
        Return
    }
    Set ..ArtIds = []
    Set tIter = tValue.%GetIterator()
    While tIter.%GetNext(.tIndex, .tId, .tType) {
        If (tType '= "string") || '..IsKebab(tId) {
            Do ..Fault(..#ARTFILE, "$[" _ tIndex _ "]", "An art id must be a lowercase kebab-case string.")
        } ElseIf ..InList(..ArtIds, tId) {
            Do ..Fault(..#ARTFILE, "$[" _ tIndex _ "]", "The art id " _ tId _ " is listed twice.")
        } Else {
            Do ..ArtIds.%Push(tId)
        }
    }
}

/// The schema of <var>class</var>, read once from the compiled class: its properties that the JSON adaptor reads.
Method LoadSchema(class As %String) [ Private ]
{
    If $Data(i%Schema(class)) Return
    Set tDef = ##class(%Dictionary.CompiledClass).%OpenId(class)
    Set tN = 0
    For i = 1:1:tDef.Properties.Count() {
        Set tProp = tDef.Properties.GetAt(i)
        If $Extract(tProp.Name) = "%" Continue
        Set tInclude = $ZConvert(tProp.Parameters.GetAt("%JSONINCLUDE"), "U")
        If (tInclude = "NONE") || (tInclude = "OUTPUTONLY") Continue
        Set tName = tProp.Parameters.GetAt("%JSONFIELDNAME")
        If tName = "" Set tName = tProp.Name
        Set tN = tN + 1
        Set i%Schema(class, tN) = $ListBuild(tName, tProp.Type, tProp.Collection, +tProp.Required, tProp.Parameters.GetAt("MAXLEN"), tProp.Parameters.GetAt("MINVAL"), tProp.Parameters.GetAt("MAXVAL"))
        Set i%SchemaIdx(class, tName) = tN
    }
    Set i%Schema(class) = tN
}

/// 1 when the class <var>class</var> has a JSON field <var>name</var>.
Method HasField(class As %String, name As %String) As %Boolean [ Private ]
{
    Do ..LoadSchema(class)
    Return (name '= "") && $Data(i%SchemaIdx(class, name))
}

/// Checks the dynamic object <var>obj</var> at <var>path</var> of <var>file</var> against the schema class
/// <var>class</var>: unknown fields, then each field present, then missing required fields.
Method WalkObject(obj As %DynamicObject, class As %String, file As %String, path As %String) [ Private ]
{
    Do ..LoadSchema(class)
    Set tIter = obj.%GetIterator()
    While tIter.%GetNext(.tKey, .tValue, .tType) {
        If '..HasField(class, tKey) {
            Do ..Fault(file, path _ "." _ tKey, "The field " _ tKey _ " is not part of the schema.")
            Continue
        }
        Do ..WalkField(i%Schema(class, i%SchemaIdx(class, tKey)), tValue, tType, file, path _ "." _ tKey)
    }
    For i = 1:1:i%Schema(class) {
        Set tInfo = i%Schema(class, i)
        If $List(tInfo, 4) && 'obj.%IsDefined($List(tInfo, 1)) {
            Do ..Fault(file, path _ "." _ $List(tInfo, 1), "The required field " _ $List(tInfo, 1) _ " is missing.")
        }
    }
}

/// Checks one field of the schema (<var>info</var>, as <method>LoadSchema</method> stores it) holding
/// <var>value</var> of the JSON type <var>type</var>: a list as an array of its elements.
Method WalkField(info As %List, value, type As %String, file As %String, path As %String) [ Private ]
{
    If type = "null" {
        Do ..Fault(file, path, "The value must not be null.")
        Return
    }
    If $List(info, 3) = "list" {
        If type '= "array" {
            Do ..Fault(file, path, "The value must be a JSON array.")
            Return
        }
        Set tIter = value.%GetIterator()
        While tIter.%GetNext(.tIndex, .tElement, .tElementType) {
            Do ..WalkValue(info, tElement, tElementType, file, path _ "[" _ tIndex _ "]", 0)
        }
        Return
    }
    Do ..WalkValue(info, value, type, file, path, 1)
}

/// Checks one value against the type of <var>info</var>. <var>single</var> is 1 for a field that is not a list
/// element, where an empty required string is a fault.
Method WalkValue(info As %List, value, type As %String, file As %String, path As %String, single As %Boolean) [ Private ]
{
    Set tType = $List(info, 2)
    If type = "null" {
        Do ..Fault(file, path, "The value must not be null.")
        Return
    }
    If $Extract(tType, 1, $Length(..#SCHEMA)) = ..#SCHEMA {
        If type '= "object" {
            Do ..Fault(file, path, "The value must be a JSON object.")
            Return
        }
        Do ..WalkObject(value, tType, file, path)
    } ElseIf tType = "%Library.Integer" {
        If (type '= "number") || '..IsInteger(value) {
            Do ..Fault(file, path, "The value must be an integer.")
            Return
        }
        If ($List(info, 6) '= "") && (value < $List(info, 6)) Do ..Fault(file, path, "The value must be at least " _ $List(info, 6) _ ".")
        If ($List(info, 7) '= "") && (value > $List(info, 7)) Do ..Fault(file, path, "The value must be at most " _ $List(info, 7) _ ".")
    } ElseIf tType = "%Library.Boolean" {
        If type '= "boolean" Do ..Fault(file, path, "The value must be true or false.")
    } Else {
        If type '= "string" {
            Do ..Fault(file, path, "The value must be a string.")
            Return
        }
        If single && $List(info, 4) && (value = "") {
            Do ..Fault(file, path, "The value must not be empty.")
        } ElseIf ($List(info, 5) '= "") && ($Length(value) > $List(info, 5)) {
            Do ..Fault(file, path, "The text is longer than " _ $List(info, 5) _ " characters.")
        }
    }
}

/// The checks of the season file that read its values: ids, dates, the id prefix and the text of the season and
/// its days.
Method CheckSeason(season As %DynamicObject) [ Private ]
{
    Set tFile = ..SeasonRel
    Set tId = ..Str(season, "id")
    If tId '= "" {
        If '..IsKebab(tId) {
            Do ..Fault(tFile, "$.id", "The id must be lowercase kebab-case.")
        } ElseIf tId '= ..SeasonId {
            Do ..Fault(tFile, "$.id", "The id must equal the folder name " _ ..SeasonId _ ".")
        }
    }
    Set tIter = ..Arr(season, "scenes").%GetIterator()
    While tIter.%GetNext(.tIndex, .tScene, .tType) {
        If tType '= "string" Continue
        If tScene = "" {
            Do ..Fault(tFile, "$.scenes[" _ tIndex _ "]", "A scene id must not be empty.")
            Continue
        }
        If '..IsKebab(tScene) {
            Do ..Fault(tFile, "$.scenes[" _ tIndex _ "]", "A scene id must be lowercase kebab-case.")
        } ElseIf $Data(tSeen(tScene)) {
            Do ..Fault(tFile, "$.scenes[" _ tIndex _ "]", "The scene " _ tScene _ " is listed twice.")
        }
        Set tSeen(tScene) = ""
    }
    Set tPrevious = ""
    Set tZero = ..Str(season, "dayZero")
    If tZero '= "" {
        Set tPrevious = ..DateH(tZero)
        If tPrevious < 0 {
            Do ..Fault(tFile, "$.dayZero", "The date must be a real date written YYYY-MM-DD.")
            Set tPrevious = ""
        }
    }
    If (season.%GetTypeOf("days") = "array") && ('season.days.%Size()) {
        Do ..Fault(tFile, "$.days", "The season needs at least one day.")
    }
    Set tIter = ..Arr(season, "days").%GetIterator()
    While tIter.%GetNext(.tIndex, .tDay, .tType) {
        If tType '= "object" Continue
        Set tDate = ..Str(tDay, "date")
        If tDate '= "" {
            Set tH = ..DateH(tDate)
            If tH < 0 {
                Do ..Fault(tFile, "$.days[" _ tIndex _ "].date", "The date must be a real date written YYYY-MM-DD.")
            } ElseIf (tPrevious '= "") && (tH <= tPrevious) {
                Do ..Fault(tFile, "$.days[" _ tIndex _ "].date", "The date must be later than the date before it.")
            } Else {
                Set tPrevious = tH
            }
        }
        Do ..CheckText(tDay, ..#SCHEMA _ "Day", tFile, "$.days[" _ tIndex _ "]", "")
    }
    Set tPrefix = ..Str(..Obj(season, "design"), "idPrefix")
    If tPrefix '= "" {
        If '$Match(tPrefix, "[A-Z]{2,4}") {
            Do ..Fault(tFile, "$.design.idPrefix", "The id prefix must be two to four uppercase letters.")
            Set tPrefix = ""
        } ElseIf tPrefix = "OCR" {
            Do ..Fault(tFile, "$.design.idPrefix", "The id prefix must not be OCR: game rows own that prefix.")
        }
    }
    Set tZeroH = $Select(tZero '= "": ..DateH(tZero), 1: -1)
    Set tIter = ..Arr(..Obj(season, "design"), "forecasts").%GetIterator()
    While tIter.%GetNext(.tIndex, .tForecast, .tType) {
        If tType '= "object" Continue
        Set tStart = ..Str(tForecast, "start")
        If tStart = "" Continue
        Set tH = ..DateH(tStart)
        If tH < 0 {
            Do ..Fault(tFile, "$.design.forecasts[" _ tIndex _ "].start", "The date must be a real date written YYYY-MM-DD.")
        } ElseIf (tZeroH >= 0) && (tH <= tZeroH) {
            Do ..Fault(tFile, "$.design.forecasts[" _ tIndex _ "].start", "The date must be later than day 0, " _ tZero _ ".")
        }
    }
    Do ..CheckDesignedRows(season, tPrefix, tZero, tZeroH)
    Set tLate = ..Arr(..Obj(season, "design"), "lateTrucks")
    If (tLate.%Size() > 0) && ('$IsObject(..Obj(..Obj(season, "rules"), "slip"))) {
        Do ..Fault(tFile, "$.design.lateTrucks", "Late trucks need a slip rule in $.rules.slip.")
    }
    Set tDamp = ..Obj(..Obj(season, "rules"), "humidity")
    If $IsObject(tDamp) && (tDamp.%GetTypeOf("items") = "array") && ('tDamp.items.%Size()) {
        Do ..Fault(tFile, "$.rules.humidity.items", "The damp-air rule needs at least one part in $.rules.humidity.items.")
    }
    Set tIter = tLate.%GetIterator()
    While tIter.%GetNext(.tIndex, .tTruck, .tType) {
        If tType '= "object" Continue
        Set tShipment = ..Str(tTruck, "shipment")
        If tShipment = "" Continue
        If $Data(tSeenTruck(tShipment)) {
            Do ..Fault(tFile, "$.design.lateTrucks[" _ tIndex _ "].shipment", "The shipment " _ tShipment _ " is listed twice.")
        }
        Set tSeenTruck(tShipment) = ""
        If (tPrefix '= "") && $Match(tShipment, tPrefix _ "-SS-[0-9]{3,}") && '..IsDesignedTruck(tShipment, tPrefix, ..Arr(..Obj(season, "design"), "trucks").%Size()) {
            Do ..Fault(tFile, "$.design.lateTrucks[" _ tIndex _ "].shipment", "The shipment " _ tShipment _ " is not one of the " _ ..Arr(..Obj(season, "design"), "trucks").%Size() _ " trucks of $.design.trucks, which are numbered " _ tPrefix _ "-SS-001 onward.")
        }
    }
    Do ..CheckWeather(season)
    Do ..CheckText(season, ..#SCHEMA _ "Season", tFile, "$", "")
}

/// The checks of the rows the design adds and of the figures it changes, which read the season's values: each truck's <b>eta</b> and each lot's <b>expires</b>
/// is a real date later than day 0 (<var>zero</var>, with the horolog date <var>zeroH</var>, or -1 when it is not a real date); each exception names a figure of the vocabulary's
/// <b>figures</b>, once, and its reason passes the narrative text checks; the slip range names both its ends or neither, and its least is not above its most.
/// <var>prefix</var> is the design's id prefix, "" when it has none.
Method CheckDesignedRows(season As %DynamicObject, prefix As %String, zero As %String, zeroH As %Integer) [ Private ]
{
    Set tFile = ..SeasonRel, tDesign = ..Obj(season, "design")
    For tRow = $ListBuild("trucks", "eta"), $ListBuild("lots", "expires") {
        Set tIter = ..Arr(tDesign, $List(tRow, 1)).%GetIterator()
        While tIter.%GetNext(.tIndex, .tEntry, .tType) {
            If tType '= "object" Continue
            Set tDate = ..Str(tEntry, $List(tRow, 2))
            If tDate = "" Continue
            Set tPath = "$.design." _ $List(tRow, 1) _ "[" _ tIndex _ "]." _ $List(tRow, 2)
            Set tH = ..DateH(tDate)
            If tH < 0 {
                Do ..Fault(tFile, tPath, "The date must be a real date written YYYY-MM-DD.")
            } ElseIf (zeroH >= 0) && (tH <= zeroH) {
                Do ..Fault(tFile, tPath, "The date must be later than day 0, " _ zero _ ".")
            }
        }
    }
    Set tIter = ..Arr(tDesign, "exceptions").%GetIterator()
    While tIter.%GetNext(.tIndex, .tEntry, .tType) {
        If tType '= "object" Continue
        Set tPath = "$.design.exceptions[" _ tIndex _ "]"
        Set tFigure = ..Str(tEntry, "figure")
        If tFigure '= "" {
            If '..InList(..Vocab.figures, tFigure) {
                Do ..Fault(tFile, tPath _ ".figure", "The figure " _ tFigure _ " is not one of the day-0 figures.")
            } ElseIf $Data(tFigures(tFigure)) {
                Do ..Fault(tFile, tPath _ ".figure", "The figure " _ tFigure _ " is listed twice.")
            }
            Set tFigures(tFigure) = ""
        }
        Do ..CheckText(tEntry, ..#SCHEMA _ "DayZeroException", tFile, tPath, "")
    }
    Set tHasMin = (tDesign '= "") && (tDesign.%GetTypeOf("slipsPerDayMin") = "number"), tHasMax = (tDesign '= "") && (tDesign.%GetTypeOf("slipsPerDayMax") = "number")
    If tHasMin && 'tHasMax && (tDesign.%GetTypeOf("slipsPerDayMax") = "unassigned") {
        Do ..Fault(tFile, "$.design.slipsPerDayMax", "The slip range needs both ends: slipsPerDayMax is missing.")
    } ElseIf tHasMax && 'tHasMin && (tDesign.%GetTypeOf("slipsPerDayMin") = "unassigned") {
        Do ..Fault(tFile, "$.design.slipsPerDayMin", "The slip range needs both ends: slipsPerDayMin is missing.")
    } ElseIf tHasMin && tHasMax && ..IsInteger(tDesign.slipsPerDayMin) && ..IsInteger(tDesign.slipsPerDayMax) && (tDesign.slipsPerDayMin > tDesign.slipsPerDayMax) {
        Do ..Fault(tFile, "$.design.slipsPerDayMin", "The least number of slips a day must not be above the most, " _ tDesign.slipsPerDayMax _ ".")
    }
}

/// 1 when <var>uid</var>, which is of the form <b>&lt;prefix&gt;-SS-&lt;nnn&gt;</b> (three or more digits), names one of the <var>count</var> designed trucks of a season whose id prefix is <var>prefix</var>:
/// numbered from 001, in the form the generator writes. Pure.
ClassMethod IsDesignedTruck(uid As %String, prefix As %String, count As %Integer) As %Boolean [ Private ]
{
    Set tN = +$Piece(uid, "-", 3)
    Return (tN >= 1) && (tN <= count) && (uid = (prefix _ "-SS-" _ $Translate($Justify(tN, 3), " ", "0")))
}

/// The checks of <b>design.weather</b>, which read the season's values: each entry's date is a day of the season and no day has two
/// entries; when the list is not empty each day has an entry; each sample name is lowercase kebab-case and has a file
/// <b>weather/&lt;name&gt;.json</b>. A season with no list has no weather and no fault.
Method CheckWeather(season As %DynamicObject) [ Private ]
{
    Set tFile = ..SeasonRel
    Set tList = ..Arr(..Obj(season, "design"), "weather")
    If 'tList.%Size() Return
    Set tIter = ..Arr(season, "days").%GetIterator()
    While tIter.%GetNext(, .tDay, .tType) {
        If tType '= "object" Continue
        Set tDate = ..Str(tDay, "date")
        If tDate '= "" Set tDays(tDate) = 0
    }
    Set tIter = tList.%GetIterator()
    While tIter.%GetNext(.tIndex, .tEntry, .tType) {
        If tType '= "object" Continue
        Set tPath = "$.design.weather[" _ tIndex _ "]"
        Set tDate = ..Str(tEntry, "date")
        If tDate '= "" {
            If '$Data(tDays(tDate)) {
                Do ..Fault(tFile, tPath _ ".date", "The date " _ tDate _ " is not a day of the season.")
            } ElseIf tDays(tDate) {
                Do ..Fault(tFile, tPath _ ".date", "The day " _ tDate _ " has a sample already.")
            } Else {
                Set tDays(tDate) = 1
            }
        }
        Set tSample = ..Str(tEntry, "sample")
        If tSample = "" Continue
        If '..IsKebab(tSample) {
            Do ..Fault(tFile, tPath _ ".sample", "A sample name must be lowercase kebab-case.")
        } ElseIf '##class(%File).Exists(..FullName(..SampleRel(tSample))) {
            Do ..Fault(tFile, tPath _ ".sample", "The sample " _ tSample _ " has no file " _ ..SampleRel(tSample) _ ".")
        }
    }
    Set tDate = ""
    For {
        Set tDate = $Order(tDays(tDate), 1, tHas)
        Quit:tDate=""
        If 'tHas Do ..Fault(tFile, "$.design.weather", "The day " _ tDate _ " has no weather sample.")
    }
}

/// The relative name (to the content folder) of the file of the weather sample <var>name</var>.
ClassMethod SampleRel(name As %String) As %String [ Private ]
{
    Return ..#WEATHERDIR _ "/" _ name _ ".json"
}

/// Reads each distinct sample <b>design.weather</b> names whose name is kebab-case and whose file exists, once: the file must hold an
/// object, which is walked against the schema (<class>OcuRush.Content.WeatherSample</class>) and then checked
/// (<method>CheckSample</method>). The samples that were read are in <b>Samples</b>.
Method ReadSamples(season As %DynamicObject) [ Private ]
{
    Kill tRead
    Set tIter = ..Arr(..Obj(season, "design"), "weather").%GetIterator()
    While tIter.%GetNext(, .tEntry, .tType) {
        If tType '= "object" Continue
        Set tName = ..Str(tEntry, "sample")
        If (tName = "") || '..IsKebab(tName) || $Data(tRead(tName)) Continue
        Set tRead(tName) = ""
        Set tRel = ..SampleRel(tName)
        If '##class(%File).Exists(..FullName(tRel)) Continue
        Set tSample = ..ReadObject(tRel)
        If tSample = "" Continue
        Do ..WalkObject(tSample, ..#SCHEMA _ "WeatherSample", tRel, "$")
        Do ..CheckSample(tSample, tRel)
        Do ..Samples.%Push({"name": (tName), "file": (tRel), "obj": (tSample)})
    }
}

/// The checks of one weather sample file that read its values: the source is an api.weather.gov address, the fetch time and the
/// coordinates are written as the engine reads them, the sample holds at least 24 hourly periods, each period's times carry an offset and
/// its unit is the percent unit.
Method CheckSample(sample As %DynamicObject, file As %String) [ Private ]
{
    Set tSource = ..Str(sample, "source")
    If (tSource '= "") && ($Extract(tSource, 1, $Length(..#WEATHERHOST)) '= ..#WEATHERHOST) {
        Do ..Fault(file, "$.source", "The source must be an api.weather.gov address.")
    }
    Set tFetched = ..Str(sample, "fetchedAt")
    If (tFetched '= "") && ('$Match(tFetched, "\d{4}-\d{2}-\d{2}T([01]\d|2[0-3]):[0-5]\d:[0-5]\dZ") || (..DateH($Extract(tFetched, 1, 10)) < 0)) {
        Do ..Fault(file, "$.fetchedAt", "The time must be written YYYY-MM-DDTHH:MM:SSZ.")
    }
    Set tPoint = ..Str(sample, "coordinates")
    If (tPoint '= "") && '$Match(tPoint, "-?\d{1,3}(\.\d{1,4})?,-?\d{1,3}(\.\d{1,4})?") {
        Do ..Fault(file, "$.coordinates", "The coordinates must be two numbers with at most 4 decimal places, written lat,lon.")
    }
    Set tPeriods = ..Obj(sample, "properties")
    If tPeriods = "" Return
    If tPeriods.%GetTypeOf("periods") '= "array" Return
    Set tPeriods = tPeriods.periods
    If tPeriods.%Size() < ..#SAMPLEHOURS {
        Do ..Fault(file, "$.properties.periods", "A sample needs at least " _ ..#SAMPLEHOURS _ " hourly periods.")
    }
    Set tIter = tPeriods.%GetIterator()
    While tIter.%GetNext(.tIndex, .tPeriod, .tType) {
        If tType '= "object" Continue
        Set tPath = "$.properties.periods[" _ tIndex _ "]"
        For tField = "startTime", "endTime" {
            Set tTime = ..Str(tPeriod, tField)
            If (tTime '= "") && ('$Match(tTime, "\d{4}-\d{2}-\d{2}T([01]\d|2[0-3]):[0-5]\d:[0-5]\d[+-]([01]\d|2[0-3]):[0-5]\d") || (..DateH($Extract(tTime, 1, 10)) < 0)) {
                Do ..Fault(file, tPath _ "." _ tField, "The time must be written YYYY-MM-DDTHH:MM:SS+HH:MM.")
            }
        }
        Set tUnit = ..Obj(tPeriod, "relativeHumidity")
        If (tUnit '= "") && (tUnit.%GetTypeOf("unitCode") = "string") && (tUnit.unitCode '= ..#WEATHERUNIT) {
            Do ..Fault(file, tPath _ ".relativeHumidity.unitCode", "The unit must be " _ ..#WEATHERUNIT _ ".")
        }
    }
}

/// The checks of one scene file that read its values: ids, the vocabulary, the options and the text.
/// <var>expectedId</var> is the id the scene is listed under, which is its file name.
Method CheckScene(scene As %DynamicObject, file As %String, expectedId As %String) [ Private ]
{
    Set tId = ..Str(scene, "id")
    If tId '= "" {
        If '..IsKebab(tId) {
            Do ..Fault(file, "$.id", "The id must be lowercase kebab-case.")
        } ElseIf tId '= expectedId {
            Do ..Fault(file, "$.id", "The id must equal the file name " _ expectedId _ ".")
        }
    }
    Set tOn = ..Obj(scene, "on"), tKind = ..Str(tOn, "kind")
    If (tKind '= "") && '..InList(..Vocab.kinds, tKind) {
        Do ..Fault(file, "$.on.kind", "The event kind " _ tKind _ " is not in the vocabulary.")
        Set tKind = ""
    }
    If (tKind = "humidity") && '$IsObject(..Obj(..Obj(..SeasonObj, "rules"), "humidity")) {
        Do ..Fault(file, "$.on.kind", "Humidity scenes need a damp-air rule in $.rules.humidity.")
    }
    Set tMood = ..Str(scene, "mood")
    If (tMood '= "") && '..InList(..Vocab.moods, tMood) Do ..Fault(file, "$.mood", "The mood " _ tMood _ " is not in the vocabulary.")
    Set tArt = ..Str(scene, "art")
    If (tArt '= "") && $IsObject(..ArtIds) && '..InList(..ArtIds, tArt) Do ..Fault(file, "$.art", "The art id " _ tArt _ " is not in the art id list.")
    Set tIter = ..Arr(tOn, "when").%GetIterator()
    While tIter.%GetNext(.tIndex, .tCondition, .tType) {
        If tType '= "object" Continue
        Set tName = ..Str(tCondition, "condition")
        If tName = "" Continue
        If '..Vocab.conditions.%IsDefined(tName) {
            Do ..Fault(file, "$.on.when[" _ tIndex _ "].condition", "The condition " _ tName _ " is not in the vocabulary.")
        } ElseIf (tKind '= "") && '##class(OcuRush.Content.Vocabulary).Conditions(tKind).%IsDefined(tName) {
            Do ..Fault(file, "$.on.when[" _ tIndex _ "].condition", "The condition " _ tName _ " is not allowed for the kind " _ tKind _ ".")
        }
    }
    If scene.%GetTypeOf("options") = "array" {
        Set tCount = scene.options.%Size()
        If (tCount < 2) || (tCount > 3) Do ..Fault(file, "$.options", "A scene needs two or three options, not " _ tCount _ ".")
    }
    Set tIter = ..Arr(scene, "options").%GetIterator()
    While tIter.%GetNext(.tIndex, .tOption, .tType) {
        If tType '= "object" Continue
        Do ..CheckOption(tOption, tKind, file, "$.options[" _ tIndex _ "]")
    }
    Do ..CheckText(scene, ..#SCHEMA _ "Scene", file, "$", tKind)
}

/// The checks of one option: its id, its effects and its text.
Method CheckOption(option As %DynamicObject, kind As %String, file As %String, path As %String) [ Private ]
{
    Set tId = ..Str(option, "id")
    If tId '= "" {
        If '..IsKebab(tId) {
            Do ..Fault(file, path _ ".id", "The id must be lowercase kebab-case.")
        } ElseIf $Data(i%OptionIds(tId)) {
            Do ..Fault(file, path _ ".id", "The option id " _ tId _ " is used twice in the season.")
        }
        Set i%OptionIds(tId) = ""
    }
    Set tIter = ..Arr(option, "effects").%GetIterator()
    While tIter.%GetNext(.tIndex, .tEffect, .tType) {
        If tType '= "object" Continue
        Do ..CheckEffect(tEffect, kind, file, path _ ".effects[" _ tIndex _ "]")
    }
    Do ..CheckText(option, ..#SCHEMA _ "Option", file, path, kind)
}

/// The checks of one effect: its verb, the verb's kinds, its parameters and their values.
Method CheckEffect(effect As %DynamicObject, kind As %String, file As %String, path As %String) [ Private ]
{
    Set tVerb = ..Str(effect, "verb")
    If tVerb = "" Return
    If ..Vocab.verbs.%GetTypeOf(tVerb) '= "object" {
        Do ..Fault(file, path _ ".verb", "The verb " _ tVerb _ " is not in the vocabulary.")
        Return
    }
    Set tDef = ..Vocab.verbs.%Get(tVerb)
    If (kind '= "") && '..InList(tDef.kinds, kind) {
        Do ..Fault(file, path _ ".verb", "The verb " _ tVerb _ " is not allowed for the kind " _ kind _ ".")
    }
    Set tIter = tDef.params.%GetIterator()
    While tIter.%GetNext(.tParam, .tParamType) {
        If 'effect.%IsDefined(tParam) {
            Do ..Fault(file, path _ "." _ tParam, "The verb " _ tVerb _ " needs the parameter " _ tParam _ ".")
            Continue
        }
        If (effect.%GetTypeOf(tParam) '= "number") || '..IsInteger(effect.%Get(tParam)) Continue
        Set tLimits = ..Vocab.paramTypes.%Get(tParamType)
        If '$IsObject(tLimits) Continue
        Set tValue = effect.%Get(tParam)
        If (tValue < tLimits.min) || (tValue > tLimits.max) {
            Do ..Fault(file, path _ "." _ tParam, "The value must be between " _ tLimits.min _ " and " _ tLimits.max _ ".")
        }
    }
    Set tLater = ..InList(..Vocab.later.verbs, tVerb)
    If tLater Do ..CheckLater(effect, file, path)
    Set tIter = effect.%GetIterator()
    While tIter.%GetNext(.tKey) {
        If (tKey = "verb") || '..HasField(..#SCHEMA _ "Effect", tKey) || tDef.params.%IsDefined(tKey) Continue
        If tLater && ((tKey = "after") || (tKey = "overnight")) Continue
        Do ..Fault(file, path _ "." _ tKey, "The verb " _ tVerb _ " does not take the parameter " _ tKey _ ".")
    }
}

/// The checks of a later effect (Story 3.4), an effect of a verb the vocabulary's <b>later</b> entry lists: <b>after</b> and <b>overnight</b> come
/// together (the one that is missing is faulted), <b>after</b> lies in the limits of the parameter type <b>days</b>, and <b>overnight</b> uses only
/// the slots of the <b>later</b> entry, holds no digit and no unbalanced braces, and is at most <parameter>OcuRush.Content.Effect.OVERNIGHTMAX</parameter> characters.
Method CheckLater(effect As %DynamicObject, file As %String, path As %String) [ Private ]
{
    Set tText = ..Str(effect, "overnight")
    Set tHasAfter = effect.%IsDefined("after"), tHasText = (tText '= "")
    If tHasAfter '= tHasText {
        Do ..Fault(file, path _ "." _ $Select(tHasAfter: "overnight", 1: "after"), "A later effect needs both after and overnight.")
    }
    If tHasAfter && (effect.%GetTypeOf("after") = "number") && ..IsInteger(effect.%Get("after")) {
        Set tLimits = ..Vocab.paramTypes.days
        Set tValue = effect.%Get("after")
        If (tValue < tLimits.min) || (tValue > tLimits.max) {
            Do ..Fault(file, path _ ".after", "The value must be between " _ tLimits.min _ " and " _ tLimits.max _ ".")
        }
    }
    If tHasText {
        Set tMax = ##class(OcuRush.Content.Effect).#OVERNIGHTMAX
        If $Length(tText) > tMax Do ..Fault(file, path _ ".overnight", "The overnight line is longer than " _ tMax _ " characters.")
        Do ..CheckOneText(tText, 1, ..Vocab.later.slots, 0, file, path _ ".overnight")
    }
}

/// The text checks of the narrative properties that the class <var>class</var> lists in its NARRATIVE
/// parameter, read from <var>obj</var> at <var>path</var>. <var>kind</var> is the scene's event kind, or "" when
/// it is not known; the slots of a text are not checked without it.
Method CheckText(obj As %DynamicObject, class As %String, file As %String, path As %String, kind As %String) [ Private ]
{
    Set tNames = $Parameter(class, "NARRATIVE"), tSlotted = +$Parameter(class, "SLOTTED")
    Set tLiteral = (obj.%GetTypeOf("literal") = "boolean") && obj.%Get("literal")
    If tSlotted && (kind '= "") {
        Set tSlots = ##class(OcuRush.Content.Vocabulary).Slots(kind)
    } Else {
        Set tSlots = ""
    }
    For i = 1:1:$Length(tNames, ",") {
        Set tName = $Piece(tNames, ",", i)
        Set tText = ..Str(obj, tName)
        If (tName = "") || (tText = "") Continue
        Do ..CheckOneText(tText, tSlotted, tSlots, tLiteral, file, path _ "." _ tName)
    }
}

/// 1 when <var>text</var>, outside its <b>{slot}</b> names, holds a digit, else 0. A slot name is the characters from a <b>{</b> to the next <b>}</b>; a <b>{</b> with no <b>}</b> after it
/// hides every character after it, and a <b>}</b> outside a slot is dropped. Pure. The loader refuses a digit in a narrative text, and a unit test refuses one in an engine text, by this method.
ClassMethod HoldsDigit(text As %String) As %Boolean
{
    Set tInSlot = 0, tRest = ""
    For i = 1:1:$Length(text) {
        Set tChar = $Extract(text, i)
        If tInSlot {
            If tChar = "}" {
                Set tInSlot = 0
            } ElseIf tChar = "{" {
                Set tInSlot = 1
            }
        } ElseIf tChar = "{" {
            Set tInSlot = 1
        } ElseIf tChar '= "}" {
            Set tRest = tRest _ tChar
        }
    }
    Return $Match(tRest, "(?s).*[0-9].*")
}

/// The checks of one text: its slots (against <var>slots</var>, a dynamic array, when it is not ""), its braces
/// and its digits, unless <var>literal</var>. <var>slotted</var> is 1 where slots are allowed.
Method CheckOneText(text As %String, slotted As %Boolean, slots, literal As %Boolean, file As %String, path As %String) [ Private ]
{
    Set tInSlot = 0, tName = "", tUnbalanced = 0, tBraces = 0
    For i = 1:1:$Length(text) {
        Set tChar = $Extract(text, i)
        If tInSlot {
            If tChar = "}" {
                Set tInSlot = 0
                If slotted {
                    If $IsObject(slots) && '..InList(slots, tName) Do ..Fault(file, path, "The slot " _ tName _ " is not a slot of this kind.")
                } Else {
                    Set tBraces = 1
                }
            } ElseIf tChar = "{" {
                Set tUnbalanced = 1, tName = ""
            } Else {
                Set tName = tName _ tChar
            }
        } ElseIf tChar = "{" {
            Set tInSlot = 1, tName = ""
        } ElseIf tChar = "}" {
            Set tUnbalanced = 1
        }
    }
    If tInSlot Set tUnbalanced = 1
    If tUnbalanced Do ..Fault(file, path, "The braces do not balance.")
    If tBraces Do ..Fault(file, path, "Braces are not allowed in this text.")
    If 'literal && ..HoldsDigit(text) {
        Do ..Fault(file, path, "The text holds a digit: write a figure as a slot, or mark the object literal.")
    }
}

/// The checks of the season folder: every entry of it and of the scene folder is expected. <var>listed</var>
/// holds the scene ids the season lists, as subscripts.
Method CheckFolder(ByRef listed) [ Private ]
{
    Do ..List(..SeasonId, .tEntries)
    For i = 1:1:tEntries {
        Set tName = $List(tEntries(i), 1), tType = $List(tEntries(i), 2)
        If (tName = ..#SEASONFILE) || (tName = ..#REPORTFILE) || ($Extract(tName) = ".") || ((tName = ..#SCENEDIR) && (tType = "D")) Continue
        Do ..Fault(..SeasonId _ "/" _ tName, "$", "This does not belong in a season folder.")
    }
    Do ..List(..SeasonId _ "/" _ ..#SCENEDIR, .tScenes)
    For i = 1:1:tScenes {
        Set tName = $List(tScenes(i), 1), tType = $List(tScenes(i), 2)
        Set tRel = ..SeasonId _ "/" _ ..#SCENEDIR _ "/" _ tName
        Set tSceneId = $Piece(tName, ".", 1, *-1)
        If tType = "D" {
            Do ..Fault(tRel, "$", "A folder does not belong in the scene folder.")
        } ElseIf ($Length(tName, ".") < 2) || ($Piece(tName, ".", *) '= "json") {
            Do ..Fault(tRel, "$", "Only JSON files belong in the scene folder.")
        } ElseIf tSceneId = "" {
            Do ..Fault(tRel, "$", "A scene file needs an id before .json.")
        } ElseIf '$Data(listed(tSceneId)) {
            Do ..Fault(tRel, "$", "The season file does not list this scene.")
        }
    }
}

/// The entries of the folder <var>rel</var> (relative to the content folder), sorted by name, as
/// <var>entries</var>: the count, and each as a $List of name and type (<b>D</b> or <b>F</b>).
Method List(rel As %String, Output entries) [ Private ]
{
    Do ..Entries(##class(%File).NormalizeDirectory(rel, ..Dir), .entries)
}

/// The entries of the folder <var>path</var>, sorted by name, as <var>entries</var>: the count, and each as a $List of name and type (<b>D</b> or <b>F</b>).
ClassMethod Entries(path As %String, Output entries) [ Private ]
{
    Kill entries
    Set entries = 0
    Set tRS = ##class(%ResultSet).%New("%File:FileSet")
    Do tRS.Execute(path, "*", "Name", 1)
    While tRS.Next() {
        Set entries = entries + 1
        Set entries(entries) = $ListBuild(tRS.Get("ItemName"), tRS.Get("Type"))
    }
}

/// The checks across scenes (AD-16), for each game day from 1 to the number of days: no more scenes than the
/// rule allows, and a catch-all scene for each kind that has a scene. A game day is allowed for a scene when
/// each of its day conditions allows it. A designed week (a design with a slip range) with a damp-air rule and at least one humidity scene is also faulted, once, for the
/// first day that no humidity scene allows: live weather plays on any day, so each day needs one (<method>CheckDampScenes</method> faults a damp-air rule with no humidity scene,
/// and a day whose humidity scenes all have another condition keeps the catch-all fault alone).
Method CheckDays(season As %DynamicObject) [ Private ]
{
    Set tDays = $Select(season.%GetTypeOf("days") = "array": season.days.%Size(), 1: 0)
    Set tRules = ..Obj(season, "rules")
    Set tMax = $Select((tRules '= "") && (tRules.%GetTypeOf("maxScenesPerDay") = "number") && ..IsInteger(tRules.%Get("maxScenesPerDay")):tRules.%Get("maxScenesPerDay"), 1: "")
    Set tOver = 0
    Set tDesign = ..Obj(season, "design")
    Set tDesigned = (tDesign '= "") && (tDesign.%GetTypeOf("slipsPerDayMin") = "number") && (tDesign.%GetTypeOf("slipsPerDayMax") = "number") && $IsObject(..Obj(tRules, "humidity"))
    Set tNoDamp = ""
    For tDay = 1:1:tDays {
        Set tCount = 0
        Set tKindIter = ..Vocab.kinds.%GetIterator()
        While tKindIter.%GetNext(, .tKind) {
            Set tHas = 0, tCatchAll = 0
            Set tIter = ..Parsed.%GetIterator()
            While tIter.%GetNext(, .tEntry) {
                If ..Str(..Obj(tEntry.obj, "on"), "kind") '= tKind Continue
                Set tWhen = ..Arr(..Obj(tEntry.obj, "on"), "when")
                If '..DayAllowed(tWhen, tDay) Continue
                Set tHas = 1
                If ..OnlyDayConditions(tWhen) Set tCatchAll = 1
            }
            If tHas Set tCount = tCount + 1
            If tHas && 'tCatchAll && '$Data(tNoCatchAll(tKind)) Set tNoCatchAll(tKind) = tDay
            If tDesigned && (tKind = "humidity") && 'tHas && (tNoDamp = "") Set tNoDamp = tDay
        }
        If (tMax '= "") && (tMax >= 1) && (tCount > tMax) && 'tOver {
            Set tOver = 1
            Do ..Fault(..SeasonRel, "$.rules.maxScenesPerDay", "Day " _ tDay _ " can produce " _ tCount _ " scenes, one for each of " _ tCount _ " event kinds, and the limit is " _ tMax _ ".")
        }
    }
    Set tKindIter = ..Vocab.kinds.%GetIterator()
    While tKindIter.%GetNext(, .tKind) {
        If $Data(tNoCatchAll(tKind)) {
            Do ..Fault(..SeasonRel, "$.scenes", "On day " _ tNoCatchAll(tKind) _ " every scene of the kind " _ tKind _ " has a condition besides the day, so an event of that kind could match no scene.")
        }
    }
    If (tNoDamp '= "") && ..AnyHumiditySceneRead() {
        Do ..Fault(..SeasonRel, "$.scenes", "Day " _ tNoDamp _ " has no humidity scene whose only conditions are day conditions. A season with a slip range and a damp-air rule needs one on every day, because live weather can bring damp air on any day.")
    }
}

/// 1 when at least one read scene is of the kind <b>humidity</b>.
Method AnyHumiditySceneRead() As %Boolean [ Private ]
{
    Set tIter = ..Parsed.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If ..Str(..Obj(tEntry.obj, "on"), "kind") = "humidity" Return 1
    }
    Return 0
}

/// The check that a later effect falls due inside the season, for each scene, option and effect with a whole <b>after</b>: the latest game day <i>d</i>
/// from 1 to the number of days that <method>DayAllowed</method> allows for the scene is the day the scene can occur on at the latest, and the effect
/// is faulted, once, when <i>d</i> plus <b>after</b> is more than the number of days, because it would never be applied. An effect whose verb is not a later verb,
/// an <b>after</b> that is not a whole number and an <b>after</b> outside the limits of the parameter type <b>days</b> are left out here: <method>CheckEffect</method>,
/// the schema walk or <method>CheckLater</method> already faults such an effect, and this check adds no fault to theirs. Only day conditions bound a scene, so a
/// scene gated on an option is bounded by its day conditions alone. A scene that no day allows has no fault here.
Method CheckLaterInSeason(season As %DynamicObject) [ Private ]
{
    Set tDays = $Select(season.%GetTypeOf("days") = "array": season.days.%Size(), 1: 0)
    Set tLimits = ..Vocab.paramTypes.days
    Set tIter = ..Parsed.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tWhen = ..Arr(..Obj(tEntry.obj, "on"), "when")
        Set tLast = 0
        For tDay = tDays:-1:1 {
            If ..DayAllowed(tWhen, tDay) Set tLast = tDay Quit
        }
        If 'tLast Continue
        Set tOptionIter = ..Arr(tEntry.obj, "options").%GetIterator()
        While tOptionIter.%GetNext(.tOption, .tOptionObj, .tOptionType) {
            If tOptionType '= "object" Continue
            Set tEffectIter = ..Arr(tOptionObj, "effects").%GetIterator()
            While tEffectIter.%GetNext(.tEffect, .tEffectObj, .tEffectType) {
                If (tEffectType '= "object") || '..InList(..Vocab.later.verbs, ..Str(tEffectObj, "verb")) Continue
                If (tEffectObj.%GetTypeOf("after") '= "number") || '..IsInteger(tEffectObj.%Get("after")) Continue
                If (tEffectObj.%Get("after") < tLimits.min) || (tEffectObj.%Get("after") > tLimits.max) Continue
                If tLast + tEffectObj.%Get("after") > tDays {
                    Do ..Fault(tEntry.file, "$.options[" _ tOption _ "].effects[" _ tEffect _ "].after", "On day " _ tLast _ " this later effect would fall due on day " _ (tLast + tEffectObj.%Get("after")) _ ", after the season's last day, day " _ tDays _ ", so it would never be applied.")
                }
            }
        }
    }
}

/// 1 when each day condition of <var>when</var> allows the game day <var>day</var>.
Method DayAllowed(when As %DynamicArray, day As %Integer) As %Boolean [ Private ]
{
    Set tIter = when.%GetIterator()
    While tIter.%GetNext(, .tCondition, .tType) {
        Set tBound = ..DayBound(tCondition)
        If (tBound = "") || (tCondition.%GetTypeOf("value") '= "number") Continue
        Set tValue = tCondition.%Get("value")
        If (tBound = "from") && (day < tValue) Return 0
        If (tBound = "to") && (day > tValue) Return 0
    }
    Return 1
}

/// 1 when no condition of <var>when</var> is other than a day condition. A name the vocabulary does not know
/// is not a day condition.
Method OnlyDayConditions(when As %DynamicArray) As %Boolean [ Private ]
{
    Set tIter = when.%GetIterator()
    While tIter.%GetNext(, .tCondition, .tType) {
        If ..DayBound(tCondition) = "" Return 0
    }
    Return 1
}

/// <b>from</b> or <b>to</b> when the condition object <var>condition</var> names a day condition of the
/// vocabulary, else "".
Method DayBound(condition) As %String [ Private ]
{
    If '$IsObject(condition) || 'condition.%IsA("%Library.DynamicObject") || (condition.%GetTypeOf("condition") '= "string") Return ""
    Set tName = condition.%Get("condition")
    If ..Vocab.conditions.%GetTypeOf(tName) '= "object" Return ""
    Return ..Vocab.conditions.%Get(tName).%Get("day")
}

}
