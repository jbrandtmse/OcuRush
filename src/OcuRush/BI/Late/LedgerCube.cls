/// The cube <b>OcuRushLedgerCube</b> over the custom object RushLedger: one fact per ledger line, with the
/// signed dollars and units as sums. It compiles only after the object exists, so the install compiles it in
/// its late step (<method>OcuRush.Install.Installer.StepLateCubes</method>), never with the package. The
/// object has no DSTIME, so the cube is rebuilt (<method>OcuRush.Product.Gateway.BuildOwnCubes</method>),
/// not synchronized. The default listing <b>Records</b> lists the record uid.
Class OcuRush.BI.Late.LedgerCube Extends %DeepSee.CubeDefinition [ DependsOn = SC.Data.RushLedger, ProcedureBlock ]
{

XData Cube [ XMLNamespace = "http://www.intersystems.com/deepsee" ]
{
<cube xmlns="http://www.intersystems.com/deepsee" name="OcuRushLedgerCube" displayName="OcuRush ledger" description="One fact per ledger line" sourceClass="SC.Data.RushLedger" countMeasureName="%COUNT" defaultListing="Records">
  <dimension name="Account" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="Account" sourceProperty="account" nullReplacement="Unknown" />
    </hierarchy>
  </dimension>
  <dimension name="Verb" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="Verb" sourceProperty="verb" nullReplacement="Unknown" />
    </hierarchy>
  </dimension>
  <dimension name="Scene" type="data" hasAll="false">
    <hierarchy name="H1">
      <level name="Scene" sourceProperty="sceneId" nullReplacement="Unknown" />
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
  <measure name="Amount" sourceProperty="amount" aggregate="SUM" type="number" />
  <measure name="Units" sourceProperty="units" aggregate="SUM" type="integer" />
  <listing name="Records" listingType="table" fieldList="uid" />
</cube>
}

}
