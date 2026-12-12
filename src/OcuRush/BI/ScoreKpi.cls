/// The dashboard's score figure: the season's starting score plus the sum of the ledger cube's <b>Amount</b>, through the rule the board uses
/// (<method>OcuRush.Engine.Board.Score</method>), so the dashboard and the board give one score. The cube and measure are those of the ledger KPI in
/// <class>OcuRush.Install.KpiDefinitions</class>. The ledger cube is as current as its last build: every reset, every advance and every board build it, so the score is the
/// board's once the day's board is made, and a choice made since the last build is not in it yet.
Class OcuRush.BI.ScoreKpi Extends %DeepSee.KPI
{

/// The task name of the ledger KPI in <class>OcuRush.Install.KpiDefinitions</class>.
Parameter TASK = "ledger";

XData KPI [ XMLNamespace = "http://www.intersystems.com/deepsee/kpi" ]
{
<kpi xmlns="http://www.intersystems.com/deepsee/kpi" name="OcuRushWarehouseScore" sourceType="manual" caption="OcuRush score">
<property name="Score" displayName="Score"/>
<property name="Start" displayName="Starting score"/>
<property name="Ledger" displayName="Ledger total"/>
</kpi>
}

/// The score in <var>score</var>, the season's starting score in <var>start</var> and the cube's sum of the ledger's amounts in <var>total</var>, to the cent.
/// Throws a status when no season is active, the season has no score rule or the cube cannot be read.
ClassMethod Read(Output start As %Numeric, Output total As %Numeric, Output score As %Numeric)
{
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    If '$IsObject(tSeason.rules.score) $$$ThrowStatus($$$ERROR($$$GeneralError, "The season " _ tSeason.id _ " has no score rule in rules.score."))
    Set start = tSeason.rules.score.start
    Set tSpec = ##class(OcuRush.BI.Figures).Spec(..#TASK)
    Set total = $Number(##class(OcuRush.BI.Figures).Single(##class(OcuRush.BI.Figures).Mdx(tSpec.cube, tSpec.kpiMeasure)), 2)
    Set score = ##class(OcuRush.Engine.Board).Score(start, total)
}

Method %OnLoadKPI() As %Status
{
    Set tSC = $$$OK
    Try {
        Do ..Read(.tStart, .tTotal, .tScore)
        Set ..%seriesCount = 1
        Set ..%seriesNames(1) = "Score"
        Set ..%data(1, "Score") = tScore
        Set ..%data(1, "Start") = tStart
        Set ..%data(1, "Ledger") = tTotal
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

}
