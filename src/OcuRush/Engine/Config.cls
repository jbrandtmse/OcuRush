/// OcuRush's install-time settings, kept in <b>^OcuRush.Config</b>: the folder that holds
/// the installed source and content (<b>root</b>) and the install profile (<b>profile</b>).
/// Every path the engine builds starts from <method>Root</method>.
Class OcuRush.Engine.Config Extends %RegisteredObject
{

/// The install profiles, in the order they are named in messages.
Parameter PROFILES = "local,demo,test";

/// The value stored under <var>key</var>, or <var>default</var> when there is none.
ClassMethod Get(key As %String, default As %String = "") As %String
{
    Return $Get(^OcuRush.Config(key), default)
}

/// Stores <var>value</var> under <var>key</var>.
ClassMethod Put(key As %String, value As %String)
{
    Set ^OcuRush.Config(key) = value
}

/// The installed root folder, with its trailing separator; empty before the first install.
ClassMethod Root() As %String
{
    Return ..Get("root")
}

/// The install profile; empty before the first install.
ClassMethod Profile() As %String
{
    Return ..Get("profile")
}

/// Stores the root folder and the profile.
ClassMethod Store(root As %String, profile As %String)
{
    Do ..Put("root", root)
    Do ..Put("profile", profile)
}

/// 1 when an install has rebuilt the product's cubes over the loaded kit; 0 before that.
ClassMethod ProductCubesBuilt() As %Boolean
{
    Return +..Get("productCubesBuilt", 0)
}

/// Records whether the product's cubes are built over the loaded kit (1) or not (0).
ClassMethod SetProductCubesBuilt(built As %Boolean)
{
    Do ..Put("productCubesBuilt", ''built)
}

/// 1 when <var>profile</var> is one of <parameter>PROFILES</parameter>.
ClassMethod IsProfile(profile As %String) As %Boolean
{
    Return $ListFind($ListFromString(..#PROFILES), profile) > 0
}

}
