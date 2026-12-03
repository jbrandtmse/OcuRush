/// The cube <b>OcuRushEventCube</b> over the custom object RushEvent: one fact per event row. It compiles
/// only after the object exists, so the install compiles it in its late step
/// (<method>OcuRush.Install.Installer.StepLateCubes</method>), never with the package. The object has no
/// DSTIME, so the cube is rebuilt (<method>OcuRush.Product.Gateway.BuildOwnCubes</method>), not synchronized.
/// The default listing <b>Records</b> lists the record uid, which an issue-raising KPI takes as the
/// impacted object.
Class OcuRush.BI.Late.EventCube Extends %DeepSee.CubeDefinition [ DependsOn = SC.Data.RushEvent, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="OcuRushEventCube" displayName="OcuRush events" description="One fact per supplier or expiry event" sourceClass="SC.Data.RushEvent" countMeasureName="%COUNT" defaultListing="Records">
  <dimension name="Kind" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="Kind" sourceProperty="kind" nullReplacement="Unknown" />
    </hierarchy>
  </dimension>
  <dimension name="Run" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="Run" sourceProperty="run" nullReplacement="0" />
    </hierarchy>
  </dimension>
  <dimension name="Day" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="Day" sourceProperty="day" nullReplacement="0" />
    </hierarchy>
  </dimension>
  <dimension name="GameDate" type="time" sourceProperty="gameDate" hasAll="false">
    <hierarchy name="H1">
      <level name="Day" timeFunction="DayMonthYear" />
    </hierarchy>
  </dimension>
  <listing name="Records" listingType="table" fieldList="uid" />
</cube>
}

}
