module NoUncheckedLevelTest exposing (all)

import NoUncheckedLevel exposing (rule)
import Review.Test
import Test exposing (Test)


all : Test
all =
    Test.describe "NoUncheckedLevel"
        [ Test.test "reports Level.builtIn used outside Game.Levels" <|
            \_ ->
                [ levelModule, """module Game.Wave exposing (a)
import Game.Level as Level
a = Level.builtIn 1
""" ]
                    |> Review.Test.runOnModules rule
                    |> Review.Test.expectErrorsForModules [ ( "Game.Wave", [ unchecked "Level.builtIn" ] ) ]
        , Test.test "reports it imported by name, and passed as a function" <|
            \_ ->
                [ levelModule, """module MainTest exposing (a)
import Game.Level exposing (builtIn)
a = List.map builtIn []
""" ]
                    |> Review.Test.runOnModules rule
                    |> Review.Test.expectErrorsForModules [ ( "MainTest", [ unchecked "builtIn" |> Review.Test.atExactly { start = { row = 3, column = 14 }, end = { row = 3, column = 21 } } ] ) ]
        , Test.test "allows it in Game.Levels" <|
            \_ ->
                [ levelModule, """module Game.Levels exposing (a)
import Game.Level as Level
a = Level.builtIn 1
""" ]
                    |> Review.Test.runOnModules rule
                    |> Review.Test.expectNoErrors
        , Test.test "allows fromDefinition anywhere, and another module's builtIn" <|
            \_ ->
                [ levelModule, """module Other exposing (builtIn)
builtIn n = n
""", """module MainTest exposing (a)
import Game.Level as Level
import Other
a = Level.fromDefinition (Other.builtIn 1)
""" ]
                    |> Review.Test.runOnModules rule
                    |> Review.Test.expectNoErrors
        ]


levelModule : String
levelModule =
    """module Game.Level exposing (builtIn, fromDefinition)
builtIn n = n
fromDefinition n = n
"""


unchecked : String -> Review.Test.ExpectedError
unchecked under =
    Review.Test.error
        { message = "Only `Game.Levels` may use `Level.builtIn`"
        , details =
            [ "It makes a level without checking it. The levels in `Game.Levels` are checked by a test instead."
            , "Use `Level.fromDefinition`, which returns the problems if the layout breaks a rule."
            ]
        , under = under
        }
