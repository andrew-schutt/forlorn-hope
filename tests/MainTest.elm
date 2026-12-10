module MainTest exposing (suite)

import Browser.Events exposing (Visibility(..))
import Expect
import FrameReadout
import Game
import Game.Clock as Clock
import Game.Level as Level
import Game.Unit exposing (UnitKind(..))
import Json.Decode as Decode
import Main exposing (Msg(..))
import Random
import Render.Board
import Test exposing (Test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector


suite : Test
suite =
    Test.describe "Main.update wiring of the game loop"
        [ Test.test "a new game on a level draws that level's board, not the default one" <|
            \_ ->
                let
                    model : Main.Model
                    model =
                        Main.newGameOn otherLevel (Random.initialSeed 4)
                in
                ( ( Game.level model.game, Render.Board.builtFor model.board ), Level.size otherLevel )
                    |> Expect.equal ( ( otherLevel, otherLevel ), { columns = 17, rows = 11 } )
        , Test.test "on a level that offers only rams, the ram starts selected and is the only unit button" <|
            \_ ->
                let
                    model : Main.Model
                    model =
                        Main.newGameOn ramsOnly (Random.initialSeed 4)
                in
                Expect.all
                    [ \_ -> model.selectedUnit |> Expect.equal Ram
                    , \_ -> Main.view model |> Query.fromHtml |> Query.has [ Selector.text "Ram (cost 30)" ]
                    , \_ -> Main.view model |> Query.fromHtml |> Query.hasNot [ Selector.text "Footman (cost 10)" ]
                    ]
                    ()
        , Test.test "a 10-second frame runs only the capped number of ticks" <|
            \_ ->
                let
                    ( afterFrame, _ ) =
                        assaultUnderWay |> Main.update (FrameElapsed 10000)

                    ( afterCappedTicks, _ ) =
                        assaultUnderWay |> stepsDirectly Clock.maxTicksPerFrame
                in
                afterFrame.game
                    |> Expect.equal afterCappedTicks.game
        , Test.test "the F key (either case) means ToggleFrameTimeReadout; other keys mean nothing" <|
            \_ ->
                [ "f", "F", "x", "Enter" ]
                    |> List.map (\key -> Decode.decodeString Main.keyDecoder ("{\"key\":\"" ++ key ++ "\"}") |> Result.toMaybe)
                    |> Expect.equal [ Just ToggleFrameTimeReadout, Just ToggleFrameTimeReadout, Nothing, Nothing ]
        , Test.test "F with Ctrl, Cmd or Alt (e.g. the browser's Find), or auto-repeat from a held key, means nothing" <|
            \_ ->
                [ "ctrlKey", "metaKey", "altKey", "repeat" ]
                    |> List.map (\modifier -> Decode.decodeString Main.keyDecoder ("{\"key\":\"f\",\"" ++ modifier ++ "\":true}") |> Result.toMaybe)
                    |> Expect.equal [ Nothing, Nothing, Nothing, Nothing ]
        , Test.test "a real key event with all modifier flags false still toggles" <|
            \_ ->
                Decode.decodeString Main.keyDecoder "{\"key\":\"f\",\"ctrlKey\":false,\"metaKey\":false,\"altKey\":false,\"repeat\":false}"
                    |> Result.toMaybe
                    |> Expect.equal (Just ToggleFrameTimeReadout)
        , Test.test "ToggleFrameTimeReadout shows the readout" <|
            \_ ->
                let
                    ( afterF, _ ) =
                        Main.update ToggleFrameTimeReadout assaultUnderWay
                in
                ( FrameReadout.summary assaultUnderWay.frameReadout, FrameReadout.summary afterF.frameReadout /= Nothing )
                    |> Expect.equal ( Nothing, True )
        , Test.test "frames are recorded in the readout while it is shown" <|
            \_ ->
                let
                    ( shown, _ ) =
                        Main.update ToggleFrameTimeReadout assaultUnderWay

                    ( afterFrame, _ ) =
                        Main.update (FrameElapsed 16) shown
                in
                FrameReadout.sampleCount afterFrame.frameReadout
                    |> Expect.equal 1
        , Test.describe "when animation frames are subscribed to (Main.wantsAnimationFrames)"
            [ Test.test "not while planning (nothing moves)" <|
                \_ ->
                    Main.wantsAnimationFrames initial |> Expect.equal False
            , Test.test "during the assault" <|
                \_ ->
                    Main.wantsAnimationFrames assaultUnderWay |> Expect.equal True
            , Test.test "not while the assault is paused because the tab was hidden" <|
                \_ ->
                    Main.update (TabVisibilityChanged Hidden) assaultUnderWay
                        |> Tuple.first
                        |> Main.wantsAnimationFrames
                        |> Expect.equal False
            , Test.test "again after Resume" <|
                \_ ->
                    assaultUnderWay
                        |> Main.update (TabVisibilityChanged Hidden)
                        |> Tuple.first
                        |> Main.update ResumeGame
                        |> Tuple.first
                        |> Main.wantsAnimationFrames
                        |> Expect.equal True
            , Test.test "while planning, if the frame-time readout is shown" <|
                \_ ->
                    Main.update ToggleFrameTimeReadout initial
                        |> Tuple.first
                        |> Main.wantsAnimationFrames
                        |> Expect.equal True
            , Test.test "not after the game is over" <|
                \_ ->
                    let
                        -- No money left and nothing on the field: the next
                        -- tick is a defeat.
                        ended : Game.Game
                        ended =
                            Game.assaultUnderWay
                                { level = Level.level
                                , seed = Random.initialSeed 1
                                , budget = 0
                                , keepHp = Level.keepHp Level.level
                                , units = []
                                , waiting = []
                                , shots = []
                                }
                                |> Game.steps 1
                    in
                    ( Game.status ended, Main.wantsAnimationFrames { assaultUnderWay | game = ended } )
                        |> Expect.equal ( Game.Over Game.Defeat, False )
            ]
        , Test.test "hiding the tab while planning does not pause (nothing is moving)" <|
            \_ ->
                Main.update (TabVisibilityChanged Hidden) initial
                    |> Tuple.first
                    |> Main.wantsAnimationFrames
                    |> Expect.equal (Main.wantsAnimationFrames initial)
        , Test.test "Restart after a pause starts a fresh clock: the next assault runs without pressing Resume" <|
            \_ ->
                let
                    restartedAndStarted : Main.Model
                    restartedAndStarted =
                        List.foldl (\msg model -> Main.update msg model |> Tuple.first)
                            assaultUnderWay
                            [ TabVisibilityChanged Hidden, RestartGame, DeployToLane north, StartAssault ]

                    ( afterFrame, _ ) =
                        Main.update (FrameElapsed 100) restartedAndStarted
                in
                ( Clock.isPaused restartedAndStarted.clock, afterFrame.game == restartedAndStarted.game )
                    |> Expect.equal ( False, False )
        , Test.test "while the tab is hidden, frames don't advance the game" <|
            \_ ->
                let
                    ( hidden, _ ) =
                        Main.update (TabVisibilityChanged Hidden) assaultUnderWay

                    ( afterFrame, _ ) =
                        Main.update (FrameElapsed 100) hidden
                in
                afterFrame.game
                    |> Expect.equal assaultUnderWay.game
        ]


{-| The default level on a bigger board (17 x 11), so its board meshes
differ from the default level's. If the definition were ever rejected, this
falls back to the default level and the test below fails.
-}
otherLevel : Level.Level
otherLevel =
    let
        base : Level.Definition
        base =
            Level.definition Level.level
    in
    Level.fromDefinition { base | size = { columns = 17, rows = 11 } }
        |> Result.withDefault Level.level


{-| The default level offering only rams. If the definition were ever
rejected, this falls back to the default level and the test above fails.
-}
ramsOnly : Level.Level
ramsOnly =
    let
        base : Level.Definition
        base =
            Level.definition Level.level
    in
    Level.fromDefinition { base | units = [ Ram ] }
        |> Result.withDefault Level.level


north : Level.Lane
north =
    Level.lanes Level.level |> List.head |> Maybe.withDefault { name = "missing", start = ( 0, 0 ), legs = [] }


initial : Main.Model
initial =
    Main.init () |> Tuple.first


assaultUnderWay : Main.Model
assaultUnderWay =
    List.foldl (\msg model -> Main.update msg model |> Tuple.first)
        initial
        (List.map DeployToLane (Level.lanes Level.level) ++ [ StartAssault, FrameElapsed 50 ])


stepsDirectly : Int -> Main.Model -> ( Main.Model, Cmd Msg )
stepsDirectly n model =
    ( { model | game = Game.steps n model.game }, Cmd.none )
