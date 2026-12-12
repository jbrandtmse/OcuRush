/// The dashboard's revenue by product figure: the sum of <b>lineValue</b> of the product's <b>SalesOrderLineCube</b> for each product name, over every sales order line
/// whatever the status of its order. The game changes no sales order, so the figure does not move with the game.
Class OcuRush.BI.RevenueKpi Extends %DeepSee.KPI
{

XData KPI [ XMLNamespace = "http://www.intersystems.com/deepsee/kpi" ]
{
<kpi xmlns="http://www.intersystems.com/deepsee/kpi" name="OcuRushWarehouseRevenue" sourceType="mdx" caption="OcuRush revenue by product"
 mdx="SELECT {[Measures].[lineValue]} ON 0, NON EMPTY [productFamily].[H1].[productName].Members ON 1 FROM [SalesOrderLineCube]">
<property name="Revenue" displayName="Revenue (sales order lines)" columnNo="1"/>
</kpi>
}

}
