/// The product gateway's REST client, call log and credential read (AD-1). The classes of the
/// <b>OcuRush.Product</b> package are the gateway, and each one that calls the product extends this class:
/// <class>OcuRush.Product.Dataset</class>, <class>OcuRush.Product.Cubes</class>, <class>OcuRush.Product.DataModel</class>,
/// <class>OcuRush.Product.Production</class>, <class>OcuRush.Product.Security</class> and
/// <class>OcuRush.Product.ServiceUser</class>. Every method that reaches into the product in-process names its
/// exception letter in its doc comment. Nothing here writes to the current device: whatever the product prints is
/// captured into a temporary file and discarded.
Class OcuRush.Product.Gateway Extends %RegisteredObject
{

/// The interoperability credential that holds the service user's name and password, and nothing else does.
Parameter CREDENTIAL = "OcuRushService";

/// The role that gives one credential read its access: exactly <parameter>CREDENTIALRESOURCES</parameter>
/// and no granted role. No user holds it; <method>ServiceCredential</method> adds it for one read.
Parameter CREDENTIALROLE = "OcuRushCredentialRead";

/// The resources of <parameter>CREDENTIALROLE</parameter>: read access to the database that holds the
/// stored credential passwords.
Parameter CREDENTIALRESOURCES = "%DB_SCSECONDARY:R";

/// The privileged routine application through which <method>ServiceCredential</method> adds
/// <parameter>CREDENTIALROLE</parameter>. It lists this class only.
Parameter CREDENTIALAPP = "OcuRushCredentialRead";

/// The host the product's REST API is called on: the instance itself.
Parameter HOST = "127.0.0.1";

/// The web server port that <method>Rest</method> calls when the instance's stored web port (<method>OcuRush.Engine.Config.WebPort</method>) is not asked: the image's own. A class that
/// extends this one and sets another <b>PORT</b> is called on its own port; every other class is called on the stored one.
Parameter PORT = 52773;

/// The seconds <method>Rest</method> waits for the product's answer.
Parameter TIMEOUT = 30;

/// The only path prefix <method>Rest</method> sends.
Parameter RESTPREFIX = "/api/SC/";

/// The only method and path pairs <method>Rest</method> sends, comma separated, each <b>METHOD template</b>. In a template
/// <b>{api}</b> is one or more lowercase letters, <b>{uid}</b> one or more letters, digits, <b>-</b>, <b>_</b> and <b>.</b> (not just
/// <b>.</b>) and <b>{name}</b> one or more letters and digits, each a whole path segment; <b>{?query}</b> at the end allows a
/// query of <b>&amp;</b>-joined <b>key=value</b> pairs, where a key starts with a letter and holds letters and digits and a value holds
/// letters, digits, <b>-</b> and <b>_</b>. A path with a query matches only a template that ends with <b>{?query}</b>.
Parameter ROUTES = "GET /api/SC/scdata/v1/{api}{?query},GET /api/SC/scdata/v1/{api}/{uid},PATCH /api/SC/scdata/v1/{api}/{uid},DELETE /api/SC/scdata/v1/{api}/{uid},GET /api/SC/scmodel/v1/objects,POST /api/SC/scmodel/v1/objects,GET /api/SC/scmodel/v1/objects/{name},POST /api/SC/scmodel/v1/attributes/{name},POST /api/SC/scbi/v1/kpi/definitions,GET /api/SC/scbi/v1/kpi/definitions/{name},GET /api/SC/scbi/v1/kpi/values/{name}{?query},PUT /api/SC/scbi/v1/kpi/definitions/{name},POST /api/SC/scbi/v1/kpiissues,POST /api/SC/scbi/v1/runissueanalysis/{uid},POST /api/SC/scbi/v1/completeissueworkflow/{uid}";

/// The class whose <b>Record</b> writes the call log row of each request <method>Rest</method> sends. A test
/// double may name another.
Parameter CALLLOG = "OcuRush.Store.CallLog";

/// The database resource the credential read needs: the resource of <parameter>CREDENTIALRESOURCES</parameter>,
/// without its permission. Makes no product call.
ClassMethod CredentialResource() As %String [ Private ]
{
    Return $Piece(..#CREDENTIALRESOURCES, ":", 1)
}

/// Exception (i), the service user's credential: returns the user name in <var>user</var> and the password
/// in <var>password</var> of the credential <parameter>CREDENTIAL</parameter>. The only place the credential's
/// password is read, and the only method that adds a role. The password is stored in a database that the roles
/// of an unauthenticated web application do not read, so when the process cannot read it the method adds
/// <parameter>CREDENTIALROLE</parameter> through the privileged routine application <parameter>CREDENTIALAPP</parameter>.
/// The added role ends when this method returns, on every path: the caller's roles are the same before and after.
ClassMethod ServiceCredential(Output user As %String, Output password As %String) As %Status [ Private ]
{
    Set user = "", password = ""
    New $ROLES
    Try {
        If '$System.Security.Check(..CredentialResource(), "READ") {
            $$$ThrowOnError($System.Security.AddRoles(..#CREDENTIALAPP))
        }
        Set tCredential = ##class(Ens.Config.Credentials).%OpenId(..#CREDENTIAL)
        If '$IsObject(tCredential) {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The credential " _ ..#CREDENTIAL _ " does not exist; the install makes it."))
        }
        Set user = tCredential.Username
        Set password = tCredential.Password
        If (user = "") || (password = "") {
            $$$ThrowStatus($$$ERROR($$$GeneralError, "The credential " _ ..#CREDENTIAL _ " could not be read: its user name or password is empty."))
        }
    } Catch ex {
        Set user = "", password = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// Sends the request <var>method</var> <var>path</var> to the product's documented REST API on
/// <parameter>HOST</parameter>:<parameter>PORT</parameter> (the instance's stored web port unless the class sets its own <parameter>PORT</parameter>), signed in as <parameter>OcuRush.Product.ServiceUser.SERVICEUSER</parameter> from its
/// credential, and returns the parsed JSON answer in <var>reply</var> (<b>%DynamicAbstractObject</b>; "" when
/// the answer has no body). <var>httpStatus</var> returns the HTTP status of the answer, 0 when no answer came (the
/// request was refused, the credential could not be read or the product did not answer). <var>path</var> must start with <parameter>RESTPREFIX</parameter> and, with <var>method</var>,
/// match an entry of <parameter>ROUTES</parameter>, else nothing is sent and no row is written. <var>body</var> (a dynamic object or array) is sent as JSON when given.
/// <var>context</var> (a dynamic object) may hold <b>run</b>, <b>day</b> and <b>eventUid</b>, which go to
/// the call log unchanged, and <b>log</b>: the number 0 makes the call write no call-log row (the public reads past their cap,
/// <method>OcuRush.Engine.Lots.NextInStock</method>); any other value, or none, writes the row. Refuses, before it sends anything and without a row, arguments <method>Refusal</method>
/// names. Writes one <class>OcuRush.Store.CallLog</class> row for every request it sends (none when <b>context.log</b> is 0),
/// with HTTP status 0 when no answer came. A status other than 2xx, and a failure to reach the product, come
/// back as an error status in plain words that names the method and path, and holds the product's own
/// message once. An error status it returns never holds the password it signed in with, an <b>Authorization</b> header or the login of a URL: where the
/// text would hold one (a product message or a transport error that echoes the request), <method>Scrub</method> replaces it, so no caller can
/// pass it on to a log (AD-13). The top-level <b>Message</b> and <b>summary</b> of a 2xx JSON answer are scrubbed the same way, so a concern
/// class that builds an error from such an answer (a refused KPI definition) gets them clean. Writes nothing to the current device.
ClassMethod Rest(method As %String, path As %String, body As %DynamicAbstractObject = "", Output reply, context As %DynamicObject = "", Output httpStatus As %Integer) As %Status
{
    Set reply = "", httpStatus = 0
    Set tMethod = $ZConvert(method, "U")
    Set tRefusal = ..Refusal(tMethod, path, body, context)
    If tRefusal '= "" Return $$$ERROR($$$GeneralError, ..Scrub(tRefusal _ " Nothing was sent."))
    Set tSC = ..ServiceCredential(.tUser, .tPassword)
    If $$$ISERR(tSC) Return tSC
    Set tRun = "", tDay = "", tUid = "", tWrite = 1
    If context '= "" {
        Set tRun = context.%Get("run"), tDay = context.%Get("day"), tUid = context.%Get("eventUid")
        If context.%IsDefined("log") && (context.%Get("log") = 0) && (context.%Get("log") '= "") Set tWrite = 0
    }
    Set tRequest = ##class(%Net.HttpRequest).%New()
    Set tRequest.Server = ..#HOST
    Set tPort = $Select(..#PORT '= ##class(OcuRush.Product.Gateway).#PORT: ..#PORT, 1: ##class(OcuRush.Engine.Config).WebPort())
    Set tRequest.Port = tPort
    Set tRequest.Timeout = ..#TIMEOUT
    Set tRequest.Username = tUser
    Set tRequest.Password = tPassword
    Set tRequest.Https = 0
    Set tRequest.FollowRedirect = 0
    If body '= "" {
        Set tRequest.ContentType = "application/json"
        Set tRequest.ContentCharset = "UTF-8"
        Set tRequest.EntityBody = ##class(%Stream.TmpCharacter).%New()
        Do tRequest.EntityBody.Write(body.%ToJSON())
    }
    Set tStatus = 0, tReply = "", tMs = 0
    Set tCapture = ..CaptureStart()
    Set tStart = $ZHorolog
    Try {
        Set tSC = tRequest.Send(tMethod, path)
        Set tMs = $Number(($ZHorolog - tStart) * 1000, 1)
        If $$$ISOK(tSC) {
            Set tStatus = +tRequest.HttpResponse.StatusCode
            Set tSC = ..ReadReply(tRequest.HttpResponse.Data, .tReply)
            If ($$$ISERR(tSC)) && (tStatus >= 200) && (tStatus < 300) {
                Set tSC = $$$ERROR($$$GeneralError, "The product answered " _ tMethod _ " " _ path _ " with HTTP " _ tStatus _ " but its answer is not JSON: " _ ..ProductMessage($System.Status.GetOneStatusText(tSC)))
            } ElseIf (tStatus < 200) || (tStatus > 299) {
                Set tSC = $$$ERROR($$$GeneralError, ..ErrorText(tMethod, path, tStatus, tReply))
            }
        } Else {
            Set tStatus = 0
            Set tSC = $$$ERROR($$$GeneralError, "The product at " _ ..#HOST _ ":" _ tPort _ " did not answer " _ tMethod _ " " _ path _ ": " _ ..ProductMessage($System.Status.GetOneStatusText(tSC)))
        }
    } Catch ex {
        Set tMs = $Number(($ZHorolog - tStart) * 1000, 1)
        Set tStatus = 0
        Set tSC = $$$ERROR($$$GeneralError, "The product at " _ ..#HOST _ ":" _ tPort _ " did not answer " _ tMethod _ " " _ path _ ": " _ ..ProductMessage(ex.DisplayString()))
    }
    Do ..CaptureStop(tCapture)
    Set httpStatus = tStatus
    Set tLog = $Select(tWrite: $ClassMethod(..#CALLLOG, "Record", tMethod, path, tStatus, tMs, tRun, tDay, tUid), 1: $$$OK)
    If $$$ISOK(tSC) {
        If $$$ISERR(tLog) {
            Set tSC = $$$ERROR($$$GeneralError, "The call " _ tMethod _ " " _ path _ " worked but its call log row was not written: " _ ..ProductMessage($System.Status.GetOneStatusText(tLog)))
        } Else {
            If $IsObject(tReply) && tReply.%IsA("%Library.DynamicObject") {
                For tKey = "Message", "summary" {
                    Set tValue = tReply.%Get(tKey)
                    If $IsObject(tValue) || (tValue = "") Continue
                    Set tClean = ..Scrub(tValue, tPassword, tUser)
                    If tClean '= tValue Do tReply.%Set(tKey, tClean)
                }
            }
            Set reply = tReply
        }
    } ElseIf $$$ISERR(tLog) {
        Set tSC = $$$ERROR($$$GeneralError, ..ProductMessage($System.Status.GetOneStatusText(tSC)) _ " Its call log row was not written either: " _ ..ProductMessage($System.Status.GetOneStatusText(tLog)))
    }
    If $$$ISERR(tSC) {
        Set tText = $System.Status.GetErrorText(tSC), tClean = ..Scrub(tText, tPassword, tUser)
        If tClean '= tText Set tSC = $$$ERROR($$$GeneralError, ..ProductMessage(tClean))
    }
    Return tSC
}

/// <var>text</var> as it may leave the gateway in an error (AD-13, the lead's ruling U-42): the value of an <b>Authorization</b> header, of
/// any scheme (the text from the colon or equals sign to the end of its line), is replaced by <b>(withheld)</b>; the <b>user:password@</b> of a
/// URL (<b>scheme://user:password@host</b>) is removed; then, when <var>user</var> and <var>password</var> are not "", every occurrence of
/// their Basic token (the Base64 of <b>user:password</b>, which decodes to the password) is replaced by <b>(withheld)</b>; and then every
/// occurrence of <var>password</var>, when it is not "", is replaced by <b>(the service password, withheld)</b>. <method>Rest</method> scrubs
/// every error status it returns, and the message of a 2xx answer, with the user and password it signed in with, so a product message or a
/// transport error that echoes the request, its header or its URL never reaches a caller or a log; its refusal (nothing sent, no credential
/// read) gets the structural rules. A concern class that builds an error from a reply passes "" and gets the structural rules. The scheme of
/// a URL is matched from the start of its run of scheme characters only, so a long text is read in linear time. Pure: reads no credential
/// and makes no product call.
ClassMethod Scrub(text As %String, password As %String = "", user As %String = "") As %String
{
    Set tText = $Get(text)
    Set tText = ##class(%Regex.Matcher).%New("(?i)(authorization[""']?[ \t]*[:=][ \t]*)[^\r\n]*", tText).ReplaceAll("$1(withheld)")
    Set tText = ##class(%Regex.Matcher).%New("(?i)(?<![a-z0-9+.\-])([a-z0-9+.\-]++://)[^\s/@:]*:[^\s/]*@", tText).ReplaceAll("$1")
    If (password '= "") && (user '= "") && (tText '= "") Set tText = $Replace(tText, $System.Encryption.Base64Encode(user _ ":" _ password, 1), "(withheld)")
    If (password '= "") && (tText '= "") Set tText = $Replace(tText, password, "(the service password, withheld)")
    Return tText
}

/// The reason <method>Rest</method> sends nothing for these arguments, or "" when it sends them: a method other
/// than GET, POST, PUT, PATCH or DELETE; a <var>path</var> that does not start with <parameter>RESTPREFIX</parameter>,
/// is longer than the call log keeps, or holds a space, a control character, a backslash, a <b>#</b> or two dots
/// in a row (<b>..</b>, also as <b>%2e</b>); a <var>body</var> that is neither "" nor a dynamic object or array; a
/// <var>context</var> that is neither "" nor a dynamic object, or whose <b>run</b> or <b>day</b> is not a whole
/// number or whose <b>eventUid</b> is longer than the call log keeps; and, after those, a method and path pair that
/// matches no entry of <method>Routes</method> (<method>OnRoute</method>). Makes no product call.
ClassMethod Refusal(method As %String, path As %String, body, context) As %String [ Private ]
{
    If '$ListFind($ListBuild("GET", "POST", "PUT", "PATCH", "DELETE"), method) {
        Return "The method '" _ method _ "' is not one the gateway sends."
    }
    If ($Extract(path, 1, $Length(..#RESTPREFIX)) '= ..#RESTPREFIX) || ($Length(path) > 2000) || (path ? .E1C.E) || (path [ " ") || (path [ "\") || (path [ "#") || ($ZConvert(path, "L") [ "%2e") || (path [ "..") {
        Return "The gateway sends only paths that start " _ ..#RESTPREFIX _ ", are at most 2000 characters and hold no space, control character, backslash, # or two dots in a row, so '" _ $Extract(path, 1, 200) _ "' was refused."
    }
    If (body '= "") && ('$IsObject(body) || 'body.%IsA("%Library.DynamicAbstractObject")) {
        Return "The body must be a dynamic object or array."
    }
    If context '= "" {
        If '$IsObject(context) || 'context.%IsA("%Library.DynamicObject") Return "The context must be a dynamic object."
        For tKey = "run", "day" {
            Set tValue = context.%Get(tKey)
            If (tValue '= "") && (tValue '? 1.N) Return "The context's " _ tKey _ " must be a whole number."
        }
        If $Length(context.%Get("eventUid")) > 200 Return "The context's eventUid is longer than 200 characters."
    }
    If '..OnRoute(method, path) {
        Return "The route " _ method _ " " _ $Extract(path, 1, 200) _ " is not one the game sends."
    }
    Return ""
}

/// The method and path pairs <method>Rest</method> sends, as <parameter>ROUTES</parameter> lists them. A test double
/// overrides it to add the routes its test needs.
ClassMethod Routes() As %String [ Private ]
{
    Return ..#ROUTES
}

/// 1 when the method <var>method</var> and the path <var>path</var> match an entry of <method>Routes</method>: the same method and
/// a template whose segments the path's segments fit (see <parameter>ROUTES</parameter>). Makes no product call.
ClassMethod OnRoute(method As %String, path As %String) As %Boolean [ Private ]
{
    Set tBase = $Piece(path, "?", 1), tQuery = $Piece(path, "?", 2, *), tHasQuery = (path [ "?")
    Set tRoutes = ..Routes()
    For i = 1:1:$Length(tRoutes, ",") {
        Set tEntry = $Piece(tRoutes, ",", i)
        If $Piece(tEntry, " ", 1) '= method Continue
        Set tTemplate = $Piece(tEntry, " ", 2)
        Set tQueryAllowed = ($Extract(tTemplate, *-7, *) = "{?query}")
        If tQueryAllowed Set tTemplate = $Extract(tTemplate, 1, *-8)
        If tHasQuery && ('tQueryAllowed || '..QueryFits(tQuery)) Continue
        If ..SegmentsFit(tTemplate, tBase) Return 1
    }
    Return 0
}

/// 1 when each segment of <var>path</var> fits the same segment of <var>template</var>: the same text for a literal segment, or the
/// kind of text its placeholder names (see <parameter>ROUTES</parameter>); the two have the same number of segments. Makes no product call.
ClassMethod SegmentsFit(template As %String, path As %String) As %Boolean [ Private ]
{
    If $Length(template, "/") '= $Length(path, "/") Return 0
    For j = 1:1:$Length(template, "/") {
        Set tPart = $Piece(template, "/", j), tSegment = $Piece(path, "/", j)
        Set tFits = $Case(tPart, "{api}": (tSegment ? 1.L), "{uid}": ((tSegment ? 1.(1AN,1"-",1"_",1".")) && (tSegment '= ".")), "{name}": (tSegment ? 1.AN), : (tSegment = tPart))
        If 'tFits Return 0
    }
    Return 1
}

/// 1 when <var>query</var> is one or more <b>key=value</b> pairs joined by <b>&amp;</b>, each key starting with a letter and holding
/// letters and digits and each value holding letters, digits, <b>-</b> and <b>_</b>. Makes no product call.
ClassMethod QueryFits(query As %String) As %Boolean [ Private ]
{
    If query = "" Return 0
    For j = 1:1:$Length(query, "&") {
        Set tPair = $Piece(query, "&", j)
        If (tPair '? 1A.AN1"=".(1AN,1"-",1"_")) || ($Piece(tPair, "=", 2) = "") Return 0
    }
    Return 1
}

/// Reads the answer body <var>stream</var> into <var>reply</var>: the parsed JSON, or "" when the body is
/// empty. Returns an error status when the body is not JSON; <var>reply</var> is "" then.
ClassMethod ReadReply(stream As %Stream.Object, Output reply) As %Status [ Private ]
{
    Set reply = ""
    If '$IsObject(stream) || (stream.Size = 0) Return $$$OK
    Try {
        Do stream.Rewind()
        Set reply = {}.%FromJSON(stream)
    } Catch ex {
        Set reply = ""
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The plain words for an answer with HTTP status <var>status</var> to <var>method</var> <var>path</var>:
/// they name all three and hold the product's <b>Message</b> (read from <var>reply</var>) once. A reply with no
/// <b>Message</b> may hold a <b>summary</b> instead (the product's 500 answers do); its text is used with the
/// <b>ERROR #n: </b> prefix removed and <b>&amp;lt;</b>, <b>&amp;gt;</b> and <b>&amp;amp;</b> decoded. Makes no product call.
ClassMethod ErrorText(method As %String, path As %String, status As %Integer, reply) As %String
{
    Set tMessage = ""
    If $IsObject(reply), reply.%IsA("%Library.DynamicObject") {
        Set tMessage = reply.%Get("Message")
        If $IsObject(tMessage) Set tMessage = ""
        If tMessage = "" {
            Set tMessage = reply.%Get("summary")
            If $IsObject(tMessage) Set tMessage = ""
            Set tMessage = $Replace($Replace($Replace(..ProductMessage(tMessage), "&lt;", "<"), "&gt;", ">"), "&amp;", "&")
        }
    }
    Set tMessage = ..ProductMessage(tMessage)
    Set tText = "The product answered " _ method _ " " _ path _ " with HTTP " _ status
    Return tText _ $Select(tMessage = "": " and no message.", 1: ": " _ tMessage)
}

/// <var>text</var> without any leading <b>ERROR #n: </b> prefixes, so that wrapping a product message in
/// a new status does not show the prefix twice. Makes no product call.
ClassMethod ProductMessage(text As %String) As %String
{
    While text ? 1"ERROR #"1.N1": ".E {
        Set text = $Piece(text, ": ", 2, *)
    }
    Return text
}

/// Exception (i), <b>test support</b>: 1 when the service credential's current password occurs in
/// <var>text</var>, 0 when it does not, and -1 when the credential cannot be read, so nothing was searched.
/// Never returns or prints the password.
ClassMethod SecretIn(text As %String) As %Integer
{
    If $$$ISERR(..ServiceCredential(.tUser, .tPassword)) || (tPassword = "") Return -1
    Return ..Contains(text, tPassword)
}

/// 1 when <var>text</var> holds <var>password</var>, else 0. Makes no product call.
ClassMethod Contains(text As %String, password As %String) As %Boolean [ Private ]
{
    Return ''$Find(text, password)
}

/// Exception (i), <b>test support</b>: 1 when the search <method>SecretIn</method> makes finds the credential's
/// password in a text that holds it and does not find it in a text that holds only its first 31 characters; else 0. Never returns or
/// prints the password.
ClassMethod SearchControl() As %Boolean
{
    If $$$ISERR(..ServiceCredential(.tUser, .tPassword)) || (tPassword = "") Return 0
    Return ..Contains("log: " _ tPassword _ " end", tPassword) && '..Contains("log: " _ $Extract(tPassword, 1, 31) _ " end", tPassword)
}

/// Exception (i), <b>test support</b>: runs <method>ServiceCredential</method> in this process and returns a
/// dynamic object with <b>read</b> (a password came back), <b>rolesBefore</b>, <b>rolesAfter</b> (the
/// process's roles before the read and after it) and <b>canReadAfter</b> (1 when the process can read
/// <parameter>CREDENTIALRESOURCES</parameter>' database after the read). Never returns the password.
ClassMethod CredentialReadProbe() As %DynamicObject
{
    Set tBefore = $ROLES
    Set tSC = ..ServiceCredential(.tUser, .tPassword)
    Set tResult = {"read": (tPassword '= ""), "status": ($Select($$$ISOK(tSC): "", 1: $System.Status.GetOneStatusText(tSC))), "rolesBefore": (tBefore), "rolesAfter": ($ROLES), "canReadAfter": (''$System.Security.Check(..CredentialResource(), "READ"))}
    Return tResult
}

/// Sends the current device's output to a temporary file; returns what
/// <method>CaptureStop</method> needs to undo it.
ClassMethod CaptureStart() As %List [ Private ]
{
    Set tFile = ##class(%File).TempFilename("txt")
    Set tIO = $IO
    Open tFile:"WS":5
    If '$Test Return $ListBuild(tIO, "")
    Use tFile
    Return $ListBuild(tIO, tFile)
}

/// Restores the device saved by <method>CaptureStart</method> and discards the captured output.
ClassMethod CaptureStop(capture As %List) [ Private ]
{
    Set tIO = $ListGet(capture, 1), tFile = $ListGet(capture, 2)
    If tFile = "" Return
    Use tIO
    Close tFile
    Do ##class(%File).Delete(tFile)
}

}
