module Game.HoldTest exposing (suite)

{-| Hold and Charge (Phase 12, part two). Units sent to an entry that holds
gather there instead of walking in; Charge sends the ones gathered in, in
the order they were sent, and the entry goes on holding whoever comes next.
Each entry has its own.
-}

import Expect
import Game exposing (Game, Outcome(..), Progress(..), Status(..))
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level
import Game.Levels as Levels
import Game.Tower exposing (Rank(..), TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Random
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Hold and Charge"
        [ Test.test "every entry starts open: nobody is mustered and orders wait to walk in" <|
            \_ ->
                planned [ ( Ram, north ) ]
                    |> summary
                    |> Expect.equal { queued = [ "Ram North" ], northHolds = False, southHolds = False, north = [], south = [] }
        , Test.test "while planning, an entry told to hold keeps its units, those already ordered too, in order; the other entry's march" <|
            \_ ->
                planned [ ( Ram, north ), ( Footman, south ), ( Footman, north ) ]
                    |> Game.hold north
                    |> Game.deploy Ram north
                    |> summary
                    |> Expect.equal { queued = [ "Footman South" ], northHolds = True, southHolds = False, north = [ "Ram North", "Footman North", "Ram North" ], south = [] }
        , Test.test "the assault starts without the mustered units, and they stay outside however long it runs" <|
            \_ ->
                planned [ ( Ram, north ), ( Footman, south ) ]
                    |> Game.hold north
                    |> Game.startAssault
                    |> Game.steps 60
                    |> (\game -> ( List.map (.lane >> Lane.name) (Game.units game), (summary game).north, (summary (Game.steps 3000 game)).north ))
                    |> Expect.equal ( [ "South" ], [ "Ram North" ], [ "Ram North" ] )
        , Test.test "Charge sends in the units mustered at that entry, in the order they were sent; the other entry's stay" <|
            \_ ->
                planned [ ( Ram, north ), ( Footman, north ), ( Footman, south ) ]
                    |> Game.hold north
                    |> Game.hold south
                    |> Game.startAssault
                    |> Game.charge north
                    |> Game.steps 1
                    |> (\game -> ( List.map .kind (Game.units game), summary game ))
                    |> Expect.equal
                        ( [ Ram ]
                        , { queued = [ "Footman North" ], northHolds = True, southHolds = True, north = [], south = [ "Footman South" ] }
                        )
        , Test.test "a charge joins the queue behind the units already walking in" <|
            \_ ->
                planned [ ( Ram, south ), ( Ram, south ) ]
                    |> Game.hold north
                    |> Game.deploy Footman north
                    |> Game.startAssault
                    |> Game.steps 1
                    |> Game.charge north
                    |> Game.marching
                    |> List.map describe
                    |> Expect.equal [ "Ram South", "Footman North" ]
        , Test.test "held units count against the level's limits, like any other unit bought" <|
            \_ ->
                Game.init Levels.killZone (Random.initialSeed 1)
                    |> Game.hold (Level.firstLane Levels.killZone)
                    |> Game.deploy Ram (Level.firstLane Levels.killZone)
                    |> Game.remaining Ram
                    |> Expect.equal (Level.unitLimit Ram Levels.killZone |> Maybe.map (\most -> most - 1))
        , Test.test "at a win, what the held units cost counts as budget left" <|
            \_ ->
                let
                    oneBlow : Level.Level -> Game
                    oneBlow level =
                        Game.assaultUnderWay
                            { level = level
                            , seed = Random.initialSeed 1
                            , budget = 100
                            , keepHp = 1
                            , units = [ { kind = Footman, lane = north, progress = Lane.length north, hp = 30 } ]
                            , waiting = []
                            , shots = []
                            }

                    won : Game
                    won =
                        oneBlow Levels.twoRoads |> Game.hold south |> Game.deploy Ram south |> Game.steps 1
                in
                ( Game.status won, Game.savings won )
                    |> Expect.equal ( Over Victory, 100 )
        , Test.test "after a charge the entry still holds: the next units gather while the charge walks in" <|
            \_ ->
                planned [ ( Ram, north ), ( Ram, north ) ]
                    |> Game.hold north
                    |> Game.startAssault
                    |> Game.charge north
                    |> Game.steps 1
                    |> Game.deploy Footman north
                    |> Game.steps 300
                    |> (\game -> ( List.map .kind (Game.units game), (summary game).north ))
                    |> Expect.equal ( [ Ram, Ram ], [ "Footman North" ] )
        , Test.test "Hold during the assault stops the units still outside, ahead of those already mustered" <|
            \_ ->
                planned [ ( Ram, north ), ( Ram, north ) ]
                    |> Game.hold north
                    |> Game.startAssault
                    |> Game.charge north
                    |> Game.steps 1
                    |> Game.deploy Footman north
                    |> Game.hold north
                    |> summary
                    |> .north
                    |> Expect.equal [ "Ram North", "Footman North" ]
        , Test.test "an entry told to stop holding lets everyone in, and whoever comes next" <|
            \_ ->
                planned [ ( Ram, north ) ]
                    |> Game.hold north
                    |> Game.open north
                    |> Game.deploy Footman north
                    |> summary
                    |> Expect.equal { queued = [ "Ram North", "Footman North" ], northHolds = False, southHolds = False, north = [], south = [] }
        , Test.test "Charge needs an assault under way and someone mustered there" <|
            \_ ->
                let
                    mustered : Game
                    mustered =
                        planned [ ( Ram, north ) ] |> Game.hold north
                in
                ( [ Game.canCharge north mustered
                  , Game.canCharge north (Game.startAssault mustered)
                  , Game.canCharge south (Game.startAssault mustered)
                  ]
                , Game.charge north mustered == mustered
                )
                    |> Expect.equal ( [ False, True, False ], True )
        , Test.test "a field with only mustered units left is stalled, not lost, even with no money: Charge gets it going" <|
            \_ ->
                let
                    broke : Game
                    broke =
                        planned (List.repeat 100 ( Footman, north ))
                            |> Game.hold north
                            |> Game.startAssault
                            |> Game.steps 600
                in
                ( ( Game.budget broke < 10, Game.status broke )
                , Game.steps 100 broke == broke
                , Game.status (Game.charge north broke)
                )
                    |> Expect.equal ( ( True, Assault Stalled ), True, Assault Running )
        , Test.test "before the last wave, mustered units keep the wave going until they charge or are taken back" <|
            \_ ->
                Fixtures.build twoWaves <|
                    \level ->
                        let
                            waitingAtTheGate : Game
                            waitingAtTheGate =
                                Game.init level (Random.initialSeed 1)
                                    |> Game.deploy Footman north
                                    |> Game.hold north
                                    |> Game.startAssault
                                    |> Game.steps 300
                        in
                        ( ( Game.wave waitingAtTheGate, Game.status waitingAtTheGate )
                        , waitingAtTheGate
                            |> Game.takeBack 0 { kind = Footman, lane = north }
                            |> (\game -> ( Game.status game, Game.status (Game.steps 1 game) ))
                        )
                            |> Expect.equal ( ( 1, Assault Stalled ), ( Assault Running, BetweenWaves ) )
        , Test.test "when the last unit on the field is gone, a wave doesn't end while others are held" <|
            \_ ->
                Fixtures.build twoWaves <|
                    \level ->
                        Game.init level (Random.initialSeed 1)
                            |> Game.hold north
                            |> Game.deploy Footman north
                            |> Game.deploy Footman south
                            |> Game.startAssault
                            |> Game.steps 3000
                            |> (\game -> ( List.length (Game.units game), Game.status game, (summary game).north ))
                            |> Expect.equal ( 0, Assault Stalled, [ "Footman North" ] )
        , Test.test "an entry holds from one wave to the next" <|
            \_ ->
                Fixtures.build twoWaves <|
                    \level ->
                        Game.init level (Random.initialSeed 1)
                            |> Game.hold north
                            |> Game.startAssault
                            |> Game.steps 1
                            |> Game.deploy Footman north
                            |> (\game -> ( Game.status game, (summary game).north ))
                            |> Expect.equal ( BetweenWaves, [ "Footman North" ] )
        , Test.test "a mustered unit can be taken back: its place comes after those walking in, and its cost returns" <|
            \_ ->
                let
                    ordered : Game
                    ordered =
                        planned [ ( Ram, north ), ( Footman, south ) ] |> Game.hold north

                    after : Game
                    after =
                        Game.takeBack 1 { kind = Ram, lane = north } ordered
                in
                ( List.map .kind (Game.waiting ordered)
                , Game.budget after - Game.budget ordered
                , summary after
                )
                    |> Expect.equal
                        ( [ Footman, Ram ]
                        , (Unit.stats Ram).cost
                        , { queued = [ "Footman South" ], northHolds = True, southHolds = False, north = [], south = [] }
                        )
        , Test.test "a fresh game (Restart) starts with every entry open" <|
            \_ ->
                planned [ ( Ram, north ) ]
                    |> Game.hold north
                    |> Game.restart
                    |> summary
                    |> Expect.equal { queued = [], northHolds = False, southHolds = False, north = [], south = [] }
        , Test.test "once the game is over, nothing holds, opens or charges" <|
            \_ ->
                let
                    over : Game
                    over =
                        Game.assaultUnderWay
                            { level = Levels.twoRoads
                            , seed = Random.initialSeed 1
                            , budget = 0
                            , keepHp = 1
                            , units = [ { kind = Footman, lane = north, progress = Lane.length north, hp = 30 } ]
                            , waiting = [ { kind = Footman, lane = south } ]
                            , shots = []
                            }
                            |> Game.steps 1
                in
                ( Game.status over, List.map (\change -> change over == over) [ Game.hold south, Game.open south, Game.charge south ] )
                    |> Expect.equal ( Over Victory, [ True, True, True ] )
        , Test.test "a lane that isn't the level's can't hold" <|
            \_ ->
                let
                    game : Game
                    game =
                        Game.init Levels.approach (Random.initialSeed 1)
                in
                (Game.hold south game == game)
                    |> Expect.equal True
        ]



-- HELPERS


{-| What waits where: the orders walking in, which entries hold, and who is
mustered at each.
-}
summary : Game -> { queued : List String, northHolds : Bool, southHolds : Bool, north : List String, south : List String }
summary game =
    { queued = List.map describe (Game.marching game)
    , northHolds = Game.isHolding north game
    , southHolds = Game.isHolding south game
    , north = List.map describe (Game.mustered north game)
    , south = List.map describe (Game.mustered south game)
    }


describe : { a | kind : UnitKind, lane : Lane } -> String
describe order =
    (Unit.stats order.kind).name ++ " " ++ Lane.name order.lane


planned : List ( UnitKind, Lane ) -> Game
planned orders =
    List.foldl (\( kind, lane ) -> Game.deploy kind lane) (Game.init Levels.twoRoads (Random.initialSeed 1)) orders


twoWaves : Level.Definition
twoWaves =
    let
        base : Level.Definition
        base =
            Level.definition Levels.twoRoads
    in
    { base | name = "Two waves", waves = [ { budget = 60, reserve = [], towers = [ { tile = { column = 1, row = 4 }, kind = Archer, rank = RankOne } ] } ] }


north : Lane
north =
    Level.firstLane Levels.twoRoads


south : Lane
south =
    Level.lanes Levels.twoRoads
        |> List.filter (\lane -> Lane.name lane == "South")
        |> List.head
        |> Maybe.withDefault north
