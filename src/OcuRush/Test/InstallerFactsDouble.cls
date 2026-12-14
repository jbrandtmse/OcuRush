/// A double of <class>OcuRush.Install.Installer</class> whose instance reports a web port that is not the image's own (<parameter>WEBPORT</parameter>), so that a test shows the steps use the port the
/// instance reports and not a fixed one. Everything else is the installer's own. This class has no tests of its own.
Class OcuRush.Test.InstallerFactsDouble Extends OcuRush.Install.Installer
{

/// The web port this double's instance reports.
Parameter WEBPORT = 41234;

/// Reports UnknownUser with no role and the web server on at <parameter>WEBPORT</parameter>; reads nothing.
ClassMethod SystemFacts(Output unknownRoles As %String, Output webServer As %Boolean, Output webPort As %Integer) As %Status [ Private ]
{
    Set unknownRoles = "", webServer = 1, webPort = ..#WEBPORT
    Return $$$OK
}

}
