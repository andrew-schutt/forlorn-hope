module Game.TarPitTest exposing (suite)

{-| The tar pit: a level feature on a lane tile, like a gate, that nothing
can destroy. A unit standing on it at the start of a tick walks half its
usual step that tick. It does no damage. Slowing never makes a unit walk
backwards or stop for good.
-}

import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Game, UnitSetup)
import Game.Battle as Battle
import Game.Board exposing (Tile)
import Game.Clock as Clock
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Speed
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "the tar pit"
        [ Test.test "the test levels have their tar pits and no towers, and offer every unit" <|
            \_ ->
                Fixtures.build onePitDefinition <|
                    \onePit ->
                        Fixtures.build allTarDefinition <|
                            \allTar ->
                                [ onePit, allTar ]
                                    |> List.map (\level -> ( Level.units level, List.length (Level.tarPits level), Level.towers level ))
                                    |> Expect.equal [ ( Unit.all, 1, [] ), ( Unit.all, List.length (Lane.tiles north), [] ) ]
        , Test.describe "which tile a unit stands on (tile k's center is k meters along the lane)"
            [ Test.test "the spawn tile at the start" <|
                \_ -> Lane.tileAt north (Length.meters 0) |> Expect.equal (Just { column = 0, row = 7 })
            , Test.test "the tile whose center is nearest, up to half a meter before it" <|
                \_ -> Lane.tileAt north (Length.meters 3.5) |> Expect.equal (Just { column = 4, row = 7 })
            , Test.test "the tile before, just short of half a meter" <|
                \_ -> Lane.tileAt north (Length.meters 3.49) |> Expect.equal (Just { column = 3, row = 7 })
            , Test.test "round the first corner, 9 m along: (8, 6)" <|
                \_ -> Lane.tileAt north (Length.meters 9) |> Expect.equal (Just { column = 8, row = 6 })
            , Test.test "the last tile at the lane's end" <|
                \_ -> Lane.tileAt north (Lane.length north) |> Expect.equal (List.head (List.reverse (Lane.tiles north)))
            ]
        , Test.test "a unit on a tar pit walks half its usual step in a tick" <|
            \_ ->
                Fixtures.build onePitDefinition <|
                    \onePit ->
                        walkedIn 1 onePit Footman 3.6
                            |> expectAbout (metersPerTick Footman / 2)
        , Test.test "a unit off the tar pit walks its usual step" <|
            \_ ->
                Fixtures.build onePitDefinition <|
                    \onePit ->
                        walkedIn 1 onePit Footman 2
                            |> expectAbout (metersPerTick Footman)
        , Test.test "where it stands at the start of the tick decides: a unit just short of the pit walks a full step into it" <|
            \_ ->
                Fixtures.build onePitDefinition <|
                    \onePit ->
                        walkedIn 1 onePit Footman 3.49
                            |> expectAbout (metersPerTick Footman)
        , Test.test "crossing the one-tile pit takes about twice as long as crossing open road" <|
            \_ ->
                Fixtures.build onePitDefinition <|
                    \onePit ->
                        -- A footman walks 1 m in 37.5 ticks on open road; 75 on tar.
                        Fixtures.build (Level.keepTowers (always False) Levels.twoRoads |> offerAll) <|
                            \openRoad ->
                                ( walkedIn 75 onePit Footman 3.5, walkedIn 37 openRoad Footman 3.5 )
                                    |> Tuple.mapBoth (\m -> round (m * 100)) (\m -> round (m * 100))
                                    |> Expect.equal ( 100, 99 )
        , Test.test "it does no damage" <|
            \_ ->
                Fixtures.build onePitDefinition <|
                    \onePit ->
                        duel onePit [ at Footman 3.6 ]
                            |> Game.steps 60
                            |> Game.units
                            |> List.map (.hp >> Hp.left)
                            |> Expect.equal [ (Unit.stats Footman).maxHp ]
        , Test.test "units never stop on it: every kind, walking a lane that is tar from end to end, reaches the keep within twice its usual time" <|
            \_ ->
                Fixtures.build allTarDefinition <|
                    \allTar ->
                        Unit.all
                            |> List.filter
                                (\kind ->
                                    let
                                        usualTicks : Int
                                        usualTicks =
                                            ceiling (Length.inMeters (Lane.length north) / metersPerTick kind)
                                    in
                                    duel allTar [ at kind 0 ]
                                        |> Game.steps (2 * usualTicks + 2)
                                        |> Game.units
                                        |> List.isEmpty
                                        |> not
                                )
                            |> Expect.equal []
        , Test.fuzz unitsFuzzer "on a lane that is tar from end to end, every unit walks exactly half its usual step each tick, never backwards and never standing still, until the keep" <|
            \fieldUnits ->
                Fixtures.build allTarDefinition <|
                    \allTar ->
                        let
                            before : Game
                            before =
                                duel allTar fieldUnits

                            after : Game
                            after =
                                Game.steps 1 before

                            expected : Battle.Unit -> Float
                            expected unit =
                                min (Length.inMeters (Lane.length north)) (Length.inMeters unit.progress + metersPerTick unit.kind / 2)
                        in
                        Game.units before
                            |> List.filterMap
                                (\unit ->
                                    Game.units after
                                        |> List.filter (\later -> later.id == unit.id)
                                        |> List.head
                                        |> Maybe.map (\later -> abs (Length.inMeters later.progress - expected unit) > 1.0e-9 || Length.inMeters later.progress <= Length.inMeters unit.progress)
                                )
                            |> List.filter identity
                            |> Expect.equal []
        ]



-- HELPERS


offerAll : Level -> Level.Definition
offerAll level =
    Level.definition level
        |> (\definition -> { definition | units = Unit.all })


{-| Two Roads without towers, every unit on offer, and one tar pit on the
North lane's fifth tile, (4, 7): from 3.5 m to 4.5 m along it.
-}
onePitDefinition : Level.Definition
onePitDefinition =
    withTarPits [ { column = 4, row = 7 } ]


{-| Two Roads without towers, every unit on offer, and a tar pit on every
tile of the North lane.
-}
allTarDefinition : Level.Definition
allTarDefinition =
    withTarPits (Lane.tiles north)


withTarPits : List Tile -> Level.Definition
withTarPits tiles =
    Level.keepTowers (always False) Levels.twoRoads
        |> Level.definition
        |> (\definition -> { definition | units = Unit.all, tarPits = tiles })


duel : Level -> List UnitSetup -> Game
duel level fieldUnits =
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
    Level.lanes Levels.twoRoads |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


at : UnitKind -> Float -> UnitSetup
at kind meters =
    { kind = kind, lane = north, progress = Length.meters meters, hp = (Unit.stats kind).maxHp }


metersPerTick : UnitKind -> Float
metersPerTick kind =
    Speed.inMetersPerSecond (Unit.stats kind).speed * Clock.tickMs / 1000


{-| How far one unit, alone on the field, walks in so many ticks.
-}
walkedIn : Int -> Level -> UnitKind -> Float -> Float
walkedIn ticks level kind meters =
    duel level [ at kind meters ]
        |> Game.steps ticks
        |> Game.units
        |> List.head
        |> Maybe.map (\unit -> Length.inMeters unit.progress - meters)
        |> Maybe.withDefault -1


expectAbout : Float -> Float -> Expect.Expectation
expectAbout expected actual =
    actual |> Expect.within (Expect.Absolute 1.0e-9) expected


{-| Up to six units of any kind anywhere on the North lane, short of the
keep.
-}
unitsFuzzer : Fuzzer (List UnitSetup)
unitsFuzzer =
    Fuzz.listOfLengthBetween 1
        6
        (Fuzz.map2 at
            (Fuzz.oneOfValues Unit.all)
            (Fuzz.floatRange 0 (Length.inMeters (Lane.length north) - 0.5))
        )
