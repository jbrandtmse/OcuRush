/// A helper of the weather tests (no test of its own): a local forecast service on 127.0.0.1 that no test reaches the real service
/// through. <method>Start</method> writes the stub's script (XData <b>Script</b>, standard library only) to a temporary folder, starts it as a
/// separate process with the instance's own Python, and waits for the file that holds the port it listens on. The stub serves one request
/// and ends, or ends after 30 seconds when none comes; before it answers it writes the request's path, <b>User-Agent</b> and <b>Accept</b>, one to
/// a line, to a file that <method>Seen</method> reads. Every temporary file the class makes is removed by <method>Clean</method>. Its modes: <b>ok &lt;body file&gt;</b> (200 with the file's bytes), <b>fail &lt;code&gt;</b> (that
/// status, body <b>{}</b>), <b>slow &lt;seconds&gt;</b> (waits, then 200 with <b>{}</b>) and <b>points &lt;body file&gt;</b> (200 with the file's bytes, as the
/// forecast service's answer for a point). <method>Body</method> writes a body file. Abstract: the test manager does not run it.
Class OcuRush.Test.WeatherStub Extends %RegisteredObject [ Abstract ]
{

/// The seconds <method>Start</method> waits for the stub to say which port it listens on.
Parameter READYSECONDS = 5;

/// The path of the address the stub serves, for the forecast and for a point alike.
Parameter PATH = "/forecast/hourly";

/// The script of the stub: <b>&lt;mode&gt; &lt;argument&gt; &lt;ready file&gt; &lt;request file&gt;</b> on the command line.
XData Script [ MimeType = text/plain ]
{
import http.server
import socketserver
import sys
from time import sleep

mode, arg, ready, seen = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        status, body = 200, b"{}"
        with open(seen, "w") as f:
            f.write(self.path + "\n" + self.headers.get("User-Agent", "") + "\n" + self.headers.get("Accept", "") + "\n")
        if mode == "slow":
            sleep(float(arg))
        elif mode == "fail":
            status = int(arg)
        else:
            with open(arg, "rb") as f:
                body = f.read()
        try:
            self.send_response(status)
            self.send_header("Content-Type", "application/geo+json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        except Exception:
            pass

    def log_message(self, *args):
        pass


class Server(http.server.HTTPServer):
    timeout = 30

    def handle_error(self, request, client_address):
        pass


server = Server(("127.0.0.1", 0), Handler)
with open(ready, "w") as f:
    f.write(str(server.server_address[1]))
server.handle_request()
}

/// Starts the stub in <var>mode</var> (<b>ok</b>, <b>fail</b>, <b>slow</b> or <b>points</b>) with <var>arg</var> (the body file, the status or the
/// seconds) and returns in <var>url</var> its address, <b>http://127.0.0.1:&lt;port&gt;/forecast/hourly</b>, once the stub says it listens. Returns an
/// error, with <var>url</var> "", when it does not within <parameter>READYSECONDS</parameter>.
ClassMethod Start(mode As %String, arg As %String, Output url As %String) As %Status
{
    Set url = ""
    Set tBase = ##class(%File).TempFilename("stub")
    Set tScript = tBase _ ".py", tReady = tBase _ ".ready", tSeen = tBase _ ".seen"
    Do ..Keep(tBase), ..Keep(tScript), ..Keep(tReady), ..Keep(tSeen)
    Set ^||OcuRush.WeatherStub("seen") = tSeen
    Set tStream = ##class(%Stream.FileCharacter).%New()
    Set tSC = tStream.LinkToFile(tScript)
    If $$$ISERR(tSC) Return tSC
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Script")
    Set tSC = tStream.CopyFrom(tXData.Data)
    If $$$ISERR(tSC) Return tSC
    Set tSC = tStream.%Save()
    If $$$ISERR(tSC) Return tSC
    Set tPython = ##class(%File).NormalizeFilename("bin/irispython", ##class(%SYSTEM.Util).InstallDirectory())
    Set tRC = $ZF(-100, "/ASYNC", tPython, tScript, mode, arg, tReady, tSeen)
    If tRC '= 0 Return $$$ERROR($$$GeneralError, "The stub did not start (code " _ tRC _ ").")
    For i = 1:1:..#READYSECONDS * 50 {
        If ##class(%File).Exists(tReady) {
            Set tFile = ##class(%Stream.FileCharacter).%New()
            Do tFile.LinkToFile(tReady)
            Set tPort = tFile.Read(10)
            If tPort '= "" Set url = "http://127.0.0.1:" _ tPort _ ..#PATH Return $$$OK
        }
        Hang 0.02
    }
    Return $$$ERROR($$$GeneralError, "The stub did not say its port within " _ ..#READYSECONDS _ " seconds.")
}

/// The path, <b>User-Agent</b> and <b>Accept</b> of the request the stub last started by this process received, as <b>{path, userAgent, accept}</b>;
/// each is "" while it has received none.
ClassMethod Seen() As %DynamicObject
{
    Set tPath = $Get(^||OcuRush.WeatherStub("seen")), tLines = ["", "", ""]
    If (tPath '= "") && ##class(%File).Exists(tPath) {
        Set tFile = ##class(%Stream.FileCharacter).%New()
        Do tFile.LinkToFile(tPath)
        For i = 0:1:2 {
            Do tLines.%Set(i, $Translate(tFile.ReadLine(), $Char(13, 10)))
        }
    }
    Return {"path": (tLines.%Get(0)), "userAgent": (tLines.%Get(1)), "accept": (tLines.%Get(2))}
}

/// Notes the temporary file <var>path</var> for <method>Clean</method>.
ClassMethod Keep(path As %String) [ Private ]
{
    Set ^||OcuRush.WeatherStub("file", $Increment(^||OcuRush.WeatherStub("file"))) = path
}

/// Removes every temporary file this process's calls of <method>Start</method> and <method>Body</method> made, and forgets its record of them. A stub that is still waiting is left to end by itself (30 seconds at most).
ClassMethod Clean()
{
    Set tN = ""
    For {
        Set tN = $Order(^||OcuRush.WeatherStub("file", tN), 1, tPath)
        Quit:tN=""
        Do ##class(%File).Delete(tPath)
    }
    Kill ^||OcuRush.WeatherStub
}

/// Writes <var>text</var> to a temporary file and returns its path: the body file of a stub in the mode <b>ok</b> or <b>points</b>.
ClassMethod Body(text As %String) As %String
{
    Set tPath = ##class(%File).TempFilename("body")
    Do ..Keep(tPath)
    Set tStream = ##class(%Stream.FileCharacter).%New()
    Set tStream.TranslateTable = "UTF8"
    Do tStream.LinkToFile(tPath)
    Do tStream.Write(text)
    Do tStream.%Save()
    Return tPath
}

}
