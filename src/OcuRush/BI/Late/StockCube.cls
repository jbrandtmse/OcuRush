/// The cube <b>OcuRushStockCube</b> over the product's inventory table: one fact per lot, with the units on hand as a sum and
/// the lot's expiry date as a time dimension down to the day. The dashboard's figure of stock that expires soon reads it
/// (<class>OcuRush.BI.ExpiringKpi</class>). It has no DSTIME and no resource, so the cube is rebuilt
/// (<method>OcuRush.Product.Cubes.BuildOwnCubes</method>), not synchronized: the install, every reset and the board that ends the season build
/// it (<method>OcuRush.Engine.Reset.DashboardCubes</method>). The default listing <b>Records</b> lists the lot's uid. It sits with the
/// other cubes of ours that the install compiles in its late step (<method>OcuRush.Install.Installer.StepLateCubes</method>).
Class OcuRush.BI.Late.StockCube Extends %DeepSee.CubeDefinition [ DependsOn = SC.Data.ProductInventory, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="OcuRushStockCube" displayName="OcuRush stock" description="One fact per inventory lot" sourceClass="SC.Data.ProductInventory" countMeasureName="%COUNT" defaultListing="Records">
  <dimension name="ExpirationDate" type="time" sourceProperty="expirationDate" hasAll="false">
    <hierarchy name="H1">
      <level name="Day" timeFunction="DayMonthYear" />
    </hierarchy>
  </dimension>
  <measure name="Quantity" sourceProperty="quantity" aggregate="SUM" type="number" />
  <listing name="Records" listingType="table" fieldList="uid" />
</cube>
}

}
