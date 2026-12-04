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
Class OcuRush.Engine.EffectVerb Extends %RegisteredObject [ Abstract ]
{

/// The verb as content writes it, such as <b>sell-lot</b>.
Parameter VERB As STRING;

/// The package of the verb classes.
Parameter PACKAGE = "OcuRush.Engine.Effect.";

/// The units and ledger lines of <var>effect</var> (<b>{verb, share, price}</b>, the parameters the content gave) for the event whose
/// facts are <var>facts</var>, when <var>left</var> units of the lot are left for it. <var>units</var> returns the units the effect
/// takes, at most <var>left</var>; <var>lines</var> a dynamic array of its ledger lines, none when <var>units</var> is 0. Pure.
ClassMethod Lines(effect As %DynamicObject, facts As %DynamicObject, left As %Integer, Output units As %Integer, Output lines As %DynamicArray) As %Status [ Abstract ]
{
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

/// The payload of a ledger line of <var>effect</var> for the facts <var>facts</var>: <b>{lot, item, share}</b>.
ClassMethod Payload(effect As %DynamicObject, facts As %DynamicObject) As %DynamicObject
{
    Set tPayload = {"lot": (facts.lot), "item": (facts.item)}
    Do tPayload.%Set("share", effect.share, "number")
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
