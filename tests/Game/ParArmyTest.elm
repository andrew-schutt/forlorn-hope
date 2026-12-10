module Game.ParArmyTest exposing (suite)

{-| Each level must be winnable but not trivial. A "par army" that should win
must win on most seeds, and a naive army must lose. When balance numbers
change on purpose, these expectations may change too; say so in the commit.
-}

import Expect
import Game exposing (Outcome(..), Status(..))
import Game.Level as Level exposing (Level)
import Game.Unit as Unit exposing (UnitKind(..))
import Random
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "par armies"
        [ Test.describe "each level" (List.map parArmyTests parArmies)
        , Test.test "The Gatehouse: 20 footmen never break the gate (it still stands at the end on all 20 seeds)" <|
            \_ ->
                seeds
                    |> List.filter
                        (\seed ->
                            Siege.playOut Level.gatehouse (List.repeat 20 ( Footman, "Gated" )) (Random.initialSeed seed)
                                |> Game.gates
                                |> List.isEmpty
                        )
                    |> Expect.equal []
        , Test.describe "Drawing Fire: scouts win by drawing fire, and only when they follow the footmen"
            [ Test.test "10 footmen alone win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Level.drawingFire (footmen 10)
                        |> Expect.equal 0
            , Test.test "the same 20 units with the scouts sent first win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Level.drawingFire (scouts 10 ++ footmen 10)
                        |> Expect.equal 0
            , Test.test "30 scouts alone win on none of 20 seeds" <|
                \_ ->
                    Siege.winsOver seeds Level.drawingFire (scouts 30)
                        |> Expect.equal 0
            , Test.test "the par army's win needs footmen at the keep: its 10 scouts alone can't do the keep's damage" <|
                \_ ->
                    -- So when 10 footmen then 10 scouts win, footmen reached
                    -- the keep, which 10 footmen alone never do: the scouts
                    -- took arrows meant for them.
                    (10 * (Unit.stats Scout).keepDamage)
                        |> Expect.lessThan (Level.keepHp Level.drawingFire)
            ]
        , Test.test "every built-in level has par armies, in campaign order" <|
            \_ ->
                List.map .level parArmies
                    |> Expect.equal Level.all
        , Test.describe "an army that spends the whole budget is always played to the end"
            (List.map
                (\level ->
                    Test.test (Level.name level) <|
                        \_ ->
                            Siege.playOut level (wholeBudget level) (Random.initialSeed 3)
                                |> Game.status
                                |> (\status -> status == Over Victory || status == Over Defeat)
                                |> Expect.equal True
                )
                Level.all
            )
        , Test.test "an army that leaves money unspent stops when the assault stalls, not at the tick limit" <|
            \_ ->
                -- Stopping at the stall leaves the tower that fired last still
                -- cooling down (a bolt lives 8 ticks, a cooldown is 40).
                -- Running on to the tick limit would leave every tower ready.
                Siege.playOut Level.approach (List.repeat 5 ( Footman, "Road" )) (Random.initialSeed 3)
                    |> (\game -> ( Game.status game, Game.isStalled game, List.any isCoolingDown (Game.towers game) ))
                    |> Expect.equal ( Assault, True, True )
        , Test.test "orders for a lane the level doesn't have are skipped, not paid for" <|
            \_ ->
                Siege.playOut Level.level [ ( Ram, "Nowhere" ) ] (Random.initialSeed 3)
                    |> Game.budget
                    |> Expect.equal (Level.budget Level.level)
        ]


isCoolingDown : Game.Tower -> Bool
isCoolingDown tower =
    case tower.condition of
        Game.Standing standing ->
            standing.cooldown > 0

        Game.Destroyed ->
            False


type alias ParArmies =
    { description : String
    , level : Level
    , wins : ( String, Army )
    , loses : ( String, Army )
    }


{-| One entry per built-in level, in campaign order. A test checks this
list against `Level.all`, so a new level can't ship without one.
-}
parArmies : List ParArmies
parArmies =
    [ { description = "The Approach (one road; teaches deploying)"
      , level = Level.approach
      , wins = ( "10 footmen, the whole budget", List.repeat 10 ( Footman, "Road" ) )
      , loses = ( "5 footmen, half the budget", List.repeat 5 ( Footman, "Road" ) )
      }
    , { description = "Two Roads (teaches choosing a lane)"
      , level = Level.level
      , wins = ( "6 rams and 2 footmen on the North lane", List.repeat 6 ( Ram, "North" ) ++ List.repeat 2 ( Footman, "North" ) )
      , loses = ( "20 footmen split across both lanes", List.concat (List.repeat 10 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
      }
    , { description = "The Long Way (teaches that the short road isn't always best)"
      , level = Level.longWay
      , wins = ( "20 footmen on the Long lane", List.repeat 20 ( Footman, "Long" ) )
      , loses = ( "20 footmen on the Short lane", List.repeat 20 ( Footman, "Short" ) )
      }
    , { description = "Kill Zone (teaches sending rams to soak fire)"
      , level = Level.killZone
      , wins = ( "8 rams split across both lanes", List.concat (List.repeat 4 [ ( Ram, "North" ), ( Ram, "South" ) ]) )
      , loses = ( "24 footmen split across both lanes", List.concat (List.repeat 12 [ ( Footman, "North" ), ( Footman, "South" ) ]) )
      }
    , { description = "The Gatehouse (teaches that a gate needs a ram)"
      , level = Level.gatehouse
      , wins = ( "6 rams and 2 footmen on the Gated lane", List.repeat 6 ( Ram, "Gated" ) ++ List.repeat 2 ( Footman, "Gated" ) )
      , loses = ( "20 footmen on the Gated lane", List.repeat 20 ( Footman, "Gated" ) )
      }
    , { description = "Drawing Fire (teaches that scouts sent behind footmen catch up and draw fire)"
      , level = Level.drawingFire
      , wins = ( "10 footmen, then 10 scouts", footmen 10 ++ scouts 10 )
      , loses = ( "15 footmen, the whole budget", footmen 15 )
      }
    ]


{-| On Drawing Fire's one lane.
-}
footmen : Int -> Army
footmen n =
    List.repeat n ( Footman, "Road" )


scouts : Int -> Army
scouts n =
    List.repeat n ( Scout, "Road" )


{-| The cheapest unit the level offers, as many as the budget buys, sent
round-robin across its lanes.
-}
wholeBudget : Level -> Army
wholeBudget level =
    let
        cheapest : UnitKind
        cheapest =
            Level.units level
                |> List.sortBy (\kind -> (Unit.stats kind).cost)
                |> List.head
                |> Maybe.withDefault Footman

        laneNames : List String
        laneNames =
            List.map .name (Level.lanes level)

        count : Int
        count =
            Level.budget level // (Unit.stats cheapest).cost
    in
    List.range 0 (count - 1)
        |> List.map
            (\i ->
                ( cheapest
                , List.drop (modBy (max 1 (List.length laneNames)) i) laneNames |> List.head |> Maybe.withDefault ""
                )
            )


{-| The par army must win on at least 18 of 20 seeds; the naive army on
none.
-}
parArmyTests : ParArmies -> Test
parArmyTests { description, level, wins, loses } =
    Test.describe description
        [ Test.test (Tuple.first wins ++ " win on at least 18 of 20 seeds") <|
            \_ ->
                Siege.winsOver seeds level (Tuple.second wins)
                    |> Expect.atLeast 18
        , Test.test (Tuple.first loses ++ " win on none of 20 seeds") <|
            \_ ->
                Siege.winsOver seeds level (Tuple.second loses)
                    |> Expect.equal 0
        ]


seeds : List Int
seeds =
    List.range 1 20
