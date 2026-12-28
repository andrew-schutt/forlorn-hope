module Game.CombatTest exposing (suite)

import Expect
import Fuzz
import Game exposing (Game, UnitSetup)
import Game.Battle as Battle exposing (Unit)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point2d exposing (Point2d)
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "towers"
        [ Test.test "a ready tower damages a unit in range by its damage roll" <|
            \_ ->
                duel [ footmanAt 3 ]
                    |> Game.steps 1
                    |> unitHps
                    |> List.map (\hp -> (Unit.stats Footman).maxHp - hp)
                    |> Expect.all
                        [ List.length >> Expect.equal 1
                        , List.all (\damage -> damage >= archerRoll.min && damage <= archerRoll.max) >> Expect.equal True
                        ]
        , Test.test "a unit out of range takes no damage" <|
            \_ ->
                duel [ footmanAt 0 ]
                    |> Game.steps 1
                    |> unitHps
                    |> Expect.equal [ (Unit.stats Footman).maxHp ]
        , Test.test "the tower shoots the nearest unit in range" <|
            \_ ->
                -- Tower at (3.5, 6.5). Progress 3 m is (3.5, 7.5), 1 m away;
                -- progress 1.5 m is (2.0, 7.5), about 1.8 m away. Units are
                -- numbered in the order given, so these are units 1 and 2.
                duel [ footmanAt 1.5, footmanAt 3 ]
                    |> Game.steps 1
                    |> units
                    |> List.map (\unit -> ( unit.id, Hp.left unit.hp < (Unit.stats Footman).maxHp ))
                    |> Expect.equal [ ( 1, False ), ( 2, True ) ]
        , Test.test "after firing, a tower waits its cooldown before firing again" <|
            \_ ->
                duel [ ramAt 3 ]
                    |> Expect.all
                        [ hitsOver (Ticks.toInt archerShooting.cooldownTicks) >> Expect.equal 1
                        , hitsOver (Ticks.toInt archerShooting.cooldownTicks + 1) >> Expect.equal 2
                        ]
        , Test.test "a unit whose health drops to zero is removed from the field" <|
            \_ ->
                duel [ { kind = Footman, lane = north, progress = Length.meters 3, hp = 1 } ]
                    |> Game.steps 1
                    |> units
                    |> Expect.equal []
        , Test.test "each hit spawns one visible bolt, which expires after its lifetime" <|
            \_ ->
                duel [ ramAt 3 ]
                    |> Expect.all
                        [ Game.steps 1 >> liveShots >> Expect.equal 1
                        , Game.steps (Ticks.toInt (Battle.shotLifetime Battle.Arrow) + 1) >> liveShots >> Expect.equal 0
                        ]
        , Test.test "live bolts are capped: a new bolt replaces the oldest when the cap is reached" <|
            \_ ->
                let
                    full : Game
                    full =
                        Game.assaultUnderWay { duelSetup | units = [ ramAt 3 ], shots = List.repeat Battle.maxShots oldShot }
                in
                Game.steps 1 full
                    |> Game.shots
                    |> Expect.all
                        [ List.length >> Expect.equal Battle.maxShots
                        , List.filter (\shot -> shot.from == oldShot.from) >> List.length >> Expect.equal (Battle.maxShots - 1)
                        ]
        , Test.fuzz Fuzz.int "the same seed always gives the same damage" <|
            \seed ->
                let
                    run : () -> Game
                    run () =
                        duelWithSeed seed [ ramAt 3 ] |> Game.steps 200
                in
                run () |> Expect.equal (run ())
        , Test.test "different seeds give different damage rolls (the seed is really used)" <|
            \_ ->
                List.range 1 20
                    |> List.map (\seed -> duelWithSeed seed [ ramAt 3 ] |> Game.steps 200 |> unitHps)
                    |> List.foldl
                        (\hps distinct ->
                            if List.member hps distinct then
                                distinct

                            else
                                hps :: distinct
                        )
                        []
                    |> List.length
                    |> Expect.greaterThan 1
        , Test.test "starting the assault readies every tower in the level" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 0)
                    |> Game.startAssault
                    |> Game.towers
                    |> List.map (\tower -> ( tower.tile, tower.condition ))
                    |> Expect.equal (List.map (\site -> ( site.tile, Battle.Standing { hp = Hp.full (Tower.stats site.kind).maxHp, cooldown = Ticks.zero } )) (Level.towers Levels.twoRoads))
        ]



-- HELPERS


{-| A level with a single tower at (3, 6), next to the North lane's first leg.
-}
oneTower : Level
oneTower =
    Level.keepTowers (\site -> site.tile == { column = 3, row = 6 }) Levels.twoRoads


{-| The archer tower's damage roll. (If its damage weren't a roll, the
impossible range from 1 to 0 makes the roll test fail.)
-}
archerRoll : { min : Int, max : Int }
archerRoll =
    case archerShooting.damage of
        Tower.Roll roll ->
            roll

        _ ->
            { min = 1, max = 0 }


{-| The archer tower's shooting numbers. (The fallback, cooldown 0 and an
impossible roll, fails every test that reads it.)
-}
archerShooting : Tower.Shooting
archerShooting =
    Tower.shooting Archer
        |> Maybe.withDefault { cooldownTicks = Ticks.fromInt 0, damage = Tower.Roll { min = 1, max = 0 }, targeting = Tower.Nearest }


{-| The given units on the North lane, facing the one tower (ready to fire),
with plenty of keep HP and budget.
-}
duel : List UnitSetup -> Game
duel =
    duelWithSeed 42


duelWithSeed : Int -> List UnitSetup -> Game
duelWithSeed seed fieldUnits =
    Game.assaultUnderWay { duelSetup | seed = Random.initialSeed seed, units = fieldUnits }


duelSetup : Game.Setup
duelSetup =
    { level = oneTower
    , seed = Random.initialSeed 42
    , budget = Level.budget oneTower
    , keepHp = 100
    , units = []
    , waiting = []
    , shots = []
    }


footmanAt : Float -> UnitSetup
footmanAt meters =
    { kind = Footman, lane = north, progress = Length.meters meters, hp = (Unit.stats Footman).maxHp }


ramAt : Float -> UnitSetup
ramAt meters =
    { kind = Ram, lane = north, progress = Length.meters meters, hp = (Unit.stats Ram).maxHp }


oldShot : Battle.Shot
oldShot =
    let
        point : Point2d Meters WorldCoordinates
        point =
            Lane.pointAt north (Length.meters 3)
    in
    { from = point, to = point, ticksLeft = Battle.shotLifetime Battle.Arrow, look = Battle.Arrow }


north : Lane
north =
    Level.lanes Levels.twoRoads
        |> List.filter (\lane -> Lane.name lane == "North")
        |> List.head
        |> Maybe.withDefault (Lane.fromDefinition { name = "missing", start = { column = 0, row = 0 }, legs = [] })


units : Game -> List Unit
units =
    Game.units


unitHps : Game -> List Int
unitHps =
    units >> List.map (.hp >> Hp.left)


liveShots : Game -> Int
liveShots =
    Game.shots >> List.length


{-| Run n ticks one at a time and count how many ticks lowered the (single)
unit's health.
-}
hitsOver : Int -> Game -> Int
hitsOver n game =
    List.range 1 n
        |> List.foldl
            (\_ ( current, hits ) ->
                let
                    next : Game
                    next =
                        Game.steps 1 current
                in
                if unitHps next /= unitHps current then
                    ( next, hits + 1 )

                else
                    ( next, hits )
            )
            ( game, 0 )
        |> Tuple.second
