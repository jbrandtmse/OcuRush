/// The dashboard's one place for what its KPI classes share (<class>OcuRush.BI.ScoreKpi</class>, <class>OcuRush.BI.SupplierKpi</class>, <class>OcuRush.BI.ExpiringKpi</class>
/// and <class>OcuRush.BI.HumidityKpi</class>): the MDX they ask a cube, built from the cube, measure and conditions of OcuRush's own KPI definitions
/// (<class>OcuRush.Install.KpiDefinitions</class>, read and never copied), and the three pure rules that turn counts into a figure (<method>Share</method>, <method>Percent</method> and
/// <method>ExpiringUnits</method>). The dashboard makes no rule of its own besides these (AD-14). The class calls no product class. The window of the expiring figure is the one rule of <class>OcuRush.Engine.Lots</class>.
Class OcuRush.BI.Figures Extends %RegisteredObject
{

/// The words of the supplier figure when no supply shipment is delivered yet and its share has no denominator.
Parameter NOSHARE = "No supply shipment is delivered yet, so there is no share.";

/// The words of the stock figure when no unit is on hand and its share has no denominator.
Parameter NOSTOCK = "No unit is on hand, so there is no share.";

/// The cube definition (<b>deepseeKpiSpec</b>) of the business KPI <var>task</var> of <class>OcuRush.Install.KpiDefinitions</class>, as a dynamic object: its
/// <b>cube</b>, <b>kpiMeasure</b>, <b>kpiConditions</b> and <b>baseConditions</b>. Throws a status that names the task when the list has none.
ClassMethod Spec(task As %String) As %DynamicObject
{
    Return ##class(OcuRush.Install.KpiDefinitions).Require(task).deepseeKpiSpec
}

/// The MDX statement that asks the cube <var>cube</var> for the measure <var>measure</var> (<b>%COUNT</b> is the cube's fact count) on the columns, with the members
/// <var>rows</var> on the rows when it is not "", and one <b>%FILTER</b> for each condition of <var>conditions</var> (a dynamic array of member or set expressions,
/// "" for none), which a fact must meet all of.
ClassMethod Mdx(cube As %String, measure As %String, conditions As %DynamicArray = "", rows As %String = "") As %String
{
    Set tMdx = "SELECT {[Measures].[" _ measure _ "]} ON 0" _ $Select(rows '= "": ", NON EMPTY " _ rows _ " ON 1", 1: "") _ " FROM [" _ cube _ "]"
    If $IsObject(conditions) {
        Set tIter = conditions.%GetIterator()
        While tIter.%GetNext(, .tCondition) {
            Set tMdx = tMdx _ " %FILTER " _ tCondition
        }
    }
    Return tMdx
}

/// The conditions of <var>first</var> and then those of <var>second</var> as one dynamic array (each a dynamic array of conditions, "" for none), for a fact that must meet them all.
ClassMethod Both(first As %DynamicArray = "", second As %DynamicArray = "") As %DynamicArray
{
    Set tAll = []
    For tList = first, second {
        If '$IsObject(tList) Continue
        Set tIter = tList.%GetIterator()
        While tIter.%GetNext(, .tCondition) {
            Do tAll.%Push(tCondition)
        }
    }
    Return tAll
}

/// Runs <var>mdx</var> and returns its result set. Throws a status when the statement does not prepare or run.
ClassMethod Run(mdx As %String) As %DeepSee.ResultSet
{
    Set tRS = ##class(%DeepSee.ResultSet).%New()
    $$$ThrowOnError(tRS.%PrepareMDX(mdx))
    $$$ThrowOnError(tRS.%Execute())
    Return tRS
}

/// The one number <var>mdx</var> answers (its first cell): 0 for an empty cube, which has no cell value. Throws a status when the statement fails.
ClassMethod Single(mdx As %String) As %Numeric
{
    Return +..Run(mdx).%GetOrdinalValue(1, 1)
}

/// The product's whole percent of <var>part</var> in <var>whole</var>: 100 * <var>part</var> / <var>whole</var> rounded up, "" when <var>whole</var> is not above 0. Pure.
ClassMethod Share(part As %Integer, whole As %Integer) As %Integer
{
    If +whole <= 0 Return ""
    Return (100 * part + whole - 1) \ whole
}

/// The share of <var>part</var> in <var>whole</var> to one decimal, as a number of percent: "" when <var>whole</var> is not above 0. Pure.
ClassMethod Percent(part As %Numeric, whole As %Numeric) As %Numeric
{
    If +whole <= 0 Return ""
    Return $Number(100 * part / whole, 1)
}

/// The units that expire soon: the sum of <var>byDate</var>'s entries (subscripted by ISO date, each the units on hand that expire that day) whose date is after
/// <var>today</var> (an ISO date, the game date) and which <method>OcuRush.Engine.Lots.IsGood</method> does not call good for <var>days</var> days, the window of
/// <class>OcuRush.Engine.Lots</class> (<b>MINDAYS</b> by default). A lot that expires on <var>today</var> is expired and a lot that expires on the last day of the window
/// counts. Pure.
ClassMethod ExpiringUnits(ByRef byDate, today As %String, days As %Integer = {##class(OcuRush.Engine.Lots).#MINDAYS}) As %Numeric
{
    Set tSum = 0, tDate = ""
    For {
        Set tDate = $Order(byDate(tDate))
        Quit:tDate=""
        If (tDate ] today) && '##class(OcuRush.Engine.Lots).IsGood(tDate, today, days) Set tSum = tSum + byDate(tDate)
    }
    Return tSum
}

}
