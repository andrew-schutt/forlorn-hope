module MainTest exposing (suite)

import Browser.Events exposing (Visibility(..))
import Expect
import FrameReadout
import Game
import Game.Clock as Clock
import Game.Level as Level
import Json.Decode as Decode
import Main exposing (Msg(..))
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Main.update wiring of the game loop"
        [ Test.test "a 10-second frame runs only the capped number of ticks" <|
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


assaultUnderWay : Main.Model
assaultUnderWay =
    let
        ( initial, _ ) =
            Main.init ()
    in
    List.foldl (\msg model -> Main.update msg model |> Tuple.first)
        initial
        (List.map DeployToLane Level.level.lanes ++ [ StartAssault, FrameElapsed 50 ])


stepsDirectly : Int -> Main.Model -> ( Main.Model, Cmd Msg )
stepsDirectly n model =
    ( { model | game = Game.steps n model.game }, Cmd.none )
