/// The dashboard's figure of stock that expires soon: the units on hand whose expiry date is after the game date
/// (<method>OcuRush.Engine.Clock.Today</method>) and not after the game date plus <parameter>OcuRush.Engine.Lots.MINDAYS</parameter> days, as a share of all
/// units on hand, from the cube <b>OcuRushStockCube</b> (<class>OcuRush.BI.Late.StockCube</class>). The rule of the window is
/// <method>OcuRush.BI.Figures.ExpiringUnits</method>, which asks <method>OcuRush.Engine.Lots.IsGood</method>: the window is the one rule of
/// <class>OcuRush.Engine.Lots</class>. With no unit on hand it shows no share and says why, first. The cube is as current as the install, the last reset
/// and the board that ends the season (<method>OcuRush.Engine.Reset.DashboardCubes</method>), and the figure's note says so (<parameter>ASOF</parameter>).
Class OcuRush.BI.ExpiringKpi Extends %DeepSee.KPI
{

/// The cube of the figure.
Parameter CUBE = "OcuRushStockCube";

/// The words under the figure that say how current the stock is: the cube is built at the install, at each new game and by the board that ends the season, so the units on
/// hand are those of the last of them, while the game date is the game's now. Short, so that the widget shows it whole on a screen 1,280 pixels wide.
Parameter ASOF = "Stock as of the last new game or the season's end.";

XData KPI [ XMLNamespace = "http://www.intersystems.com/deepsee/kpi" ]
{
<kpi xmlns="http://www.intersystems.com/deepsee/kpi" name="OcuRushWarehouseExpiring" sourceType="manual" caption="OcuRush stock expiring soon">
<property name="Percent" displayName="Expiring (percent)"/>
<property name="Expiring" displayName="Units expiring"/>
<property name="OnHand" displayName="Units on hand"/>
<property name="AsOf" displayName="Game date"/>
<property name="Note" displayName="Note"/>
</kpi>
}

/// The game date in <var>today</var>, the units that expire in the window in <var>expiring</var>, all units on hand in <var>onHand</var> and their percent to one decimal
/// in <var>percent</var> ("" when none is on hand). Throws a status when there is no game or the cube cannot be read.
ClassMethod Read(Output today As %String, Output expiring As %Numeric, Output onHand As %Numeric, Output percent As %Numeric)
{
    Set today = ##class(OcuRush.Engine.Clock).Today()
    If today = "" $$$ThrowStatus($$$ERROR($$$GeneralError, "There is no game, so there is no game date."))
    Kill tByDate
    Set tRS = ##class(OcuRush.BI.Figures).Run(##class(OcuRush.BI.Figures).Mdx(..#CUBE, "Quantity", "", "[ExpirationDate].[H1].[Day].Members"))
    For tRow = 1:1:tRS.%GetRowCount() {
        Do tRS.%GetOrdinalKey(.tKey, 2, tRow)
        If +$Get(tKey(1)) < 1 Continue
        Set tDate = $ZDate(tKey(1), 3)
        Set tByDate(tDate) = $Get(tByDate(tDate)) + +tRS.%GetOrdinalValue(1, tRow)
    }
    Set expiring = ##class(OcuRush.BI.Figures).ExpiringUnits(.tByDate, today, ##class(OcuRush.Engine.Lots).#MINDAYS)
    Set onHand = ##class(OcuRush.BI.Figures).Single(##class(OcuRush.BI.Figures).Mdx(..#CUBE, "Quantity"))
    Set percent = ##class(OcuRush.BI.Figures).Percent(expiring, onHand)
}

Method %OnLoadKPI() As %Status
{
    Set tSC = $$$OK
    Try {
        Do ..Read(.tToday, .tExpiring, .tOnHand, .tPercent)
        Set ..%seriesCount = 1
        Set ..%seriesNames(1) = "Stock expiring soon"
        Set ..%data(1, "Percent") = tPercent
        Set ..%data(1, "Expiring") = tExpiring
        Set ..%data(1, "OnHand") = tOnHand
        Set ..%data(1, "AsOf") = tToday
        Set ..%data(1, "Note") = $Select(tPercent = "": ##class(OcuRush.BI.Figures).#NOSTOCK _ " ", 1: "") _ ..#ASOF
    } Catch ex {
        Set tSC = ex.AsStatus()
    }
    Return tSC
}

}
