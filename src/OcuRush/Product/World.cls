/// The gateway's world writes (AD-1 exception (e)): the two writes to <b>SC_Data.ProductInventory</b> (a new lot, and a lot's quantity), the write
/// that marks a landed truck <b>Delivered</b> in <b>SC_Data.SupplyShipment</b>, the write that gives a slipped truck its <b>updatedEta</b> there,
/// the write that cancels a truck there (<b>Canceled</b>), the write that puts a truck back in transit (<b>RestoreShipment</b>, the reset's restore), the write of the day's event row to <b>SC_Data.RushEvent</b> and the write of a ledger line of
/// a carried-out choice (or, since Story 3.4, of a later effect that phase 1 of the due day applies) to <b>SC_Data.RushLedger</b> and the write of the day's weather reading to <b>SC_Data.HumidityReading</b>, each one typed
/// method that declares its table and columns. The day's world step and a
/// carried-out choice write through them (a choice's supplier effects use <method>InsertLot</method>, <method>LandShipment</method> and
/// <method>CancelShipment</method>); the reset restores a lot's quantity through <method>SetLotQuantity</method> and a truck through
/// <method>RestoreShipment</method>. They are the only
/// SQL the advance, the choice and the reset's restore run; their reads go through the documented data API
/// (<method>OcuRush.Product.Dataset.ListRecords</method>). Each checks <b>SQLCODE</b> and the affected row count and returns an
/// error status in plain words, and none writes <b>recordCreatedTime</b> or <b>lastUpdatedTime</b>. None opens or ends a
/// transaction: the caller's does.
Class OcuRush.Product.World Extends OcuRush.Product.Gateway
{

/// The prefix of the uid of every row these methods insert (AD-5).
Parameter LOTPREFIX = "OCR-";

/// The unit of measure of a lot the step inserts.
Parameter LOTUOM = "Each";

/// The longest payload of an event row, the length of the custom object's <b>payload</b> attribute.
Parameter PAYLOADMAX = 32000;

/// The longest source of a humidity reading, the length of the custom object's <b>source</b> attribute.
Parameter SOURCEMAX = 128;

/// Exception (e), the day's world writes: inserts one event row into the product's custom object <b>RushEvent</b>.
/// <var>uid</var> must start <parameter>LOTPREFIX</parameter>, <var>run</var> is a whole number, <var>day</var> a whole number of
/// at least 1, <var>gameDate</var> the game date, ISO <b>YYYY-MM-DD</b> and a date that exists, written as the logical date (the
/// table's date column does not take ISO text), <var>kind</var> is not empty and <var>payload</var> is at most
/// <parameter>PAYLOADMAX</parameter> characters. A <var>uid</var> that already exists fails the write, and so does any
/// statement that does not insert exactly one row.
/// Inserts SC_Data.RushEvent
ClassMethod InsertEvent(uid As %String, run As %Integer, day As %Integer, gameDate As %String, kind As %String, payload As %String) As %Status
{
    Set tSC = ..CheckRow("An event the day's step inserts", "event", uid, run, day, gameDate, payload, .tLogicalDate)
    If $$$ISERR(tSC) Return tSC
    If kind = "" {
        Return $$$ERROR($$$GeneralError, "The event " _ uid _ " needs a kind, so nothing was inserted.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO SC_Data.RushEvent (uid, run, day, gameDate, kind, payload) VALUES (?, ?, ?, ?, ?, ?)", uid, run, day, tLogicalDate, kind, payload)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The event " _ uid _ " was not inserted: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The event " _ uid _ " was not inserted: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

/// The checks every row of a custom object shares, for the methods that insert one: <var>uid</var> starts <parameter>LOTPREFIX</parameter>,
/// <var>run</var> is a whole number, <var>day</var> a whole number of at least 1, <var>gameDate</var> an ISO date (YYYY-MM-DD) that exists, and
/// <var>payload</var> at most <parameter>PAYLOADMAX</parameter> characters. <var>lead</var> names the row for the uid's error (for example "An
/// event the day's step inserts") and <var>noun</var> for the others (for example "event"). Returns the first failed check as an error
/// that says nothing was inserted, else OK with <var>logicalDate</var> the game date as the logical date, the form the table's date
/// column takes.
ClassMethod CheckRow(lead As %String, noun As %String, uid As %String, run As %Integer, day As %Integer, gameDate As %String, payload As %String, Output logicalDate As %Integer) As %Status [ Private ]
{
    Set logicalDate = ""
    If $Extract(uid, 1, $Length(..#LOTPREFIX)) '= ..#LOTPREFIX {
        Return $$$ERROR($$$GeneralError, lead _ " has a uid that starts " _ ..#LOTPREFIX _ "; '" _ uid _ "' does not, so nothing was inserted.")
    }
    If (run '? 1.N) || (day '? 1.N) || (+day < 1) {
        Return $$$ERROR($$$GeneralError, "The " _ noun _ " " _ uid _ " needs a whole run number and a whole day of at least 1; it was given '" _ run _ "' and '" _ day _ "', so nothing was inserted.")
    }
    If gameDate '? 4N1"-"2N1"-"2N {
        Return $$$ERROR($$$GeneralError, "The " _ noun _ " " _ uid _ " needs an ISO game date (YYYY-MM-DD); it was given '" _ gameDate _ "', so nothing was inserted.")
    }
    If $Length(payload) > ..#PAYLOADMAX {
        Return $$$ERROR($$$GeneralError, "The " _ noun _ " " _ uid _ " has a payload of " _ $Length(payload) _ " characters, more than " _ ..#PAYLOADMAX _ ", so nothing was inserted.")
    }
    Try {
        Set logicalDate = $ZDateH(gameDate, 3)
    } Catch ex {
        Return $$$ERROR($$$GeneralError, "The " _ noun _ " " _ uid _ " needs a game date that exists; '" _ gameDate _ "' is not one, so nothing was inserted.")
    }
    Return $$$OK
}

/// Exception (e), the day's world writes: inserts one ledger line into the product's custom object <b>RushLedger</b>. <var>uid</var>
/// must start <parameter>LOTPREFIX</parameter>, <var>run</var> is a whole number, <var>day</var> a whole number of at least 1,
/// <var>gameDate</var> the game date, ISO <b>YYYY-MM-DD</b> and a date that exists, written as the logical date (the table's date
/// column does not take ISO text), <var>sceneId</var>, <var>optionId</var>, <var>verb</var> and <var>account</var> are not empty,
/// <var>amount</var> is a number of at most two decimals, <var>units</var> is a whole number or "" (stored as no value) and
/// <var>payload</var> is at most <parameter>PAYLOADMAX</parameter> characters. A <var>uid</var> that already exists fails the
/// write, and so does any statement that does not insert exactly one row. The choice writes its lines when it is carried out; a later effect
/// (<class>OcuRush.Engine.Later</class>, Story 3.4) writes its own in phase 1 of the day it falls due, through this same method, so the engine's
/// role needs <b>INSERT</b> on the table for the advance.
/// Inserts SC_Data.RushLedger
ClassMethod InsertLedger(uid As %String, run As %Integer, day As %Integer, gameDate As %String, sceneId As %String, optionId As %String, verb As %String, account As %String, amount As %Numeric, units As %Integer, payload As %String) As %Status
{
    Set tSC = ..CheckRow("A ledger line the choice inserts", "ledger line", uid, run, day, gameDate, payload, .tLogicalDate)
    If $$$ISERR(tSC) Return tSC
    If (sceneId = "") || (optionId = "") || (verb = "") || (account = "") {
        Return $$$ERROR($$$GeneralError, "The ledger line " _ uid _ " needs a scene, an option, a verb and an account, so nothing was inserted.")
    }
    If '$IsValidNum(amount) || (+amount '= $Number(amount, 2)) {
        Return $$$ERROR($$$GeneralError, "The ledger line " _ uid _ " needs an amount that is a number of at most two decimals; it was given '" _ amount _ "', so nothing was inserted.")
    }
    If (units '= "") && ('$IsValidNum(units) || (+units '= (units \ 1))) {
        Return $$$ERROR($$$GeneralError, "The ledger line " _ uid _ " needs whole units or none; it was given '" _ units _ "', so nothing was inserted.")
    }
    Set tArgs = 9, tUnits = "NULL"
    For i = 1:1:9 {
        Set tArgs(i) = $Case(i, 1: uid, 2: run, 3: day, 4: tLogicalDate, 5: sceneId, 6: optionId, 7: verb, 8: account, : amount)
    }
    If units '= "" Set tArgs = 10, tArgs(10) = units, tUnits = "?"
    Set tArgs = tArgs + 1, tArgs(tArgs) = payload
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO SC_Data.RushLedger (uid, run, day, gameDate, sceneId, optionId, verb, account, amount, units, payload) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, " _ tUnits _ ", ?)", tArgs...)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The ledger line " _ uid _ " was not inserted: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The ledger line " _ uid _ " was not inserted: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

/// Exception (e), the day's weather reading: inserts one reading into the product's custom object <b>HumidityReading</b>, the day's
/// one row (wet or dry). <var>uid</var> must start <parameter>LOTPREFIX</parameter>, <var>run</var> is a whole number, <var>day</var> a whole number of
/// at least 1, <var>gameDate</var> the game date, ISO <b>YYYY-MM-DD</b> and a date that exists, written as the logical date (the
/// table's date column does not take ISO text), <var>peakHumidity</var> a whole number from 0 to 100, <var>peakAt</var> and <var>fetchedAt</var>
/// times written <b>YYYY-MM-DDTHH:MM:SSZ</b>, <var>mode</var> <b>live</b> or <b>recorded</b>, <var>source</var> not empty and at most
/// <parameter>SOURCEMAX</parameter> characters, and <var>payload</var> at most <parameter>PAYLOADMAX</parameter> characters. It writes no
/// <b>recordCreatedTime</b> or <b>lastUpdatedTime</b>. A <var>uid</var> that already exists fails the write, and so does any statement that does not
/// insert exactly one row.
/// Inserts SC_Data.HumidityReading
ClassMethod InsertReading(uid As %String, run As %Integer, day As %Integer, gameDate As %String, peakHumidity As %Integer, peakAt As %String, fetchedAt As %String, mode As %String, source As %String, payload As %String) As %Status
{
    Set tSC = ..CheckRow("A humidity reading the day's step inserts", "humidity reading", uid, run, day, gameDate, payload, .tLogicalDate)
    If $$$ISERR(tSC) Return tSC
    If (peakHumidity '? 1.N) || (+peakHumidity > 100) {
        Return $$$ERROR($$$GeneralError, "The humidity reading " _ uid _ " needs a peak humidity that is a whole number from 0 to 100; it was given '" _ peakHumidity _ "', so nothing was inserted.")
    }
    If (peakAt '? 4N1"-"2N1"-"2N1"T"2N1":"2N1":"2N1"Z") || (fetchedAt '? 4N1"-"2N1"-"2N1"T"2N1":"2N1":"2N1"Z") {
        Return $$$ERROR($$$GeneralError, "The humidity reading " _ uid _ " needs a peak time and a fetch time written YYYY-MM-DDTHH:MM:SSZ; it was given '" _ peakAt _ "' and '" _ fetchedAt _ "', so nothing was inserted.")
    }
    If (mode '= "live") && (mode '= "recorded") {
        Return $$$ERROR($$$GeneralError, "The humidity reading " _ uid _ " needs the mode live or recorded; it was given '" _ mode _ "', so nothing was inserted.")
    }
    If (source = "") || ($Length(source) > ..#SOURCEMAX) {
        Return $$$ERROR($$$GeneralError, "The humidity reading " _ uid _ " needs a source of 1 to " _ ..#SOURCEMAX _ " characters, not " _ $Length(source) _ ", so nothing was inserted.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO SC_Data.HumidityReading (uid, run, day, gameDate, peakHumidity, peakAt, fetchedAt, mode, source, payload) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)", uid, run, day, tLogicalDate, peakHumidity, peakAt, fetchedAt, mode, source, payload)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The humidity reading " _ uid _ " was not inserted: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The humidity reading " _ uid _ " was not inserted: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

/// Exception (e), the world writes of the day's step and of a choice: inserts one lot into the product's stock. <var>uid</var> must start
/// <parameter>LOTPREFIX</parameter>, <var>quantity</var> is a whole number above 0, and <var>expirationDate</var> and
/// <var>storageDate</var> are game dates, ISO <b>YYYY-MM-DD</b>, written as that date at 00:00:00. A <var>uid</var>
/// that already exists fails the write (the uid index, SQLCODE -119), and so does any statement that does not insert
/// exactly one row.
/// Inserts SC_Data.ProductInventory
ClassMethod InsertLot(uid As %String, productId As %String, siteLocationId As %String, quantity As %Integer, expirationDate As %String, storageDate As %String) As %Status
{
    If $Extract(uid, 1, $Length(..#LOTPREFIX)) '= ..#LOTPREFIX {
        Return $$$ERROR($$$GeneralError, "A lot the game inserts has a uid that starts " _ ..#LOTPREFIX _ "; '" _ uid _ "' does not, so nothing was inserted.")
    }
    If (productId = "") || (siteLocationId = "") {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " needs a part and a location, so nothing was inserted.")
    }
    If (quantity '? 1.N) || (+quantity < 1) {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " needs a whole quantity above 0; it was given '" _ quantity _ "', so nothing was inserted.")
    }
    For tDate = expirationDate, storageDate {
        If tDate '? 4N1"-"2N1"-"2N {
            Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " needs ISO dates (YYYY-MM-DD); it was given '" _ tDate _ "', so nothing was inserted.")
        }
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "INSERT INTO SC_Data.ProductInventory (uid, productId, siteLocationId, quantity, quantityUom, storageDate, expirationDate) VALUES (?, ?, ?, ?, ?, ?, ?)", uid, productId, siteLocationId, quantity, ..#LOTUOM, storageDate _ " 00:00:00", expirationDate _ " 00:00:00")
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " was not inserted: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " was not inserted: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

/// Exception (e), the day's world writes: lowers or sets the <b>quantity</b> of the lot <var>uid</var> from
/// <var>before</var> to <var>after</var>, both whole numbers of at least 0. In the same method it reads the lot's
/// quantity again, and it changes the row only while the quantity is still <var>before</var>: a lot that is missing,
/// or that holds another quantity, fails the write with an error that names the lot, the quantity planned and the
/// quantity found, and so does an update that does not change exactly one row.
/// Writes SC_Data.ProductInventory: quantity
ClassMethod SetLotQuantity(uid As %String, before As %Integer, after As %Integer) As %Status
{
    If (uid = "") || (before '? 1.N) || (after '? 1.N) {
        Return $$$ERROR($$$GeneralError, "A lot's quantity is set from a whole number to a whole number of at least 0; it was given the lot '" _ uid _ "' from '" _ before _ "' to '" _ after _ "', so nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT quantity FROM SC_Data.ProductInventory WHERE uid = ?", uid)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " could not be read: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If 'tRS.%Next() {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " is not in the stock, though the plan took it from " _ before _ " to " _ after _ "; nothing was written.")
    }
    Set tFound = tRS.%GetData(1)
    If +tFound '= +before {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " holds " _ tFound _ ", not the " _ before _ " the plan took it from; nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE SC_Data.ProductInventory SET quantity = ? WHERE uid = ? AND quantity = ?", after, uid, before)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " was not written: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The lot " _ uid _ " was not written: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

/// Exception (e), the world writes of the day's step and of a choice: marks the supply shipment <var>uid</var> delivered. <var>arrivedAt</var> is its arrival
/// time, ISO 8601 UTC <b>YYYY-MM-DDTHH:MM:SSZ</b>, a date and time that exist. In the same method it reads the status of the row it
/// writes: a shipment that is missing, or whose <b>status</b> is not <b>Shipped</b> (any case), fails the write with an error that names
/// the shipment, and nothing is written. Otherwise it sets <b>status</b> to <b>Delivered</b> and <b>actualTimeOfArrival</b> to
/// <var>arrivedAt</var> only while the row still holds the status it read, and an update that does not change exactly one row fails the write.
/// Writes SC_Data.SupplyShipment: status, actualTimeOfArrival
ClassMethod LandShipment(uid As %String, arrivedAt As %String) As %Status
{
    If uid = "" {
        Return $$$ERROR($$$GeneralError, "A shipment is landed by its uid; it was given none, so nothing was written.")
    }
    If arrivedAt '? 4N1"-"2N1"-"2N1"T"2N1":"2N1":"2N1"Z" {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " lands at an ISO time (YYYY-MM-DDTHH:MM:SSZ); it was given '" _ arrivedAt _ "', so nothing was written.")
    }
    Try {
        Set tDate = $ZDateH($Extract(arrivedAt, 1, 10), 3)
        Set tTime = $ZTimeH($Extract(arrivedAt, 12, 19), 1)
    } Catch ex {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " lands at a date and time that exist; '" _ arrivedAt _ "' is not one, so nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT status FROM SC_Data.SupplyShipment WHERE uid = ?", uid)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " could not be read: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If 'tRS.%Next() {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " is not in the product, though the game lands it; nothing was written.")
    }
    Set tFound = tRS.%GetData(1)
    If $ZConvert(tFound, "L") '= "shipped" {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " is " _ tFound _ ", not in transit, though the game lands it; nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE SC_Data.SupplyShipment SET status = 'Delivered', actualTimeOfArrival = ? WHERE uid = ? AND status = ?", $Extract(arrivedAt, 1, 10) _ " " _ $Extract(arrivedAt, 12, 19), uid, tFound)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " was not written: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " was not written: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

/// Exception (e), the day's world writes: gives the supply shipment <var>uid</var> an updated estimated arrival, its <b>updatedEta</b> (the
/// season's slip, AD-14). <var>updatedEta</var> is an ISO 8601 UTC time, <b>YYYY-MM-DDTHH:MM:SSZ</b>, a date and time that exist. In the same
/// method it reads the <b>status</b> and <b>updatedEta</b> of the row it writes: a shipment that is missing, whose <b>status</b> is not
/// <b>Shipped</b> (any case) or that already has an <b>updatedEta</b> fails the write with an error that names the shipment, and nothing is
/// written. Otherwise it sets <b>updatedEta</b> only while the row still holds the status it read and no <b>updatedEta</b>, and an update that
/// does not change exactly one row fails the write. The shipment's <b>estimatedTimeOfArrival</b> is never written.
/// Writes SC_Data.SupplyShipment: updatedEta
ClassMethod SlipShipment(uid As %String, updatedEta As %String) As %Status
{
    If uid = "" {
        Return $$$ERROR($$$GeneralError, "A shipment is slipped by its uid; it was given none, so nothing was written.")
    }
    If updatedEta '? 4N1"-"2N1"-"2N1"T"2N1":"2N1":"2N1"Z" {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " slips to an ISO time (YYYY-MM-DDTHH:MM:SSZ); it was given '" _ updatedEta _ "', so nothing was written.")
    }
    Try {
        Set tDate = $ZDateH($Extract(updatedEta, 1, 10), 3)
        Set tTime = $ZTimeH($Extract(updatedEta, 12, 19), 1)
    } Catch ex {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " slips to a date and time that exist; '" _ updatedEta _ "' is not one, so nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT status, updatedEta FROM SC_Data.SupplyShipment WHERE uid = ?", uid)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " could not be read: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If 'tRS.%Next() {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " is not in the product, though the plan slips it; nothing was written.")
    }
    Set tFound = tRS.%GetData(1)
    If $ZConvert(tFound, "L") '= "shipped" {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " is " _ tFound _ ", not in transit, though the plan slips it; nothing was written.")
    }
    If tRS.%GetData(2) '= "" {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " already has an updated arrival time, so it slips once only; nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE SC_Data.SupplyShipment SET updatedEta = ? WHERE uid = ? AND status = ? AND updatedEta IS NULL", $Extract(updatedEta, 1, 10) _ " " _ $Extract(updatedEta, 12, 19), uid, tFound)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " was not written: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " was not written: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

/// Exception (e), a choice's world writes: cancels the supply shipment <var>uid</var>, a truck the player canceled. In the same method it reads the
/// <b>status</b> of the row it writes: a shipment that is missing, or whose <b>status</b> is not <b>Shipped</b> (any case), fails the write with an
/// error that names the shipment, and nothing is written. Otherwise it sets <b>status</b> to <b>Canceled</b> only while the row still holds the status it
/// read, and an update that does not change exactly one row fails the write. A canceled shipment is no longer in transit, so it never lands. Nothing
/// else of the shipment is written.
/// Writes SC_Data.SupplyShipment: status
ClassMethod CancelShipment(uid As %String) As %Status
{
    If uid = "" {
        Return $$$ERROR($$$GeneralError, "A shipment is canceled by its uid; it was given none, so nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT status FROM SC_Data.SupplyShipment WHERE uid = ?", uid)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " could not be read: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If 'tRS.%Next() {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " is not in the product, though the choice cancels it; nothing was written.")
    }
    Set tFound = tRS.%GetData(1)
    If $ZConvert(tFound, "L") '= "shipped" {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " is " _ tFound _ ", not in transit, though the choice cancels it; nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE SC_Data.SupplyShipment SET status = 'Canceled' WHERE uid = ? AND status = ?", uid, tFound)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " was not written: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " was not written: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

/// Exception (e), the reset's restore of the columns the reset registry lists (AD-5 step 3, AD-1): puts the supply shipment <var>uid</var> back to the status
/// <var>status</var> of the starting snapshot with no <b>actualTimeOfArrival</b> and no <b>updatedEta</b>, the state of a truck in transit that the
/// kit holds. <var>uid</var> and <var>status</var> are not empty, and a <var>uid</var> that starts <parameter>LOTPREFIX</parameter> is a game row
/// and is refused: nothing is written. The row is written whatever it holds now (it may be landed, canceled or slipped), and an update that does
/// not change exactly one row fails the write with an error that names the shipment.
/// Writes SC_Data.SupplyShipment: status, actualTimeOfArrival, updatedEta
ClassMethod RestoreShipment(uid As %String, status As %String) As %Status
{
    If (uid = "") || (status = "") {
        Return $$$ERROR($$$GeneralError, "A shipment is restored by its uid and its status; it was given the uid '" _ uid _ "' and the status '" _ status _ "', so nothing was written.")
    }
    If $Extract(uid, 1, $Length(..#LOTPREFIX)) = ..#LOTPREFIX {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " is a game row, and the restore puts back only rows of the starting snapshot; nothing was written.")
    }
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE SC_Data.SupplyShipment SET status = ?, actualTimeOfArrival = NULL, updatedEta = NULL WHERE uid = ?", status, uid)
    If tRS.%SQLCODE < 0 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " was not restored: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message)
    }
    If tRS.%ROWCOUNT '= 1 {
        Return $$$ERROR($$$GeneralError, "The shipment " _ uid _ " was not restored: the statement changed " _ tRS.%ROWCOUNT _ " rows, not 1.")
    }
    Return $$$OK
}

}
