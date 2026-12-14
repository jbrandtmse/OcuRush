/// The active season (AD-4): its id, its id prefix, the hash of the dataset that was loaded for it, the row count
/// it added to each table, and the accepted copy of its content, kept in <b>^OcuRush.Season</b>. The global lives
/// outside <b>OcuRush.Store.*</b>, so a game's reset keeps it. The layout:
/// <ul>
/// <li><b>("id")</b>, <b>("prefix")</b>, <b>("dataset")</b>: the season's id, id prefix and dataset hash;</li>
/// <li><b>("generated", &lt;table&gt;)</b>: the number of rows the season added to the table;</li>
/// <li><b>("source")</b>: <b>$ListBuild(&lt;season folder hash&gt;, &lt;inputs hash&gt;)</b> of the content folder the copy was loaded from
/// (<method>OcuRush.Content.Loader.Hash</method> and <method>OcuRush.Content.Loader.FilesHash</method>), "" when the copy was kept with no source;</li>
/// <li><b>("season")</b>: the season's JSON text (<b>%JSONExportToString</b> of the accepted copy);</li>
/// <li><b>("scene", n)</b>: the JSON text of each scene, in the season's declared order;</li>
/// <li><b>("sample", &lt;name&gt;)</b>: the JSON text of each weather sample the design names.</li>
/// </ul>
Class OcuRush.Season.Active Extends %RegisteredObject
{

/// Keeps <var>season</var> (the accepted <class>OcuRush.Content.Season</class> with its scenes in
/// <b>sceneObjects</b>, and its weather samples in <b>sampleObjects</b>) as the active season, with <var>dataset</var> (the dataset hash) and <var>generated</var>
/// (the generated row count by table name, only the tables that hold season rows) and <var>source</var>, the hashes of the files the copy was loaded from
/// (<method>Source</method>; "" for none). Replaces whatever was kept.
ClassMethod Keep(season As %RegisteredObject, dataset As %String, ByRef generated, source As %List = "") As %Status
{
    Set tSC = season.%JSONExportToString(.tJSON)
    If $$$ISERR(tSC) Return tSC
    Kill tScenes
    For i = 1:1:season.sceneObjects.Count() {
        Set tSC = season.sceneObjects.GetAt(i).%JSONExportToString(.tScene)
        If $$$ISERR(tSC) Return tSC
        Set tScenes(i) = tScene
    }
    Kill tSamples
    Set tName = ""
    For {
        Set tSample = season.sampleObjects.GetNext(.tName)
        Quit:tName=""
        Set tSC = tSample.%JSONExportToString(.tText)
        If $$$ISERR(tSC) Return tSC
        Set tSamples(tName) = tText
    }
    Kill ^OcuRush.Season
    Set ^OcuRush.Season("id") = season.id
    Set ^OcuRush.Season("prefix") = season.design.idPrefix
    Set ^OcuRush.Season("dataset") = dataset
    If source '= "" Set ^OcuRush.Season("source") = source
    Set tTable = ""
    For {
        Set tTable = $Order(generated(tTable))
        Quit:tTable=""
        Set ^OcuRush.Season("generated", tTable) = generated(tTable)
    }
    Set ^OcuRush.Season("season") = tJSON
    Set tN = ""
    For {
        Set tN = $Order(tScenes(tN))
        Quit:tN=""
        Set ^OcuRush.Season("scene", tN) = tScenes(tN)
    }
    Set tName = ""
    For {
        Set tName = $Order(tSamples(tName))
        Quit:tName=""
        Set ^OcuRush.Season("sample", tName) = tSamples(tName)
    }
    Return $$$OK
}

/// The active season's id, or "" when none is active.
ClassMethod Id() As %String
{
    Return $Get(^OcuRush.Season("id"))
}

/// The active season's id prefix (without the dash), or "" when none is active.
ClassMethod Prefix() As %String
{
    Return $Get(^OcuRush.Season("prefix"))
}

/// The hash of the dataset loaded for the active season, or "" when none is active.
ClassMethod Dataset() As %String
{
    Return $Get(^OcuRush.Season("dataset"))
}

/// The hashes of the content files the active copy was loaded from, as <method>Keep</method> recorded them: <b>$ListBuild(&lt;season folder hash&gt;, &lt;inputs hash&gt;)</b>, or ""
/// when none is active or the copy was kept with no source.
ClassMethod Source() As %List
{
    Return $Get(^OcuRush.Season("source"))
}

/// <var>byTable</var>, subscripted by table name, returns the number of rows the active season added to each table that holds season rows, as
/// <method>Keep</method> recorded them (empty when none is active).
ClassMethod Generated(Output byTable)
{
    Kill byTable
    Merge byTable = ^OcuRush.Season("generated")
}

/// Rebuilds the accepted copy of the active season in <var>season</var>: the <class>OcuRush.Content.Season</class>
/// with its scenes in <b>sceneObjects</b>, in the declared order, and its weather samples in <b>sampleObjects</b>. Returns an error when no season is active.
ClassMethod Copy(Output season As %RegisteredObject) As %Status
{
    Set season = ""
    If ..Id() = "" Return $$$ERROR($$$GeneralError, "No season is active.")
    Set tSeason = ##class(OcuRush.Content.Season).%New()
    Set tSC = tSeason.%JSONImport(^OcuRush.Season("season"))
    If $$$ISERR(tSC) Return tSC
    Set tN = ""
    For {
        Set tN = $Order(^OcuRush.Season("scene", tN))
        Quit:tN=""
        Set tScene = ##class(OcuRush.Content.Scene).%New()
        Set tSC = tScene.%JSONImport(^OcuRush.Season("scene", tN))
        If $$$ISERR(tSC) Return tSC
        Do tSeason.sceneObjects.Insert(tScene)
    }
    Set tName = ""
    For {
        Set tName = $Order(^OcuRush.Season("sample", tName))
        Quit:tName=""
        Set tSample = ##class(OcuRush.Content.WeatherSample).%New()
        Set tSC = tSample.%JSONImport(^OcuRush.Season("sample", tName))
        If $$$ISERR(tSC) Return tSC
        Do tSeason.sampleObjects.SetAt(tSample, tName)
    }
    Set season = tSeason
    Return $$$OK
}

/// Writes <b>season &lt;id&gt; &lt;prefix&gt; &lt;dataset&gt;</b> and then one line <b>generated &lt;table&gt;
/// &lt;count&gt;</b> for each kit table that holds rows of the season's prefix, with the count the table holds now
/// (<method>OcuRush.Product.Dataset.KitTableCounts</method>), in the kit's load order. Writes nothing when no
/// season is active.
ClassMethod Report() As %Status
{
    If ..Id() = "" Return $$$OK
    Set tSC = ##class(OcuRush.Product.Dataset).KitTableCounts(##class(OcuRush.Install.Kit).Tables(), .tCounts, "", ..Prefix() _ "-")
    If $$$ISERR(tSC) Return tSC
    Write "season ", ..Id(), " ", ..Prefix(), " ", ..Dataset(), !
    Set tIter = ##class(OcuRush.Install.Kit).Tables().%GetIterator()
    While tIter.%GetNext(, .tTable) {
        If tCounts(tTable) > 0 Write "generated ", tTable, " ", tCounts(tTable), !
    }
    Return $$$OK
}

}
