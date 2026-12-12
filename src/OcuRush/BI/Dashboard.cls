/// The warehouse dashboard (contest task 4, AD-14): the IRIS BI dashboard <b>OcuRush/Warehouse.dashboard</b> that shows the state of the warehouse on one screen, as
/// six scorecards, each driven by a KPI class of this package over a cube: the score (<class>OcuRush.BI.ScoreKpi</class>), supplier on-time
/// (<class>OcuRush.BI.SupplierKpi</class>), the share of stock that expires soon (<class>OcuRush.BI.ExpiringKpi</class>), late sales orders
/// (<class>OcuRush.BI.LateOrdersKpi</class>), revenue by product (<class>OcuRush.BI.RevenueKpi</class>) and the day's humidity and its issue
/// (<class>OcuRush.BI.HumidityKpi</class>). Each widget's title says what the figure is and which cube it comes from.
/// The definition is the XData block <b>Dashboard</b>. This is a plain class and not a <class>%DeepSee.UserLibrary.Container</class>, whose compile would install the
/// dashboard before the install step does. <method>Install</method> puts the definition into the namespace's IRIS BI library, in the installer's
/// <b>Dashboard</b> step (<method>OcuRush.Install.Installer.StepDashboard</method>), on every profile.
Class OcuRush.BI.Dashboard Extends %RegisteredObject
{

/// The dashboard's name in the IRIS BI library: its folder, its name and its type.
Parameter NAME = "OcuRush/Warehouse.dashboard";

/// The address of the dashboard on the instance's web port: the product's web application <b>/csp/sc</b>, the IRIS BI user portal's dashboard viewer and the
/// dashboard's name. A path, never a full URL, because the game's page and the dashboard share the instance's origin.
Parameter LINK = "/csp/sc/_DeepSee.UserPortal.DashboardViewer.zen?DASHBOARD=OcuRush/Warehouse.dashboard";

XData Dashboard [ MimeType = application/xml ]
{
<dashboard xmlns="http://www.intersystems.com/deepsee/library" name="Warehouse" folderName="OcuRush" title="The warehouse" description="The state of the warehouse on one screen. Each widget's title names the cube its figure comes from." keywords="" owner="" shared="true" public="true" locked="false" resource="" category="" bookCover="" scheme="" worklistCount="2" snapTo="true" snapGrid="true" gridRows="12" gridCols="10" canResize="true" canModify="false" showTitleBar="true" titleBarOpacity="" titleBarColor="" selectedTitleBarOpacity="" selectedTitleBarColor="" titleBarTextColor="" selectedTitleBarTextColor="" titleBarFont="" companyName="" companyLogo="" companyStyle="" backgroundColor="" backgroundImage="" backgroundRepeat="" backgroundSize="" backgroundOpacity="" widgetBorders="1px solid #F0F0F0" widgetBordersSwitch="edit" widgetBordersColor="#F0F0F0" widgetBordersStyle="solid" widgetBordersWidth="1" widgetBordersToggle="true">
  <widget name="Score" type="scoreCardWidget" subtype="regular" subtypeClass="" title="Score: start plus the sum of OcuRushLedgerCube" dataSource="OcuRushWarehouseScore.kpi" dataLink="" drillDownDataSource="" width="460" height="260" sidebarContent="" showSidebar="false" sidebarWidth="" maximized="false" homeRowL="0" homeColL="0" colSpanL="4" rowSpanL="2" showToolbar="false" showToolbarBottomBorder="true" showToolbarOnlyWhenMaximized="false" colorToolbar="#F0F0F0" opacityToolbar="1" backgroundColor="#F0F0F0" opacity="1" theme="" dataColorList="">
    <override name="scoreCard">{width:460,selectedSeries:-1,columns:[
    {align:'left',dataValue:'Score',display:'value',format:'#,###.##',headerAlign:'left',label:'Score',_type:'scoreCardColumn'},
    {align:'left',dataValue:'Start',display:'value',format:'#,###.##',headerAlign:'left',label:'Starting score',_type:'scoreCardColumn'},
    {align:'left',dataValue:'Ledger',display:'value',format:'#,###.##',headerAlign:'left',label:'Ledger total',_type:'scoreCardColumn'}
     ],rowHeight:25,_type:'scoreCard'}</override>
  </widget>
  <widget name="LateOrders" type="scoreCardWidget" subtype="regular" subtypeClass="" title="Late sales orders (the product's count), from SalesOrderCube" dataSource="OcuRushWarehouseLateOrders.kpi" dataLink="" drillDownDataSource="" width="460" height="260" sidebarContent="" showSidebar="false" sidebarWidth="" maximized="false" homeRowL="0" homeColL="4" colSpanL="6" rowSpanL="2" showToolbar="false" showToolbarBottomBorder="true" showToolbarOnlyWhenMaximized="false" colorToolbar="#F0F0F0" opacityToolbar="1" backgroundColor="#F0F0F0" opacity="1" theme="" dataColorList="">
    <override name="scoreCard">{width:460,selectedSeries:-1,columns:[
    {align:'left',display:'label',headerAlign:'left',label:'Delivered or due over a day after the requested date',_type:'scoreCardColumn'},
    {align:'right',dataValue:'Orders',display:'value',headerAlign:'right',label:'Orders',_type:'scoreCardColumn'}
     ],rowHeight:25,_type:'scoreCard'}</override>
  </widget>
  <widget name="SupplierOnTime" type="scoreCardWidget" subtype="regular" subtypeClass="" title="Supplier on-time: the KPI OcuRushSupplierOnTime over all suppliers, its percent rounded up, from SupplyShipmentCube" dataSource="OcuRushWarehouseSupplierOnTime.kpi" dataLink="" drillDownDataSource="" width="460" height="260" sidebarContent="" showSidebar="false" sidebarWidth="" maximized="false" homeRowL="2" homeColL="0" colSpanL="10" rowSpanL="2" showToolbar="false" showToolbarBottomBorder="true" showToolbarOnlyWhenMaximized="false" colorToolbar="#F0F0F0" opacityToolbar="1" backgroundColor="#F0F0F0" opacity="1" theme="" dataColorList="">
    <override name="scoreCard">{width:460,selectedSeries:-1,columns:[
    {align:'left',dataValue:'Share',display:'value',headerAlign:'left',label:'On time (percent)',_type:'scoreCardColumn'},
    {align:'left',dataValue:'OnTime',display:'value',headerAlign:'left',label:'On-time shipments',_type:'scoreCardColumn'},
    {align:'left',dataValue:'Delivered',display:'value',headerAlign:'left',label:'Delivered shipments',_type:'scoreCardColumn'},
    {align:'left',dataValue:'Note',display:'value',headerAlign:'left',label:'Note',_type:'scoreCardColumn'}
     ],rowHeight:25,_type:'scoreCard'}</override>
  </widget>
  <widget name="Expiring" type="scoreCardWidget" subtype="regular" subtypeClass="" title="Stock expiring within 21 days of the game date, as a percent of all units on hand, from OcuRushStockCube" dataSource="OcuRushWarehouseExpiring.kpi" dataLink="" drillDownDataSource="" width="460" height="260" sidebarContent="" showSidebar="false" sidebarWidth="" maximized="false" homeRowL="4" homeColL="0" colSpanL="10" rowSpanL="2" showToolbar="false" showToolbarBottomBorder="true" showToolbarOnlyWhenMaximized="false" colorToolbar="#F0F0F0" opacityToolbar="1" backgroundColor="#F0F0F0" opacity="1" theme="" dataColorList="">
    <override name="scoreCard">{width:460,selectedSeries:-1,columns:[
    {align:'left',dataValue:'Percent',display:'value',format:'#.#',headerAlign:'left',label:'Expiring (percent)',_type:'scoreCardColumn'},
    {align:'left',dataValue:'Expiring',display:'value',headerAlign:'left',label:'Units expiring',_type:'scoreCardColumn'},
    {align:'left',dataValue:'OnHand',display:'value',headerAlign:'left',label:'Units on hand',_type:'scoreCardColumn'},
    {align:'left',dataValue:'AsOf',display:'value',headerAlign:'left',label:'Game date',_type:'scoreCardColumn'},
    {align:'left',dataValue:'Note',display:'value',headerAlign:'left',label:'Note',_type:'scoreCardColumn'}
     ],rowHeight:25,_type:'scoreCard'}</override>
  </widget>
  <widget name="Humidity" type="scoreCardWidget" subtype="regular" subtypeClass="" title="Humidity of the game day: the reading in OcuRushHumidityCube, the damp-air line (a game rule) and the day's issue" dataSource="OcuRushWarehouseHumidity.kpi" dataLink="" drillDownDataSource="" width="460" height="260" sidebarContent="" showSidebar="false" sidebarWidth="" maximized="false" homeRowL="6" homeColL="0" colSpanL="10" rowSpanL="2" showToolbar="false" showToolbarBottomBorder="true" showToolbarOnlyWhenMaximized="false" colorToolbar="#F0F0F0" opacityToolbar="1" backgroundColor="#F0F0F0" opacity="1" theme="" dataColorList="">
    <override name="scoreCard">{width:460,selectedSeries:-1,columns:[
    {align:'left',dataValue:'Peak',display:'value',headerAlign:'left',label:'Peak (percent)',_type:'scoreCardColumn'},
    {align:'left',dataValue:'Mode',display:'value',headerAlign:'left',label:'Reading',_type:'scoreCardColumn'},
    {align:'left',dataValue:'Line',display:'value',headerAlign:'left',label:'Damp-air line (percent)',_type:'scoreCardColumn'},
    {align:'left',dataValue:'Issue',display:'value',headerAlign:'left',label:'Humidity issue',_type:'scoreCardColumn'}
     ],rowHeight:25,_type:'scoreCard'}</override>
  </widget>
  <widget name="Revenue" type="scoreCardWidget" subtype="regular" subtypeClass="" title="Revenue by product: the value of every sales order line, open orders included, from SalesOrderLineCube" dataSource="OcuRushWarehouseRevenue.kpi" dataLink="" drillDownDataSource="" width="460" height="260" sidebarContent="" showSidebar="false" sidebarWidth="" maximized="false" homeRowL="8" homeColL="0" colSpanL="10" rowSpanL="4" showToolbar="false" showToolbarBottomBorder="true" showToolbarOnlyWhenMaximized="false" colorToolbar="#F0F0F0" opacityToolbar="1" backgroundColor="#F0F0F0" opacity="1" theme="" dataColorList="">
    <override name="scoreCard">{width:460,selectedSeries:-1,columns:[
    {align:'left',display:'label',headerAlign:'left',label:'Product',_type:'scoreCardColumn'},
    {align:'right',dataValue:'Revenue',display:'value',format:'#,###.##',headerAlign:'right',label:'Revenue',_type:'scoreCardColumn'}
     ],rowHeight:25,_type:'scoreCard'}</override>
  </widget>
</dashboard>
}

/// Puts the dashboard of the XData block <b>Dashboard</b> into the IRIS BI library of the caller's namespace as <parameter>NAME</parameter>, replacing any earlier copy, and
/// leaves it alone when the library already holds it as the block gives it: <var>changed</var> is 1 only when the library did not hold the item or held another
/// one. Returns an error when the block cannot be read or the import fails.
ClassMethod Install(Output changed As %Boolean) As %Status
{
    Set changed = 0
    Try {
        Set tWanted = ..Text(..Wanted())
        Set tItem = ##class(%DeepSee.UserLibrary.Utils).%OpenFolderItem(..#NAME)
        If $IsObject(tItem), ..Text(tItem) = tWanted Return $$$OK
        Set changed = 1
        $$$ThrowOnError(##class(%DeepSee.UserLibrary.Utils).%Import(..Source(), 1, 0))
    } Catch ex {
        Return ex.AsStatus()
    }
    Return $$$OK
}

/// The stream of the XData block <b>Dashboard</b>. Throws a status when the block is missing.
ClassMethod Source() As %Stream.Object [ Private ]
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Dashboard")
    If '$IsObject(tXData) $$$ThrowStatus($$$ERROR($$$GeneralError, "The dashboard XData is missing from " _ $CLASSNAME() _ "."))
    Return tXData.Data
}

/// The dashboard of the XData block, read as the library reads an import but not saved. Throws a status when the block is not a dashboard.
ClassMethod Wanted() As %DeepSee.Dashboard.Definition [ Private ]
{
    Set tReader = ##class(%XML.Reader).%New()
    $$$ThrowOnError(tReader.OpenStream(..Source()))
    Do tReader.Correlate("dashboard", "%DeepSee.Dashboard.Definition")
    If 'tReader.Next(.tItem, .tSC) {
        $$$ThrowOnError(tSC)
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The dashboard XData of " _ $CLASSNAME() _ " holds no dashboard."))
    }
    Return tItem
}

/// The XML of the dashboard <var>item</var> without the attributes that the library sets when it saves an item (who made it and when), so that a saved item and the
/// block it came from read alike.
ClassMethod Text(item As %DeepSee.Dashboard.Definition) As %String [ Private ]
{
    Set tStream = ##class(%Stream.TmpCharacter).%New()
    Set tWriter = ##class(%XML.Writer).%New()
    Set tWriter.Indent = 1
    $$$ThrowOnError(tWriter.OutputToStream(tStream))
    $$$ThrowOnError(tWriter.StartDocument())
    $$$ThrowOnError(tWriter.RootObject(item))
    $$$ThrowOnError(tWriter.EndDocument())
    Set tText = tStream.Read(tStream.Size)
    Set tMatcher = ##class(%Regex.Matcher).%New(" (?:timeCreated|createdBy|owner)=""[^""]*""", tText)
    Return tMatcher.ReplaceAll("")
}

}
