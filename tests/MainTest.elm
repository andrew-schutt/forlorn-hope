module MainTest exposing (suite)

import Browser.Events exposing (Visibility(..))
import Expect
import Game
import Game.Clock as Clock
import Game.Level as Level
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
