/// Pins the season generator (AD-4): it keeps every kit row of the 17 files byte for byte and adds only the
/// designed rows (forecasts, trucks with their orders, lots), the same inputs give byte-identical files, a changed design field changes them, a prefix that
/// starts a kit uid and an id the kit does not hold are refused with nothing written, a late truck may name a designed truck, Rush Week's own design generates
/// the same bytes twice, and the generator's methods read no clock. Each test generates from the folder the product's loader reads
/// (<method>OcuRush.Install.Kit.LoadDir</method>) into its own scratch folders, with the design of the active
/// season's accepted copy, so it needs an installed instance whose active season is <b>fixture-3day</b>. The
/// tokens that no generator method may hold are in the XData block <b>Clock</b>.
Class OcuRush.Test.Generator Extends OcuRush.Test.ScratchCase
{

/// The generator class whose methods are scanned.
Parameter GENERATOR = "OcuRush.Season.Generator";

XData Clock [ MimeType = application/json ]
{
    ["datetime", "time.", "import time", "from time", "random", "secrets", "uuid", "$h", "$zh", "$zts", "nowutc", "timestamp(", "now(", "getdate("]
}

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The tests read the active season's design; an instance without the fixture stops here with a message that says
/// what is missing.
Method OnBeforeAllTests() As %Status
{
    If ##class(OcuRush.Season.Active).Id() '= "fixture-3day" {
        Return $$$ERROR($$$GeneralError, "OcuRush.Test.Generator needs an installed instance whose active season is fixture-3day; the active season is '" _ ##class(OcuRush.Season.Active).Id() _ "'.")
    }
    Return $$$OK
}

/// The fixture's design as a dynamic object, from the active season's accepted copy.
ClassMethod Design() As %DynamicObject
{
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    $$$ThrowOnError(tSeason.design.%JSONExportToString(.tJSON))
    Return {}.%FromJSON(tJSON)
}

/// Generates <var>design</var> into a new scratch folder <var>out</var>, for the active season's day 0; <var>summary</var> is the generator's.
Method Generate(design As %DynamicObject, Output out As %String, Output summary As %DynamicObject) As %Status
{
    Set out = ..NewDir()
    $$$ThrowOnError(##class(OcuRush.Season.Active).Copy(.tSeason))
    Return ##class(OcuRush.Season.Generator).Generate(design.%ToJSON(), ##class(OcuRush.Install.Kit).LoadDir(), out, .summary, tSeason.dayZero)
}

/// The fixture's design with two designed trucks (and so two orders) and two designed lots added.
ClassMethod DesignedDesign() As %DynamicObject
{
    Set tDesign = ..Design()
    Do tDesign.%Set("trucks", [{"supplier": "SUP-0002", "carrier": "CAR001", "location": "LOC-WARE-001", "eta": "2026-12-15", "part": "PART008", "quantity": 300}, {"supplier": "SUP-0005", "carrier": "CAR002", "location": "LOC-WARE-001", "eta": "2026-12-18", "part": "PART004", "quantity": 250}])
    Do tDesign.%Set("lots", [{"part": "PART011", "location": "LOC-WARE-001", "quantity": 300, "expires": "2027-01-07"}, {"part": "PART012", "location": "LOC-WARE-001", "quantity": 250, "expires": "2027-01-08"}])
    Return tDesign
}

/// The unit cost of the part <var>part</var> in the kit's order lines as the generator takes it, and the value of <var>quantity</var> units at that cost in dollars to the cent, written as the kit
/// writes a value (a whole number of dollars ends in <b>.0</b>).
ClassMethod Worth(part As %String, quantity As %Integer) As %String
{
    Set tKit = ..Bytes(##class(OcuRush.Install.Kit).LoadDir() _ "purchaseOrderLines.csv")
    Set tQuantity = 0, tValue = 0
    For i = 2:1:$Length(tKit, $Char(10)) {
        Set tLine = $Piece(tKit, $Char(10), i)
        If $Piece(tLine, ",", 4) '= part Continue
        Set tQuantity = tQuantity + $Piece(tLine, ",", 5), tValue = tValue + $Piece(tLine, ",", 8)
    }
    Set tWorth = $Number(quantity * tValue / tQuantity, 2)
    Return $Select(tWorth = (tWorth \ 1): tWorth _ ".0", 1: tWorth)
}

/// The load names of the 17 files, in the manifest's order.
ClassMethod Names() As %DynamicArray
{
    Set tNames = []
    Set tIter = ##class(OcuRush.Install.KitManifest).Get().files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Do tNames.%Push($Select(tEntry.%IsDefined("loadAs"): tEntry.loadAs, 1: tEntry.file))
    }
    Return tNames
}

/// The file names (and folder names) directly in <var>dir</var>, joined with commas in name order.
ClassMethod Entries(dir As %String) As %String
{
    Set tRS = ##class(%ResultSet).%New("%File:FileSet")
    Do tRS.Execute(dir, "*", "Name", 1)
    Set tText = ""
    While tRS.Next() {
        Set tText = tText _ $Select(tText = "": "", 1: ",") _ tRS.Get("ItemName")
    }
    Return tText
}

/// The SHA-256 of the file <var>name</var> in the <var>folder</var> ("dataset" or "additions") of <var>out</var>.
ClassMethod Hash(out As %String, folder As %String, name As %String) As %String
{
    Return ##class(OcuRush.Install.Kit).FileHash(out _ folder _ "/" _ name)
}

/// The designed row of the fixture, as the dataset file holds it.
ClassMethod FixtureRow() As %String
{
    Return "FX-DP-001,PROD001,LOC-WARE-001,2027-02-01 09:00:00,7,60,Each" _ $Char(13, 10)
}

/// The dataset holds the 17 files, each starting with its kit file's bytes; the demand plan ends with the designed
/// row; <b>additions</b> holds only the demand plan, with the kit's header and that row; the summary agrees.
Method TestKeepsEveryKitRowAndAddsTheDesignedRows()
{
    Set tSC = ..Generate(..Design(), .tOut, .tSummary)
    Do $$$AssertStatusOK(tSC, "the fixture's design is generated")
    If $$$ISERR(tSC) Return
    Set tNames = ..Names()
    Do $$$AssertEquals(tNames.%Size(), 17, "the file list holds the 17 kit files")
    Do $$$AssertEquals(tSummary.files.%Size(), 17, "the summary lists 17 files")
    Set tGeneratedTotal = 0, tFound = 0
    Set tIter = tNames.%GetIterator()
    While tIter.%GetNext(.tIndex, .tName) {
        Set tKitPath = ##class(OcuRush.Install.Kit).LoadDir() _ tName
        Set tKit = ..Bytes(tKitPath), tData = ..Bytes(tOut _ "dataset/" _ tName)
        Do $$$AssertEquals($Length(tKit), ##class(%File).GetFileSize(tKitPath), tName _ ": the whole kit file was read")
        Do $$$AssertTrue($Length(tKit) > 0, tName _ ": the kit file is not empty")
        Do $$$AssertEquals($Extract(tData, 1, $Length(tKit)), tKit, tName _ ": the dataset file starts with the kit file's bytes")
        Set tEntry = tSummary.files.%Get(tIndex)
        Do $$$AssertEquals(tEntry.file, tName, tName _ ": the summary lists it in the manifest's order")
        Do $$$AssertEquals(tEntry.sha256, ..Hash(tOut, "dataset", tName), tName _ ": the summary holds the file's SHA-256")
        Set tGeneratedTotal = tGeneratedTotal + tEntry.generatedRows
        If tName = "demandPlan.csv" {
            Set tFound = 1
            Do $$$AssertEquals($Extract(tData, $Length(tKit) + 1, *), ..FixtureRow(), "the demand plan ends with the designed row and CRLF")
            Do $$$AssertEquals($Length(tData), $Length(tKit) + $Length(..FixtureRow()), "nothing else was added to the demand plan")
            Do $$$AssertEquals(tEntry.generatedRows, 1, "the summary counts one generated demand plan row")
            Do $$$AssertEquals(tEntry.kitRows, 38, "the summary counts 38 kit demand plan rows")
            Set tHeader = $Piece(tKit, $Char(10), 1) _ $Char(10)
            Do $$$AssertEquals(..Bytes(tOut _ "additions/demandPlan.csv"), tHeader _ ..FixtureRow(), "the additions file holds the kit's header and the designed row")
        } Else {
            Do $$$AssertEquals($Length(tData), $Length(tKit), tName _ ": nothing was added")
            Do $$$AssertEquals(tEntry.generatedRows, 0, tName _ ": the summary counts no generated row")
        }
    }
    Do $$$AssertTrue(tFound, "the demand plan was among the files")
    Do $$$AssertEquals(tGeneratedTotal, 1, "one generated row in all")
    Do $$$AssertEquals(..Entries(tOut _ "additions"), "demandPlan.csv", "additions holds only the demand plan")
}

/// Two runs on the same kit files, design and file list give files with equal SHA-256 and an equal dataset hash.
Method TestSameInputsGiveByteIdenticalFiles()
{
    Do $$$AssertStatusOK(..Generate(..Design(), .tOne, .tFirst), "the first run")
    Do $$$AssertStatusOK(..Generate(..Design(), .tTwo, .tSecond), "the second run")
    Do $$$AssertTrue($Length(tFirst.dataset) = 64, "the dataset hash is a SHA-256: " _ tFirst.dataset)
    Do $$$AssertEquals(tSecond.dataset, tFirst.dataset, "the dataset hash is equal")
    Set tIter = ..Names().%GetIterator()
    While tIter.%GetNext(, .tName) {
        Set tHash = ..Hash(tOne, "dataset", tName)
        Do $$$AssertEquals($Length(tHash), 64, tName _ ": the first run wrote the file")
        Do $$$AssertEquals(..Hash(tTwo, "dataset", tName), tHash, tName _ ": the second run's file is byte-identical")
    }
    Do $$$AssertEquals(..Hash(tTwo, "additions", "demandPlan.csv"), ..Hash(tOne, "additions", "demandPlan.csv"), "the additions file is byte-identical")
    Do $$$AssertEquals(tSecond.files.%ToJSON(), tFirst.files.%ToJSON(), "the summaries agree")
    Do $$$AssertStatusOK(..Generate(..DesignedDesign(), .tDesignedOne, .tDesignedFirst), "the first run with trucks and lots")
    Do $$$AssertStatusOK(..Generate(..DesignedDesign(), .tDesignedTwo, .tDesignedSecond), "the second run with trucks and lots")
    Do $$$AssertEquals(tDesignedSecond.dataset, tDesignedFirst.dataset, "the dataset hash with trucks and lots is equal")
    Set tIter = ..Names().%GetIterator()
    While tIter.%GetNext(, .tName) {
        Do $$$AssertEquals(..Hash(tDesignedTwo, "dataset", tName), ..Hash(tDesignedOne, "dataset", tName), tName _ ": the second run's file with trucks and lots is byte-identical")
    }
}

/// A changed forecast quantity changes the demand plan file and no other file; a changed id prefix changes the
/// demand plan file, whose designed row then starts with the new prefix.
Method TestAChangedDesignFieldChangesTheFiles()
{
    Do $$$AssertStatusOK(..Generate(..Design(), .tBase, .tBaseSummary), "the base run")
    Set tDesign = ..Design()
    Do tDesign.forecasts.%Get(0).%Set("quantity", 61)
    Do $$$AssertStatusOK(..Generate(tDesign, .tQuantity, .tQuantitySummary), "the run with quantity 61")
    Do $$$AssertNotEquals(tQuantitySummary.dataset, tBaseSummary.dataset, "the dataset hash changes with the quantity")
    Do $$$AssertTrue(..Bytes(tQuantity _ "dataset/demandPlan.csv") [ ",7,61,Each", "the demand plan holds quantity 61")
    Set tDesign = ..Design()
    Do tDesign.%Set("idPrefix", "FY")
    Do $$$AssertStatusOK(..Generate(tDesign, .tPrefix, .tPrefixSummary), "the run with the prefix FY")
    Do $$$AssertNotEquals(tPrefixSummary.dataset, tBaseSummary.dataset, "the dataset hash changes with the prefix")
    Do $$$AssertTrue(..Bytes(tPrefix _ "dataset/demandPlan.csv") [ ($Char(10) _ "FY-DP-001,PROD001,"), "the designed row starts with FY-DP-001")
    Set tIter = ..Names().%GetIterator()
    While tIter.%GetNext(, .tName) {
        Set tBaseHash = ..Hash(tBase, "dataset", tName)
        If tName = "demandPlan.csv" {
            Do $$$AssertNotEquals(..Hash(tQuantity, "dataset", tName), tBaseHash, tName _ ": the quantity changes it")
            Do $$$AssertNotEquals(..Hash(tPrefix, "dataset", tName), tBaseHash, tName _ ": the prefix changes it")
        } Else {
            Do $$$AssertEquals(..Hash(tQuantity, "dataset", tName), tBaseHash, tName _ ": the quantity leaves it as it was")
            Do $$$AssertEquals(..Hash(tPrefix, "dataset", tName), tBaseHash, tName _ ": the prefix leaves it as it was")
        }
    }
    Do $$$AssertStatusOK(..Generate(..DesignedDesign(), .tDesigned, .tDesignedSummary), "the run with trucks and lots")
    Set tDesign = ..DesignedDesign()
    Do tDesign.trucks.%Get(0).%Set("quantity", 301)
    Do $$$AssertStatusOK(..Generate(tDesign, .tTruck, .tTruckSummary), "the run with a first truck of 301 units")
    Do $$$AssertNotEquals(tTruckSummary.dataset, tDesignedSummary.dataset, "the dataset hash changes with the truck's quantity")
    Set tDesign = ..DesignedDesign()
    Do tDesign.lots.%Get(1).%Set("expires", "2027-01-09")
    Do $$$AssertStatusOK(..Generate(tDesign, .tLot, .tLotSummary), "the run with a second lot that expires a day later")
    Do $$$AssertNotEquals(tLotSummary.dataset, tDesignedSummary.dataset, "the dataset hash changes with the lot's expiry")
    Set tTruckFiles = ",supplyShipmentLines.csv,purchaseOrders.csv,purchaseOrderLines.csv,"
    Set tIter = ..Names().%GetIterator()
    While tIter.%GetNext(, .tName) {
        Set tHash = ..Hash(tDesigned, "dataset", tName)
        If tTruckFiles [ ("," _ tName _ ",") {
            Do $$$AssertNotEquals(..Hash(tTruck, "dataset", tName), tHash, tName _ ": the truck's quantity changes it")
        } Else {
            Do $$$AssertEquals(..Hash(tTruck, "dataset", tName), tHash, tName _ ": the truck's quantity leaves it as it was")
        }
        If tName = "productInventory.csv" {
            Do $$$AssertNotEquals(..Hash(tLot, "dataset", tName), tHash, tName _ ": the lot's expiry changes it")
        } Else {
            Do $$$AssertEquals(..Hash(tLot, "dataset", tName), tHash, tName _ ": the lot's expiry leaves it as it was")
        }
    }
}

/// Two forecasts give two designed rows, numbered from 1 in the design's order, in the dataset's demand plan and in
/// the additions file.
Method TestNumbersForecastsInDesignOrder()
{
    Set tDesign = ..Design()
    Do tDesign.forecasts.%Push({"product": "PROD002", "location": "LOC-WARE-001", "start": "2027-02-08", "days": 14, "quantity": 25})
    Set tSC = ..Generate(tDesign, .tOut, .tSummary)
    Do $$$AssertStatusOK(tSC, "two forecasts are generated")
    If $$$ISERR(tSC) Return
    Set tKit = ..Bytes(##class(OcuRush.Install.Kit).LoadDir() _ "demandPlan.csv")
    Set tRows = ..FixtureRow() _ "FX-DP-002,PROD002,LOC-WARE-001,2027-02-08 09:00:00,14,25,Each" _ $Char(13, 10)
    Do $$$AssertEquals($Extract(..Bytes(tOut _ "dataset/demandPlan.csv"), $Length(tKit) + 1, *), tRows, "the demand plan ends with the two designed rows, in the design's order")
    Do $$$AssertEquals(..Bytes(tOut _ "additions/demandPlan.csv"), $Piece(tKit, $Char(10), 1) _ $Char(10) _ tRows, "the additions file holds the header and the two rows")
    Do $$$AssertEquals(tSummary.files.%Get(tSummary.files.%Size() - 1).generatedRows, 2, "the summary counts two generated demand plan rows")
}

/// The dataset hash is the SHA-256 over each file's name, a line feed, the file's SHA-256 and a line feed, in the
/// manifest's order.
Method TestDatasetHashCoversEachFileNameAndHashInOrder()
{
    Set tSC = ..Generate(..Design(), .tOut, .tSummary)
    Do $$$AssertStatusOK(tSC, "the fixture's design is generated")
    If $$$ISERR(tSC) Return
    Set tText = ""
    Set tIter = tSummary.files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        Set tText = tText _ tEntry.file _ $Char(10) _ tEntry.sha256 _ $Char(10)
    }
    Set tWant = $ZConvert(##class(%xsd.hexBinary).LogicalToXSD($System.Encryption.SHAHash(256, tText)), "L")
    Do $$$AssertEquals(tSummary.dataset, tWant, "the dataset hash is the SHA-256 of the names and file hashes")
}

/// Writes <var>bytes</var> to the file <var>path</var> as they are.
Method WriteBytes(path As %String, bytes As %String)
{
    Set tStream = ##class(%Stream.FileBinary).%New()
    Do $$$AssertStatusOK(tStream.LinkToFile(path), "linked " _ path)
    Do tStream.Write(bytes)
    Do $$$AssertStatusOK(tStream.%Save(), "wrote " _ path)
}

/// A kit file that lacks its final line break gets one before the designed rows, and a kit file with no designed
/// rows gets one too; the kit's rows are kept, the additions file holds the header and the designed row, and the
/// summary still counts the kit's rows.
Method TestAddsALineBreakAKitFileLacks()
{
    Set tKitDir = ..NewDir(), tOut = ..NewDir()
    Set tLoadDir = ##class(OcuRush.Install.Kit).LoadDir()
    Set tIter = ..Names().%GetIterator()
    While tIter.%GetNext(, .tName) {
        If (tName '= "demandPlan.csv") && (tName '= "products.csv") {
            Do $$$AssertTrue(##class(%File).CopyFile(tLoadDir _ tName, tKitDir _ tName), "copied " _ tName)
        }
    }
    Set tPlan = ..Bytes(tLoadDir _ "demandPlan.csv"), tProducts = ..Bytes(tLoadDir _ "products.csv")
    Set tCRLF = $Char(13, 10)
    Do $$$AssertEquals($Extract(tPlan, *-1, *), tCRLF, "the kit's demand plan ends with a line break")
    Do $$$AssertEquals($Extract(tProducts, *-1, *), tCRLF, "the kit's products file ends with a line break")
    Set tPlan = $Extract(tPlan, 1, *-2), tProducts = $Extract(tProducts, 1, *-2)
    Do ..WriteBytes(tKitDir _ "demandPlan.csv", tPlan)
    Do ..WriteBytes(tKitDir _ "products.csv", tProducts)
    Set tSC = ##class(OcuRush.Season.Generator).Generate(..Design().%ToJSON(), tKitDir, tOut, .tSummary)
    Do $$$AssertStatusOK(tSC, "the files without a final line break are generated")
    If $$$ISERR(tSC) Return
    Do $$$AssertEquals(..Bytes(tOut _ "dataset/demandPlan.csv"), tPlan _ tCRLF _ ..FixtureRow(), "the designed row starts on its own line")
    Do $$$AssertEquals(..Bytes(tOut _ "dataset/products.csv"), tProducts _ tCRLF, "a file with no designed rows gets the line break only")
    Do $$$AssertEquals(..Bytes(tOut _ "additions/demandPlan.csv"), $Piece(tPlan, $Char(10), 1) _ $Char(10) _ ..FixtureRow(), "the additions file holds the header and the designed row")
    Set tIter = tSummary.files.%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.file = "demandPlan.csv" Do $$$AssertEquals(tEntry.kitRows, 38, "the summary counts the 38 kit demand plan rows")
        If tEntry.file = "products.csv" Do $$$AssertEquals(tEntry.kitRows, 24, "the summary counts the 24 kit product rows")
    }
}

/// A run into a folder that an earlier run filled replaces the additions: with no designed rows left, the
/// additions folder is empty and the demand plan is the kit's file.
Method TestRemovesAStaleAdditionsFile()
{
    Set tOut = ..NewDir()
    Set tDesign = ..Design()
    Do $$$AssertStatusOK(##class(OcuRush.Season.Generator).Generate(tDesign.%ToJSON(), ##class(OcuRush.Install.Kit).LoadDir(), tOut, .tFirst), "the first run")
    Do $$$AssertEquals(..Entries(tOut _ "additions"), "demandPlan.csv", "the first run wrote the additions file")
    Do tDesign.%Set("forecasts", [])
    Do $$$AssertStatusOK(##class(OcuRush.Season.Generator).Generate(tDesign.%ToJSON(), ##class(OcuRush.Install.Kit).LoadDir(), tOut, .tSecond), "the second run, with no forecast")
    Do $$$AssertEquals(..Entries(tOut _ "additions"), "", "the stale additions file is gone")
    Do $$$AssertEquals(..Bytes(tOut _ "dataset/demandPlan.csv"), ..Bytes(##class(OcuRush.Install.Kit).LoadDir() _ "demandPlan.csv"), "the demand plan is the kit's file")
    Do $$$AssertNotEquals(tSecond.dataset, tFirst.dataset, "the dataset hash changed")
}

/// A prefix that a kit uid starts with (LOC, from LOC-WARE-001) is refused; the message names the prefix and a kit
/// uid, and the scratch folder stays empty.
Method TestRefusesAPrefixAKitIdStartsWith()
{
    Set tDesign = ..Design()
    Do tDesign.%Set("idPrefix", "LOC")
    Set tSC = ..Generate(tDesign, .tOut, .tSummary)
    Do $$$AssertStatusNotOK(tSC, "the prefix LOC is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ "LOC") && (tText [ "LOC-WARE-001"), "the message names the prefix and a kit uid: " _ tText)
    Do $$$AssertEquals(..Entries(tOut), "", "nothing was written")
}

/// A forecast that names a product or a location that the kit does not hold is refused; the message names the
/// field, and the scratch folder stays empty.
Method TestRefusesAnIdNotInTheKit()
{
    Set tDesign = ..Design()
    Do tDesign.forecasts.%Get(0).%Set("product", "PROD999")
    Set tSC = ..Generate(tDesign, .tOut, .tSummary)
    Do $$$AssertStatusNotOK(tSC, "the product PROD999 is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ "forecasts[0].product") && (tText [ "PROD999"), "the message names the field and the id: " _ tText)
    Do $$$AssertEquals(..Entries(tOut), "", "nothing was written for the product")
    Set tDesign = ..Design()
    Do tDesign.forecasts.%Get(0).%Set("location", "LOC-NONE")
    Set tSC = ..Generate(tDesign, .tOut, .tSummary)
    Do $$$AssertStatusNotOK(tSC, "the location LOC-NONE is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ "forecasts[0].location") && (tText [ "LOC-NONE"), "the message names the field and the id: " _ tText)
    Do $$$AssertEquals(..Entries(tOut), "", "nothing was written for the location")
}

/// A late truck that is a kit shipment already <b>Delivered</b>, and one the kit does not hold, are each refused; the message names the field and the
/// uid, and the scratch folder stays empty.
Method TestRefusesALateTruckNotInTransit()
{
    Set tKit = ..Bytes(##class(OcuRush.Install.Kit).LoadDir() _ "supplyShipments.csv"), tDelivered = ""
    For i = 2:1:$Length(tKit, $Char(10)) {
        Set tLine = $Piece(tKit, $Char(10), i)
        If $Piece(tLine, ",", 3) = "Delivered" Set tDelivered = $Piece(tLine, ",", 1) Quit
    }
    Do $$$AssertTrue(tDelivered '= "", "the kit file holds a delivered truck")
    Set tUids = $ListBuild(tDelivered, "NO-SUCH-SHIPMENT")
    For i = 1:1:2 {
        Set tDesign = ..Design()
        Do tDesign.lateTrucks.%Set(0, {"shipment": ($List(tUids, i))})
        Set tSC = ..Generate(tDesign, .tOut, .tSummary)
        Do $$$AssertStatusNotOK(tSC, "late truck " _ i _ " is refused")
        Set tText = $System.Status.GetOneStatusText(tSC)
        Do $$$AssertTrue((tText [ "design.lateTrucks[0].shipment") && (tText [ $List(tUids, i)), "the message names the field and the uid for late truck " _ i)
        Do $$$AssertEquals(..Entries(tOut), "", "nothing was written for late truck " _ i)
    }
}

/// The fixture's design with its late trucks and without them gives the same dataset hash and the same file hashes: the late trucks add no row.
Method TestLateTrucksChangeNoFile()
{
    Set tDesign = ..Design()
    Do $$$AssertTrue(tDesign.lateTrucks.%Size() > 0, "the fixture's design names late trucks")
    Do $$$AssertStatusOK(..Generate(tDesign, .tWith, .tSummaryWith), "the design with late trucks is generated")
    Do tDesign.%Remove("lateTrucks")
    Do $$$AssertStatusOK(..Generate(tDesign, .tWithout, .tSummaryWithout), "the design without them is generated")
    Do $$$AssertEquals(tSummaryWith.dataset, tSummaryWithout.dataset, "the dataset hash is the same")
    Do $$$AssertEquals(tSummaryWith.files.%ToJSON(), tSummaryWithout.files.%ToJSON(), "and every file's hash")
    Do $$$AssertEquals(..Entries(tWith _ "additions"), "demandPlan.csv", "the late trucks add no additions file")
}

/// The rows <b>DesignedDesign</b> makes in each file, as the dataset file holds them after the kit's rows: the kit's name of the file to the text.
ClassMethod DesignedRows() As %DynamicObject
{
    Set tCRLF = $Char(13, 10)
    Set tFirst = ..Worth("PART008", 300), tSecond = ..Worth("PART004", 250)
    Set tRows = {}
    Do tRows.%Set("supplyShipments.csv", "FX-SS-001,SUP-0002,Shipped,CAR001,SUP-0002,LOC-WARE-001,2026-12-11 09:00:00,2026-12-15 09:00:00,,2026-12-15 09:00:00,2026-12-15 09:00:00,," _ tCRLF _ "FX-SS-002,SUP-0005,Shipped,CAR002,SUP-0005,LOC-WARE-001,2026-12-11 09:00:00,2026-12-18 09:00:00,,2026-12-18 09:00:00,2026-12-18 09:00:00,," _ tCRLF)
    Do tRows.%Set("supplyShipmentLines.csv", "FX-SS-001-10,FX-SS-001,10,FX-PO-001-10,FX-PO-001,10,PART008,300,Each" _ tCRLF _ "FX-SS-002-10,FX-SS-002,10,FX-PO-002-10,FX-PO-002,10,PART004,250,Each" _ tCRLF)
    Do tRows.%Set("purchaseOrders.csv", "FX-PO-001,SUP-0002,FullShip,2026-12-11,LOC-WARE-001," _ tFirst _ ",USD,2026-12-11,2026-12-15" _ tCRLF _ "FX-PO-002,SUP-0005,FullShip,2026-12-11,LOC-WARE-001," _ tSecond _ ",USD,2026-12-11,2026-12-18" _ tCRLF)
    Do tRows.%Set("purchaseOrderLines.csv", "FX-PO-001-10,FX-PO-001,10,PART008,300,Each,Active," _ tFirst _ ",USD" _ tCRLF _ "FX-PO-002-10,FX-PO-002,10,PART004,250,Each,Active," _ tSecond _ ",USD" _ tCRLF)
    Do tRows.%Set("productInventory.csv", "FX-LOT-001,LOC-WARE-001,PART011,300,Each,2027-01-07 09:00:00" _ tCRLF _ "FX-LOT-002,LOC-WARE-001,PART012,250,Each,2027-01-08 09:00:00" _ tCRLF)
    Do tRows.%Set("demandPlan.csv", ..FixtureRow())
    Return tRows
}

/// The designed rows of <b>DesignedDesign</b> follow the kit's rows in the six files they belong to, in the kit's layout and columns: a truck is a shipment in transit with its one line,
/// and the purchase order it fills with its one line, a lot is an inventory row, and the order and its line are worth the quantity at the kit's unit cost of the part; every other file and every kit row are
/// as they were, the summary counts the generated rows of each file, and <b>additions</b> holds the six files that have designed rows, each with the kit's header and those rows only.
Method TestWritesDesignedTrucksOrdersAndLots()
{
    Set tSC = ..Generate(..DesignedDesign(), .tOut, .tSummary)
    Do $$$AssertStatusOK(tSC, "the design with trucks and lots is generated")
    If $$$ISERR(tSC) Return
    Set tWant = ..DesignedRows(), tGenerated = 0, tAdditions = ","
    Set tIter = ..Names().%GetIterator()
    While tIter.%GetNext(.tIndex, .tName) {
        Set tKit = ..Bytes(##class(OcuRush.Install.Kit).LoadDir() _ tName), tData = ..Bytes(tOut _ "dataset/" _ tName)
        Set tRows = tWant.%Get(tName), tEntry = tSummary.files.%Get(tIndex)
        Do $$$AssertEquals($Extract(tData, 1, $Length(tKit)), tKit, tName _ ": the dataset file starts with the kit file's bytes")
        Do $$$AssertEquals($Extract(tData, $Length(tKit) + 1, *), tRows, tName _ ": the designed rows follow the kit's, and nothing else")
        Set tCount = $Select(tRows = "": 0, 1: $Length(tRows, $Char(13, 10)) - 1)
        Do $$$AssertEquals(tEntry.generatedRows, tCount, tName _ ": the summary counts the generated rows")
        Set tGenerated = tGenerated + tCount
        If tRows '= "" {
            Set tAdditions = tAdditions _ tName _ ","
            Do $$$AssertEquals(..Bytes(tOut _ "additions/" _ tName), $Piece(tKit, $Char(10), 1) _ $Char(10) _ tRows, tName _ ": the additions file holds the kit's header and the designed rows")
        }
    }
    Do $$$AssertEquals(tGenerated, 11, "eleven generated rows in all: one forecast, two trucks with a line, an order and an order line each, two lots")
    Do $$$AssertEquals(tAdditions, ",productInventory.csv,purchaseOrders.csv,purchaseOrderLines.csv,supplyShipments.csv,supplyShipmentLines.csv,demandPlan.csv,", "six files have designed rows, in the manifest's order")
    Set tFound = ..Entries(tOut _ "additions")
    Do $$$AssertEquals($Length(tFound, ","), 6, "additions holds six files: " _ tFound)
    For i = 2:1:$Length(tAdditions, ",") - 1 {
        Do $$$AssertTrue(("," _ tFound _ ",") [ ("," _ $Piece(tAdditions, ",", i) _ ","), "additions holds " _ $Piece(tAdditions, ",", i))
    }
}

/// A late truck may name a designed truck: <b>FX-SS-002</b> of the two trucks is accepted and changes no file, and <b>FX-SS-003</b>, one past the count, is refused with the field and the uid, as is
/// <b>FX-SS-001</b> in a design that has no truck, with nothing written.
Method TestALateTruckMayNameADesignedTruck()
{
    Do $$$AssertStatusOK(..Generate(..DesignedDesign(), .tBase, .tBaseSummary), "the design with two trucks is generated")
    Set tDesign = ..DesignedDesign()
    Do tDesign.lateTrucks.%Push({"shipment": "FX-SS-002"})
    Do $$$AssertStatusOK(..Generate(tDesign, .tOut, .tSummary), "a late truck that names the second designed truck is accepted")
    Do $$$AssertEquals(tSummary.dataset, tBaseSummary.dataset, "it changes no file")
    Set tDesign = ..DesignedDesign()
    Do tDesign.lateTrucks.%Push({"shipment": "FX-SS-003"})
    Set tSC = ..Generate(tDesign, .tOut, .tSummary)
    Do $$$AssertStatusNotOK(tSC, "a late truck one past the designed trucks is refused")
    Set tText = $System.Status.GetOneStatusText(tSC)
    Do $$$AssertTrue((tText [ "design.lateTrucks[4].shipment") && (tText [ "FX-SS-003"), "the message names the field and the uid: " _ tText)
    Do $$$AssertEquals(..Entries(tOut), "", "nothing was written")
    Set tDesign = ..Design()
    Do tDesign.lateTrucks.%Push({"shipment": "FX-SS-001"})
    Set tSC = ..Generate(tDesign, .tOut, .tSummary)
    Do $$$AssertStatusNotOK(tSC, "a designed truck's uid is refused in a design with no truck")
    Do $$$AssertEquals(..Entries(tOut), "", "nothing was written for it")
}

/// A designed truck or lot that names a supplier, carrier, part or location the kit does not hold is refused, each field in turn; the message names the field and the id, and the scratch folder stays empty.
Method TestRefusesADesignedRowOfAnUnknownId()
{
    Set tCases = [
        {"row": "trucks", "field": "supplier"}, {"row": "trucks", "field": "carrier"}, {"row": "trucks", "field": "part"}, {"row": "trucks", "field": "location"},
        {"row": "lots", "field": "part"}, {"row": "lots", "field": "location"}
    ]
    Set tIter = tCases.%GetIterator()
    While tIter.%GetNext(, .tCase) {
        Set tDesign = ..DesignedDesign()
        Do tDesign.%Get(tCase.row).%Get(0).%Set(tCase.field, "NO-SUCH-ID")
        Set tSC = ..Generate(tDesign, .tOut, .tSummary)
        Set tWhere = "design." _ tCase.row _ "[0]." _ tCase.field
        Do $$$AssertStatusNotOK(tSC, tWhere _ " is refused")
        Set tText = $System.Status.GetOneStatusText(tSC)
        Do $$$AssertTrue((tText [ tWhere) && (tText [ "NO-SUCH-ID"), "the message names " _ tWhere _ " and the id")
        Do $$$AssertEquals(..Entries(tOut), "", "nothing was written for " _ tWhere)
    }
}

/// Rush Week's own design, as the loader accepts it from the content folder, generates twice into two scratch folders to byte-identical files and the same dataset hash, with 20 designed rows, each id starting <b>RW-</b>.
Method TestRushWeekIsByteIdentical()
{
    Set tSC = ##class(OcuRush.Content.Loader).Load(##class(OcuRush.Engine.Config).Root() _ "content/", "rush-week", .tSeason, .tFaults)
    Do $$$AssertStatusOK(tSC, "Rush Week is accepted: " _ $Select($IsObject($Get(tFaults)): tFaults.%Size() _ " faults", 1: ""))
    If $$$ISERR(tSC) Return
    Do $$$AssertStatusOK(tSeason.design.%JSONExportToString(.tDesign), "its design is exported")
    Set tLoadDir = ##class(OcuRush.Install.Kit).LoadDir()
    Set tOne = ..NewDir(), tTwo = ..NewDir()
    Do $$$AssertStatusOK(##class(OcuRush.Season.Generator).Generate(tDesign, tLoadDir, tOne, .tFirst, tSeason.dayZero), "the first run")
    Do $$$AssertStatusOK(##class(OcuRush.Season.Generator).Generate(tDesign, tLoadDir, tTwo, .tSecond, tSeason.dayZero), "the second run")
    Do $$$AssertEquals(tSecond.dataset, tFirst.dataset, "the dataset hash is equal")
    Set tTotal = 0
    Set tIter = ..Names().%GetIterator()
    While tIter.%GetNext(.tIndex, .tName) {
        Do $$$AssertEquals(..Hash(tTwo, "dataset", tName), ..Hash(tOne, "dataset", tName), tName _ ": the second run's file is byte-identical")
        Set tRows = tFirst.files.%Get(tIndex).generatedRows, tTotal = tTotal + tRows
        If tRows = 0 Continue
        Do $$$AssertEquals(..Bytes(tTwo _ "additions/" _ tName), ..Bytes(tOne _ "additions/" _ tName), tName _ ": the additions file is byte-identical")
        Set tAdded = ..Bytes(tOne _ "additions/" _ tName)
        For i = 2:1:$Length(tAdded, $Char(10)) - 1 {
            Do $$$AssertEquals($Extract($Piece(tAdded, $Char(10), i), 1, 3), "RW-", tName _ ": designed row " _ (i - 1) _ " starts RW-")
        }
    }
    Do $$$AssertEquals(tTotal, 20, "Rush Week writes 20 designed rows")
}

/// No method of the generator, with its comments removed, holds a clock or random token; the scan did read the
/// Python method that writes the files. The methods and their stripped code come from
/// <method>OcuRush.Test.Clock.Code</method>.
Method TestReadsNoClock()
{
    Set tTokens = {}.%FromJSON(##class(%Dictionary.CompiledXData).%OpenId($CLASSNAME() _ "||Clock").Data)
    Set tMembers = ##class(OcuRush.Test.Clock).Code(..#GENERATOR)
    Do $$$AssertTrue(tMembers.%Size() > 0, "the generator class is read")
    Set tFound = [], tRead = ""
    Set tMemberIter = tMembers.%GetIterator()
    While tMemberIter.%GetNext(, .tMember) {
        Set tCode = $ZConvert(tMember.code, "L")
        If (tMember.name = "Write") && (tCode [ "hashlib") Set tRead = tRead _ tMember.name
        Set tIter = tTokens.%GetIterator()
        While tIter.%GetNext(, .tToken) {
            If tCode [ tToken Do tFound.%Push(tMember.name _ " holds " _ tToken)
        }
    }
    Do $$$AssertEquals(tRead, "Write", "the scan read the Python method that writes the files")
    Do $$$AssertEquals(tFound.%Size(), 0, "no clock or random token: " _ tFound.%ToJSON())
}

}
