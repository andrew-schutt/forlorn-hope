module Game.CombatTest exposing (suite)

import Expect
import Fuzz
import Game exposing (Battle, Game, Phase(..), Tower, Unit)
import Game.Level as Level exposing (Lane, Level)
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "towers"
        [ Test.test "a ready tower damages a unit in range by its damage roll" <|
            \_ ->
                duel [ footmanAt 1 3 ]
                    |> Game.steps 1
                    |> unitHps
                    |> List.map (\hp -> (Unit.stats Footman).maxHp - hp)
                    |> Expect.all
                        [ List.length >> Expect.equal 1
                        , List.all (\damage -> damage >= Game.towerDamageMin && damage <= Game.towerDamageMax) >> Expect.equal True
                        ]
        , Test.test "a unit out of range takes no damage" <|
            \_ ->
                duel [ footmanAt 1 0 ]
                    |> Game.steps 1
                    |> unitHps
                    |> Expect.equal [ (Unit.stats Footman).maxHp ]
        , Test.test "the tower shoots the nearest unit in range" <|
            \_ ->
                -- Tower at (3.5, 6.5). Progress 3 m is (3.5, 7.5), 1 m away;
                -- progress 1.5 m is (2.0, 7.5), about 1.8 m away.
                duel [ footmanAt 1 1.5, footmanAt 2 3 ]
                    |> Game.steps 1
                    |> units
                    |> List.map (\unit -> ( unit.id, unit.hp < (Unit.stats Footman).maxHp ))
                    |> Expect.equal [ ( 1, False ), ( 2, True ) ]
        , Test.test "after firing, a tower waits its cooldown before firing again" <|
            \_ ->
                duel [ ramAt 1 3 ]
                    |> Expect.all
                        [ hitsOver Game.towerCooldownTicks >> Expect.equal 1
                        , hitsOver (Game.towerCooldownTicks + 1) >> Expect.equal 2
                        ]
        , Test.test "a unit whose health drops to zero is removed from the field" <|
            \_ ->
                duel [ { id = 1, kind = Footman, lane = north, progress = Length.meters 3, hp = 1 } ]
                    |> Game.steps 1
                    |> units
                    |> Expect.equal []
        , Test.test "each hit spawns one visible bolt, which expires after its lifetime" <|
            \_ ->
                duel [ ramAt 1 3 ]
                    |> Expect.all
                        [ Game.steps 1 >> liveShots >> Expect.equal 1
                        , Game.steps (Game.shotLifetimeTicks + 1) >> liveShots >> Expect.equal 0
                        ]
        , Test.test "live bolts are capped: a new bolt replaces the oldest when the cap is reached" <|
            \_ ->
                let
                    full : Game
                    full =
                        duel [ ramAt 1 3 ]
                            |> mapBattle (\battle -> { battle | shots = List.repeat Game.maxShots oldShot })
                in
                Game.steps 1 full
                    |> battleOf
                    |> Maybe.map .shots
                    |> Maybe.withDefault []
                    |> Expect.all
                        [ List.length >> Expect.equal Game.maxShots
                        , List.filter (\shot -> shot.ticksLeft > 1000) >> List.length >> Expect.equal (Game.maxShots - 1)
                        ]
        , Test.fuzz Fuzz.int "the same seed always gives the same damage" <|
            \seed ->
                let
                    run : () -> Game
                    run () =
                        duelWithSeed seed [ ramAt 1 3 ] |> Game.steps 200
                in
                run () |> Expect.equal (run ())
        , Test.test "different seeds give different damage rolls (the seed is really used)" <|
            \_ ->
                List.range 1 20
                    |> List.map (\seed -> duelWithSeed seed [ ramAt 1 3 ] |> Game.steps 200 |> unitHps)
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
                Game.init Level.level (Random.initialSeed 0)
                    |> Game.startAssault
                    |> battleOf
                    |> Maybe.map (.towers >> List.map .tile)
                    |> Expect.equal (Just (List.map .tile Level.level.towers))
        ]



-- HELPERS


{-| A level with a single tower at (3, 6), next to the North lane's first leg.
-}
oneTower : Level
oneTower =
    let
        base : Level
        base =
            Level.level
    in
    { base | towers = [ { tile = ( 3, 6 ) } ] }


duel : List Unit -> Game
duel =
    duelWithSeed 42


duelWithSeed : Int -> List Unit -> Game
duelWithSeed seed fieldUnits =
    let
        game : Game
        game =
            Game.init oneTower (Random.initialSeed seed)
    in
    { game
        | phase =
            Assault
                { units = fieldUnits
                , waiting = []
                , nextUnitId = 100
                , towers = [ readyTower ]
                , shots = []
                , keepHp = 100
                }
    }


readyTower : Tower
readyTower =
    { tile = ( 3, 6 ), cooldown = 0 }


footmanAt : Int -> Float -> Unit
footmanAt id meters =
    { id = id, kind = Footman, lane = north, progress = Length.meters meters, hp = (Unit.stats Footman).maxHp }


ramAt : Int -> Float -> Unit
ramAt id meters =
    { id = id, kind = Ram, lane = north, progress = Length.meters meters, hp = (Unit.stats Ram).maxHp }


oldShot : Game.Shot
oldShot =
    let
        unit : Unit
        unit =
            ramAt 99 3
    in
    { from = Game.unitPosition unit, to = Game.unitPosition unit, ticksLeft = 5000 }


north : Lane
north =
    Level.level.lanes
        |> List.filter (\lane -> lane.name == "North")
        |> List.head
        |> Maybe.withDefault { name = "missing", start = ( 0, 0 ), legs = [] }


battleOf : Game -> Maybe Battle
battleOf game =
    case game.phase of
        Assault battle ->
            Just battle

        Over _ battle ->
            Just battle

        Planning _ ->
            Nothing


mapBattle : (Battle -> Battle) -> Game -> Game
mapBattle f game =
    case game.phase of
        Assault battle ->
            { game | phase = Assault (f battle) }

        _ ->
            game


units : Game -> List Unit
units =
    battleOf >> Maybe.map .units >> Maybe.withDefault []


unitHps : Game -> List Int
unitHps =
    units >> List.map .hp


liveShots : Game -> Int
liveShots =
    battleOf >> Maybe.map (.shots >> List.length) >> Maybe.withDefault 0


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
