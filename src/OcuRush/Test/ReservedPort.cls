/// Pins the port reservation of <b>docker-compose.yml</b> (DW-192): inside the stack, the port of the image's <b>%Java Server</b> gateway (read in <b>%SYS</b> from
/// <b>Config.Gateways</b>, read-only) is in the kernel's list of reserved ports (<parameter>RESERVEDFILE</parameter>), so that a socket left in TIME_WAIT
/// on it cannot make the server's start fail. It goes red when the compose file's <b>sysctls</b> line is dropped or names another port, and when the image's port changes. It needs a stack
/// built from the compose file; it changes nothing.
Class OcuRush.Test.ReservedPort Extends %UnitTest.TestCase
{

/// The file that lists the ports the kernel does not hand out as ephemeral ports.
Parameter RESERVEDFILE = "/proc/sys/net/ipv4/ip_local_reserved_ports";

/// The gateway whose port the stack reserves.
Parameter GATEWAY = "%Java Server";

Method %OnNew(initvalue As %String = "") As %Status
{
    Return ##super(initvalue)
}

/// The <b>%Java Server</b> port of the instance's configuration, or 0 when it cannot be read. The namespace is changed for the read and restored, also on an error.
ClassMethod JavaServerPort() As %Integer
{
    Set tOrigin = $NAMESPACE, tPort = 0
    Try {
        New $NAMESPACE
        Set $NAMESPACE = "%SYS"
        Set tSC = ##class(Config.Gateways).Get(..#GATEWAY, .tProperties)
        If $$$ISOK(tSC) Set tPort = +$Get(tProperties("Port"))
    } Catch tEx {
        Set $NAMESPACE = tOrigin
        Set tPort = 0
    }
    Return tPort
}

/// The one line of <parameter>RESERVEDFILE</parameter> ("" when it cannot be read). The file is read with <b>%File</b>: a character stream reads it as empty.
ClassMethod ReservedList() As %String
{
    Set tLine = ""
    Try {
        Set tFile = ##class(%File).%New(..#RESERVEDFILE)
        If $$$ISOK(tFile.Open("RU")) {
            Set tLine = tFile.ReadLine()
            Do tFile.Close()
        }
    } Catch tEx {
        Set tLine = ""
    }
    Return tLine
}

/// 1 when <var>port</var> is in <var>list</var>, the text of the kernel's reserved ports: numbers and ranges <b>a-b</b>, separated by commas (and white space). Pure.
ClassMethod Reserved(list As %String, port As %Integer) As %Boolean
{
    Set tList = $Translate(list, " " _ $Char(9, 10, 13))
    For i = 1:1:$Length(tList, ",") {
        Set tItem = $Piece(tList, ",", i)
        If tItem = "" Continue
        Set tFrom = +$Piece(tItem, "-", 1), tTo = $Select($Length(tItem, "-") > 1: +$Piece(tItem, "-", 2), 1: tFrom)
        If (port >= tFrom) && (port <= tTo) Return 1
    }
    Return 0
}

/// The <b>%Java Server</b> port of this image is in the reserved ports of this container; the message names both.
Method TestTheJavaServerPortIsReserved()
{
    Set tPort = ..JavaServerPort()
    Set tList = ..ReservedList()
    Do $$$AssertTrue(tPort > 0, "the " _ ..#GATEWAY _ " port is read from the configuration (" _ tPort _ ")")
    Do $$$AssertTrue(..Reserved(tList, tPort), "the " _ ..#GATEWAY _ " port " _ tPort _ " is in the reserved ports '" _ tList _ "'")
}

/// <method>Reserved</method> reads a single port, a list, a range, an empty list and a port next to a range.
Method TestTheReservedListIsRead()
{
    Do $$$AssertEquals(..Reserved("53274", 53274), 1, "a single port")
    Do $$$AssertEquals(..Reserved("", 53274), 0, "an empty list")
    Do $$$AssertEquals(..Reserved("53273", 53274), 0, "the port next to it")
    Do $$$AssertEquals(..Reserved("1000,53274", 53274), 1, "a list")
    Do $$$AssertEquals(..Reserved("53270-53280", 53274), 1, "a range that holds it")
    Do $$$AssertEquals(..Reserved("53275-53280", 53274), 0, "a range that starts after it")
    Do $$$AssertEquals(..Reserved("53274-53274", 53274), 1, "a range of one")
}

}
