/// The one trigger evaluator (AD-16): which scene an event becomes. The day step (<class>OcuRush.Engine.Advance</class>) and the
/// play-through use <method>Choose</method> and nothing else to decide it. It is pure: it reads the closed vocabulary
/// (<class>OcuRush.Content.Vocabulary</class>) and the values it is given.
Class OcuRush.Engine.Scenes Extends %RegisteredObject
{

/// The id of the first scene of <var>scenes</var> (a list of <class>OcuRush.Content.Scene</class>, in the season's declared order) whose
/// trigger names <var>kind</var> and all of whose conditions hold for the event whose facts are <var>facts</var> on game day
/// <var>day</var>, or "" when no scene matches. A trigger with no conditions matches every event of its kind. A condition holds
/// as the vocabulary says: <b>day-at-least</b> and <b>day-at-most</b> compare <var>day</var> with the value, both bounds included;
/// <b>units-at-least</b> holds when <b>facts.units</b> is at least the value; <b>days-left-at-most</b> when <b>facts.daysLeft</b> is at most
/// the value; <b>option-chosen</b> holds when <var>chosen</var> defines the condition's option. A condition the evaluator does not know, or a fact the
/// event does not hold, does not hold. <var>chosen</var> is a dynamic object keyed by option id: the options that applied decisions of the same game took on days
/// before <var>day</var> (<method>OcuRush.Store.Decision.Chosen</method>). With "" no option was chosen.
ClassMethod Choose(kind As %String, facts As %DynamicObject, day As %Integer, scenes, chosen = "") As %String
{
    Set tConditions = ##class(OcuRush.Content.Vocabulary).Get().conditions
    For i = 1:1:scenes.Count() {
        Set tScene = scenes.GetAt(i)
        If tScene.trigger.kind '= kind Continue
        Set tHolds = 1
        For j = 1:1:tScene.trigger.when.Count() {
            Set tWhen = tScene.trigger.when.GetAt(j)
            If '..Holds(tConditions.%Get(tWhen.condition), tWhen, facts, day, chosen) {
                Set tHolds = 0
                Quit
            }
        }
        If tHolds Return tScene.id
    }
    Return ""
}

/// 1 when the condition <var>when</var> (a <class>OcuRush.Content.Condition</class>; <var>definition</var> is its vocabulary entry, "" when the vocabulary has none)
/// holds on game day <var>day</var> for the event's <var>facts</var> and the earlier choices <var>chosen</var>.
ClassMethod Holds(definition, when, facts As %DynamicObject, day As %Integer, chosen) As %Boolean [ Private ]
{
    If '$IsObject(definition) Return 0
    Set name = when.condition, value = when.value
    If name = "option-chosen" Return $IsObject(chosen) && chosen.%IsDefined(when.option)
    If definition.%IsDefined("day") {
        Return $Select(definition.day = "from": day >= value, definition.day = "to": day <= value, 1: 0)
    }
    If name = "units-at-least" Return facts.%IsDefined("units") && (facts.units >= value)
    If name = "days-left-at-most" Return facts.%IsDefined("daysLeft") && (facts.daysLeft <= value)
    Return 0
}

}
