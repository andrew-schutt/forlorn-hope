module Game.CommandTest exposing (suite)

{-| The commander's abilities (Phase 10: rally only), their numbers, and
the level setting that offers them.
-}

import Expect
import Game.Command as Command exposing (Command(..), Effect(..))
import Game.Level as Level
import Game.Levels as Levels
import Game.Ticks as Ticks
import Length
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Command"
        [ Test.test "Command.all lists every command once, by following Command.after from rally to the last" <|
            \_ ->
                ( Command.all, List.map Command.after Command.all )
                    |> Expect.equal ( [ Rally ], List.map Just (List.drop 1 Command.all) ++ [ Nothing ] )
        , Test.test "rally's numbers: cost 15, a 5 s cooldown, units within 2.5 m walk 50% faster for 4 s (made stronger in Phase 10 at the owner's request)" <|
            \_ ->
                Command.stats Rally
                    |> Expect.equal
                        { name = "Rally"
                        , description = "Units within 2.5 m of where you click walk 50% faster for 4 s."
                        , cost = 15
                        , cooldownTicks = Ticks.fromInt 300
                        , effect = Hasten { radius = Length.meters 2.5, fasterPercent = 50, durationTicks = Ticks.fromInt 240 }
                        }
        , Test.test "every command's numbers are sensible: a cost of at least 1, a cooldown of at least one tick, and its effect's reach, size and length positive" <|
            \_ ->
                Command.all
                    |> List.filter
                        (\command ->
                            let
                                stats : Command.Stats
                                stats =
                                    Command.stats command
                            in
                            case stats.effect of
                                Hasten hasten ->
                                    stats.cost < 1 || Ticks.toInt stats.cooldownTicks < 1 || Length.inMeters hasten.radius <= 0 || hasten.fasterPercent < 1 || Ticks.toInt hasten.durationTicks < 1
                        )
                    |> Expect.equal []
        , Test.test "rally is offered from Drawing Fire (level 6, the first of \"Your new troops\") to the last level, and not before" <|
            \_ ->
                Levels.all
                    |> List.map (\level -> ( Level.name level, Level.commands level ))
                    |> Expect.equal
                        (List.map (\level -> ( Level.name level, [] )) (List.take 5 Levels.all)
                            ++ List.map (\level -> ( Level.name level, [ Rally ] )) (List.drop 5 Levels.all)
                        )
        , Test.test "Drawing Fire is the sixth level" <|
            \_ ->
                List.drop 5 Levels.all |> List.head |> Expect.equal (Just Levels.drawingFire)
        , Test.test "a level offers no commands unless its definition lists them" <|
            \_ ->
                ( Level.commands Levels.twoRoads
                , Level.definition Levels.twoRoads
                    |> (\definition -> { definition | commands = [ Rally ] })
                    |> Level.fromDefinition
                    |> Result.map Level.commands
                )
                    |> Expect.equal ( [], Ok [ Rally ] )
        ]
