/// The base of the effect verb classes of <b>OcuRush.Engine.Effect</b>. A verb class is named for its verb in
/// PascalCase and holds the verb in <parameter>VERB</parameter>. The vocabulary of
/// <class>OcuRush.Content.Vocabulary</class> lists exactly the verbs of those classes; a unit test fails when
/// they differ (AD-6). This class sits outside the <b>Effect</b> package so that package holds verbs only.
/// <p>The apply contract: <method>Lines</method>, which each verb class implements, works out from an effect, the facts of the
/// event and what is left of the lot how many units the effect takes and which ledger lines it writes. It is pure and writes nothing.
/// <method>OcuRush.Engine.Choice.Effects</method> calls it for each effect of an option in turn, and
/// <method>OcuRush.Engine.Choice.Carry</method> writes the lines. The <b>facts</b> are <b>{lot, item, quantity, value, linesQuantity}</b>:
/// the lot's uid and part, its quantity when it was read, and the part's purchase order lines summed by
/// <method>OcuRush.Engine.Composer.PartCost</method> (<b>value</b> over <b>linesQuantity</b> is the unit cost). A line is
/// <b>{verb, account, amount, units, payload}</b>.</p>
/// <p>A damp-air event (kind <b>humidity</b>) has the facts of an expiry event, for the lot at stake, and the same lot verbs: <b>sell-damp-lot</b> is <b>sell-lot</b> under its own verb, and <b>dry-lot</b>
/// takes no units and writes one <b>fees</b> line, of a percent of the lot's worth at cost.</p>
/// <p>The facts of a late-truck event (kind <b>supplier</b>) are <b>{kind, scene, truck, supplierId, location, eta, date, lines, units, lots}</b>:
/// the event's kind, the scene's id, the lead truck's uid, its supplier, its destination and its <b>estimatedTimeOfArrival</b>, the game date, the truck's lines
/// <b>{productId, units, value, linesQuantity}</b> (<method>OcuRush.Engine.LateTrucks.Worth</method> prices them), its units, and the lots its
/// parts make, <b>{productId, siteLocationId, quantity, expirationDate}</b> in part order. <method>OcuRush.Engine.Choice.Effects</method> also sets
/// <b>lotsBefore</b>, the lots that the option's earlier effects numbered. The verbs of a truck take no units, so their <method>Lines</method> return units 0. Where a verb also writes product rows,
/// <method>Writes</method> lists them, and <method>OcuRush.Engine.Choice.Carry</method> performs them, in order, under the world lock, before the
/// ledger lines. A write is <b>{write: "lot", uid, productId, siteLocationId, quantity, expirationDate}</b> (a new lot),
/// <b>{write: "land", uid, arrivedAt}</b> (the truck lands) or <b>{write: "cancel", uid}</b> (the truck is canceled).</p>
Class OcuRush.Engine.EffectVerb Extends %RegisteredObject [ Abstract ]
{

/// The verb as content writes it, such as <b>sell-lot</b>.
Parameter VERB As STRING;

/// The package of the verb classes.
Parameter PACKAGE = "OcuRush.Engine.Effect.";

/// The units and ledger lines of <var>effect</var> (<b>{verb, share, price, fee}</b>, the parameters the content gave) for the event whose
/// facts are <var>facts</var>, when <var>left</var> units of the lot are left for it. <var>units</var> returns the units the effect
/// takes, at most <var>left</var>; <var>lines</var> a dynamic array of its ledger lines. A verb of a lot writes no line when its <var>units</var> is 0; a verb of a
/// truck takes no units and writes its lines from the truck's cost. Pure.
ClassMethod Lines(effect As %DynamicObject, facts As %DynamicObject, left As %Integer, Output units As %Integer, Output lines As %DynamicArray) As %Status [ Abstract ]
{
}

/// The product rows that <var>effect</var> writes for the event whose facts are <var>facts</var>, in <var>writes</var>, a dynamic array of writes
/// (see the class description); none by default. <var>lot</var> counts the lots that the option's effects have numbered so far: a verb that writes lots
/// numbers them from <var>lot</var> + 1 and returns the count. Pure.
ClassMethod Writes(effect As %DynamicObject, facts As %DynamicObject, ByRef lot As %Integer, Output writes As %DynamicArray) As %Status
{
    Set writes = []
    Return $$$OK
}

/// The lot writes of the facts <var>facts</var> of a late-truck event: one <b>{write: "lot", uid, productId, siteLocationId, quantity, expirationDate}</b> for each
/// of <b>facts.lots</b>, whose uid is <b>&lt;facts.scene&gt;-lot-&lt;n&gt;</b>, <b>n</b> counting from <var>lot</var> + 1. <var>lot</var> returns the last number used. Pure.
ClassMethod LotWrites(facts As %DynamicObject, ByRef lot As %Integer) As %DynamicArray
{
    Set tWrites = []
    Set tIter = facts.lots.%GetIterator()
    While tIter.%GetNext(, .tLot) {
        Set lot = +lot + 1
        Do tWrites.%Push({"write": "lot", "uid": (facts.scene _ "-lot-" _ lot), "productId": (tLot.productId), "siteLocationId": (tLot.siteLocationId), "quantity": (tLot.quantity), "expirationDate": (tLot.expirationDate)})
    }
    Return tWrites
}

/// The <b>fees</b> line of a truck verb: <b>amount</b> is minus <b>effect.fee</b> percent of the truck's cost
/// (<method>OcuRush.Engine.LateTrucks.Worth</method>), and it has no units. Returns "" when the amount is 0. Pure.
ClassMethod Fee(verb As %String, effect As %DynamicObject, facts As %DynamicObject) As %DynamicObject
{
    Set tAmount = ##class(OcuRush.Engine.LateTrucks).Worth(facts.lines, effect.fee)
    If tAmount = 0 Return ""
    Return ..Line(verb, "fees", -tAmount, "", ..Payload(effect, facts))
}

/// The units of a share: <var>share</var> percent of <var>quantity</var>, rounded half up exactly, and at most <var>left</var>. Pure.
ClassMethod Units(quantity As %Integer, share As %Integer, left As %Integer) As %Integer
{
    Set tUnits = (quantity * share + 50) \ 100
    Return $Select(tUnits < left: tUnits, 1: left)
}

/// The dollars of <var>units</var> of the lot at <var>percent</var> percent of the part's unit cost, to two decimals:
/// <var>units</var> times <b>facts.value</b> times <var>percent</var> over <b>facts.linesQuantity</b> times 100, the rule of the scene's
/// <b>value</b> figure (<method>OcuRush.Engine.Composer.PartCost</method>). Pure.
ClassMethod Dollars(units As %Integer, facts As %DynamicObject, percent As %Integer = 100) As %Numeric
{
    Return $Number(units * facts.value * percent / (facts.linesQuantity * 100), 2)
}

/// The class of the verb <var>verb</var>: <parameter>PACKAGE</parameter> and the verb in PascalCase, so <b>write-off-lot</b> gives
/// <b>OcuRush.Engine.Effect.WriteOffLot</b>. A verb with no compiled class of that name is an error that names it.
ClassMethod ClassOf(verb As %String) As %String
{
    Set tName = ""
    For i = 1:1:$Length(verb, "-") {
        Set tPart = $Piece(verb, "-", i)
        Set tName = tName _ $ZConvert($Extract(tPart), "U") _ $Extract(tPart, 2, *)
    }
    Set tClass = ..#PACKAGE _ tName
    If (tName = "") || '##class(%Dictionary.CompiledClass).%ExistsId(tClass) {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "The effect verb '" _ verb _ "' has no class " _ tClass _ ", so it cannot be carried out."))
    }
    Return tClass
}

/// The payload of a ledger line of <var>effect</var> for the facts <var>facts</var>: <b>{lot, item}</b> and then the effect's <b>share</b> and its <b>fee</b>, each only when the
/// effect has one, for an event of a lot (expiry or damp air), and <b>{truck, supplierId, fee}</b> for a late-truck event (facts with a <b>truck</b>).
ClassMethod Payload(effect As %DynamicObject, facts As %DynamicObject) As %DynamicObject
{
    If facts.%IsDefined("truck") {
        Set tTruck = {"truck": (facts.truck), "supplierId": (facts.supplierId)}
        Do tTruck.%Set("fee", effect.fee, "number")
        Return tTruck
    }
    Set tPayload = {"lot": (facts.lot), "item": (facts.item)}
    If effect.%IsDefined("share") Do tPayload.%Set("share", effect.share, "number")
    If effect.%IsDefined("fee") Do tPayload.%Set("fee", effect.fee, "number")
    Return tPayload
}

/// A ledger line <b>{verb, account, amount, units, payload}</b>: <var>amount</var> and <var>units</var> are JSON numbers, and
/// <var>units</var> "" is <b>null</b>.
ClassMethod Line(verb As %String, account As %String, amount As %Numeric, units As %Integer, payload As %DynamicObject) As %DynamicObject
{
    Set tLine = {"verb": (verb), "account": (account)}
    Do tLine.%Set("amount", amount, "number")
    If units = "" {
        Do tLine.%Set("units", "", "null")
    } Else {
        Do tLine.%Set("units", units, "number")
    }
    Set tLine.payload = payload
    Return tLine
}

}
