/// The dashboard's late sales orders figure: the product's own count, the number of sales orders in the product's <b>SalesOrderCube</b> whose
/// <b>latestDeliveryVsRequested</b> status is <b>Late</b> (delivered, or due, more than a day after the customer's requested date). It is the product's
/// count and not a game rule: the game keeps no list of late orders.
Class OcuRush.BI.LateOrdersKpi Extends %DeepSee.KPI
{

XData KPI [ XMLNamespace = "http://www.intersystems.com/deepsee/kpi" ]
{
<kpi xmlns="http://www.intersystems.com/deepsee/kpi" name="OcuRushWarehouseLateOrders" sourceType="mdx" caption="OcuRush late sales orders"
 mdx="SELECT {[Measures].[%COUNT]} ON 0, {[latestDeliveryVsRequested].[H1].[status].&amp;[Late]} ON 1 FROM [SalesOrderCube]">
<property name="Orders" displayName="Late sales orders (the product's count)" columnNo="1"/>
</kpi>
}

}
