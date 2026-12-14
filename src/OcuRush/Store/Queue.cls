/// The queue of rows a polling job sends on (Story 4.0): the common part of <class>OcuRush.Store.Decision</class> and <class>OcuRush.Store.WeatherCall</class>, which have a
/// <b>Sent</b> flag that is 0 until <class>OcuRush.Production.DecisionAdapter</class> claims the row to send it. <method>Unsent</method> lists the ids of the unsent rows and
/// <method>Claim</method> takes one row, once. A subclass names its table in <parameter>TABLE</parameter>, what a row is called in <parameter>NOUN</parameter> and the
/// columns its row holds in <parameter>COLUMNS</parameter>, and gives the row its shape in <method>Shape</method>. The statements take no lock and no transaction of their own.
Class OcuRush.Store.Queue Extends %RegisteredObject [ Abstract ]
{

/// The SQL name of the subclass's table.
Parameter TABLE;

/// What one row is called in an error, singular.
Parameter NOUN;

/// The columns of the row <method>Claim</method> hands out, in the order <method>Shape</method> reads them.
Parameter COLUMNS;

/// The row <method>Claim</method> hands out, from the columns <parameter>COLUMNS</parameter> of the claimed row <var>id</var> as the result set <var>rs</var> holds them (positioned on it).
ClassMethod Shape(rs As %SQL.StatementResult, id As %Integer) As %DynamicObject
{
}

/// The ids of the rows whose <b>Sent</b> is 0, in id order, as a <b>$List</b>, read by one SQL <b>SELECT</b> that takes no lock. Throws a
/// status when the statement fails.
ClassMethod Unsent() As %List
{
    Set tIds = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "SELECT ID FROM " _ ..#TABLE _ " WHERE Sent = 0 ORDER BY ID")
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the unsent " _ ..#NOUN _ "s failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    While tRS.%Next() {
        Set tIds = tIds _ $ListBuild(tRS.%GetData(1))
    }
    If tRS.%SQLCODE < 0 $$$ThrowStatus($$$ERROR($$$GeneralError, "Listing the unsent " _ ..#NOUN _ "s failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    Return tIds
}

/// Claims the row <var>id</var> for sending, in one SQL <b>UPDATE</b> that sets <b>Sent</b> to 1 where it is 0, with no transaction
/// around it. Returns 0 when no row was updated (the row is gone, or was claimed already); otherwise returns 1 and <var>row</var> is the row's
/// <method>Shape</method>. The statement waits for a row whose transaction has not committed and finds no row after a rollback. Throws a status when a statement fails.
ClassMethod Claim(id As %Integer, Output row As %DynamicObject) As %Boolean
{
    Set row = ""
    Set tRS = ##class(%SQL.Statement).%ExecDirect(, "UPDATE " _ ..#TABLE _ " SET Sent = 1 WHERE ID = ? AND Sent = 0", id)
    If tRS.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Claiming the " _ ..#NOUN _ " " _ id _ " failed: SQLCODE " _ tRS.%SQLCODE _ " " _ tRS.%Message))
    }
    If +tRS.%ROWCOUNT = 0 Return 0
    Set tRead = ##class(%SQL.Statement).%ExecDirect(, "SELECT " _ ..#COLUMNS _ " FROM " _ ..#TABLE _ " WHERE ID = ?", id)
    If tRead.%SQLCODE < 0 {
        $$$ThrowStatus($$$ERROR($$$GeneralError, "Reading the " _ ..#NOUN _ " " _ id _ " failed: SQLCODE " _ tRead.%SQLCODE _ " " _ tRead.%Message))
    }
    If 'tRead.%Next() Return 0
    Set row = ..Shape(tRead, id)
    Return 1
}

}
