module Game.CrossingTest exposing (suite)

{-| Two lanes that cross: units on one never hold up units on the other,
each stays on its own road, and a tower beside the crossing shoots both.
-}

import Expect
import Game exposing (Game)
import Game.Lane as Lane exposing (Heading(..))
import Game.Level as Level exposing (Definition, Level)
import Game.Levels as Levels
import Game.Tower exposing (Rank(..), TowerKind(..))
import Game.Unit exposing (UnitKind(..))
import Random
import Support.Fixtures as Fixtures
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "lanes that cross"
        [ Test.test "a column down each road does the keep exactly the damage the two do on their own" <|
            \_ ->
                Fixtures.build { crossroads | towers = [] } <|
                    \level ->
                        ( damageDone level (along ++ down), damageDone level along + damageDone level down )
                            |> Expect.equal ( 200, 200 )
        , Test.test "and takes no longer than the slower of the two on its own" <|
            \_ ->
                Fixtures.build { crossroads | towers = [] } <|
                    \level ->
                        ticksToFinish level (along ++ down)
                            |> Expect.equal (max (ticksToFinish level along) (ticksToFinish level down))
        , Test.test "one tower beside the crossing kills a lone footman on either road; without it both reach the keep" <|
            \_ ->
                let
                    alone : Level -> List Int
                    alone level =
                        [ "Along", "Down" ] |> List.map (\road -> damageDone level [ ( Footman, road ) ])
                in
                Fixtures.build crossroads <|
                    \guarded ->
                        Fixtures.build { crossroads | towers = [] } <|
                            \open ->
                                ( alone guarded, alone open )
                                    |> Expect.equal ( [ 0, 0 ], [ 10, 10 ] )
        ]


along : Army
along =
    List.repeat 10 ( Footman, "Along" )


down : Army
down =
    List.repeat 10 ( Footman, "Down" )


damageDone : Level -> Army -> Int
damageDone level army =
    Level.keepHp level - Game.keepHp (Siege.playOut level army (Random.initialSeed 1))


{-| Ticks from the start of the assault until no unit is left on the field
or waiting.
-}
ticksToFinish : Level -> Army -> Int
ticksToFinish level army =
    let
        start : Game
        start =
            List.foldl
                (\( kind, laneName ) game ->
                    Level.lanes level
                        |> List.filter (\lane -> Lane.name lane == laneName)
                        |> List.foldl (Game.deploy kind) game
                )
                (Game.init level (Random.initialSeed 1))
                army
                |> Game.startAssault

        count : Int -> Game -> Int
        count ticks game =
            if ticks > 20000 || (List.isEmpty (Game.units game) && List.isEmpty (Game.waiting game)) then
                ticks

            else
                count (ticks + 1) (Game.steps 1 game)
    in
    count 0 (Game.steps 1 start)


{-| Along comes in from the west and Down from the north; they cross at
(3, 6), with one archer tower at (4, 7), and end on two sides of a keep in
the middle that this many footmen can't take.
-}
crossroads : Definition
crossroads =
    let
        base : Definition
        base =
            Level.definition Levels.twoRoads
    in
    { base
        | name = "Crossroads"
        , units = [ Footman ]
        , unitLimits = Level.noLimits
        , budget = 1000
        , keep = { southWest = { column = 7, row = 3 }, northEast = { column = 7, row = 5 } }
        , keepHp = 1000
        , towers = [ { tile = { column = 4, row = 7 }, kind = Archer, rank = RankOne } ]
        , lanes =
            [ { name = "Along", start = { column = 0, row = 6 }, legs = [ ( East, 7 ) ] }
            , { name = "Down", start = { column = 3, row = 8 }, legs = [ ( South, 6 ), ( East, 4 ) ] }
            ]
    }
