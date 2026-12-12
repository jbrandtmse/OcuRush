/// The dashboard's supplier on-time figure (task 1): over all suppliers, the delivered supply shipments and the ones among them that arrived on time, from the cube,
/// conditions and counts of the KPI <b>OcuRushSupplierOnTime</b> in <class>OcuRush.Install.KpiDefinitions</class> (read, never copied), and the product's whole percent of
/// them (<method>OcuRush.BI.Figures.Share</method>, the ceiling of 100 * on time / delivered). With no delivered shipment it shows no share and says why.
Class OcuRush.BI.SupplierKpi Extends %DeepSee.KPI
{

/// The task name of the supplier on-time KPI in <class>OcuRush.Install.KpiDefinitions</class>.
Parameter TASK = "supplier-on-time";

XData KPI [ XMLNamespace = "http://www.intersystems.com/deepsee/kpi" ]
{
<kpi xmlns="http://www.intersystems.com/deepsee/kpi" name="OcuRushWarehouseSupplierOnTime" sourceType="manual" caption="OcuRush supplier on-time">
<property name="Share" displayName="On time (percent)"/>
<property name="OnTime" displayName="On-time shipments"/>
<property name="Delivered" displayName="Delivered shipments"/>
<property name="Note" displayName="Note"/>
</kpi>
}

/// The count of delivered supply shipments in <var>delivered</var> and of the delivered shipments that arrived on time in <var>onTime</var>, over all suppliers: the
/// cube's count under the KPI's base conditions, and under its base and its on-time conditions. Throws a status when the cube cannot be read.
ClassMethod Counts(Output onTime As %Integer, Output delivered As %Integer)
{
    Set tSpec = ##class(OcuRush.BI.Figures).Spec(..#TASK)
    Set delivered = ##class(OcuRush.BI.Figures).Single(##class(OcuRush.BI.Figures).Mdx(tSpec.cube, tSpec.kpiMeasure, tSpec.baseConditions))
    Set onTime = ##class(OcuRush.BI.Figures).Single(##class(OcuRush.BI.Figures).Mdx(tSpec.cube, tSpec.kpiMeasure, ##class(OcuRush.BI.Figures).Both(tSpec.baseConditions, tSpec.kpiConditions)))
}

/// The words of the figure's note: why there is no share when <var>share</var> is "" (no shipment is delivered yet), else none. Pure.
ClassMethod Note(share As %Integer) As %String
{
    Return $Select(share = "": ##class(OcuRush.BI.Figures).#NOSHARE, 1: "")
}

Method %OnLoadKPI() As %Status
{
    Set tSC = $$$OK
    Try {
        Do ..Counts(.tOnTime, .tDelivered)
        Set tShare = ##class(OcuRush.BI.Figures).Share(tOnTime, tDelivered)
        Set ..%seriesCount = 1
        Set ..%seriesNames(1) = "Supplier on-time"
        Set ..%data(1, "Share") = tShare
        Set ..%data(1, "OnTime") = tOnTime
        Set ..%data(1, "Delivered") = tDelivered
        Set ..%data(1, "Note") = ..Note(tShare)
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

}
