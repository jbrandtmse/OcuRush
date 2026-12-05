/// The contest kit's install steps: fetch the 17 files at the pinned commit, check each
/// against <class>OcuRush.Install.KitManifest</class>, prepare the load folder (the BOM file
/// fixed), classify the state of the kit tables, check row counts and report them. Each step
/// returns a status whose text is plain US English and names the file or table, what was
/// expected and what was found. Progress is written as plain lines to the current device.
Class OcuRush.Install.Kit Extends %RegisteredObject
{

/// The seconds one download may take.
Parameter TIMEOUT = 30;

/// How many times a download is tried.
Parameter ATTEMPTS = 2;

/// The folder under the instance's manager directory that holds the kit and load folders.
ClassMethod WorkDir() As %String
{
    Return ##class(%File).NormalizeDirectory(##class(%File).ManagerDirectory() _ "ocurush")
}

/// Where the fetched kit files are kept.
ClassMethod KitDir() As %String
{
    Return ##class(%File).NormalizeDirectory(..WorkDir() _ "kit")
}

/// Where the files the product's loader reads are written.
ClassMethod LoadDir() As %String
{
    Return ##class(%File).NormalizeDirectory(..WorkDir() _ "load")
}

/// Creates <var>dir</var> (and its parents) when it does not exist.
ClassMethod EnsureDir(dir As %String) As %Status
{
    If ##class(%File).DirectoryExists(dir) Return $$$OK
    If '##class(%File).CreateDirectoryChain(dir) {
        Return $$$ERROR($$$GeneralError, "Cannot create the folder " _ dir _ ".")
    }
    Return $$$OK
}

/// Fetches every manifest file into <var>dir</var> from the pinned commit. A file that is
/// already there and matches its manifest hash is kept; any other file is downloaded again.
/// <var>fetched</var> and <var>kept</var> return the counts. This step does not check the
/// downloaded bytes; <method>Verify</method> does.
ClassMethod Fetch(dir As %String, Output fetched As %Integer, Output kept As %Integer) As %Status
{
    Set fetched = 0, kept = 0
    Set tSC = ..EnsureDir(dir)
    If $$$ISERR(tSC) Return tSC
    Set tManifest = ##class(OcuRush.Install.KitManifest).Get()
    Set tIter = tManifest.files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tPath = ##class(%File).NormalizeFilename(tEntry.file, dir)
        If ..FileHash(tPath) = tEntry.sha256 {
            Set kept = kept + 1
            Continue
        }
        Set tURL = tManifest.baseUrl _ tManifest.commit _ "/dataset/" _ tEntry.file
        Set tProblem = ""
        For tTry = 1:1:..#ATTEMPTS {
            Set tProblem = ..Download(tURL, tPath, ..#TIMEOUT)
            If tProblem = "" Quit
        }
        If tProblem '= "" {
            Return $$$ERROR($$$GeneralError, "Cannot fetch " _ tEntry.file _ " from " _ tURL _ " after " _ ..#ATTEMPTS _ " attempts: " _ tProblem)
        }
        Set fetched = fetched + 1
    }
    Write "Kit: fetched ", fetched, " files and kept ", kept, " at commit ", $Extract(tManifest.commit, 1, 12), !
    Return $$$OK
}

/// Checks that every manifest file is in <var>dir</var> and that its SHA-256 equals the
/// manifest's. Stops at the first file that is missing or differs.
ClassMethod Verify(dir As %String) As %Status
{
    Set tManifest = ##class(OcuRush.Install.KitManifest).Get()
    Set tIter = tManifest.files.%GetIterator()
    Set tCount = 0
    While tIter.%GetNext(, .tEntry) {
        Set tPath = ##class(%File).NormalizeFilename(tEntry.file, dir)
        If '##class(%File).Exists(tPath) {
            Return $$$ERROR($$$GeneralError, "The kit file " _ tEntry.file _ " is missing from " _ dir _ "; the manifest expects SHA-256 " _ tEntry.sha256 _ ".")
        }
        Set tHash = ..FileHash(tPath)
        If tHash '= tEntry.sha256 {
            Return $$$ERROR($$$GeneralError, "The kit file " _ tEntry.file _ " does not match the manifest: expected SHA-256 " _ tEntry.sha256 _ ", found " _ tHash _ ".")
        }
        Set tCount = tCount + 1
    }
    Write "Kit: verified ", tCount, " files against the manifest", !
    Return $$$OK
}

/// Fills <var>loadDir</var> with what the product's loader reads: a copy of every manifest file
/// except the BOM file, and the BOM file fixed under its <b>loadAs</b> name (headers without
/// spaces, IsAlternate YES and NO written as 1 and 0, CRLF kept). Files already in
/// <var>loadDir</var> under those names are replaced.
ClassMethod PrepareLoad(kitDir As %String, loadDir As %String) As %Status
{
    Set tSC = ..EnsureDir(loadDir)
    If $$$ISERR(tSC) Return tSC
    Set tManifest = ##class(OcuRush.Install.KitManifest).Get()
    Set tIter = tManifest.files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tFrom = ##class(%File).NormalizeFilename(tEntry.file, kitDir)
        If tEntry.%IsDefined("loadAs") {
            Set tTo = ##class(%File).NormalizeFilename(tEntry.loadAs, loadDir)
            Set tProblem = ..FixBOM(tFrom, tTo)
            If tProblem '= "" Return $$$ERROR($$$GeneralError, "Cannot fix " _ tEntry.file _ ": " _ tProblem)
            Write "Kit: fixed ", tEntry.file, " as ", tEntry.loadAs, !
        } Else {
            Set tTo = ##class(%File).NormalizeFilename(tEntry.file, loadDir)
            If '##class(%File).CopyFile(tFrom, tTo, 1) {
                Return $$$ERROR($$$GeneralError, "Cannot copy " _ tEntry.file _ " from " _ kitDir _ " to " _ loadDir _ ".")
            }
        }
    }
    Return $$$OK
}

/// The expected row count of each kit table, subscripted by table name.
ClassMethod ExpectedCounts(Output expected) As %Status
{
    Kill expected
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set expected(tEntry.table) = tEntry.rows
    }
    Return $$$OK
}

/// The names of the kit tables as a dynamic array, in load order.
ClassMethod Tables() As %DynamicArray
{
    Set tTables = []
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Do tTables.%Push(tEntry.table)
    }
    Return tTables
}

/// The loader method names as a dynamic array, in load order.
ClassMethod Loaders() As %DynamicArray
{
    Set tLoaders = []
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Do tLoaders.%Push(tEntry.loader)
    }
    Return tLoaders
}

/// Classifies <var>counts</var> (row counts by table) against <var>expected</var>: "empty" when
/// every table holds no rows, "loaded" when every table holds its expected count, otherwise
/// "partial", with <var>detail</var> naming the first table out of line.
ClassMethod Classify(ByRef counts, ByRef expected, Output detail As %String) As %String
{
    Set detail = ""
    Set tEmpty = 1, tLoaded = 1, tFirst = ""
    Set tIter = ..Tables().%GetIterator()
    While tIter.%GetNext(, .tTable) {
        Set tHas = +$Get(counts(tTable))
        If tHas '= 0 Set tEmpty = 0
        If tHas '= expected(tTable) {
            Set tLoaded = 0
            If tFirst = "" Set tFirst = tTable
        }
    }
    If tEmpty Return "empty"
    If tLoaded Return "loaded"
    Set detail = tFirst _ " holds " _ +$Get(counts(tFirst)) _ " rows; the kit has " _ expected(tFirst)
    Return "partial"
}

/// The uid prefixes of the rows that are not kit rows, as a $List: <b>OCR-</b> (the game's rows, AD-5) and the
/// active season's prefix with its dash when a season is active, and <var>extra</var> (a prefix without its dash)
/// when given.
ClassMethod KitPrefixes(extra As %String = "") As %List [ Private ]
{
    Set tPrefixes = $ListBuild("OCR-")
    If extra '= "" Set tPrefixes = tPrefixes _ $ListBuild(extra _ "-")
    Set tSeason = ##class(OcuRush.Season.Active).Prefix()
    If tSeason '= "" Set tPrefixes = tPrefixes _ $ListBuild(tSeason _ "-")
    Return tPrefixes
}

/// The state of the kit tables now, counting kit rows only: "empty", "loaded" or "partial" (see
/// <method>Classify</method>), or "unknown" when the tables cannot be counted. <var>extraPrefix</var> (a season's
/// id prefix, without its dash) also leaves out the rows of a season that is being activated.
ClassMethod State(Output detail As %String, extraPrefix As %String = "") As %String
{
    Set detail = ""
    Do ..ExpectedCounts(.tExpected)
    Set tSC = ##class(OcuRush.Product.Dataset).KitTableCounts(..Tables(), .tCounts, ..KitPrefixes(extraPrefix))
    If $$$ISERR(tSC) {
        Set detail = $System.Status.GetOneStatusText(tSC)
        Return "unknown"
    }
    Return ..Classify(.tCounts, .tExpected, .detail)
}

/// Checks the kit rows of the kit tables against <var>expected</var> (row counts by table, from
/// <method>ExpectedCounts</method> when not given). The first table that differs is named with
/// what it holds and what the kit has.
ClassMethod CheckCounts(ByRef expected) As %Status
{
    If '$Data(expected) Do ..ExpectedCounts(.expected)
    Set tSC = ##class(OcuRush.Product.Dataset).KitTableCounts(..Tables(), .tCounts, ..KitPrefixes())
    If $$$ISERR(tSC) Return tSC
    Set tIter = ..Tables().%GetIterator()
    While tIter.%GetNext(, .tTable) {
        Set tHas = +$Get(tCounts(tTable))
        If tHas '= expected(tTable) {
            Return $$$ERROR($$$GeneralError, tTable _ " holds " _ tHas _ " rows; the kit has " _ expected(tTable))
        }
    }
    Return $$$OK
}

/// Writes one line per kit file, "<file> <table> <count>", with the table's current count of kit rows.
ClassMethod Report() As %Status
{
    Set tSC = ##class(OcuRush.Product.Dataset).KitTableCounts(..Tables(), .tCounts, ..KitPrefixes())
    If $$$ISERR(tSC) Return tSC
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Write tEntry.file, " ", tEntry.table, " ", tCounts(tEntry.table), !
    }
    Return $$$OK
}

/// The SHA-256 of the file at <var>path</var> as lower-case hex, or "" when there is no such file.
ClassMethod FileHash(path As %String) As %String [ Language = python ]
{
    import hashlib, os
    if not os.path.isfile(path):
        return ""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()
}

/// Downloads <var>url</var> over HTTPS into <var>path</var> (through a temporary neighbor, so
/// a failed download leaves no partial file), with <var>timeout</var> seconds per request and
/// the User-Agent OcuRush. Returns "" on success, otherwise the HTTP status or the reason.
ClassMethod Download(url As %String, path As %String, timeout As %Integer) As %String [ Language = python ]
{
    import os, urllib.request, urllib.error
    part = path + ".part"
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "OcuRush"})
        with urllib.request.urlopen(req, timeout=int(timeout)) as resp:
            if resp.status != 200:
                return "HTTP " + str(resp.status)
            with open(part, "wb") as f:
                while True:
                    chunk = resp.read(65536)
                    if not chunk:
                        break
                    f.write(chunk)
        os.replace(part, path)
        return ""
    except urllib.error.HTTPError as e:
        reason = "HTTP " + str(e.code) + " " + str(e.reason)
    except Exception as e:
        reason = str(e) or type(e).__name__
    if os.path.exists(part):
        os.remove(part)
    return reason
}

/// Writes the fixed copy of the kit's BOM file from <var>src</var> to <var>dst</var>: header
/// spaces removed, the IsAlternate column's YES and NO written as 1 and 0, CRLF line ends.
/// Returns "" on success, otherwise what was wrong with the file.
ClassMethod FixBOM(src As %String, dst As %String) As %String [ Language = python ]
{
    import csv
    try:
        with open(src, "r", newline="", encoding="utf-8") as f:
            rows = list(csv.reader(f))
    except Exception as e:
        return str(e) or type(e).__name__
    if not rows:
        return "the file is empty"
    header = [h.replace(" ", "") for h in rows[0]]
    if "IsAlternate" not in header:
        return "the header has no Is Alternate column; found " + ",".join(rows[0])
    col = header.index("IsAlternate")
    flags = {"YES": "1", "NO": "0"}
    out = [header]
    for n, row in enumerate(rows[1:], start=2):
        if len(row) != len(header):
            return "line " + str(n) + " has " + str(len(row)) + " fields; the header has " + str(len(header))
        value = row[col].strip().upper()
        if value not in flags:
            return "line " + str(n) + " has Is Alternate '" + row[col] + "'; expected YES or NO"
        row[col] = flags[value]
        out.append(row)
    try:
        with open(dst, "w", newline="", encoding="utf-8") as f:
            csv.writer(f, lineterminator="\r\n").writerows(out)
    except Exception as e:
        return str(e) or type(e).__name__
    return ""
}

}
