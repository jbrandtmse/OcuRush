/// The day's weather reading (AD-14, AD-5): the logic behind <b>OcuRush Weather</b>, the production item that has no polling.
/// <p><method>Call</method> runs in the advance, after the plan and before phase 1, with no world lock held: it records the day's call
/// (<class>OcuRush.Store.WeatherCall</class>), which <b>OcuRush Entry</b>'s polling job hands to <b>OcuRush Weather</b>, waits for its
/// outcome for at most <parameter>WAITSECONDS</parameter> and reads the day's <b>HumidityReading</b> row back through the gateway.
/// <method>Take</method> runs in the item's job: it refuses a request of another run or during a reset, makes the reading from the live
/// forecast (<method>Fetch</method>, at most <parameter>FETCHSECONDS</parameter>) or, in recorded mode and on any live failure, from the
/// day's recorded sample of the accepted season, and writes the day's one row through
/// <method>OcuRush.Product.World.InsertReading</method> under the world lock. A failed live fetch is logged as <b>weather-fallback</b> and
/// recorded in the reading's payload. Every reading, live or recorded, comes through <method>Hours</method>: a sample keeps the forecast
/// service's own shape.</p>
/// <p>The embedded Python of <method>Fetch</method>, <method>Resolve</method> and <method>Hours</method> uses only the standard library
/// and reads no clock; the fetch time of a live reading is <method>OcuRush.Store.CallLog.Stamp</method> and the fetch's duration is
/// measured with <method>OcuRush.Engine.Advance.Now</method> (AD-19).</p>
Class OcuRush.Engine.Weather Extends %RegisteredObject
{

/// The forecast service's address for a point: the hourly-forecast address is read from its answer for the warehouse's coordinates.
Parameter POINTSURL = "https://api.weather.gov/points/";

/// What a live hourly-forecast address starts with.
Parameter FORECASTPREFIX = "https://api.weather.gov/gridpoints/";

/// What a live hourly-forecast address ends with.
Parameter FORECASTSUFFIX = "/forecast/hourly";

/// The <b>User-Agent</b> of every request: the application's name only.
Parameter USERAGENT = "OcuRush";

/// The seconds after which a live fetch gives up (AD-14).
Parameter FETCHSECONDS = 3;

/// The hours a reading holds: the first hourly periods of a forecast, as UTC hours.
Parameter HOURS = 24;

/// The seconds <method>Call</method> waits for the item's outcome.
Parameter WAITSECONDS = 6;

/// The seconds between two reads of the call's outcome while <method>Call</method> waits.
Parameter POLLSECONDS = 0.02;

/// The <b>Source</b> of the engine log's rows of <method>Take</method>.
Parameter SOURCE = "OcuRush.Engine.Weather:Take";

/// The class whose <b>Now</b> is the elapsed-time counter (AD-19).
Parameter COUNTER = "OcuRush.Engine.Advance";

/// The gateway's data API name of the readings.
Parameter READINGS = "humidityreadings";

/// The gateway's data API name of the product's locations.
Parameter LOCATIONS = "locations";

/// The mode the game plays in: the process's override (<method>Recorded</method>) when one is set, else the stored weather mode
/// (<method>OcuRush.Engine.Config.WeatherMode</method>), <b>live</b> or <b>recorded</b>.
ClassMethod Mode() As %String
{
    Set tOverride = $Get(^||OcuRush.Weather("mode"))
    Return $Select(tOverride '= "": tOverride, 1: ##class(OcuRush.Engine.Config).WeatherMode())
}

/// Sets (<var>on</var> 1) or removes (0) this process's override that makes <method>Mode</method> <b>recorded</b>. Only the play-through uses it.
ClassMethod Recorded(on As %Boolean)
{
    If on {
        Set ^||OcuRush.Weather("mode") = "recorded"
    } Else {
        Kill ^||OcuRush.Weather("mode")
    }
}

/// The name of the recorded sample of the date <var>date</var> in <b>design.weather</b> of <var>season</var> (an
/// <class>OcuRush.Content.Season</class>), or "" when the design names none. Pure.
ClassMethod SampleFor(season As %RegisteredObject, date As %String) As %String
{
    For i = 1:1:season.design.weather.Count() {
        Set tDay = season.design.weather.GetAt(i)
        If tDay.date = date Return tDay.sample
    }
    Return ""
}

/// The uid of the reading of day <var>day</var> in run <var>run</var>: <b>OCR-&lt;run&gt;-D&lt;day&gt;-humidity-1</b> (AD-5).
ClassMethod Uid(run As %Integer, day As %Integer) As %String
{
    Return ##class(OcuRush.Engine.Snapshot).#GAMEPREFIX _ run _ "-D" _ day _ "-humidity-1"
}

/// The advance's call, with no world lock held: records the call of run <var>run</var> for day <var>day</var> (game date <var>date</var>,
/// recorded sample <var>sample</var>) with the process's <method>Mode</method>, waits for its outcome for at most
/// <parameter>WAITSECONDS</parameter> (the elapsed-time counter, polling every <parameter>POLLSECONDS</parameter>) and, when the outcome is
/// <b>written</b>, reads the day's row back through <method>OcuRush.Product.Dataset.GetRecord</method> with the run, day and uid as the call
/// context. <var>reading</var> is <b>{uid, peakHumidity, peakAt, fetchedAt, mode, source, payload}</b>, the payload parsed. A call whose
/// reading was written by an earlier advance of the same day sends no request and reads the row back. Any other outcome, or none, is an
/// error that names the day and says the day was not played.
ClassMethod Call(run As %Integer, day As %Integer, date As %String, sample As %String, Output reading As %DynamicObject) As %Status
{
    Set reading = ""
    Try {
        Set tUid = ..Uid(run, day)
        Set tId = ##class(OcuRush.Store.WeatherCall).Arm(run, day, date, ..Mode(), sample)
        Set tBegan = $ClassMethod(..#COUNTER, "Now"), tOutcome = ""
        For {
            Set tOutcome = ##class(OcuRush.Store.WeatherCall).OutcomeOf(tId)
            If tOutcome '= "" Quit
            If $ClassMethod(..#COUNTER, "Now") - tBegan >= ..#WAITSECONDS Quit
            Hang ..#POLLSECONDS
        }
        If tOutcome '= "written" {
            Return $$$ERROR($$$GeneralError, "The weather reading of day " _ day _ " was not written (" _ $Select(tOutcome '= "": tOutcome, 1: "no answer within " _ ..#WAITSECONDS _ " seconds") _ "), so the day was not played.")
        }
        Set tSC = ##class(OcuRush.Product.Dataset).GetRecord(..#READINGS, tUid, .tRecord, {"run": (run), "day": (day), "eventUid": (tUid)}, .tHttp)
        If $$$ISERR(tSC) || '$IsObject(tRecord) {
            Return $$$ERROR($$$GeneralError, "The weather reading of day " _ day _ " was not read back (HTTP " _ tHttp _ "), so the day was not played.")
        }
        Set reading = {"uid": (tRecord.uid), "peakHumidity": (tRecord.peakHumidity), "peakAt": (tRecord.peakAt), "fetchedAt": (tRecord.fetchedAt), "mode": (tRecord.mode), "source": (tRecord.source), "payload": ({}.%FromJSON(tRecord.payload))}
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The item's work for one request. In order: a reset in progress, or a run that is not the current run, ends with <var>outcome</var>
/// <b>refused</b> and one refusal row of <class>OcuRush.Engine.Log</class> (<b>resetting</b> or <b>stale-run</b>), and nothing is fetched. In
/// <b>live</b> mode, with no stored address the fallback code is <b>no-url</b>; otherwise <method>Fetch</method> gets the stored address, timed with
/// <method>OcuRush.Engine.Advance.Now</method>, and an error code of the fetch, or <method>Hours</method> failing on its text (<b>bad-answer</b>),
/// is the fallback code. A live reading has the address as its source, the fetch time as <method>OcuRush.Store.CallLog.Stamp</method>
/// cut to whole seconds and the stored coordinates. Otherwise, and on any fallback, the reading is the hours of the accepted season's
/// sample <var>sample</var> (<method>OcuRush.Season.Active.Copy</method>) with the sample's own source, fetch time and coordinates; a fallback
/// adds one <b>weather-fallback</b> failure row, with the code and its detail, and the payload's <b>fallback</b> and <b>fetchMs</b>. Under the world
/// lock the run is checked again and the row is written (<method>OcuRush.Product.World.InsertReading</method>); when that fails and the product
/// holds the day's row all the same, the outcome is <b>written</b>; a failure otherwise is <b>failed</b>, with a <b>weather-error</b> row.
/// <var>outcome</var> is <b>written</b>, <b>refused</b> or <b>failed</b>. Never throws and never holds the lock across a product call.
/// Returns an error, with <var>outcome</var> <b>failed</b>, when the reading was not written.
ClassMethod Take(run As %Integer, day As %Integer, date As %String, mode As %String, sample As %String, Output outcome As %String) As %Status
{
    Set outcome = "failed", tUid = ..Uid(run, day), tLocked = 0
    Try {
        Set tCode = ..Stale(run)
        If tCode '= "" {
            Set outcome = "refused"
            Do ..Stopped(tCode, run, day, tUid)
            Return $$$OK
        }
        Do ..Make(run, day, date, mode, sample, tUid, .tRow)
        If tRow.error '= "" {
            Do ##class(OcuRush.Engine.Log).Failure(..#SOURCE, "weather-error", tRow.error, run, day, tUid)
            Return $$$ERROR($$$GeneralError, tRow.error)
        }
        Set tSC = ##class(OcuRush.Engine.WorldLock).Take()
        If $$$ISERR(tSC) {
            Set tText = ..StatusText(tSC)
            Do ##class(OcuRush.Engine.Log).Failure(..#SOURCE, "weather-error", tText, run, day, tUid)
            Return $$$ERROR($$$GeneralError, tText)
        }
        Set tLocked = 1
        Set tCode = ..Stale(run)
        If tCode '= "" {
            Set outcome = "refused"
            Do ##class(OcuRush.Engine.WorldLock).Release()
            Set tLocked = 0
            Do ..Stopped(tCode, run, day, tUid)
            Return $$$OK
        }
        Set tInsert = ##class(OcuRush.Product.World).InsertReading(tUid, run, day, date, tRow.peak, tRow.peakAt, tRow.fetchedAt, tRow.mode, tRow.source, tRow.payload.%ToJSON())
        Do ##class(OcuRush.Engine.WorldLock).Release()
        Set tLocked = 0
        If $$$ISOK(tInsert) {
            Set outcome = "written"
            Return $$$OK
        }
        Do ##class(OcuRush.Product.Dataset).GetRecord(..#READINGS, tUid, , {"run": (run), "day": (day), "eventUid": (tUid)}, .tHttp)
        If tHttp = 200 {
            Set outcome = "written"
            Return $$$OK
        }
        Set tText = ..StatusText(tInsert)
        Do ##class(OcuRush.Engine.Log).Failure(..#SOURCE, "weather-error", tText, run, day, tUid)
        Return $$$ERROR($$$GeneralError, tText)
    } Catch ex {
        If tLocked Do ##class(OcuRush.Engine.WorldLock).Release()
        Set outcome = "failed"
        Do ##class(OcuRush.Engine.Log).Failure(..#SOURCE, "weather-error", ex.DisplayString(), run, day, tUid)
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The code of the refusal of work for run <var>run</var>: <b>resetting</b> while a reset is in progress, <b>stale-run</b> when <var>run</var>
/// is not the current run, else "".
ClassMethod Stale(run As %Integer) As %String [ Private ]
{
    If ##class(OcuRush.Engine.Reset).InProgress() Return "resetting"
    Return $Select(run '= ##class(OcuRush.Engine.Reset).Run(): "stale-run", 1: "")
}

/// Records one refusal row for the stopped work of the reading <var>uid</var> with the code <var>code</var> (<method>Stale</method>).
ClassMethod Stopped(code As %String, run As %Integer, day As %Integer, uid As %String) [ Private ]
{
    Do ##class(OcuRush.Engine.Log).Refusal(..#SOURCE, code, "The weather reading " _ uid _ " was stopped: " _ $Select(code = "resetting": "a reset is in progress.", 1: "the current run is not " _ run _ "."), run, day, uid)
}

/// The text of <var>status</var> without its <b>ERROR #n:</b> prefix.
ClassMethod StatusText(status As %Status) As %String [ Private ]
{
    Set tText = $System.Status.GetErrorText(status)
    If $Match(tText, "(?s)ERROR #\d+: .*") Set tText = $Piece(tText, ": ", 2, *)
    Return tText
}

/// Makes the reading of <method>Take</method> in <var>row</var>: <b>{mode, source, fetchedAt, peak, peakAt, payload}</b> with the payload an
/// object, or <b>{error}</b> with plain words when no reading could be made.
ClassMethod Make(run As %Integer, day As %Integer, date As %String, mode As %String, sample As %String, uid As %String, Output row As %DynamicObject) [ Private ]
{
    Set row = {"error": ""}, tFallback = "", tHours = "", tFetchMs = ""
    If mode = "live" {
        Set tUrl = ##class(OcuRush.Engine.Config).WeatherUrl()
        If tUrl = "" {
            Set tFallback = "no-url", tDetail = "no forecast address is stored"
        } Else {
            Set tBegan = $ClassMethod(..#COUNTER, "Now")
            Set tAnswer = {}.%FromJSON(..Fetch(tUrl, ..#FETCHSECONDS, ..#USERAGENT))
            Set tFetchMs = (($ClassMethod(..#COUNTER, "Now") - tBegan) * 1000) \ 1
            If tAnswer.%Get("error") '= "" {
                Set tFallback = tAnswer.error, tDetail = tAnswer.%Get("detail")
            } Else {
                Set tParsed = {}.%FromJSON(..Hours(tAnswer.text))
                If tParsed.%Get("error") '= "" {
                    Set tFallback = tParsed.error, tDetail = tParsed.%Get("detail")
                } Else {
                    Set tHours = tParsed.hours
                    Set row.mode = "live", row.source = tUrl, row.fetchedAt = $Extract(##class(OcuRush.Store.CallLog).Stamp(), 1, 19) _ "Z", tPoint = ##class(OcuRush.Engine.Config).WeatherPoint()
                }
            }
        }
    }
    If tHours = "" {
        Set tSC = ##class(OcuRush.Season.Active).Copy(.tSeason)
        Set tSample = $Select($$$ISOK(tSC): tSeason.sampleObjects.GetAt(sample), 1: "")
        If '$IsObject(tSample) {
            Set row = {"error": ("The recorded sample '" _ sample _ "' of day " _ day _ " is not in the active season.")}
            Return
        }
        Do tSample.%JSONExportToString(.tText)
        Set tParsed = {}.%FromJSON(..Hours(tText))
        If tParsed.%Get("error") '= "" {
            Set row = {"error": ("The recorded sample '" _ sample _ "' of day " _ day _ " is not a forecast.")}
            Return
        }
        Set tHours = tParsed.hours
        Set row.mode = "recorded", row.source = tSample.source, row.fetchedAt = tSample.fetchedAt, tPoint = tSample.coordinates
    }
    Set tPeak = ..Peak(tHours, .tAt)
    Set tPayload = {"requested": (mode), "coordinates": (tPoint)}
    If row.mode = "recorded" Set tPayload.sample = sample
    If tFallback '= "" Set tPayload.fallback = tFallback
    If tFetchMs '= "" Set tPayload.fetchMs = tFetchMs
    Set tPayload.hours = tHours
    If tFallback '= "" {
        Do ##class(OcuRush.Engine.Log).Failure(..#SOURCE, "weather-fallback", tFallback _ ": " _ tDetail, run, day, uid)
    }
    Set row.peak = tPeak, row.peakAt = tAt, row.payload = tPayload
}

/// The highest humidity of <var>hours</var> (a dynamic array of <b>{at, humidity}</b>), and in <var>at</var> the first hour that has it; ""
/// and "" for no hours. Pure.
ClassMethod Peak(hours As %DynamicArray, Output at As %String) As %Integer
{
    Set at = "", tPeak = ""
    Set tIter = hours.%GetIterator()
    While tIter.%GetNext(, .tHour) {
        If (tPeak = "") || (tHour.humidity > tPeak) Set tPeak = tHour.humidity, at = tHour.at
    }
    Return tPeak
}

/// The hours of the forecast text <var>text</var> as JSON text: <b>{"hours": [{"at": "&lt;UTC&gt;Z", "humidity": n}, ...]}</b>, the first
/// <parameter>HOURS</parameter> of <b>properties.periods</b> in order, each at its start time in UTC. Or <b>{"error": "bad-answer", "detail":
/// "..."}</b> when the text is not JSON, has fewer periods, or has a period whose start time has no offset or whose humidity is not a whole
/// number from 0 to 100. Pure.
ClassMethod Hours(text As %String) As %String
{
    Return ..Parse(text, ..#HOURS)
}

/// <method>Hours</method> for the first <var>count</var> periods. Embedded Python, standard library only, no clock.
ClassMethod Parse(text As %String, count As %Integer) As %String [ Language = python, Private ]
{
    import json, datetime
    count = int(count)
    def bad(detail):
        return json.dumps({"error": "bad-answer", "detail": detail})
    try:
        periods = json.loads(text)["properties"]["periods"]
    except Exception:
        return bad("the text is not a forecast with periods")
    if not isinstance(periods, list) or len(periods) < count:
        return bad("the forecast has fewer than " + str(count) + " periods")
    hours = []
    for n, period in enumerate(periods[:count]):
        try:
            start = datetime.datetime.fromisoformat(period["startTime"])
            value = period["relativeHumidity"]["value"]
        except Exception:
            return bad("period " + str(n) + " has no start time or humidity")
        if start.tzinfo is None:
            return bad("period " + str(n) + " has a start time with no offset")
        try:
            if isinstance(value, float) and value == int(value):
                value = int(value)
        except Exception:
            return bad("period " + str(n) + " has a humidity that is not a whole number from 0 to 100")
        if isinstance(value, bool) or not isinstance(value, int) or value < 0 or value > 100:
            return bad("period " + str(n) + " has a humidity that is not a whole number from 0 to 100")
        try:
            utc = start.astimezone(datetime.timezone.utc)
        except Exception:
            return bad("period " + str(n) + " has a start time that cannot be converted to UTC")
        at = "%04d-%02d-%02dT%02d:%02d:%02dZ" % (utc.year, utc.month, utc.day, utc.hour, utc.minute, utc.second)
        hours.append({"at": at, "humidity": value})
    return json.dumps({"hours": hours})
}

/// One <b>GET</b> of <var>url</var> with the headers <b>User-Agent</b> (<var>agent</var>) and <b>Accept: application/geo+json</b>, as JSON
/// text: <b>{"status": 200, "text": "..."}</b>, or <b>{"error": "timeout" | "http-&lt;n&gt;" | "not-reached", "detail": "..."}</b>. The request runs
/// in a thread that the call waits for at most <var>seconds</var>, so no answer within that time is <b>timeout</b>, whatever the service
/// does; a thread that answers later is left to end at its socket time-out. Embedded Python, standard library only, no clock.
ClassMethod Fetch(url As %String, seconds As %Integer, agent As %String) As %String [ Language = python ]
{
    import json, socket, threading, urllib.request, urllib.error
    seconds = float(seconds)
    result = {}
    def work():
        try:
            request = urllib.request.Request(url, headers={"User-Agent": agent, "Accept": "application/geo+json"})
            with urllib.request.urlopen(request, timeout=seconds) as response:
                result["status"] = response.status
                result["text"] = response.read().decode("utf-8")
        except urllib.error.HTTPError as e:
            result["error"] = "http-" + str(e.code)
            result["detail"] = str(e.reason)
        except Exception as e:
            reason = getattr(e, "reason", e)
            slow = isinstance(e, (socket.timeout, TimeoutError)) or isinstance(reason, (socket.timeout, TimeoutError))
            result["error"] = "timeout" if slow else "not-reached"
            result["detail"] = str(reason) or type(e).__name__
    worker = threading.Thread(target=work, daemon=True)
    worker.start()
    worker.join(seconds)
    if worker.is_alive():
        return json.dumps({"error": "timeout", "detail": "no answer within " + str(seconds) + " seconds"})
    if "error" in result:
        return json.dumps({"error": result["error"], "detail": result["detail"]})
    if result.get("status") != 200:
        return json.dumps({"error": "http-" + str(result.get("status")), "detail": "the service did not answer 200"})
    return json.dumps({"status": 200, "text": result["text"]})
}

/// The hourly-forecast address of the point <var>point</var> (written lat,lon): <method>Fetch</method> of <var>pointsUrl</var> followed by
/// the point, then the answer's <b>properties.forecastHourly</b>, as JSON text: <b>{"forecastHourly": "..."}</b>, or <b>{"error", "detail"}</b>
/// with the fetch's error codes, or <b>bad-answer</b> when the answer has no such address. Embedded Python, standard library only, no clock.
ClassMethod Resolve(pointsUrl As %String, point As %String, seconds As %Integer, agent As %String) As %String [ Language = python ]
{
    import json, iris
    answer = json.loads(iris.cls("OcuRush.Engine.Weather").Fetch(pointsUrl + point, seconds, agent))
    if "error" in answer:
        return json.dumps(answer)
    try:
        url = json.loads(answer["text"])["properties"]["forecastHourly"]
    except Exception:
        url = None
    if not isinstance(url, str) or not url:
        return json.dumps({"error": "bad-answer", "detail": "the answer has no hourly forecast address"})
    return json.dumps({"forecastHourly": url})
}

/// The point of <var>text</var>, two numbers separated by a comma, each rounded to 4 decimal places and written as a canonical number,
/// joined by a comma (<b>40.264070, -76.795410</b> gives <b>40.2641,-76.7954</b>); "" when the text is not two numbers.
ClassMethod Point(text As %String) As %String
{
    If $Length(text, ",") '= 2 Return ""
    Set tOne = $ZStrip($Piece(text, ",", 1), "<>W"), tTwo = $ZStrip($Piece(text, ",", 2), "<>W")
    If '$IsValidNum(tOne) || '$IsValidNum(tTwo) Return ""
    Return +$FNumber(tOne, "", 4) _ "," _ +$FNumber(tTwo, "", 4)
}

/// The warehouse's point (<method>Point</method> of its <b>coordinates</b>) in <var>point</var>, read through the data API's locations with
/// the filter <b>type</b> <b>Warehouse</b>, and 1 returned, when the product holds exactly one warehouse and it has coordinates. Otherwise 0, and
/// <var>problem</var> says why in the words of the installer's <b>Weather:</b> line (the count of warehouses, or no coordinates); a read
/// that fails counts as no warehouse.
ClassMethod Warehouse(Output point As %String, Output problem As %String) As %Boolean
{
    Set point = "", problem = ""
    Set tSC = ##class(OcuRush.Product.Dataset).ListRecords(..#LOCATIONS, .tRows, 1000, "", {"type": "Warehouse"})
    Set tCount = $Select($$$ISOK(tSC) && $IsObject(tRows): tRows.%Size(), 1: 0)
    If tCount '= 1 {
        Set problem = "the product holds " _ tCount _ " warehouses, not one"
        Return 0
    }
    Set point = ..Point(tRows.%Get(0).coordinates)
    If point = "" {
        Set problem = "the warehouse has no coordinates in the product's data"
        Return 0
    }
    Return 1
}

/// The installer's check (AD-14): whether the forecast service resolves the warehouse. <var>mode</var> is <b>live</b>, with <var>url</var> the
/// hourly-forecast address and <var>point</var> the rounded point, only when <method>Warehouse</method> gives a point and
/// <method>Resolve</method> of <var>pointsUrl</var> (<parameter>POINTSURL</parameter> when "") gives an address that starts <parameter>FORECASTPREFIX</parameter> and ends
/// <parameter>FORECASTSUFFIX</parameter>; otherwise <b>recorded</b>, with <var>url</var> and <var>point</var> "" and <var>reason</var> the
/// words of the installer's <b>Weather:</b> line. Never returns an error.
ClassMethod Check(Output mode As %String, Output url As %String, Output point As %String, Output reason As %String, pointsUrl As %String = "")
{
    Set mode = "recorded", url = "", point = "", reason = ""
    If pointsUrl = "" Set pointsUrl = ..#POINTSURL
    Try {
        If '..Warehouse(.tPoint, .reason) Return
        Set tAnswer = {}.%FromJSON(..Resolve(pointsUrl, tPoint, ..#FETCHSECONDS, ..#USERAGENT))
        Set tCode = tAnswer.%Get("error")
        If tCode = "" {
            Set tUrl = tAnswer.forecastHourly
            If ($Extract(tUrl, 1, $Length(..#FORECASTPREFIX)) '= ..#FORECASTPREFIX) || ($Extract(tUrl, *-$Length(..#FORECASTSUFFIX) + 1, *) '= ..#FORECASTSUFFIX) Set tCode = "bad-answer"
        }
        If tCode '= "" {
            Set reason = "the forecast service did not resolve the warehouse at " _ tPoint _ ": " _ tCode
            Return
        }
        Set mode = "live", url = tUrl, point = tPoint
    } Catch ex {
        Set mode = "recorded", url = "", point = "", reason = "the forecast service did not resolve the warehouse at " _ $Get(tPoint) _ ": not-reached"
    }
}

}
