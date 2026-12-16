module NoCatchAllInGameTest exposing (all)

import NoCatchAllInGame exposing (rule)
import Review.Test
import Test exposing (Test)


all : Test
all =
    Test.describe "NoCatchAllInGame"
        [ Test.test "reports a `_ ->` branch in a Game submodule" <|
            \_ ->
                """module Game.Units exposing (a)
a kind =
    case kind of
        Ram -> 1
        _ -> 2
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors [ catchAll "_" ]
        , Test.test "reports a branch that names whatever it gets, in the top-level Game module too" <|
            \_ ->
                """module Game exposing (a)
a kind =
    case kind of
        Ram -> 1
        other -> 2
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors [ catchAll "other" ]
        , Test.test "reports a tuple of wildcards, and a wildcard in parentheses or named with `as`" <|
            \_ ->
                """module Game.Units exposing (a, b, c)
a pair =
    case pair of
        ( Ram, Ram ) -> 1
        ( _, _ ) -> 2
b kind =
    case kind of
        Ram -> 1
        (_) -> 2
c kind =
    case kind of
        Ram -> 1
        (_ as whatever) -> 2
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ catchAll "( _, _ )"
                        , catchAll "(_)"
                        , catchAll "(_ as whatever)"
                        ]
        , Test.test "reports a catch-all in a nested case" <|
            \_ ->
                """module Game.Units exposing (a)
a kind other =
    case kind of
        Ram ->
            case other of
                Footman -> 1
                _ -> 2
        Footman -> 3
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors [ catchAll "_" ]
        , Test.test "allows branches that each name their case, wildcards inside them included" <|
            \_ ->
                """module Game.Units exposing (a, b)
a kind =
    case kind of
        Ram -> 1
        Footman -> 2
b pair =
    case pair of
        ( Just _, _ ) -> 1
        ( Nothing, _ ) -> 2
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectNoErrors
        , Test.test "allows a case with one branch, which only takes a value apart" <|
            \_ ->
                """module Game.Units exposing (a)
a pair =
    case pair of
        ( first, _ ) -> first
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectNoErrors
        , Test.test "allows catch-alls outside Game modules" <|
            \_ ->
                """module Gameplay exposing (a)
a kind =
    case kind of
        Ram -> 1
        _ -> 2
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectNoErrors
        ]


catchAll : String -> Review.Test.ExpectedError
catchAll under =
    Review.Test.error
        { message = "Game modules must not use a catch-all case branch"
        , details =
            [ "A branch that matches anything hides new cases: add a case to a custom type and the compiler won't point here."
            , "Name every case instead, so a new one is a compile error until it is handled. (The owner chose this in Phase 10.)"
            ]
        , under = under
        }
