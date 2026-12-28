module Game.OutcomeTest exposing (suite)

import Expect
import Fuzz
import Game exposing (Game, Outcome(..), Progress(..), Status(..), UnitSetup)
import Game.Battle as Battle
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Point2d
import Random
import Support.Fixtures as Fixtures
import Support.Siege as Siege
import Test exposing (Test)


suite : Test
suite =
    Test.describe "winning and losing"
        [ Test.test "a unit that reaches the end of its lane hits the keep and leaves the field" <|
            \_ ->
                battle { emptyBattle | units = [ footmanNearKeep ] }
                    |> Game.steps 2
                    |> Expect.all
                        [ Game.keepHp >> Expect.equal (Level.keepHp Levels.twoRoads - (Unit.stats Footman).keepDamage)
                        , Game.units >> Expect.equal []
                        ]
        , Test.test "a ram hits the keep no harder than a footman (Phase 11: rams are for gates)" <|
            \_ ->
                (Unit.stats Ram).keepDamage
                    |> Expect.atMost (Unit.stats Footman).keepDamage
        , Test.test "when the keep's HP reaches zero the assault is won" <|
            \_ ->
                battle { emptyBattle | units = [ footmanNearKeep ], keepHp = 3 }
                    |> Game.steps 2
                    |> Game.status
                    |> Expect.equal (Over Victory)
        , Test.test "keep HP stops at zero, never below" <|
            \_ ->
                battle { emptyBattle | units = [ footmanNearKeep, footmanNearKeep ], keepHp = 3 }
                    |> Game.steps 2
                    |> Game.keepHp
                    |> Expect.equal 0
        , Test.test "with no units left, none waiting and too little budget for any unit, the assault is lost" <|
            \_ ->
                battle { emptyBattle | budget = cheapestCost - 1 }
                    |> Game.steps 1
                    |> Game.status
                    |> Expect.equal (Over Defeat)
        , Test.test "not lost while the player can still afford a unit" <|
            \_ ->
                battle { emptyBattle | budget = cheapestCost }
                    |> Game.steps 1
                    |> Game.status
                    |> Expect.equal (Assault Stalled)
        , Test.test "not lost while units are still on the field" <|
            \_ ->
                battle { emptyBattle | units = [ footmanAt 0 ], budget = 0 }
                    |> Game.steps 1
                    |> Game.status
                    |> Expect.equal (Assault Running)
        , Test.test "not lost while orders are still waiting to enter" <|
            \_ ->
                battle { emptyBattle | waiting = [ { kind = Footman, lane = north } ], budget = 0 }
                    |> Game.steps 1
                    |> Game.status
                    |> Expect.equal (Assault Running)
        , Test.describe "a stalled assault: nothing left on the field, but money to send more"
            [ Test.test "is stalled when no units are on the field or waiting, no bolts fly, and money is left" <|
                \_ ->
                    battle emptyBattle
                        |> Game.steps 1
                        |> Expect.all
                            [ Game.status >> Expect.equal (Assault Stalled)
                            ]
            , Test.test "is not stalled while units are on the field" <|
                \_ ->
                    battle { emptyBattle | units = [ footmanAt 0 ] }
                        |> Game.steps 1
                        |> Game.status
                        |> Expect.equal (Assault Running)
            , Test.test "is not stalled while orders wait to enter" <|
                \_ ->
                    battle { emptyBattle | waiting = [ { kind = Footman, lane = north } ] }
                        |> Game.status
                        |> Expect.equal (Assault Running)
            , Test.test "is not stalled while a bolt is still in flight, so the last shot isn't frozen on screen" <|
                \_ ->
                    battle { emptyBattle | shots = [ { from = Point2d.origin, to = Point2d.origin, ticksLeft = Ticks.fromInt 3, look = Battle.Arrow } ] }
                        |> Game.status
                        |> Expect.equal (Assault Running)
            , Test.test "deploying more ends the stall" <|
                \_ ->
                    battle emptyBattle
                        |> Game.steps 1
                        |> Game.deploy Footman north
                        |> Game.status
                        |> Expect.equal (Assault Running)
            , Test.test "planning and finished games are never stalled" <|
                \_ ->
                    [ Game.init Levels.twoRoads (Random.initialSeed 1)
                    , battle { emptyBattle | budget = 0 } |> Game.steps 1
                    ]
                        |> List.map Game.status
                        |> Expect.equal [ Planning, Over Defeat ]
            ]
        , Test.describe "survivors: units no tower killed"
            [ Test.test "nobody while planning, and units waiting to enter don't count" <|
                \_ ->
                    ( Game.survivors (Game.init Levels.twoRoads (Random.initialSeed 1) |> Game.deploy Footman north)
                    , Game.survivors (battle { emptyBattle | units = [ footmanAt 0 ], waiting = [ { kind = Footman, lane = north } ] })
                    )
                        |> Expect.equal ( 0, 1 )
            , Test.test "at a victory, the unit that struck the keep and the one still on the road both count" <|
                \_ ->
                    battle { emptyBattle | units = [ footmanNearKeep, footmanAt 1 ], keepHp = 3 }
                        |> Game.steps 2
                        |> (\game -> ( Game.status game, List.length (Game.units game), Game.survivors game ))
                        |> Expect.equal ( Over Victory, 1, 2 )
            , Test.fuzz (Fuzz.pair (Fuzz.intRange 0 1000) (Fuzz.intRange 1 4)) "one level, a lost assault of footmen: the survivors are exactly those that struck the keep" <|
                \( seed, footmen ) ->
                    Siege.playOut Levels.approach (List.repeat footmen ( Footman, "Road" )) (Random.initialSeed seed)
                        |> survivorsStruck
            , Test.fuzz (Fuzz.triple (Fuzz.intRange 0 1000) (Fuzz.intRange 1 14) (Fuzz.intRange 1 14)) "over two waves, survivors of both count" <|
                \( seed, firstWave, secondWave ) ->
                    Siege.playOutWaves twoWaves [ List.repeat firstWave ( Footman, "Road" ), List.repeat secondWave ( Footman, "Road" ) ] (Random.initialSeed seed)
                        |> survivorsStruck
            , Test.test "the two-wave level is accepted" <|
                \_ -> Fixtures.accepted [ twoWavesDefinition ]
            ]
        , Test.test "once the game is over, ticks and deploys change nothing" <|
            \_ ->
                let
                    over : Game
                    over =
                        battle { emptyBattle | units = [ footmanNearKeep ], keepHp = 3 } |> Game.steps 2
                in
                over
                    |> Game.steps 100
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Expect.equal over
        , Test.test "the keep starts the assault at the level's keep HP" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 1)
                    |> Game.startAssault
                    |> Expect.all
                        [ Game.status >> Expect.equal (Assault Stalled)
                        , Game.keepHp >> Expect.equal (Level.keepHp Levels.twoRoads)
                        ]
        ]



-- HELPERS


{-| The Approach with a second wave and a keep no such army can take.
-}
twoWavesDefinition : Level.Definition
twoWavesDefinition =
    Level.definition Levels.approach
        |> (\definition -> { definition | name = "Two Waves", budget = 140, keepHp = 500, waves = [ { budget = 140, reserve = [], towers = [] } ] })


twoWaves : Level
twoWaves =
    Level.fromDefinition twoWavesDefinition |> Result.withDefault Levels.approach


{-| When only footmen were sent, the field is empty and the keep stands, the
keep's lost HP says how many reached it, counted without `Game.survivors`.
-}
survivorsStruck : Game -> Expect.Expectation
survivorsStruck game =
    ( Game.status game == Over Victory, Game.survivors game * (Unit.stats Footman).keepDamage )
        |> Expect.equal ( False, Level.keepHp (Game.level game) - Game.keepHp game )


{-| The real level without towers.
-}
quiet : Level
quiet =
    Level.keepTowers (always False) Levels.twoRoads


{-| An assault on the quiet level with nothing on the field yet.
-}
emptyBattle : Game.Setup
emptyBattle =
    { level = quiet
    , seed = Random.initialSeed 3
    , budget = Level.budget quiet
    , keepHp = Level.keepHp quiet
    , units = []
    , waiting = []
    , shots = []
    }


battle : Game.Setup -> Game
battle =
    Game.assaultUnderWay


{-| The cheapest unit the quiet level offers. Defeat is judged by what the
level offers, not by every unit in the game.
-}
cheapestCost : Int
cheapestCost =
    Level.units quiet |> List.map (Unit.stats >> .cost) |> List.minimum |> Maybe.withDefault 0


footmanAt : Float -> UnitSetup
footmanAt meters =
    { kind = Footman, lane = north, progress = Length.meters meters, hp = (Unit.stats Footman).maxHp }


{-| A footman one centimeter from the end of the North lane.
-}
footmanNearKeep : UnitSetup
footmanNearKeep =
    footmanAt (Length.inMeters (Lane.length north) - 0.01)


north : Lane
north =
    Level.lanes Levels.twoRoads
        |> List.filter (\lane -> Lane.name lane == "North")
        |> List.head
        |> Maybe.withDefault (Lane.fromDefinition { name = "missing", start = { column = 0, row = 0 }, legs = [] })
