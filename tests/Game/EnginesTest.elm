module Game.EnginesTest exposing (suite)

{-| The four towers of Phase 12, part three: the cannon, the mortar, the
storm spire and the sniper. Each has a place where it is strongest, and
these tests are about that: who one shot hits, and who it misses.

Most play one tick (or a few) with one tower, at (3, 6), a meter below the
North road's first straight, which runs east along y = 7.5.

-}

import Expect
import Game exposing (Game, Progress(..), Status(..), UnitSetup)
import Game.Battle as Battle
import Game.Board exposing (Tile)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (Damage(..), Targeting(..), TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point2d exposing (Point2d)
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the cannon, the mortar, the storm spire and the sniper"
        [ Test.test "every fixture level here is accepted" <|
            \_ ->
                Fixtures.accepted (atTheEnd Cannon :: List.map beside [ Cannon, Mortar, Spire, Sniper ])
        , cannon
        , mortar
        , spire
        , sniper
        ]


cannon : Test
cannon =
    Test.describe "the cannon"
        [ -- At (9, 7), level with the straight, the whole column is in line.
          Test.test "at the end of a straight its ball goes through everyone in range on it" <|
            \_ ->
                lostHp 1 (atTheEnd Cannon) [ at Ram 8, at Ram 7, at Ram 6, at Ram 5.6, at Ram 3 ]
                    |> Expect.equal [ hit Cannon, hit Cannon, hit Cannon, hit Cannon, 0 ]
        , Test.test "beside the road, the same column loses one unit's worth: the ball crosses it" <|
            \_ ->
                lostHp 1 (beside Cannon) [ at Ram 3, at Ram 4, at Ram 5, at Ram 2 ]
                    |> Expect.equal [ hit Cannon, 0, 0, 0 ]
        , Test.test "its ball flies at a shieldbearer in range, away from the crowd" <|
            \_ ->
                lostHp 1 (beside Cannon) [ at Ram 3, at Shieldbearer 6, at Ram 2.5 ]
                    |> Expect.equal [ 0, hit Cannon, 0 ]
        , Test.test "its ball is narrow: past the bend, a unit 0.3 m off its line is hit and one 0.6 m off is not" <|
            \_ ->
                lostHp 1 (atTheEnd Cannon) [ at Ram 8, at Ram 8.3, at Ram 8.6, at Ram 7 ]
                    |> Expect.equal [ hit Cannon, hit Cannon, 0, hit Cannon ]
        , Test.test "its ball is on the board long enough to see: a third of a second, not an arrow's eighth" <|
            \_ ->
                played 20 (atTheEnd Cannon) [ at Ram 5 ]
                    |> Result.map (Game.shots >> List.map .look)
                    |> Expect.equal (Ok [ Battle.Ball ])
        , Test.test "one shot, one bolt, to where the ball stops" <|
            \_ ->
                played 1 (atTheEnd Cannon) [ at Ram 8, at Ram 7 ]
                    |> Result.map (Game.shots >> List.map .look)
                    |> Expect.equal (Ok [ Battle.Ball ])
        ]


mortar : Test
mortar =
    Test.describe "the mortar"
        [ Test.test "its shell is in the air for its flight and hurts nobody until it lands" <|
            \_ ->
                played (flight - 1) (beside Mortar) [ at Ram 5 ]
                    |> Result.map (\game -> ( List.length (Game.shells game), List.map (.hp >> Hp.isFull) (Game.units game) ))
                    |> Expect.equal (Ok ( 1, [ True ] ))
        , Test.test "it lands where its target stood: slow units, still near, are hit, all of them" <|
            \_ ->
                lostHp (flight + 1) (beside Mortar) [ at Ram 5, at Ram 5.2 ]
                    |> Expect.equal [ hit Mortar, hit Mortar ]
        , Test.test "a scout has run clear by then" <|
            \_ ->
                lostHp (flight + 1) (beside Mortar) [ at Scout 5 ]
                    |> Expect.equal [ 0 ]
        , Test.test "a footman alone has walked clear; the one following walks into it" <|
            \_ ->
                lostHp (flight + 1) (beside Mortar) [ at Footman 1.2, at Footman 0.2 ]
                    |> Expect.equal [ 0, hit Mortar ]
        , Test.test "it can't hit close by: a unit in its blind spot is left alone" <|
            \_ ->
                played 1 (beside Mortar) [ at Ram 3 ]
                    |> Result.map (Game.shells >> List.length)
                    |> Expect.equal (Ok 0)
        , Test.test "with units near and far, it shoots the nearest one outside its blind spot" <|
            \_ ->
                played 1 (beside Mortar) [ at Ram 3, at Ram 5, at Ram 6 ]
                    |> Result.map (Game.shells >> List.map (.at >> rounded))
                    |> Expect.equal (Ok [ ( 5.5, 7.5 ) ])
        , Test.test "a shieldbearer beyond its blind spot draws its shell from nearer units" <|
            \_ ->
                played 1 (beside Mortar) [ at Ram 5, at Shieldbearer 6 ]
                    |> Result.map (Game.shells >> List.map (.at >> rounded))
                    |> Expect.equal (Ok [ ( 6.5, 7.5 ) ])
        , Test.test "a shell in the air still lands and hurts when its mortar has fallen" <|
            \_ ->
                Fixtures.accept (beside Mortar)
                    |> Result.map
                        (\level ->
                            duel level [ at Ram 5 ]
                                |> Game.steps 1
                                |> Game.setTowerHp { column = 3, row = 6 } 0
                                |> Game.steps flight
                                |> Game.units
                                |> List.map (\unit -> (Unit.stats Ram).maxHp - Hp.left unit.hp)
                        )
                    |> Expect.equal (Ok [ hit Mortar ])
        , Test.test "a shell in the air keeps the assault running, and lands with nobody there" <|
            \_ ->
                played 1 (beside Mortar) [ at Ram 5 ]
                    |> Result.map
                        (\game ->
                            ( Game.shells game |> List.length
                            , Game.steps flight game |> Game.shells |> List.length
                            , Game.status game
                            )
                        )
                    |> Expect.equal (Ok ( 1, 0, Assault Running ))
        , Test.test "with the last unit gone and a shell still in the air, the assault isn't stalled until it lands" <|
            \_ ->
                Fixtures.accept (oneTower { column = 10, row = 6 } Mortar)
                    |> Result.map
                        (\level ->
                            let
                                game : Game
                                game =
                                    duel level [ at Ram (Length.inMeters (Lane.length north) - 0.03) ] |> Game.steps 10
                            in
                            ( List.length (Game.units game), Game.status game, Game.status (Game.steps 60 game) )
                        )
                    |> Expect.equal (Ok ( 0, Assault Running, Assault Stalled ))
        ]


spire : Test
spire =
    Test.describe "the storm spire"
        [ Test.test "its spark jumps from unit to unit while they are close together" <|
            \_ ->
                lostHp 1 (beside Spire) [ at Ram 3, at Ram 3.5, at Ram 4 ]
                    |> Expect.equal [ hit Spire, hit Spire, hit Spire ]
        , Test.test "each jump is shown, from where the last ended" <|
            \_ ->
                played 1 (beside Spire) [ at Ram 3, at Ram 3.5, at Ram 4 ]
                    |> Result.map (Game.shots >> List.map (\shot -> ( shot.look, rounded shot.from, rounded shot.to )) >> List.sortBy (\( _, _, to ) -> to))
                    |> Expect.equal
                        (Ok
                            [ ( Battle.Spark, ( 3.5, 6.5 ), ( 3.5, 7.5 ) )
                            , ( Battle.Spark, ( 3.5, 7.5 ), ( 4, 7.5 ) )
                            , ( Battle.Spark, ( 4, 7.5 ), ( 4.5, 7.5 ) )
                            ]
                        )
        , Test.test "round a bend a marching column is closer together, and a spark can pass on" <|
            \_ ->
                lostHp 1 (atTheEnd Spire) [ at Ram 8.35, at Ram 7.6 ]
                    |> Expect.equal [ hit Spire, hit Spire ]
        , Test.test "on a straight, units a marching distance apart aren't close enough: only the nearest is hit" <|
            \_ ->
                lostHp 1 (beside Spire) [ at Ram 3, at Ram 3.75, at Ram 4.5 ]
                    |> Expect.equal [ hit Spire, 0, 0 ]
        , Test.test "its jumps run out: with a long line close together, only so many are hit" <|
            \_ ->
                lostHp 1 (beside Spire) (List.map (\i -> at Ram (3 + 0.4 * toFloat i)) (List.range 0 9))
                    |> List.filter ((/=) 0)
                    |> List.length
                    |> Expect.equal 5
        , Test.test "it may jump out of the spire's own range, and hits nobody twice" <|
            \_ ->
                lostHp 1 (beside Spire) [ at Ram 5, at Ram 5.6, at Ram 6.2 ]
                    |> Expect.equal [ hit Spire, hit Spire, hit Spire ]
        , Test.test "a lone shieldbearer takes the spark for those behind" <|
            \_ ->
                lostHp 1 (beside Spire) [ at Shieldbearer 4.5, at Ram 3, at Ram 3.4 ]
                    |> Expect.equal [ hit Spire, 0, 0 ]
        ]


sniper : Test
sniper =
    Test.describe "the sniper"
        [ Test.test "it shoots the units with a craft first, however much nearer the others are" <|
            \_ ->
                [ Sapper, Catapult, Priest ]
                    |> List.map (\kind -> lostHp 1 (beside Sniper) [ at Ram 3, at kind 7, at Footman 4 ] |> List.map ((/=) 0))
                    |> Expect.equal (List.repeat 3 [ False, True, False ])
        , Test.test "but not one out of its range" <|
            \_ ->
                lostHp 1 (beside Sniper) [ at Ram 3, at Sapper 14 ]
                    |> Expect.equal [ hit Sniper, 0 ]
        , Test.test "with none about, the nearest" <|
            \_ ->
                lostHp 1 (beside Sniper) [ at Ram 6, at Ram 3 ]
                    |> Expect.equal [ 0, hit Sniper ]
        , Test.test "a shieldbearer in range draws its shot from a sapper" <|
            \_ ->
                lostHp 1 (beside Sniper) [ at Sapper 3, at Shieldbearer 6 ]
                    |> Expect.equal [ 0, hit Sniper ]
        , Test.test "it kills an untrained sapper or priest in one shot, but not a shieldbearer" <|
            \_ ->
                [ Sapper, Priest, Shieldbearer ]
                    |> List.map (\kind -> hit Sniper >= (Unit.stats kind).maxHp)
                    |> Expect.equal [ True, True, False ]
        , Test.test "it reaches further than any other tower" <|
            \_ ->
                Tower.all
                    |> List.filter (\kind -> kind /= Sniper && Length.inMeters (Tower.stats kind).range >= Length.inMeters (Tower.stats Sniper).range)
                    |> Expect.equal []
        ]



-- HELPERS


{-| What one hit of this kind takes from a unit with HP to spare.
-}
hit : TowerKind -> Int
hit kind =
    case Tower.shooting kind |> Maybe.map .damage of
        Just (Fixed amount) ->
            amount

        _ ->
            -1


{-| How long the mortar's shell flies, in ticks.
-}
flight : Int
flight =
    case Tower.shooting Mortar |> Maybe.map .targeting of
        Just (Lob lob) ->
            Ticks.toInt lob.flightTicks

        _ ->
            0


{-| Two Roads with one tower, of this kind, at (3, 6).
-}
beside : TowerKind -> Level.Definition
beside =
    oneTower { column = 3, row = 6 }


{-| Two Roads with one tower at (9, 7), where the North road's first
straight, if it didn't turn, would run into it.
-}
atTheEnd : TowerKind -> Level.Definition
atTheEnd =
    oneTower { column = 9, row = 7 }


oneTower : Tile -> TowerKind -> Level.Definition
oneTower tile kind =
    let
        base : Level.Definition
        base =
            Level.definition Levels.twoRoads
    in
    { base | units = Unit.all, towers = [ { tile = tile, kind = kind, rank = Tower.RankOne } ] }


at : UnitKind -> Float -> UnitSetup
at kind meters =
    { kind = kind, lane = north, progress = Length.meters meters, hp = (Unit.stats kind).maxHp }


played : Int -> Level.Definition -> List UnitSetup -> Result String Game
played ticks definition units =
    Fixtures.accept definition |> Result.map (\level -> Game.steps ticks (duel level units))


duel : Level -> List UnitSetup -> Game
duel level units =
    Game.assaultUnderWay
        { level = level
        , seed = Random.initialSeed 42
        , budget = Level.budget level
        , keepHp = 100
        , units = units
        , waiting = []
        , shots = []
        }


{-| The HP each unit has lost after this many ticks (all it had if it died),
in the order given. A rejected level loses nothing, so no test that expects
a hit passes on one.
-}
lostHp : Int -> Level.Definition -> List UnitSetup -> List Int
lostHp ticks definition units =
    case played ticks definition units of
        Ok game ->
            List.indexedMap
                (\index unit ->
                    unit.hp - (Game.units game |> List.filter (\later -> later.id == index + 1) |> List.head |> Maybe.map (.hp >> Hp.left) |> Maybe.withDefault 0)
                )
                units

        Err _ ->
            []


north : Lane
north =
    Level.firstLane Levels.twoRoads


{-| A point to the nearest 10 cm: a unit walks a centimeter or two before
the towers act.
-}
rounded : Point2d Meters WorldCoordinates -> ( Float, Float )
rounded point =
    let
        { x, y } =
            Point2d.toMeters point
    in
    ( toFloat (round (x * 10)) / 10, toFloat (round (y * 10)) / 10 )
