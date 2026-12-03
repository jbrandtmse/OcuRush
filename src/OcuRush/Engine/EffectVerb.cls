/// The base of the effect verb classes of <b>OcuRush.Engine.Effect</b>. A verb class is named for its verb in
/// PascalCase and holds the verb in <parameter>VERB</parameter>. The vocabulary of
/// <class>OcuRush.Content.Vocabulary</class> lists exactly the verbs of those classes; a unit test fails when
/// they differ (AD-6). This class sits outside the <b>Effect</b> package so that package holds verbs only.
Class OcuRush.Engine.EffectVerb Extends %RegisteredObject [ Abstract ]
{

/// The verb as content writes it, such as <b>sell-lot</b>.
Parameter VERB As STRING;

}
