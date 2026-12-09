/// The contest kit's manifest: the pinned commit, where the files are fetched from and,
/// for each of the 17 files in load order, its SHA-256, its data-row count, the
/// <class>SC.Core.Util.DataLoader</class> method that loads it, the table that holds it and <b>api</b>, the name of the table's documented data API
/// (<class>OcuRush.Product.Dataset</class> reads, patches and deletes a row through it), as the product names it.
/// A file with <b>loadAs</b> is loaded under that name after Kit.PrepareLoad fixes it.
Class OcuRush.Install.KitManifest Extends %RegisteredObject
{

/// The manifest as a dynamic object: commit, baseUrl, files (an array in load order).
ClassMethod Get() As %DynamicObject
{
    Set tXData = ##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Manifest")
    If '$IsObject(tXData) $$$ThrowStatus($$$ERROR($$$GeneralError, "The kit manifest XData is missing from " _ $CLASSNAME() _ "."))
    Return {}.%FromJSON(tXData.Data)
}

XData Manifest [ MimeType = application/json ]
{
{
  "commit": "90f15b90705043aab2cd79092db925acc3604a62",
  "baseUrl": "https://raw.githubusercontent.com/isc-chlangle/sc-developer-contest-setup/",
  "files": [
    {"file": "locations.csv", "sha256": "d11d1ab784af399a3680ebda2fd6a6583256a9888f6579a7f300c7bbad6e6b45", "rows": 17, "loader": "LoadLocation", "table": "SC_Data.Location", "api": "locations"},
    {"file": "carriers.csv", "sha256": "d695064972435872dfd46cdd3e29888eba22b99d1dc3c247952b970f65859d34", "rows": 3, "loader": "LoadCarrier", "table": "SC_Data.Carrier", "api": "carriers"},
    {"file": "products.csv", "sha256": "f94d761d56e7a3d0efee4edc5bdb36565413592c5e1f941d370077978b98de52", "rows": 24, "loader": "LoadProduct", "table": "SC_Data.Product", "api": "products"},
    {"file": "BOM.csv", "sha256": "840d398e22e3787031881cc6ba788cf7108c64499f54f41ca6bff1e911a77c16", "rows": 39, "loader": "LoadBOM", "table": "SC_Data.BOM", "loadAs": "bom.csv", "api": "billofmaterials"},
    {"file": "customers.csv", "sha256": "b81852662e326fd924b3231fe566041f185a6e4264d051e755691530128526f3", "rows": 10, "loader": "LoadCustomer", "table": "SC_Data.Customer", "api": "customers"},
    {"file": "suppliers.csv", "sha256": "dcda6dc4e0ec31760853ec4651e1a1b28d5cb7ed8fd6bd1bbfe87755a12d7db9", "rows": 6, "loader": "LoadSupplier", "table": "SC_Data.Supplier", "api": "suppliers"},
    {"file": "inventoryThresholds.csv", "sha256": "43ce0abefbb8a17e045eb98ae79722fa1f2767dc8fde9300d0399d1c90497047", "rows": 24, "loader": "LoadInventoryThreshold", "table": "SC_Data.InventoryThreshold", "api": "inventorythresholds"},
    {"file": "productInventory.csv", "sha256": "18791bc28acfb60d9817953a66834a31b1417be0d794702c0a09ca5274315104", "rows": 120, "loader": "LoadProductInventory", "table": "SC_Data.ProductInventory", "api": "productinventories"},
    {"file": "salesOrders.csv", "sha256": "c69f348703a51cf5eddb7a8397734d513f77bf786a12e9806473c65badaad0f1", "rows": 3620, "loader": "LoadSalesOrder", "table": "SC_Data.SalesOrder", "api": "salesorders"},
    {"file": "salesOrderLines.csv", "sha256": "3f3366b587f2eb19a53517fe208662f3e0b62023d812f618ec6ce438ece23496", "rows": 7161, "loader": "LoadSalesOrderLine", "table": "SC_Data.SalesOrderLine", "api": "salesorderlines"},
    {"file": "salesShipments.csv", "sha256": "36029ccddf1173d4a2b91f51c79fbbd0cdad23180e7912ed8c4f27e4f24dc705", "rows": 4204, "loader": "LoadSalesShipment", "table": "SC_Data.SalesShipment", "api": "salesshipments"},
    {"file": "salesShipmentLines.csv", "sha256": "77244e2237fb9b971f25c6221fa4e8ae69796a2efd84e772ec76907fd8731c53", "rows": 6625, "loader": "LoadSalesShipmentLine", "table": "SC_Data.SalesShipmentLine", "api": "salesshipmentlines"},
    {"file": "purchaseOrders.csv", "sha256": "86835e24850b17af4c3d89dbeb044234d479276cff82198ef716b465b89788a3", "rows": 1510, "loader": "LoadPurchaseOrder", "table": "SC_Data.PurchaseOrder", "api": "purchaseorders"},
    {"file": "purchaseOrderLines.csv", "sha256": "7a3a2ff748127ff2f2e4744740a2c31e927806a5fd913aa55aa6a8753246de08", "rows": 2974, "loader": "LoadPurchaseOrderLine", "table": "SC_Data.PurchaseOrderLine", "api": "purchaseorderlines"},
    {"file": "supplyShipments.csv", "sha256": "e36b47be75ba9384c4f289753d9b31daa949ffcf823e5a4809be90283b7cdf88", "rows": 1777, "loader": "LoadSupplyShipment", "table": "SC_Data.SupplyShipment", "api": "supplyshipments"},
    {"file": "supplyShipmentLines.csv", "sha256": "74df38c647adc75e397775025e56079981e613de021ce441bb2d8fe25ae28967", "rows": 2786, "loader": "LoadSupplyShipmentLine", "table": "SC_Data.SupplyShipmentLine", "api": "supplyshipmentlines"},
    {"file": "demandPlan.csv", "sha256": "a2dba63922291d3984ebfdd737bc74f3830248ce4d3fb9bd367d3c8c4fcd95d3", "rows": 38, "loader": "LoadDemandPlan", "table": "SC_Data.DemandPlan", "api": "demandplans"}
  ]
}
}

}
