/// The dashboard's humidity figure: the current game day's peak humidity and the mode of its reading (live or recorded) from the cube <b>OcuRushHumidityCube</b>, the
/// season's damp-air line as a game rule (<b>rules.humidity.threshold</b>), and that day's humidity issue, with its uid and the status of its scene
/// (<class>OcuRush.Store.Scene</class>). The day and the date are the game's (<method>OcuRush.Engine.Clock.Today</method>); the issue and scene are those of the reading's
/// own uid (<method>OcuRush.Engine.Weather.Uid</method>). At day 0, on a day with no reading, on a day with no issue and on a day whose issue the product did not raise it says
/// so in plain words.
Class OcuRush.BI.HumidityKpi Extends %DeepSee.KPI
{

/// The cube of the figure.
Parameter CUBE = "OcuRushHumidityCube";

/// The words of a day with no reading yet.
Parameter NOREADING = "No reading yet.";

/// The words of a day whose reading raised no humidity issue.
Parameter NOISSUE = "No issue.";

/// The words of a day whose scene holds no issue, because the product has not raised it: the status of the scene follows them.
Parameter NOTRAISED = "Issue not raised, scene ";

XData KPI [ XMLNamespace = "http://www.intersystems.com/deepsee/kpi" ]
{
<kpi xmlns="http://www.intersystems.com/deepsee/kpi" name="OcuRushWarehouseHumidity" sourceType="manual" caption="OcuRush humidity">
<property name="Peak" displayName="Peak (percent)"/>
<property name="Mode" displayName="Reading"/>
<property name="Line" displayName="Damp-air line (percent)"/>
<property name="Issue" displayName="Humidity issue"/>
</kpi>
}

/// The current game day's figures in <var>figures</var> as <b>{day, date, peak, mode, line, issue}</b>: <b>peak</b> and <b>mode</b> are "" when the day has no reading,
/// <b>line</b> is "" when the season has no damp-air rule and <b>issue</b> is the words of the day's issue (<method>IssueWords</method>). Throws a status when there is no game
/// or the cube cannot be read.
ClassMethod Read(Output figures As %DynamicObject)
{
    Set tGame = ##class(OcuRush.Store.Game).Current()
    If '$IsObject(tGame) $$$ThrowStatus($$$ERROR($$$GeneralError, "There is no game, so there is no current day."))
    Set tDay = tGame.Day, tDate = ##class(OcuRush.Engine.Clock).Today(), tRun = ##class(OcuRush.Engine.Reset).Run()
    Set tPeak = "", tMode = ""
    If tDay >= 1 {
        Set tConditions = [("[Run].[H1].[Run].&[" _ tRun _ "]"), ("[Day].[H1].[Day].&[" _ tDay _ "]")]
        Set tRS = ##class(OcuRush.BI.Figures).Run(##class(OcuRush.BI.Figures).Mdx(..#CUBE, "PeakHumidity", tConditions, "[Mode].[H1].[Mode].Members"))
        If (tRS.%GetRowCount() >= 1) && (tRS.%GetOrdinalValue(1, 1) '= "") {
            Set tPeak = +tRS.%GetOrdinalValue(1, 1)
            Do tRS.%GetOrdinalLabel(.tLabel, 2, 1)
            Set tMode = $Get(tLabel(1))
        }
    }
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    Set tLine = $Select($IsObject(tSeason.rules.humidity): tSeason.rules.humidity.threshold, 1: "")
    Set figures = {"day": (tDay), "date": (tDate), "peak": (tPeak), "mode": (tMode), "line": (tLine), "issue": (..IssueWords(tRun, tDay))}
}

/// The words for the humidity issue of day <var>day</var> of run <var>run</var>: its uid and the status of its scene; <parameter>NOTRAISED</parameter> and the status
/// when the scene has no issue; <parameter>NOISSUE</parameter> when the day has no humidity scene; and <parameter>NOREADING</parameter> at day 0.
ClassMethod IssueWords(run As %Integer, day As %Integer) As %String
{
    If day < 1 Return ..#NOREADING
    Set tScene = ##class(OcuRush.Store.Scene).SceneIdIdxOpen(##class(OcuRush.Engine.Weather).Uid(run, day))
    If '$IsObject(tScene) Return ..#NOISSUE
    If tScene.IssueId = "" Return ..#NOTRAISED _ tScene.Status
    Return tScene.IssueId _ ", scene " _ tScene.Status
}

Method %OnLoadKPI() As %Status
{
    Set tSC = $$$OK
    Try {
        Do ..Read(.tFigures)
        Set ..%seriesCount = 1
        Set ..%seriesNames(1) = "Humidity"
        Set ..%data(1, "Peak") = $Select(tFigures.peak '= "": tFigures.peak, 1: ..#NOREADING)
        Set ..%data(1, "Mode") = tFigures.mode
        Set ..%data(1, "Line") = tFigures.line
        Set ..%data(1, "Issue") = tFigures.issue
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

}
