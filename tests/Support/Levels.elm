module Support.Levels exposing (first, second, third, threeLevels)

{-| Small campaigns for tests: copies of today's level under other names.
-}

import Game.Level as Level exposing (Level)


threeLevels : List Level
threeLevels =
    [ first, second, third ]


first : Level
first =
    named "First"


second : Level
second =
    named "Second"


third : Level
third =
    named "Third"


{-| Today's level under another name. Falls back to today's level if the
definition is rejected, which would make the levels equal and the tests
using them fail.
-}
named : String -> Level
named name =
    let
        base : Level.Definition
        base =
            Level.definition Level.level
    in
    Level.fromDefinition { base | name = name }
        |> Result.withDefault Level.level
