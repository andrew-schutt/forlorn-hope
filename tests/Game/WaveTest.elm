module Game.WaveTest exposing (suite)

{-| Waves: a level may have more than one assault. A wave ends when the
field clears (nothing on it, nothing waiting). Then, between waves, the
level's towers for the next wave join the defenders on empty sites, the
damage and rubble of the last wave stay, the keep keeps its HP, and the
level's budget for the wave is added to what is left. The player plans
and starts the next wave. The keep falling wins at once in any wave;
defeat needs the last wave spent.
-}

import Expect
import Game exposing (Game, Outcome(..), Progress(..), Status(..))
import Game.Battle exposing (TowerCondition(..))
import Game.Board exposing (Tile)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level, noLimits)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (TowerKind(..))
import Game.Unit exposing (UnitKind(..))
import Length
import Quantity
import Random
import Support.Fixtures as Fixtures
import Support.Siege as Siege
import Test exposing (Test)


suite : Test
suite =
    Test.describe "waves"
        [ Test.describe "wave facts from the level (one source for the game and the HUD)"
            [ Test.test "wave numbers: the first assault is wave 1 and brings no later wave; the wave after it is wave 2, the first later wave; after the last there is none" <|
                \_ ->
                    Fixtures.build waveLevelDefinition <|
                        \waveLevel ->
                            let
                                second : Maybe ( Level.WaveNumber, Level.Wave )
                                second =
                                    Level.waveAfter Level.firstWave waveLevel
                            in
                            ( ( Level.waveNumber Level.firstWave, Level.laterWave Level.firstWave waveLevel, Level.isLastWave Level.firstWave waveLevel )
                            , second |> Maybe.map (\( number, coming ) -> ( Level.waveNumber number, coming.budget, Level.laterWave number waveLevel |> Maybe.map .budget ))
                            , second |> Maybe.map (\( number, _ ) -> ( Level.waveAfter number waveLevel, Level.isLastWave number waveLevel ))
                            )
                                |> Expect.equal
                                    ( ( 1, Nothing, False )
                                    , Just ( 2, 60, Just 60 )
                                    , Just ( Nothing, True )
                                    )
            , Test.test "firstWaveOf: archers stand from wave 1, the ballista only from wave 2, a kind the level lacks never" <|
                \_ ->
                    Fixtures.build waveLevelDefinition <|
                        \waveLevel ->
                            [ Archer, Ballista, Cauldron ]
                                |> List.map (\kind -> Level.firstWaveOf kind waveLevel)
                                |> Expect.equal [ Just 1, Just 2, Nothing ]
            , Test.test "a single-assault level has no later wave" <|
                \_ ->
                    ( Level.waveAfter Level.firstWave Levels.twoRoads, Level.isLastWave Level.firstWave Levels.twoRoads )
                        |> Expect.equal ( Nothing, True )
            ]
        , Test.test "the test level has two waves, the second adding a ballista at (1, 4) and 60 budget" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        ( Level.name waveLevel, Level.waves waveLevel )
                            |> Expect.equal ( "Two Waves", [ { budget = 60, reserve = [], towers = [ { tile = newTowerTile, kind = Ballista, rank = Tower.RankOne } ] } ] )
        , Test.test "a level without waves is wave 1 of 1 throughout" <|
            \_ ->
                ( Game.wave (Game.init Levels.twoRoads seed), Game.waveCount (Game.init Levels.twoRoads seed) )
                    |> Expect.equal ( 1, 1 )
        , Test.test "a wave level starts at wave 1 of 2, planning, with the first wave's towers only" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        Game.init waveLevel seed
                            |> (\game -> ( ( Game.wave game, Game.waveCount game ), Game.status game, Game.towers game |> List.map .tile ))
                            |> Expect.equal ( ( 1, 2 ), Planning, firstWaveTiles )
        , Test.test "savings count the orders still waiting, but not the budget of a wave that hasn't come, so an early win isn't worth more" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        let
                            planning : Game
                            planning =
                                Game.init waveLevel seed

                            total : Int
                            total =
                                Level.budget waveLevel

                            ordered : Game
                            ordered =
                                started waveLevel (List.repeat 3 ( Footman, "North" ))
                        in
                        [ planning
                        , ordered
                        , -- One footman has entered; two wait.
                          Game.steps 1 ordered
                        , -- In the break wave 2's budget is in hand.
                          Game.steps 1 (started waveLevel [])
                        ]
                            |> List.map Game.savings
                            |> Expect.equal [ total, total, total - 10, total + 60 ]
        , Test.test "while units are on the field, wave 1 goes on" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel [ ( Footman, "North" ) ]
                            |> Game.steps 30
                            |> (\game -> ( Game.wave game, Game.status game ))
                            |> Expect.equal ( 1, Assault Running )
        , Test.test "when the field clears, the break before wave 2 begins: between waves, wave 2" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel []
                            |> Game.steps 1
                            |> (\game -> ( Game.wave game, Game.status game ))
                            |> Expect.equal ( 2, BetweenWaves )
        , Test.test "starting wave 1 with nothing ordered isn't a stall: the next tick starts the break" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel []
                            |> (\game -> ( Game.status game, Game.steps 1 game |> Game.wave ))
                            |> Expect.equal ( Assault Running, 2 )
        , Test.test "the field clearing in wave 1 with money left is a break, not a stall" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel [ ( Footman, "North" ) ]
                            |> runToBreak
                            |> (\game -> ( Game.status game, Game.wave game ))
                            |> Expect.equal ( BetweenWaves, 2 )
        , Test.test "at the break, the wave's budget is added to what was left" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel [ ( Footman, "North" ), ( Footman, "North" ) ]
                            |> runToBreak
                            |> Game.budget
                            |> Expect.equal (Level.budget waveLevel - 20 + 60)
        , Test.test "the tiles the next test damages, (3, 6) and (7, 4), hold first-wave towers" <|
            \_ ->
                List.filter (\tile -> List.member tile firstWaveTiles) [ { column = 3, row = 6 }, { column = 7, row = 4 } ]
                    |> Expect.equal [ { column = 3, row = 6 }, { column = 7, row = 4 } ]
        , Test.test "at the break, the new tower stands at full HP and ready, and the first wave's towers keep their damage and rubble" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel []
                            |> Game.setTowerHp { column = 3, row = 6 } 40
                            |> Game.setTowerHp { column = 7, row = 4 } 0
                            |> Game.steps 1
                            |> Game.towers
                            |> List.map (\tower -> ( tower.tile, tower.condition ))
                            |> Expect.equal
                                (List.map
                                    (\tile ->
                                        if tile == { column = 3, row = 6 } then
                                            ( tile, Standing { hp = Hp.upTo (Tower.stats Archer).maxHp 40, cooldown = Ticks.zero } )

                                        else if tile == { column = 7, row = 4 } then
                                            ( tile, Destroyed )

                                        else
                                            ( tile, Standing { hp = Hp.full (Tower.stats Archer).maxHp, cooldown = Ticks.zero } )
                                    )
                                    firstWaveTiles
                                    ++ [ ( newTowerTile, Standing { hp = Hp.full (Tower.stats Ballista).maxHp, cooldown = Ticks.zero } ) ]
                                )
        , Test.test "at the break, every standing tower is ready to fire again" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel [ ( Footman, "North" ), ( Footman, "North" ) ]
                            |> runToBreak
                            |> Game.towers
                            |> List.filterMap
                                (\tower ->
                                    case tower.condition of
                                        Standing standing ->
                                            Just (Ticks.toInt standing.cooldown)

                                        Destroyed ->
                                            Nothing
                                )
                            |> List.filter (\cooldown -> cooldown /= 0)
                            |> Expect.equal []
        , Test.test "at the break, the keep has the HP wave 1 left it" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        -- A footman a step from the keep hits it for 10, then the
                        -- field is clear.
                        let
                            battle : Game.Setup
                            battle =
                                setup waveLevel
                        in
                        Game.assaultUnderWay { battle | units = [ { kind = Footman, lane = north, progress = Lane.length north |> Quantity.minus (Length.meters 0.01), hp = 30 } ] }
                            |> runToBreak
                            |> (\game -> ( Game.wave game, Game.keepHp game ))
                            |> Expect.equal ( 2, Level.keepHp waveLevel - 10 )
        , Test.test "at the break, nothing is on the field, waiting or in the air" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel [ ( Footman, "North" ) ]
                            |> runToBreak
                            |> (\game -> ( List.length (Game.units game), List.length (Game.waiting game), List.length (Game.shots game) ))
                            |> Expect.equal ( 0, 0, 0 )
        , Test.test "the break waits for the player: ticks change nothing" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        let
                            atBreak : Game
                            atBreak =
                                started waveLevel [] |> Game.steps 1
                        in
                        Game.steps 500 atBreak
                            |> Expect.equal atBreak
        , Test.test "during the break the player orders units for wave 2, paying for them, and starting sends them in" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel []
                            |> Game.steps 1
                            |> deployNamed Footman "South"
                            |> Expect.all
                                [ Game.budget >> Expect.equal (Level.budget waveLevel + 60 - 10)
                                , Game.waiting >> List.map .kind >> Expect.equal [ Footman ]
                                , Game.startAssault >> Game.steps 1 >> (\game -> ( Game.status game, Game.wave game, List.map .kind (Game.units game) )) >> Expect.equal ( Assault Running, 2, [ Footman ] )
                                ]
        , Test.test "wave 2 starts with the towers and keep HP of the break" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        let
                            atBreak : Game
                            atBreak =
                                started waveLevel [] |> Game.setTowerHp { column = 3, row = 6 } 40 |> Game.steps 1
                        in
                        atBreak
                            |> deployNamed Footman "South"
                            |> Game.startAssault
                            |> (\game -> ( Game.towers game, Game.keepHp game ))
                            |> Expect.equal ( Game.towers atBreak, Game.keepHp atBreak )
        , Test.test "unit limits count wave 1's units too" <|
            \_ ->
                Fixtures.build limitedWaveLevelDefinition <|
                    \limitedWaveLevel ->
                        Game.init limitedWaveLevel seed
                            |> deployNamed Ram "North"
                            |> deployNamed Ram "North"
                            |> Game.startAssault
                            |> runToBreak
                            |> Game.remaining Ram
                            |> Expect.equal (Just 1)
        , Test.test "the keep falling in wave 1 wins at once: no break" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        let
                            battle : Game.Setup
                            battle =
                                setup waveLevel
                        in
                        Game.assaultUnderWay { battle | keepHp = 10, units = [ { kind = Footman, lane = north, progress = Lane.length north |> Quantity.minus (Length.meters 0.01), hp = 30 } ] }
                            |> Game.steps 1
                            |> (\game -> ( Game.status game, Game.wave game ))
                            |> Expect.equal ( Over Victory, 1 )
        , Test.test "in the last wave, the field clearing with nothing affordable is a defeat" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel []
                            |> Game.steps 1
                            |> spendAll
                            |> Game.startAssault
                            |> runUntilOver
                            |> Game.status
                            |> Expect.equal (Over Defeat)
        , Test.test "in the last wave, the field clearing with money left is a stall, as on a single-assault level" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel []
                            |> Game.steps 1
                            |> deployNamed Footman "North"
                            |> Game.startAssault
                            |> runToClearField
                            |> (\game -> ( Game.status game, Game.wave game ))
                            |> Expect.equal ( Assault Stalled, 2 )
        , Test.test "a gate broken in wave 1 stays broken at the break and in wave 2" <|
            \_ ->
                Fixtures.build gatedWaveLevelDefinition <|
                    \gatedWaveLevel ->
                        let
                            atBreak : Game
                            atBreak =
                                Game.init gatedWaveLevel seed
                                    |> deployNamed Footman "North"
                                    |> Game.startAssault
                                    |> runToBreak
                        in
                        ( ( List.length (Level.gates gatedWaveLevel), Game.wave atBreak )
                        , Game.gates atBreak
                        , atBreak |> deployNamed Footman "South" |> Game.startAssault |> Game.steps 1 |> Game.gates
                        )
                            |> Expect.equal ( ( 1, 2 ), [], [] )
        , Test.test "Siege.playOutWaves buys each army in its own wave: the second army's units are bought in the break and fight wave 2" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        Siege.playOutWaves waveLevel [ [ ( Footman, "North" ) ], [ ( Ram, "South" ), ( Ram, "South" ) ] ] seed
                            |> (\game -> ( Game.wave game, Game.budget game ))
                            |> Expect.equal ( 2, Level.budget waveLevel - 10 + 60 - 60 )
        , Test.test "Siege.playOutWaves with nothing in wave 1 still reaches wave 2 and buys its army (it used to stop at the empty start)" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        Siege.playOutWaves waveLevel [ [], [ ( Footman, "North" ) ] ] seed
                            |> (\game -> ( Game.wave game, Game.budget game ))
                            |> Expect.equal ( 2, Level.budget waveLevel + 60 - 10 )
        , Test.test "Siege.playOut on a wave level starts wave 2 with nothing and stops when it stalls" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        Siege.playOut waveLevel [ ( Footman, "North" ) ] seed
                            |> (\game -> ( Game.wave game, Game.status game ))
                            |> Expect.equal ( 2, Assault Stalled )
        , Test.test "restart goes back to wave 1, with the level's budget and first-wave towers" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        started waveLevel []
                            |> Game.steps 1
                            |> Game.restart
                            |> (\game -> ( Game.wave game, Game.budget game, List.map .tile (Game.towers game) ))
                            |> Expect.equal ( 1, Level.budget waveLevel, firstWaveTiles )
        ]



-- HELPERS


seed : Random.Seed
seed =
    Random.initialSeed 5


newTowerTile : Tile
newTowerTile =
    { column = 1, row = 4 }


firstWaveTiles : List Tile
firstWaveTiles =
    List.map .tile (Level.towers Levels.twoRoads)


{-| Two Roads with a second wave: a ballista at (1, 4), off both lanes,
and 60 more budget.
-}
waveLevelDefinition : Level.Definition
waveLevelDefinition =
    withWaves identity


limitedWaveLevelDefinition : Level.Definition
limitedWaveLevelDefinition =
    withWaves (\definition -> { definition | unitLimits = { noLimits | ram = Just 3 } })


{-| The wave level with a 2 HP gate on the North lane: one footman's hit
breaks it.
-}
gatedWaveLevelDefinition : Level.Definition
gatedWaveLevelDefinition =
    withWaves (\definition -> { definition | gates = [ { tile = { column = 4, row = 7 }, hp = 2 } ] })


withWaves : (Level.Definition -> Level.Definition) -> Level.Definition
withWaves change =
    Level.definition Levels.twoRoads
        |> (\definition ->
                { definition
                    | name = "Two Waves"
                    , unitLimits = noLimits
                    , waves = [ { budget = 60, reserve = [], towers = [ { tile = newTowerTile, kind = Ballista, rank = Tower.RankOne } ] } ]
                }
           )
        |> change


setup : Level -> Game.Setup
setup waveLevel =
    { level = waveLevel
    , seed = seed
    , budget = 0
    , keepHp = Level.keepHp waveLevel
    , units = []
    , waiting = []
    , shots = []
    }


north : Lane
north =
    laneNamed "North"


laneNamed : String -> Lane
laneNamed name =
    Level.lanes Levels.twoRoads
        |> List.filter (\lane -> Lane.name lane == name)
        |> List.head
        |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


deployNamed : UnitKind -> String -> Game -> Game
deployNamed kind laneName =
    Game.deploy kind (laneNamed laneName)


started : Level -> List ( UnitKind, String ) -> Game
started waveLevel orders =
    List.foldl (\( kind, laneName ) game -> deployNamed kind laneName game) (Game.init waveLevel seed) orders
        |> Game.startAssault


{-| Buy footmen down South, the road more towers watch (Phase 11), until
nothing more is affordable.
-}
spendAll : Game -> Game
spendAll game =
    if Game.canAfford Footman game then
        spendAll (deployNamed Footman "South" game)

    else
        game


{-| Step until the game leaves wave 1's assault (at most 20 000 ticks).
-}
runToBreak : Game -> Game
runToBreak =
    stepWhile (\game -> Game.wave game == 1 && inAssault game)


runUntilOver : Game -> Game
runUntilOver =
    stepWhile
        (\game ->
            case Game.status game of
                Over _ ->
                    False

                _ ->
                    True
        )


runToClearField : Game -> Game
runToClearField =
    stepWhile (\game -> Game.status game == Assault Running)


stepWhile : (Game -> Bool) -> Game -> Game
stepWhile going =
    let
        go : Int -> Game -> Game
        go ticksLeft game =
            if ticksLeft <= 0 || not (going game) then
                game

            else
                go (ticksLeft - 1) (Game.steps 1 game)
    in
    go 20000


inAssault : Game -> Bool
inAssault game =
    case Game.status game of
        Assault _ ->
            True

        Planning ->
            False

        BetweenWaves ->
            False

        Over _ ->
            False
