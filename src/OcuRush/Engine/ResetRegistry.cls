/// The reset registry (AD-5): every table of the product that the engine inserts into or changes, and for each
/// the columns it changes. <method>List</method> returns a dynamic object with <b>tables</b>, each with
/// <b>table</b> (the SQL name, for example <b>SC_Data.ProductInventory</b>), <b>api</b> (its documented data API
/// name), <b>columns</b> (the columns the engine changes, which the starting snapshot keeps and reset restores; an
/// empty list for a table the engine only inserts into) and, where the table's rows enter the starting fingerprint
/// as sums, <b>units</b> and <b>dollars</b> (the names of the columns summed), and, for a table whose rows the engine
/// changes only among those that match a filter at day 0, <b>scope</b>: a dynamic object of data API search
/// filters (<b>{"status": "Shipped"}</b>). The snapshot, the fingerprint and the restore list only the rows in the scope, so
/// they never page the whole table; a snapshot row that the scope no longer lists is a row the game changed out of it, and the restore
/// puts its columns back. A story that writes to the product
/// adds its table or column here. Every world-write method of the gateway declares what it writes in its doc
/// comment, and <method>CheckDeclarations</method> checks those lines against this list (AD-1 (e)):
/// <ul>
/// <li><b>Writes &lt;table&gt;: &lt;column&gt;[, &lt;column&gt;]</b> for a column the method changes;</li>
/// <li><b>Inserts &lt;table&gt;</b> for a table the method inserts rows into.</li>
/// </ul>
Class OcuRush.Engine.ResetRegistry Extends OcuRush.Install.ListData
{

XData Items [ MimeType = application/json ]
{
{
  "tables": [
    {"table": "SC_Data.ProductInventory", "api": "productinventories", "columns": ["quantity"], "units": "quantity"},
    {"table": "SC_Data.RushEvent", "api": "rushevents", "columns": []},
    {"table": "SC_Data.RushLedger", "api": "rushledgers", "columns": [], "units": "units", "dollars": "amount"},
    {"table": "SC_Data.HumidityReading", "api": "humidityreadings", "columns": []},
    {"table": "SC_Data.SupplyShipment", "api": "supplyshipments", "columns": ["status", "actualTimeOfArrival", "updatedEta"], "scope": {"status": "Shipped"}}
  ]
}
}

/// The registry's tables, in order, as a dynamic array.
ClassMethod Tables() As %DynamicArray
{
    Return ..List().tables
}

/// The entry of <var>table</var> (its SQL name), or "" when the registry has none.
ClassMethod Entry(table As %String) As %DynamicObject
{
    Set tIter = ..Tables().%GetIterator()
    While tIter.%GetNext(, .tEntry) {
        If tEntry.table = table Return tEntry
    }
    Return ""
}

/// The registry's signature: the JSON text of its tables with their columns. A starting snapshot keeps it, so a
/// change of the registry is seen as a change.
ClassMethod Signature() As %String
{
    Return ..Tables().%ToJSON()
}

/// Checks the declarations of the world-write methods of <var>classes</var> (a dynamic array of class names) against
/// the registry. Reads each class's own methods; one whose description names the exception letter (e) is a world
/// write, and <var>checked</var> returns how many there are. <var>faults</var> returns a dynamic array of plain
/// sentences, each naming <b>class:method</b>, for a world write that declares nothing, a table that is not in the
/// registry, and a written column that is not among the table's <b>columns</b>.
ClassMethod CheckDeclarations(classes As %DynamicArray, Output faults As %DynamicArray, Output checked As %Integer)
{
    Set faults = [], checked = 0
    Set tIter = classes.%GetIterator()
    While tIter.%GetNext(, .tClass) {
        Set tDef = ##class(%Dictionary.ClassDefinition).%OpenId(tClass)
        If '$IsObject(tDef) {
            Do faults.%Push(tClass _ " is not a class that can be read")
            Continue
        }
        For i = 1:1:tDef.Methods.Count() {
            Set tMethod = tDef.Methods.GetAt(i)
            Set tText = ..Text(tMethod.Description)
            If '$Match(tText, "(?s).*\(e\).*") Continue
            Set checked = checked + 1
            Do ..CheckMethod(tClass _ ":" _ tMethod.Name, tText, faults)
        }
    }
}

/// Adds to <var>faults</var> what is wrong with the declarations in <var>description</var>, the doc comment of the
/// world-write method <var>name</var> (<b>class:method</b>).
ClassMethod CheckMethod(name As %String, description As %String, faults As %DynamicArray) [ Private ]
{
    Set tDeclared = 0
    For i = 1:1:$Length(description, $Char(10)) {
        Set tLine = $ZStrip($Translate($Piece(description, $Char(10), i), $Char(13)), "<>W")
        If $Match(tLine, "Writes SC_Data\.\w+: .+") {
            Set tDeclared = 1
            Set tTable = $Piece($Piece(tLine, " ", 2), ":", 1)
            Set tEntry = ..Entry(tTable)
            If '$IsObject(tEntry) {
                Do faults.%Push(name _ " writes " _ tTable _ ", which is not in the reset registry")
                Continue
            }
            For j = 1:1:$Length($Piece(tLine, ": ", 2, *), ",") {
                Set tColumn = $ZStrip($Piece($Piece(tLine, ": ", 2, *), ",", j), "<>W")
                If '..HasColumn(tEntry, tColumn) {
                    Do faults.%Push(name _ " writes " _ tTable _ "." _ tColumn _ ", which is not among the table's reset columns")
                }
            }
        } ElseIf $Match(tLine, "Inserts SC_Data\.\w+") {
            Set tDeclared = 1
            Set tTable = $Piece(tLine, " ", 2)
            If '$IsObject(..Entry(tTable)) {
                Do faults.%Push(name _ " inserts into " _ tTable _ ", which is not in the reset registry")
            }
        }
    }
    If 'tDeclared Do faults.%Push(name _ " names the exception letter (e) and declares no 'Writes <table>: <columns>' or 'Inserts <table>' line")
}

/// 1 when <var>column</var> is one of the <b>columns</b> of the registry <var>entry</var>.
ClassMethod HasColumn(entry As %DynamicObject, column As %String) As %Boolean [ Private ]
{
    Set tIter = entry.columns.%GetIterator()
    While tIter.%GetNext(, .tName) {
        If tName = column Return 1
    }
    Return 0
}

/// The text of <var>value</var>, a string or a stream.
ClassMethod Text(value) As %String [ Private ]
{
    If '$IsObject(value) Return value
    Do value.Rewind()
    Set tText = ""
    While 'value.AtEnd {
        Set tText = tText _ value.Read(32000)
    }
    Return tText
}

}
