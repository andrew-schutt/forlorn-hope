module Game.SpamTest exposing (suite)

{-| No level falls to the simplest strategy there is: buy as many rams as
the budget and the level's limit allow and send them all down one lane
(or split them across the lanes). The owner found that after Phase 4 a
whole budget of rams won every level that offers rams but Heavy Bolts;
the levels now cap rams (see DECISIONS, "Ram spam and unit limits").
-}

import Expect
import Game.Level as Level exposing (Level)
import Game.Unit as Unit exposing (UnitKind(..))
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
        ]


ramLevels : List Level
ramLevels =
    List.filter (\level -> List.member Ram (Level.units level)) Level.all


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
            List.map Level.laneName (Level.lanes level)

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
