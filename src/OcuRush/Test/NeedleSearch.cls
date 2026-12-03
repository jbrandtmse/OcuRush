/// A stand-in for the gateway's <method>OcuRush.Product.Gateway.SecretIn</method> that looks for a fixed word,
/// so a test can check how <method>OcuRush.Test.ServiceUser.LogHoldsPassword</method> reads a file without
/// the service credential's password. This class has no tests of its own.
Class OcuRush.Test.NeedleSearch Extends %RegisteredObject
{

/// The word searched for.
Parameter NEEDLE = "NEEDLE-QA-7";

/// 1 when <var>text</var> holds <parameter>NEEDLE</parameter>, else 0.
ClassMethod SecretIn(text As %String) As %Integer
{
    Return ''$Find(text, ..#NEEDLE)
}

}
