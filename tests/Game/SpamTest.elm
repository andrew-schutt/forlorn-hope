module Game.SpamTest exposing (suite)

{-| No level falls to the simplest strategy there is: buy as many rams as
the budget and the level's limit allow and send them all down one lane
(or split them across the lanes). The owner found that after Phase 4 a
whole budget of rams won every level that offers rams but Heavy Bolts;
levels then capped rams (see DECISIONS, "Ram spam and unit limits"). Since
the ram became a gate breaker (Phase 11), only Kill Zone and Boiling Oil
still need a cap.
-}

import Expect
import Game exposing (Outcome(..), Status(..))
import Game.Armory exposing (Training)
import Game.Lane as Lane
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit as Unit exposing (UnitKind(..))
import Random
import Support.Armory exposing (everyTraining, trainedIn)
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "as many rams as the level allows, and nothing else,"
        [ Test.test "some levels offer rams, so these tests check something" <|
            \_ ->
                List.length ramLevels
                    |> Expect.atLeast 5
        , Test.describe "wins on none of 20 seeds, down any lane or split"
            (List.map
                (\level ->
                    Test.test (Level.name level) <|
                        \_ ->
                            ramArmies level
                                |> List.map (\( name, army ) -> ( name, Siege.winsOver (List.range 1 20) level army ))
                                |> List.filter (\( _, wins ) -> wins > 0)
                                |> Expect.equal []
                )
                ramLevels
            )
        , Test.describe "wins on none of 5 seeds however the rams are trained, down any lane or split"
            (List.map
                (\level ->
                    Test.test (Level.name level) <|
                        \_ ->
                            List.map2 Tuple.pair (List.range 1 (List.length everyTraining)) everyTraining
                                |> List.concatMap
                                    (\( way, training ) ->
                                        ramArmies level
                                            |> List.map (\( name, army ) -> ( way, name, trainedWins training level army ))
                                    )
                                |> List.filter (\( _, _, wins ) -> wins > 0)
                                |> Expect.equal []
                )
                ramLevels
            )
        , Test.test "Kill Zone and Boiling Oil still need their ram limit: without it, rams alone win on some of 20 seeds, and no other level limits rams" <|
            \_ ->
                let
                    spamWins : Level -> Bool
                    spamWins level =
                        ramArmies level |> List.any (\( _, army ) -> Siege.winsOver (List.range 1 20) level army > 0)
                in
                Levels.all
                    |> List.filter (\level -> Level.unitLimit Ram level /= Nothing)
                    |> List.map (\level -> ( Level.name level, spamWins (withoutRamLimit level) ))
                    |> Expect.equal [ ( "Kill Zone", True ), ( "Boiling Oil", True ) ]
        ]


{-| On how many of 5 seeds this army wins with its rams trained so. A level
with later waves gets the same army again in each, as far as money goes.
-}
trainedWins : Training -> Level -> Army -> Int
trainedWins training level army =
    List.range 1 5
        |> List.filter
            (\seed ->
                (Siege.playOutTrained (trainedIn Ram training) level (List.repeat (1 + List.length (Level.waves level)) army) (Random.initialSeed seed)
                    |> Game.status
                )
                    == Over Victory
            )
        |> List.length


{-| The level with no limit on rams. If it were rejected this is the level
itself, on which rams alone don't win, so the test above would fail.
-}
withoutRamLimit : Level -> Level
withoutRamLimit given =
    let
        shipped : Level.Definition
        shipped =
            Level.definition given

        limits : Level.UnitLimits
        limits =
            shipped.unitLimits
    in
    Level.fromDefinition { shipped | unitLimits = { limits | ram = Nothing } }
        |> Result.withDefault given


ramLevels : List Level
ramLevels =
    List.filter (\level -> List.member Ram (Level.units level)) Levels.all


{-| As many rams as the budget buys (orders past the level's limit are
refused when played): all down each lane in turn, and, if the level has
more than one lane, split evenly across them in turn.
-}
ramArmies : Level -> List ( String, Army )
ramArmies level =
    let
        count : Int
        count =
            Level.budget level // (Unit.stats Ram).cost

        names : List String
        names =
            List.map Lane.name (Level.lanes level)

        split : List ( String, Army )
        split =
            if List.length names > 1 then
                [ ( "split"
                  , List.range 0 (count - 1)
                        |> List.filterMap (\i -> List.head (List.drop (modBy (List.length names) i) names))
                        |> List.map (\lane -> ( Ram, lane ))
                  )
                ]

            else
                []
    in
    List.map (\lane -> ( lane, List.repeat count ( Ram, lane ) )) names ++ split
