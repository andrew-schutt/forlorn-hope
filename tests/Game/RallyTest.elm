module Game.RallyTest exposing (suite)

{-| Rally, the commander's first ability (Phase 10): during an assault, on
a level that offers it, the player pays its cost and picks a tile; every
unit within its radius of the tile's center walks faster for a while.
Then it can't be used again until its cooldown has passed.
-}

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Game, UnitSetup)
import Game.Battle as Battle exposing (Hurry(..))
import Game.Board exposing (Tile)
import Game.Clock as Clock
import Game.Command as Command exposing (Command(..), Effect(..))
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Unit as Unit exposing (UnitKind(..))
import Length exposing (Length)
import Random
import Speed
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "rally"
        [ Test.test "the test levels offer rally and every unit, and have no towers; the plain copy offers no commands" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        Fixtures.build plainLevelDefinition <|
                            \plainLevel ->
                                [ rallyLevel, plainLevel ]
                                    |> List.map (\level -> ( Level.commands level, Level.units level, Level.towers level ))
                                    |> Expect.equal [ ( [ Rally ], Unit.all, [] ), ( [], Unit.all, [] ) ]
        , Test.test "a rallied footman walks its step and half again each tick" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        battle rallyLevel [ footmanAt 2 ]
                            |> Game.command Rally { column = 2, row = 7 }
                            |> walkedIn 1
                            |> Expect.equal [ about (1.5 * metersPerTick Footman) ]
        , Test.test "the rally lasts its duration exactly, then the unit walks at its usual speed" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            rallied : Game
                            rallied =
                                battle rallyLevel [ footmanAt 0.5 ]
                                    |> Game.command Rally { column = 0, row = 7 }
                        in
                        ( walkedIn duration rallied
                        , rallied |> Game.steps duration |> walkedIn 1
                        )
                            |> Expect.equal
                                ( [ about (toFloat duration * 1.5 * metersPerTick Footman) ]
                                , [ about (metersPerTick Footman) ]
                                )
        , Test.test "units within 2.5 m of the tile's center are rallied, on any lane; units further away are not" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        battle rallyLevel [ footmanAt 0, footmanAt 4.4, footmanAt 4.6, { kind = Footman, lane = south, progress = Length.meters 2, hp = 30 } ]
                            |> Game.command Rally { column = 2, row = 7 }
                            |> Game.units
                            |> List.map (\unit -> unit.hurry /= NotHurried)
                            |> Expect.equal [ True, True, False, False ]
        , Test.test "the rally reaches a unit on another lane if it is near the tile" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        -- (1, 2) is 1 m from the South footman at (1, 1), and
                        -- 5 m from the North one at (1, 7).
                        battle rallyLevel [ footmanAt 1, { kind = Footman, lane = south, progress = Length.meters 1, hp = 30 } ]
                            |> Game.command Rally { column = 1, row = 2 }
                            |> Game.units
                            |> List.map (\unit -> unit.hurry /= NotHurried)
                            |> Expect.equal [ False, True ]
        , Test.test "it costs 15 from the budget" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        battle rallyLevel [ footmanAt 2 ]
                            |> Game.command Rally { column = 2, row = 7 }
                            |> Game.budget
                            |> Expect.equal (Level.budget rallyLevel - 15)
        , Test.test "it costs the same with nobody in reach" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        battle rallyLevel [ footmanAt 2 ]
                            |> Game.command Rally { column = 12, row = 4 }
                            |> Game.budget
                            |> Expect.equal (Level.budget rallyLevel - 15)
        , Test.test "after a rally it waits out its cooldown: refused for 299 ticks, ready at 300" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            used : Game
                            used =
                                battle rallyLevel [ footmanAt 0.2 ]
                                    |> Game.command Rally { column = 0, row = 7 }
                        in
                        ( ( Game.canCommand Rally used, Game.canCommand Rally (Game.steps 299 used), Game.canCommand Rally (Game.steps 300 used) )
                        , ( Game.steps 299 used |> Game.command Rally { column = 5, row = 7 } |> Game.budget
                          , Game.steps 300 used |> Game.command Rally { column = 5, row = 7 } |> Game.budget
                          )
                        )
                            |> Expect.equal
                                ( ( False, False, True )
                                , ( Level.budget rallyLevel - 15, Level.budget rallyLevel - 30 )
                                )
        , Test.test "the cooldown left counts down from 300 ticks, and is zero when ready" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            fresh : Game
                            fresh =
                                battle rallyLevel [ footmanAt 2 ]
                        in
                        [ fresh, Game.command Rally { column = 2, row = 7 } fresh, Game.command Rally { column = 2, row = 7 } fresh |> Game.steps 100 ]
                            |> List.map (Game.commandCooldown Rally >> Ticks.toInt)
                            |> Expect.equal [ 0, 300, 200 ]
        , Test.test "a rally is a moment, not a place: a unit that walks into the area afterwards isn't hurried" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        battle rallyLevel [ footmanAt 2, footmanAt 0 ]
                            |> Game.command Rally { column = 3, row = 7 }
                            |> Game.steps 60
                            |> Game.units
                            |> List.map .hurry
                            |> Expect.equal [ Hurried { fasterPercent = 50, ticksLeft = Ticks.fromInt (duration - 60) }, NotHurried ]
        , Test.test "on tar a rallied unit walks half of its rallied step" <|
            \_ ->
                Fixtures.build tarLevelDefinition <|
                    \tarLevel ->
                        battle tarLevel [ footmanAt 2 ]
                            |> Game.command Rally { column = 2, row = 7 }
                            |> walkedIn 1
                            |> Expect.equal [ about (0.75 * metersPerTick Footman) ]
        , Test.test "a rallied unit still stops at a gate" <|
            \_ ->
                Fixtures.build gateLevelDefinition <|
                    \gateLevel ->
                        battle gateLevel [ footmanAt 2 ]
                            |> Game.command Rally { column = 2, row = 7 }
                            |> Game.steps 60
                            |> Game.units
                            |> List.map (\unit -> ( Just unit.progress, unit.action == Battle.Walking ))
                            |> Expect.equal [ ( Lane.gateStop north { column = 4, row = 7 }, False ) ]
        , Test.test "nothing happens on a level that doesn't offer rally" <|
            \_ ->
                Fixtures.build plainLevelDefinition <|
                    \plainLevel ->
                        let
                            fresh : Game
                            fresh =
                                battle plainLevel [ footmanAt 2 ]
                        in
                        ( Game.canCommand Rally fresh, Game.command Rally { column = 2, row = 7 } fresh == fresh )
                            |> Expect.equal ( False, True )
        , Test.test "nothing happens without the money for it" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            poor : Game
                            poor =
                                Game.assaultUnderWay
                                    { level = rallyLevel, seed = Random.initialSeed 1, budget = 14, keepHp = 100, units = [ footmanAt 2 ], waiting = [], shots = [] }
                        in
                        ( Game.canCommand Rally poor, Game.command Rally { column = 2, row = 7 } poor == poor )
                            |> Expect.equal ( False, True )
        , Test.test "nothing happens with no units on the field, even with units still waiting to enter (the Phase 10 player review paid 15 to rally an empty field)" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        [ []
                        , [ { kind = Footman, lane = north } ]
                        ]
                            |> List.map
                                (\waiting ->
                                    let
                                        empty : Game
                                        empty =
                                            Game.assaultUnderWay
                                                { level = rallyLevel, seed = Random.initialSeed 1, budget = 100, keepHp = 100, units = [], waiting = waiting, shots = [] }
                                    in
                                    ( Game.canCommand Rally empty, Game.command Rally { column = 2, row = 7 } empty == empty )
                                )
                            |> Expect.equal [ ( False, True ), ( False, True ) ]
        , Test.test "while the assault is stalled, time stands still: its cooldown and everything else wait for the player (Phase 10 seed review)" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            -- Rallied as it walks into the keep, so the next
                            -- tick leaves the field empty with money left.
                            stalled : Game
                            stalled =
                                Game.assaultUnderWay
                                    { level = rallyLevel, seed = Random.initialSeed 1, budget = 100, keepHp = 100, units = [ footmanAt (Length.inMeters (Lane.length north) - 0.01) ], waiting = [], shots = [] }
                                    |> Game.command Rally { column = 2, row = 7 }
                                    |> Game.steps 1
                        in
                        ( ( Game.status stalled, Ticks.toInt (Game.commandCooldown Rally stalled) )
                        , Game.steps 500 stalled == stalled
                        )
                            |> Expect.equal ( ( Game.Assault Game.Stalled, 299 ), True )
        , Test.test "nothing happens while planning, between waves, or once the game is over" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        Fixtures.build waveLevelDefinition <|
                            \waveLevel ->
                                let
                                    planning : Game
                                    planning =
                                        Game.init rallyLevel (Random.initialSeed 1) |> Game.deploy Footman north

                                    betweenWaves : Game
                                    betweenWaves =
                                        Game.init waveLevel (Random.initialSeed 1) |> Game.startAssault |> Game.steps 1

                                    over : Game
                                    over =
                                        Game.assaultUnderWay
                                            { level = rallyLevel, seed = Random.initialSeed 1, budget = 100, keepHp = 1, units = [ footmanAt (Length.inMeters (Lane.length north)) ], waiting = [], shots = [] }
                                            |> Game.steps 1
                                in
                                [ planning, betweenWaves, over ]
                                    |> List.map (\game -> ( Game.status game, Game.canCommand Rally game, Game.command Rally { column = 2, row = 7 } game == game ))
                                    |> Expect.equal
                                        [ ( Game.Planning, False, True )
                                        , ( Game.BetweenWaves, False, True )
                                        , ( Game.Over Game.Victory, False, True )
                                        ]
        , Test.fuzz rallyFuzzer "rallying anywhere, at any time, never moves a unit back, never stops one while the assault goes on, and never rallies longer than the duration" <|
            \( fieldUnits, ( tile, waitFirst ) ) ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            before : Game
                            before =
                                battle rallyLevel fieldUnits |> Game.steps waitFirst

                            rallied : Game
                            rallied =
                                Game.command Rally tile before

                            after : Game
                            after =
                                Game.steps 1 rallied
                        in
                        ( Game.units rallied |> List.filter (\unit -> not (hurryWithin unit.hurry)) |> List.map .id
                        , (if Game.status after == Game.Over Game.Victory then
                            -- The game ended this tick, and the field froze.
                            []

                           else
                            Game.units before
                          )
                            |> List.filterMap
                                (\unit ->
                                    Game.units after
                                        |> List.filter (\later -> later.id == unit.id)
                                        |> List.head
                                        |> Maybe.andThen
                                            (\later ->
                                                if Length.inMeters later.progress > Length.inMeters unit.progress || (later.action /= Battle.Walking) || Length.inMeters later.progress >= Length.inMeters (Lane.length north) then
                                                    Nothing

                                                else
                                                    Just later.id
                                            )
                                )
                        )
                            |> Expect.equal ( [], [] )
        ]



-- HELPERS


rally : { radius : Length, fasterPercent : Int, durationTicks : Ticks.Ticks }
rally =
    case (Command.stats Rally).effect of
        Hasten hasten ->
            hasten


duration : Int
duration =
    Ticks.toInt rally.durationTicks


hurryWithin : Hurry -> Bool
hurryWithin hurry =
    case hurry of
        NotHurried ->
            True

        Hurried { fasterPercent, ticksLeft } ->
            fasterPercent == rally.fasterPercent && Ticks.toInt ticksLeft >= 1 && Ticks.toInt ticksLeft <= duration


{-| Two Roads with no towers, offering every unit and rally.
-}
rallyLevelDefinition : Level.Definition
rallyLevelDefinition =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | name = "Rally Roads", towers = [], units = Unit.all, commands = [ Rally ] })


plainLevelDefinition : Level.Definition
plainLevelDefinition =
    rallyLevelDefinition |> (\definition -> { definition | name = "Plain Roads", commands = [] })


tarLevelDefinition : Level.Definition
tarLevelDefinition =
    rallyLevelDefinition |> (\definition -> { definition | name = "Tar Roads", tarPits = [ { column = 2, row = 7 } ] })


{-| A gate 1 m ahead of a footman at 2 m on North.
-}
gateLevelDefinition : Level.Definition
gateLevelDefinition =
    rallyLevelDefinition |> (\definition -> { definition | name = "Gate Roads", gates = [ { tile = { column = 4, row = 7 }, hp = 500 } ] })


waveLevelDefinition : Level.Definition
waveLevelDefinition =
    rallyLevelDefinition |> (\definition -> { definition | name = "Wave Roads", waves = [ { budget = 50, reserve = [], towers = [] } ] })


battle : Level -> List UnitSetup -> Game
battle level fieldUnits =
    Game.assaultUnderWay
        { level = level
        , seed = Random.initialSeed 42
        , budget = Level.budget level
        , keepHp = 100
        , units = fieldUnits
        , waiting = []
        , shots = []
        }


north : Lane
north =
    laneNamed "North"


south : Lane
south =
    laneNamed "South"


laneNamed : String -> Lane
laneNamed name =
    Level.lanes Levels.twoRoads
        |> List.filter (\lane -> Lane.name lane == name)
        |> List.head
        |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


footmanAt : Float -> UnitSetup
footmanAt meters =
    { kind = Footman, lane = north, progress = Length.meters meters, hp = (Unit.stats Footman).maxHp }


metersPerTick : UnitKind -> Float
metersPerTick kind =
    Speed.inMetersPerSecond (Unit.stats kind).speed * Clock.tickMs / 1000


{-| How far each unit walks in so many ticks, rounded to a micrometre.
-}
walkedIn : Int -> Game -> List Float
walkedIn ticks game =
    let
        later : Game
        later =
            Game.steps ticks game
    in
    Game.units game
        |> List.filterMap
            (\unit ->
                Game.units later
                    |> List.filter (\after -> after.id == unit.id)
                    |> List.head
                    |> Maybe.map (\after -> about (Length.inMeters after.progress - Length.inMeters unit.progress))
            )


about : Float -> Float
about meters =
    toFloat (round (meters * 1.0e6)) / 1.0e6


{-| Up to six units of any kind anywhere on either lane short of the keep,
a tile anywhere on the board (or just off it), and up to 400 ticks to wait
before rallying.
-}
rallyFuzzer : Fuzzer ( List UnitSetup, ( Tile, Int ) )
rallyFuzzer =
    Fuzz.pair
        (Fuzz.listOfLengthBetween 1
            6
            (Fuzz.map3 (\kind lane meters -> { kind = kind, lane = lane, progress = Length.meters meters, hp = (Unit.stats kind).maxHp })
                (Fuzz.oneOfValues Unit.all)
                (Fuzz.oneOfValues [ north, south ])
                (Fuzz.floatRange 0 (Length.inMeters (Lane.length north) - 0.5))
            )
        )
        (Fuzz.pair (Fuzz.map2 Tile (Fuzz.intRange -1 15) (Fuzz.intRange -1 9)) (Fuzz.intRange 0 400))
