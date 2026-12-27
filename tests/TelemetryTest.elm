module TelemetryTest exposing (suite)

import Browser.Events exposing (Visibility(..))
import Expect
import Game
import Game.Clock as Clock
import Game.Command exposing (Command(..))
import Game.Lane as Lane
import Game.Level as Level
import Game.Levels as Levels
import Game.Unit exposing (UnitKind(..))
import Json.Encode as Encode
import Length
import LevelInPlay
import LevelSelect exposing (Msg(..))
import Main exposing (Msg(..), Screen(..))
import Quantity
import Random
import Session exposing (Msg(..))
import Support.Fixtures as Fixtures exposing (first, second, threeLevels)
import Telemetry exposing (Prop(..))
import Test exposing (Test)


suite : Test
suite =
    Test.describe "what the game tells Rastro about the player (Main.telemetry)"
        [ choosingLevels
        , playingALevel
        , howALevelEnds
        , rally
        , quiet
        , progress
        , encoding
        ]


choosingLevels : Test
choosingLevels =
    Test.describe "choosing a level"
        [ Test.test "choosing an open level from the list starts it" <|
            \_ ->
                campaign
                    |> sent (ChooseLevel first)
                    |> Expect.equal [ event "level.started" [ ( "level", Text "First" ), ( "from", Text "list" ) ] ]
        , Test.test "choosing a locked level sends nothing, since nothing started" <|
            \_ ->
                campaign
                    |> sent (ChooseLevel second)
                    |> Expect.equal []
        , Test.test "Next level after a victory starts the next level, from \"next\"" <|
            \_ ->
                campaign
                    |> updates [ ChooseLevel first ]
                    |> withGame (nearlyWon first)
                    |> updates [ FrameElapsed 50 ]
                    |> sent (ChooseLevel second)
                    |> Expect.equal [ event "level.started" [ ( "level", Text "Second" ), ( "from", Text "next" ) ] ]
        ]


playingALevel : Test
playingALevel =
    Test.describe "playing a level"
        [ Test.test "selecting a unit names it" <|
            \_ ->
                twoRoads
                    |> sent (OnLevel (SelectUnitType Ram))
                    |> Expect.equal [ event "unit.selected" [ ( "level", Text "Two Roads" ), ( "unit", Text "Ram" ) ] ]
        , Test.test "ordering a unit names the unit and the lane, and that it was paid for" <|
            \_ ->
                twoRoads
                    |> sent (OnLevel (DeployToLane north))
                    |> Expect.equal [ event "unit.ordered" (inTwoRoads [ ( "unit", Text "Footman" ), ( "lane", Text (Lane.name north) ), ( "accepted", Flag True ) ]) ]
        , Test.test "an order the player can't afford is still sent, as not accepted" <|
            \_ ->
                Fixtures.build poorDefinition <|
                    \poor ->
                        playing poor
                            |> sent (OnLevel (DeployToLane north))
                            |> Expect.equal [ event "unit.ordered" [ ( "level", Text "Poor Roads" ), ( "unit", Text "Footman" ), ( "lane", Text (Lane.name north) ), ( "accepted", Flag False ) ] ]
        , Test.test "taking back an order names it" <|
            \_ ->
                twoRoads
                    |> updates [ OnLevel (DeployToLane north) ]
                    |> sent (OnLevel (TakeBackOrder 0 { kind = Footman, lane = north }))
                    |> Expect.equal [ event "order.taken_back" (inTwoRoads [ ( "unit", Text "Footman" ), ( "lane", Text (Lane.name north) ) ]) ]
        , Test.test "starting the assault says which wave" <|
            \_ ->
                twoRoads
                    |> updates [ OnLevel (DeployToLane north) ]
                    |> sent (OnLevel StartAssault)
                    |> Expect.equal [ event "assault.started" (inTwoRoads [ ( "wave", Whole 1 ) ]) ]
        , Test.test "pausing and resuming during the assault, and changing speed, are sent" <|
            \_ ->
                underWay
                    |> sentAll [ OnLevel PauseGame, OnLevel ResumeGame, OnLevel (ChangeSpeed Clock.Double) ]
                    |> Expect.equal
                        [ event "game.paused" (inTwoRoads [ ( "wave", Whole 1 ) ])
                        , event "game.resumed" (inTwoRoads [ ( "wave", Whole 1 ) ])
                        , event "game.speed_changed" (inTwoRoads [ ( "speed", Text "double" ) ])
                        ]
        , Test.test "pause and speed while planning do nothing, so they send nothing" <|
            \_ ->
                twoRoads
                    |> sentAll [ OnLevel PauseGame, OnLevel ResumeGame, OnLevel (ChangeSpeed Clock.Double) ]
                    |> Expect.equal []
        , Test.test "leaving a level says how far the player got" <|
            \_ ->
                underWay
                    |> sent ReturnToLevelSelect
                    |> Expect.equal [ event "level.left" (inTwoRoads [ ( "stage", Text "assault" ), ( "wave", Whole 1 ) ]) ]
        , Test.test "restarting a level says how far the player got" <|
            \_ ->
                twoRoads
                    |> sent (OnLevel RestartGame)
                    |> Expect.equal [ event "level.restarted" (inTwoRoads [ ( "stage", Text "planning" ), ( "wave", Whole 1 ) ]) ]
        ]


howALevelEnds : Test
howALevelEnds =
    Test.describe "how a level ends, found by comparing the game before and after a message"
        [ Test.test "the frame that wins the level sends level.won, once" <|
            \_ ->
                twoRoads
                    |> withGame (nearlyWon Levels.twoRoads)
                    |> sentAll [ FrameElapsed 50, FrameElapsed 50 ]
                    |> Expect.equal [ event "level.won" (inTwoRoads [ ( "wave", Whole 1 ), ( "budget_left", Whole 0 ), ( "survivors", Whole 1 ) ]) ]
        , Test.test "the frame that loses the level sends level.lost" <|
            \_ ->
                twoRoads
                    |> withGame (always defeatedOnNextTick)
                    |> sent (FrameElapsed 50)
                    |> Expect.equal [ event "level.lost" (inTwoRoads [ ( "wave", Whole 1 ) ]) ]
        , Test.test "leaving after a win says the level was won" <|
            \_ ->
                twoRoads
                    |> withGame (nearlyWon Levels.twoRoads)
                    |> updates [ FrameElapsed 50 ]
                    |> sent ReturnToLevelSelect
                    |> Expect.equal [ event "level.left" (inTwoRoads [ ( "stage", Text "won" ), ( "wave", Whole 1 ) ]) ]
        ]


rally : Test
rally =
    Test.test "aiming rally and using it on a tile names the command and the tile" <|
        \_ ->
            Fixtures.build rallyDefinition <|
                \rallyRoads ->
                    playing rallyRoads
                        |> updates [ OnLevel (DeployToLane north), OnLevel StartAssault, FrameElapsed 50 ]
                        |> sentAll [ OnLevel (AimCommand Rally), OnLevel (UseCommandAt Rally { column = 4, row = 3 }) ]
                        |> Expect.equal
                            [ event "command.aimed" [ ( "level", Text "Rally Roads" ), ( "command", Text "Rally" ) ]
                            , event "command.used" [ ( "level", Text "Rally Roads" ), ( "command", Text "Rally" ), ( "column", Whole 4 ), ( "row", Whole 3 ), ( "accepted", Flag True ) ]
                            ]


quiet : Test
quiet =
    Test.test "frames, pointing, resizing, the tab and the frame-time readout send nothing" <|
        \_ ->
            underWay
                |> sentAll [ FrameElapsed 50, OnLevel (PointAtTile (Just { column = 1, row = 1 })), OnLevel (PointAtTile Nothing), WindowResized 1400 900, OnLevel (TabVisibilityChanged Hidden), OnLevel (TabVisibilityChanged Visible), ToggleFrameTimeReadout ]
                |> Expect.equal []


progress : Test
progress =
    Test.describe "resetting progress, on the list of levels"
        [ Test.test "asking, confirming and keeping are each sent" <|
            \_ ->
                campaign
                    |> updates [ ChooseLevel first ]
                    |> withGame (nearlyWon first)
                    |> updates [ FrameElapsed 50, ReturnToLevelSelect ]
                    |> sentAll [ OnList AskToResetProgress, OnList KeepProgress, OnList AskToResetProgress, OnList ResetProgress ]
                    |> Expect.equal
                        [ event "progress.reset_asked" []
                        , event "progress.kept" []
                        , event "progress.reset_asked" []
                        , event "progress.reset" [ ( "levels_forgotten", Whole 1 ) ]
                        ]
        , Test.test "with nothing won there is nothing to reset, so nothing is sent" <|
            \_ ->
                campaign
                    |> sentAll [ OnList AskToResetProgress, OnList ResetProgress, OnList KeepProgress ]
                    |> Expect.equal []
        ]


encoding : Test
encoding =
    Test.test "an event goes to main.js as { name, props }, the shape rastro-elm reads" <|
        \_ ->
            event "unit.ordered" [ ( "unit", Text "Ram" ), ( "lane", Whole 2 ), ( "accepted", Flag False ) ]
                |> Telemetry.encode
                |> Encode.encode 0
                |> Expect.equal """{"name":"unit.ordered","props":{"unit":"Ram","lane":2,"accepted":false}}"""



-- HELPERS


event : String -> List ( String, Prop ) -> Telemetry.Event
event name props =
    { name = name, props = props }


inTwoRoads : List ( String, Prop ) -> List ( String, Prop )
inTwoRoads props =
    ( "level", Text "Two Roads" ) :: props


{-| What one message sends, given the model it arrives at.
-}
sent : Main.Msg -> Main.Model -> List Telemetry.Event
sent msg model =
    Main.telemetry msg model (Main.update msg model |> Tuple.first)


{-| What a run of messages sends, in order.
-}
sentAll : List Main.Msg -> Main.Model -> List Telemetry.Event
sentAll msgs model =
    List.foldl
        (\msg ( current, events ) ->
            ( Main.update msg current |> Tuple.first, events ++ sent msg current )
        )
        ( model, [] )
        msgs
        |> Tuple.second


updates : List Main.Msg -> Main.Model -> Main.Model
updates msgs model =
    List.foldl (\msg current -> Main.update msg current |> Tuple.first) model msgs


withGame : (Game.Game -> Game.Game) -> Main.Model -> Main.Model
withGame change model =
    case model.screen of
        Playing session ->
            { model | screen = Playing { session | play = LevelInPlay.mapGame change session.play } }

        ChoosingLevel _ ->
            model

        InArmory _ ->
            model


{-| The three-level test campaign, on the list of levels: First open, the
others locked.
-}
campaign : Main.Model
campaign =
    Main.startCampaign threeLevels (Random.initialSeed 2026)


playing : Level.Level -> Main.Model
playing level =
    Main.startCampaign [ level ] (Random.initialSeed 2026)
        |> updates [ ChooseLevel level ]


twoRoads : Main.Model
twoRoads =
    playing Levels.twoRoads


underWay : Main.Model
underWay =
    twoRoads |> updates [ OnLevel (DeployToLane north), OnLevel StartAssault, FrameElapsed 50 ]


north : Lane.Lane
north =
    Level.firstLane Levels.twoRoads


{-| A footman one centimeter from the keep, which has 1 HP left: the next
frame wins the level.
-}
nearlyWon : Level.Level -> Game.Game -> Game.Game
nearlyWon level game =
    Game.assaultUnderWay
        { level = level
        , seed = Game.seed game
        , budget = 0
        , keepHp = 1
        , units =
            List.take 1 (Level.lanes level)
                |> List.map (\lane -> { kind = Footman, lane = lane, progress = Lane.length lane |> Quantity.minus (Length.meters 0.01), hp = 1 })
        , waiting = []
        , shots = []
        }


{-| No money left and nothing on the field: the next tick is a defeat.
-}
defeatedOnNextTick : Game.Game
defeatedOnNextTick =
    Game.assaultUnderWay
        { level = Levels.twoRoads
        , seed = Random.initialSeed 1
        , budget = 0
        , keepHp = Level.keepHp Levels.twoRoads
        , units = []
        , waiting = []
        , shots = []
        }


poorDefinition : Level.Definition
poorDefinition =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | name = "Poor Roads", budget = 5 })


rallyDefinition : Level.Definition
rallyDefinition =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | name = "Rally Roads", commands = [ Rally ] })
