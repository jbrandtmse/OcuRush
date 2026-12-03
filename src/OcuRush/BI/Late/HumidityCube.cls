/// The cube <b>OcuRushHumidityCube</b> over the custom object HumidityReading: one fact per run and game
/// day. The peak humidity is both a level, which a KPI condition picks wet days by, and a measure (the
/// maximum). It compiles only after the object exists, so the install compiles it in its late step
/// (<method>OcuRush.Install.Installer.StepLateCubes</method>), never with the package. The object has no
/// DSTIME, so the cube is rebuilt (<method>OcuRush.Product.Gateway.BuildOwnCubes</method>), not synchronized.
/// The default listing <b>Records</b> lists the record uid, which is the impacted object of the issue a KPI
/// raises for the day.
Class OcuRush.BI.Late.HumidityCube Extends %DeepSee.CubeDefinition [ DependsOn = SC.Data.HumidityReading, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="OcuRushHumidityCube" displayName="OcuRush humidity" description="One fact per run and game day" sourceClass="SC.Data.HumidityReading" countMeasureName="%COUNT" defaultListing="Records">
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
  <dimension name="Mode" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="Mode" sourceProperty="mode" nullReplacement="Unknown" />
    </hierarchy>
  </dimension>
  <dimension name="PeakHumidity" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="PeakHumidity" sourceProperty="peakHumidity" nullReplacement="-1" />
    </hierarchy>
  </dimension>
  <measure name="PeakHumidity" sourceProperty="peakHumidity" aggregate="MAX" type="integer" />
  <listing name="Records" listingType="table" fieldList="uid" />
</cube>
}

}
