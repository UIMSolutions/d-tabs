/**
 * Author:    Ozan Nurettin Süel
 * Copyright: © 2026 Ozan Nurettin Süel
 * License:   Apache-2.0
 */
module uim.tabulator.domain.enumerations.technique;

/// Playing technique of a note. Member names are part of the JSON format.
enum Technique { none, hammerOn, pullOff, slideUp, slideDown, bend, vibrato }

string symbol(Technique t) pure nothrow @nogc @safe
{
    final switch (t)
    {
        case Technique.none:      return "";
        case Technique.hammerOn:  return "h";
        case Technique.pullOff:   return "p";
        case Technique.slideUp:   return "/";
        case Technique.slideDown: return "\\";
        case Technique.bend:      return "b";
        case Technique.vibrato:   return "~";
    }
}

/// Connecting techniques lead from the previous note on the same string to this one.
bool isConnecting(Technique t) pure nothrow @nogc @safe
{
    return t >= Technique.hammerOn && t <= Technique.slideDown;
}
