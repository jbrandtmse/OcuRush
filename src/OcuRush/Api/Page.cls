/// Serves the files of the installed web/ folder at /ocurush: unauthenticated, no session, GET
/// only. It holds no game logic. A path is served only when <method>FilePath</method> accepts it. Every answer, a file, a 404 or an error, carries the
/// <b>Content-Security-Policy</b> header <parameter>CSP</parameter> (<method>Page</method>): the page loads only its own files and <b>data:</b> images.
Class OcuRush.Api.Page Extends %CSP.REST
{

/// No CSP session: the routes set no cookie.
Parameter UseSession = 0;

/// The content type is the file's, set per answer.
Parameter CONTENTTYPE = "";

/// The value of the <b>Content-Security-Policy</b> header of every answer.
Parameter CSP = "default-src 'self'; img-src 'self' data:";

XData UrlMap [ XMLNamespace = "http://www.intersystems.com/urlmap" ]
{
<Routes>
  <Route Url="/(.*)" Method="GET" Call="Serve"/>
</Routes>
}

/// Sets the <b>Content-Security-Policy</b> header (<parameter>CSP</parameter>) and dispatches the request as the framework does, so the header is on every answer.
ClassMethod Page(skipheader As %Boolean = 1) As %Status [ ProcedureBlock = 1 ]
{
    Do %response.SetHeader("Content-Security-Policy", ..#CSP)
    Return ##super(skipheader)
}

/// The path <var>rel</var> (relative to web/, with / separators) when it may be served, "" when it
/// may not. An empty <var>rel</var> means index.html. Accepted: the ASCII letters, digits and . _ - /,
/// with no leading / and no empty segment (so no trailing / either) and no segment that starts with
/// a dot (so no . or .. segment and no hidden file).
ClassMethod FilePath(rel As %String) As %String
{
    If rel = "" Return "index.html"
    If rel '? 1.(1AN,1".",1"_",1"-",1"/") Return ""
    If $Length($ZConvert(rel, "O", "UTF8")) '= $Length(rel) Return ""
    For i = 1:1:$Length(rel, "/") {
        Set tSegment = $Piece(rel, "/", i)
        If (tSegment = "") || ($Extract(tSegment) = ".") Return ""
    }
    Return rel
}

/// GET /<path>: the file web/<path> with its content type (text files are UTF-8); a plain 404 when the path is refused or
/// there is no such file.
ClassMethod Serve(path As %String = "") As %Status
{
    Set tRel = ..FilePath(path)
    Set tRoot = ##class(OcuRush.Engine.Config).Root()
    If (tRel = "") || (tRoot = "") Return ..NotFound()
    Set tFile = ##class(%File).NormalizeFilename(tRel, tRoot _ "web/")
    If '##class(%File).Exists(tFile) || ##class(%File).DirectoryExists(tFile) Return ..NotFound()
    Set tExt = $Piece(tRel, ".", *)
    If $ZConvert(tExt, "L") = "json" {
        Set tType = "application/json", tBinary = 0
    } Else {
        Do ##class(%CSP.StreamServer).FileClassify(tExt, .tType, .tBinary)
    }
    Set tStream = ##class(%Stream.FileBinary).%New()
    Set tSC = tStream.LinkToFile(tFile)
    If $$$ISERR(tSC) Return ..NotFound()
    Set %response.ContentType = tType
    If 'tBinary Set %response.CharSet = "utf-8"
    Set %response.NoCharSetConvert = 1
    Set %response.Status = ..#HTTP200OK
    Do tStream.OutputToDevice()
    Return $$$OK
}

/// A plain 404 without a body.
ClassMethod NotFound() As %Status
{
    Set %response.Status = ..#HTTP404NOTFOUND
    Return $$$OK
}

/// Answers a status the framework reports with the status line only.
ClassMethod ReportHttpStatusCode(pHttpStatus, pSC As %Status = {$$$OK}) As %Status
{
    Set %response.Status = pHttpStatus
    Return $$$OK
}

}
