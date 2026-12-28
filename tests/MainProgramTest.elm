module MainProgramTest exposing (suite)

import Browser.Events exposing (Visibility(..))
import Expect
import Game exposing (Game, Outcome(..))
import Game.Board as Board exposing (Tile)
import Game.Lane as Lane
import Game.Level as Level exposing (noLimits)
import Game.Levels as Levels
import Game.Unit exposing (UnitKind(..))
import Html.Attributes
import Json.Encode as Encode
import Length
import LevelInPlay
import Main exposing (Msg(..), Screen(..))
import Point2d
import Point3d
import Point3d.Projection
import ProgramTest exposing (ProgramTest)
import Quantity
import Random
import Rectangle2d
import Render.Camera
import Render.Layout
import Render.Picking
import Session exposing (Msg(..))
import Support.Fixtures as Fixtures exposing (first, threeLevels)
import Test exposing (Test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector


suite : Test
suite =
    Test.describe "Main"
        [ fixturesAccepted
        , Test.test "the page shows the title, the budget and the board" <|
            \_ ->
                start
                    |> ProgramTest.expectViewHas
                        [ Selector.text "Forlorn Hope"
                        , Selector.text "Two Roads"
                        , Selector.text "Two lanes, six towers. Choose where to strike."
                        , Selector.text "Budget: 240"
                        , Selector.class "board"
                        ]
        , levelSelect
        , hudFlows
        , mouseOverBoard
        ]


levelSelect : Test
levelSelect =
    Test.describe "choosing a level"
        [ Test.test "the app opens on the list of levels: the first can be chosen, later ones are locked" <|
            \_ ->
                onCampaign threeLevels identity
                    |> Expect.all
                        [ ProgramTest.expectViewHas [ Selector.text "Choose a level" ]
                        , ProgramTest.expectViewHasNot [ Selector.class "board" ]
                        , expectLevelButton "First" False
                        , expectLevelButton "Second" True
                        , expectLevelButton "Third" True
                        ]
        , Test.test "choosing a level shows its name, its budget and the board" <|
            \_ ->
                onCampaign threeLevels identity
                    |> ProgramTest.clickButton "First"
                    |> ProgramTest.expectViewHas [ Selector.tag "h2", Selector.text "First", Selector.text "Budget: 240", Selector.class "board" ]
        , Test.test "Back to levels leaves the level and shows the list again" <|
            \_ ->
                onCampaign threeLevels identity
                    |> ProgramTest.clickButton "First"
                    |> ProgramTest.clickButton "Deploy to North lane"
                    |> ProgramTest.clickButton "Back to levels"
                    |> Expect.all
                        [ ProgramTest.expectViewHas [ Selector.text "Choose a level" ]
                        , ProgramTest.expectViewHasNot [ Selector.class "board" ]
                        ]
        , Test.test "Reset progress asks first; keeping progress keeps the win, and forgetting it locks the second level again" <|
            \_ ->
                Expect.all
                    [ \_ ->
                        onCampaign threeLevels (winLevel first >> Main.update ReturnToLevelSelect >> Tuple.first)
                            |> ProgramTest.clickButton "Reset progress"
                            |> ProgramTest.clickButton "Keep my progress"
                            |> Expect.all [ expectLevelButton "Second" False, ProgramTest.expectViewHas [ Selector.text "Reset progress" ] ]
                    , \_ ->
                        onCampaign threeLevels (winLevel first >> Main.update ReturnToLevelSelect >> Tuple.first)
                            |> ProgramTest.clickButton "Reset progress"
                            |> ProgramTest.expectViewHas [ Selector.text "Forget the 1 level you have won?" ]
                    , \_ ->
                        onCampaign threeLevels (winLevel first >> Main.update ReturnToLevelSelect >> Tuple.first)
                            |> ProgramTest.clickButton "Reset progress"
                            |> ProgramTest.clickButton "Yes, forget my progress"
                            |> Expect.all [ expectLevelButton "Second" True, ProgramTest.expectViewHasNot [ Selector.text "Reset progress" ] ]
                    ]
                    ()
        , Test.test "after winning the open level, the list shows it won and the next one can be chosen" <|
            \_ ->
                onCampaign threeLevels (winLevel first)
                    |> ProgramTest.clickButton "Back to levels"
                    |> Expect.all
                        [ expectLevelButton "Second" False
                        , expectLevelButton "Third" True
                        , ProgramTest.expectView
                            (Query.find [ Selector.class "level", Selector.containing [ Selector.text "First" ] ]
                                >> Query.has [ Selector.text "Won" ]
                            )
                        ]
        , Test.test "after a victory, a button leads straight to the next level" <|
            \_ ->
                onCampaign threeLevels (winLevel first)
                    |> ProgramTest.clickButton "Next level: Second"
                    |> ProgramTest.expectViewHas [ Selector.tag "h2", Selector.text "Second", Selector.text "Budget: 240", Selector.text "Start assault" ]
        , Test.test "a level with gates shows each gate's HP; a level without gates shows none" <|
            \_ ->
                Fixtures.build gatedLevelDefinition <|
                    \gatedLevel ->
                        Expect.all
                            [ \_ ->
                                onCampaign [ gatedLevel ] (Main.update (ChooseLevel gatedLevel) >> Tuple.first)
                                    |> ProgramTest.expectViewHas [ Selector.text "Gates: 300 / 300 HP" ]
                            , \_ ->
                                start
                                    |> ProgramTest.expectViewHasNot [ Selector.text "Gates:" ]
                            ]
                            ()
        , Test.test "once every gate has fallen, the HUD says so" <|
            \_ ->
                Fixtures.build gatedLevelDefinition <|
                    \gatedLevel ->
                        onCampaign [ gatedLevel ]
                            (Main.update (ChooseLevel gatedLevel)
                                >> Tuple.first
                                >> withGame
                                    (\game ->
                                        Game.assaultUnderWay
                                            { level = gatedLevel
                                            , seed = Game.seed game
                                            , budget = 100
                                            , keepHp = 120
                                            , units = List.repeat 4 { kind = Ram, lane = gatedLane, progress = Length.meters 3.5, hp = 120 }
                                            , waiting = []
                                            , shots = []
                                            }
                                            -- The 4 rams hit the
                                            -- 300 HP gate for 30 each at ticks 1, 61
                                            -- and 121: 360 in all.
                                            |> Game.steps 125
                                    )
                            )
                            |> ProgramTest.expectViewHas [ Selector.text "Gates: all broken" ]
        , Test.test "the last level's victory offers no next level" <|
            \_ ->
                onCampaign [ first ] (winLevel first)
                    |> ProgramTest.expectViewHasNot [ Selector.text "Next level" ]
        ]


hudFlows : Test
hudFlows =
    Test.describe "HUD flows"
        [ Test.test "sending a footman to the North lane spends 10" <|
            \_ ->
                start
                    |> ProgramTest.clickButton "Deploy to North lane"
                    |> ProgramTest.expectViewHas [ Selector.text "Budget: 230", Selector.text "1 ordered" ]
        , Test.test "picking the ram first makes the deploy button send a ram (cost 30)" <|
            \_ ->
                start
                    |> ProgramTest.clickButton "Ram (cost 30)"
                    |> ProgramTest.clickButton "Deploy to South lane"
                    |> ProgramTest.expectViewHas [ Selector.text "Budget: 210" ]
        , Test.test "the HUD says what the selected unit does, and changes when another is picked" <|
            \_ ->
                start
                    |> ProgramTest.ensureViewHas [ Selector.text (Game.Unit.stats Footman).description ]
                    |> ProgramTest.clickButton "Ram (cost 30)"
                    |> ProgramTest.ensureViewHasNot [ Selector.text (Game.Unit.stats Footman).description ]
                    |> ProgramTest.expectViewHas [ Selector.text (Game.Unit.stats Ram).description ]
        , Test.test "the selected unit button is marked as pressed" <|
            \_ ->
                start
                    |> ProgramTest.clickButton "Ram (cost 30)"
                    |> ProgramTest.expectView
                        (Query.find [ Selector.tag "button", Selector.attribute (Html.Attributes.attribute "aria-pressed" "true") ]
                            >> Query.has [ Selector.text "Ram (cost 30)" ]
                        )
        , Test.test "deploy buttons are disabled once the selected unit is unaffordable" <|
            \_ ->
                -- Two Roads has no unit limits, so only the money (240, 24
                -- footmen) can disable the button.
                start
                    |> clickTimes 24 "Deploy to North lane"
                    |> ProgramTest.ensureViewHas [ Selector.text "Budget: 0" ]
                    |> ProgramTest.expectView
                        (Query.find [ Selector.tag "button", Selector.containing [ Selector.text "Deploy to North lane" ] ]
                            >> Query.has [ Selector.disabled True ]
                        )
        , Test.test "a unit with a limit says how many are left on its button, counting down as it's deployed" <|
            \_ ->
                Fixtures.build ramLimitedDefinition <|
                    \ramLimited ->
                        onCampaign [ ramLimited ] (Main.update (ChooseLevel ramLimited) >> Tuple.first)
                            |> ProgramTest.ensureViewHas [ Selector.text "Ram (cost 30, 2 left)", Selector.text "Footman (cost 10)" ]
                            |> ProgramTest.clickButton "Ram (cost 30, 2 left)"
                            |> ProgramTest.clickButton "Deploy to North lane"
                            |> ProgramTest.expectViewHas [ Selector.text "Ram (cost 30, 1 left)" ]
        , Test.test "a unit's button is the same button to Rastro, however many are left" <|
            \_ ->
                Fixtures.build ramLimitedDefinition <|
                    \ramLimited ->
                        let
                            isRam : String -> ProgramTest Main.Model Main.Msg (Cmd Main.Msg) -> ProgramTest Main.Model Main.Msg (Cmd Main.Msg)
                            isRam text =
                                ProgramTest.ensureView
                                    (Query.find [ Selector.attribute (Html.Attributes.attribute "data-telemetry-id" "unit.ram") ]
                                        >> Query.has [ Selector.tag "button", Selector.text text ]
                                    )
                        in
                        onCampaign [ ramLimited ] (Main.update (ChooseLevel ramLimited) >> Tuple.first)
                            |> isRam "Ram (cost 30, 2 left)"
                            |> ProgramTest.clickButton "Ram (cost 30, 2 left)"
                            |> ProgramTest.clickButton "Deploy to North lane"
                            |> isRam "Ram (cost 30, 1 left)"
                            |> ProgramTest.done
        , Test.test "at its limit, a unit's deploy buttons are disabled though money is left" <|
            \_ ->
                Fixtures.build ramLimitedDefinition <|
                    \ramLimited ->
                        onCampaign [ ramLimited ] (Main.update (ChooseLevel ramLimited) >> Tuple.first)
                            |> ProgramTest.clickButton "Ram (cost 30, 2 left)"
                            |> clickTimes 2 "Deploy to North lane"
                            |> ProgramTest.ensureViewHas [ Selector.text "Budget: 180", Selector.text "Ram (cost 30, 0 left)" ]
                            |> ProgramTest.expectView
                                (Query.find [ Selector.tag "button", Selector.containing [ Selector.text "Deploy to North lane" ] ]
                                    >> Query.has [ Selector.disabled True ]
                                )
        , Test.test "starting the assault changes the status and hides the start button" <|
            \_ ->
                start
                    |> ProgramTest.clickButton "Deploy to North lane"
                    |> ProgramTest.clickButton "Start assault"
                    |> Expect.all
                        [ ProgramTest.expectViewHas [ Selector.text "Assault in progress." ]
                        , ProgramTest.expectViewHasNot [ Selector.text "Start assault" ]
                        ]
        , Test.test "when the keep falls, the HUD announces victory and deploying is disabled" <|
            \_ ->
                startWith (withGame (endedIn Victory))
                    |> Expect.all
                        [ ProgramTest.expectViewHas [ Selector.text "Victory! The keep has fallen.", Selector.text "Keep HP: 0" ]
                        , ProgramTest.expectView
                            (Query.find [ Selector.tag "button", Selector.containing [ Selector.text "Deploy to North lane" ] ]
                                >> Query.has [ Selector.disabled True ]
                            )
                        ]
        , Test.test "when every unit is gone but money is left, the HUD says to send more" <|
            \_ ->
                startWith (withGame (\game -> Game.assaultUnderWay { level = Game.level game, seed = Game.seed game, budget = 50, keepHp = 60, units = [], waiting = [], shots = [] } |> Game.steps 1))
                    |> Expect.all
                        [ ProgramTest.expectViewHas [ Selector.text "Your units are spent and the keep still stands. Send more, or restart." ]
                        , ProgramTest.clickButton "Deploy to North lane"
                            >> ProgramTest.expectViewHas [ Selector.text "Assault in progress." ]
                        ]
        , Test.test "when the assault is spent, the HUD announces defeat" <|
            \_ ->
                startWith (withGame (endedIn Defeat))
                    |> ProgramTest.expectViewHas [ Selector.text "Defeat: the assault is spent and the keep still stands." ]
        , Test.test "Restart starts a new game: budget refilled, back to planning" <|
            \_ ->
                start
                    |> ProgramTest.clickButton "Deploy to North lane"
                    |> ProgramTest.clickButton "Start assault"
                    |> ProgramTest.clickButton "Restart"
                    |> ProgramTest.expectViewHas [ Selector.text "Budget: 240", Selector.text "Start assault", Selector.text "0 ordered" ]
        , Test.test "Restart is offered after a defeat" <|
            \_ ->
                startWith (withGame (endedIn Defeat))
                    |> ProgramTest.clickButton "Restart"
                    |> ProgramTest.expectViewHas [ Selector.text "Budget: 240", Selector.text "Start assault" ]
        , Test.test "the frame-time button is a developer control: not shown in the hosted game" <|
            \_ ->
                start
                    |> ProgramTest.expectViewHasNot [ Selector.text "Show frame time (F)" ]
        , Test.test "with developer controls (the dev server), the frame-time readout is hidden at first and toggled by its button" <|
            \_ ->
                startWith (\model -> { model | devControls = True })
                    |> Expect.all
                        [ ProgramTest.expectViewHasNot [ Selector.text "Frame time:" ]
                        , ProgramTest.clickButton "Show frame time (F)"
                            >> ProgramTest.expectViewHas [ Selector.text "Frame time: waiting for frames…" ]
                        , ProgramTest.clickButton "Show frame time (F)"
                            >> ProgramTest.clickButton "Hide frame time (F)"
                            >> ProgramTest.expectViewHasNot [ Selector.text "Frame time:" ]
                        ]
        , Test.test "hiding the tab during the assault pauses it and offers Resume, which unpauses it" <|
            \_ ->
                startWith (Main.update (OnLevel StartAssault) >> Tuple.first >> Main.update (OnLevel (TabVisibilityChanged Hidden)) >> Tuple.first)
                    |> Expect.all
                        [ ProgramTest.expectViewHas [ Selector.text "Paused (the tab was hidden)." ]
                        , ProgramTest.clickButton "Resume"
                            >> ProgramTest.expectViewHasNot [ Selector.text "Paused (the tab was hidden)." ]
                        ]
        , Test.test "while planning there is no Pause button and no speed control" <|
            \_ ->
                start
                    |> Expect.all
                        [ ProgramTest.expectViewHasNot [ Selector.tag "button", Selector.containing [ Selector.text "Pause" ] ]
                        , ProgramTest.expectViewHasNot [ Selector.tag "button", Selector.containing [ Selector.text "Speed up (2×)" ] ]
                        ]
        , Test.test "during the assault, Pause pauses it and offers Resume, which unpauses it" <|
            \_ ->
                startWith assaultUnderWay
                    |> ProgramTest.clickButton "Pause"
                    |> Expect.all
                        [ ProgramTest.expectViewHas [ Selector.text "Paused." ]
                        , ProgramTest.expectViewHasNot [ Selector.tag "button", Selector.containing [ Selector.text "Pause" ] ]
                        , ProgramTest.clickButton "Resume"
                            >> Expect.all
                                [ ProgramTest.expectViewHas [ Selector.text "Assault in progress." ]
                                , ProgramTest.expectViewHas [ Selector.tag "button", Selector.containing [ Selector.text "Pause" ] ]
                                ]
                        ]
        , Test.test "during the assault, Speed up (2×) runs at double speed, says so, and offers Slow down (1×)" <|
            \_ ->
                startWith assaultUnderWay
                    |> ProgramTest.clickButton "Speed up (2×)"
                    |> Expect.all
                        [ ProgramTest.expectViewHas [ Selector.text "Assault in progress (2× speed)." ]
                        , ProgramTest.clickButton "Slow down (1×)"
                            >> ProgramTest.expectViewHas [ Selector.text "Assault in progress." ]
                        ]
        , Test.test "the speed control is still there while paused" <|
            \_ ->
                startWith assaultUnderWay
                    |> ProgramTest.clickButton "Pause"
                    |> ProgramTest.clickButton "Speed up (2×)"
                    |> ProgramTest.expectViewHas [ Selector.text "Paused." ]
        ]


mouseOverBoard : Test
mouseOverBoard =
    Test.describe "mouse over the board (event decoding: offsetX/offsetY -> tile)"
        [ Test.test "moving the mouse onto a tile's center hovers that tile" <|
            \_ ->
                start
                    |> mouseOnBoard "mousemove" (onScreen Render.Layout.smallestWindow { column = 7, row = 4 }).x (onScreen Render.Layout.smallestWindow { column = 7, row = 4 }).y
                    |> ProgramTest.expectModel (hoveredTile >> Expect.equal (Just (Just { column = 7, row = 4 })))
        , Test.test "moving the mouse over empty space hovers nothing" <|
            \_ ->
                start
                    |> mouseOnBoard "mousemove" 460 360
                    |> mouseOnBoard "mousemove" 1 1
                    |> ProgramTest.expectModel (hoveredTile >> Expect.equal (Just Nothing))
        , Test.test "leaving the canvas clears the hover" <|
            \_ ->
                start
                    |> mouseOnBoard "mousemove" 460 360
                    |> ProgramTest.simulateDomEvent (Query.find [ Selector.class "board" ]) ( "mouseleave", Encode.object [] )
                    |> ProgramTest.expectModel (hoveredTile >> Expect.equal (Just Nothing))
        , Test.test "clicking a South lane tile deploys the selected unit to the South lane" <|
            \_ ->
                start
                    |> clickTile Render.Layout.smallestWindow { column = 7, row = 3 }
                    |> ProgramTest.expectViewHas [ Selector.text "Budget: 230", Selector.text "1 ordered" ]
        , Test.test "after the window grows, the mouse picks tiles on the bigger canvas: the corner tiles are where the new camera draws them" <|
            \_ ->
                let
                    big : Render.Layout.Window
                    big =
                        { width = 1920, height = 1080 }

                    -- Where the corner tiles were in the smallest window
                    -- isn't where they are now, so a decoder that ignored
                    -- the new size would pick other tiles.
                    moved : Bool
                    moved =
                        onScreen big { column = 0, row = 0 } /= onScreen Render.Layout.smallestWindow { column = 0, row = 0 }
                in
                start
                    |> ProgramTest.update (WindowResized big.width big.height)
                    |> mouseOnBoard "mousemove" (onScreen big { column = 0, row = 0 }).x (onScreen big { column = 0, row = 0 }).y
                    |> ProgramTest.expectModel (hoveredTile >> (\tile -> ( moved, tile )) >> Expect.equal ( True, Just (Just { column = 0, row = 0 }) ))
        , Test.test "after the window grows, clicking a South lane tile still deploys there" <|
            \_ ->
                start
                    |> ProgramTest.update (WindowResized 1920 1080)
                    |> clickTile { width = 1920, height = 1080 } { column = 10, row = 3 }
                    |> ProgramTest.expectViewHas [ Selector.text "Budget: 230", Selector.text "1 ordered" ]
        , Test.test "tapping a tower (a click with no mouse move first, as on a touch screen) points at it, so its description and range ring show" <|
            \_ ->
                start
                    |> clickTile Render.Layout.smallestWindow { column = 7, row = 4 }
                    |> ProgramTest.expectModel (hoveredTile >> Expect.equal (Just (Just { column = 7, row = 4 })))
        , Test.test "tapping a tower shows the same text as hovering it" <|
            \_ ->
                let
                    hoverLine : Program -> Expect.Expectation
                    hoverLine =
                        ProgramTest.expectView (Query.find [ Selector.class "hover-line" ] >> Query.has [ Selector.class "hover-info" ])
                in
                start
                    |> clickTile Render.Layout.smallestWindow { column = 7, row = 4 }
                    |> hoverLine
        , Test.test "tapping a grass tile after a tower stops pointing at the tower, and orders nothing" <|
            \_ ->
                start
                    |> clickTile Render.Layout.smallestWindow { column = 7, row = 4 }
                    |> clickTile Render.Layout.smallestWindow { column = 0, row = 0 }
                    |> Expect.all
                        [ ProgramTest.expectModel (hoveredTile >> Expect.equal (Just (Just { column = 0, row = 0 })))
                        , ProgramTest.expectViewHas [ Selector.text "Budget: 240" ]
                        ]
        , Test.test "on a phone held upright (390 x 844, board on top), tapping a South lane tile deploys there" <|
            \_ ->
                start
                    |> ProgramTest.update (WindowResized 390 844)
                    |> clickTile { width = 390, height = 844 } { column = 7, row = 3 }
                    |> ProgramTest.expectViewHas [ Selector.text "Budget: 230", Selector.text "1 ordered" ]
        , Test.test "on a phone held upright, tapping a tower points at it" <|
            \_ ->
                start
                    |> ProgramTest.update (WindowResized 390 844)
                    |> clickTile { width = 390, height = 844 } { column = 7, row = 4 }
                    |> ProgramTest.expectModel (hoveredTile >> Expect.equal (Just (Just { column = 7, row = 4 })))
        ]



-- HELPERS


type alias Program =
    ProgramTest Main.Model Main.Msg (Cmd Main.Msg)


start : Program
start =
    startWith identity


{-| Start the app already playing today's level, Two Roads as it ships,
after applying some change to that model.
-}
startWith : (Main.Model -> Main.Model) -> Program
startWith prepare =
    onCampaign [ Levels.twoRoads ] (Main.update (ChooseLevel Levels.twoRoads) >> Tuple.first >> prepare)


{-| A unit sent down every lane and the assault started, so something is
moving (an assault with nothing ordered is stalled at once).
-}
assaultUnderWay : Main.Model -> Main.Model
assaultUnderWay model =
    List.foldl (\msg current -> Main.update msg current |> Tuple.first)
        model
        (List.map (OnLevel << DeployToLane) (Level.lanes Levels.twoRoads) ++ [ OnLevel StartAssault ])


{-| Start the app on a campaign of the given levels, after applying some
change to its first model (the list of levels).
-}
onCampaign : List Level.Level -> (Main.Model -> Main.Model) -> Program
onCampaign levels prepare =
    ProgramTest.createElement
        { init = \_ -> ( Main.startCampaign levels (Random.initialSeed 2026) |> prepare, Cmd.none )
        , update = Main.update
        , view = Main.view
        }
        |> ProgramTest.start ()


{-| The hovered tile, wrapped in `Just` only while a level is being played,
so "hovers nothing" can't pass on the list of levels.
-}
hoveredTile : Main.Model -> Maybe (Maybe Tile)
hoveredTile model =
    case model.screen of
        Playing session ->
            Just session.hoveredTile

        ChoosingLevel _ ->
            Nothing

        InArmory _ ->
            Nothing


{-| Change the game being played, if a level is being played.
-}
withGame : (Game -> Game) -> Main.Model -> Main.Model
withGame change model =
    case model.screen of
        Playing session ->
            { model | screen = Playing { session | play = LevelInPlay.mapGame change session.play } }

        ChoosingLevel _ ->
            model

        InArmory _ ->
            model


{-| Choose a level and win it through the real update: a footman one
centimeter from the keep takes its last hit point on the next frame.
-}
winLevel : Level.Level -> Main.Model -> Main.Model
winLevel level =
    Main.update (ChooseLevel level)
        >> Tuple.first
        >> withGame (nearlyWon level)
        >> Main.update (FrameElapsed 50)
        >> Tuple.first


nearlyWon : Level.Level -> Game -> Game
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


{-| Today's level with a 300 HP gate on the North lane. Falls back to the
plain level if rejected, which would fail the gate tests.
-}
gatedLevelDefinition : Level.Definition
gatedLevelDefinition =
    let
        base : Level.Definition
        base =
            Level.definition Levels.twoRoads
    in
    { base | name = "Gated", gates = [ { tile = { column = 4, row = 7 }, hp = 300 } ] }


{-| Today's level with at most 2 rams. Falls back to the plain level if
rejected, which would fail the limit tests (no "left" on any button).
-}
ramLimitedDefinition : Level.Definition
ramLimitedDefinition =
    let
        base : Level.Definition
        base =
            Level.definition Levels.twoRoads
    in
    { base | name = "Limited", unitLimits = { noLimits | ram = Just 2 } }


gatedLane : Lane.Lane
gatedLane =
    Level.lanes Levels.twoRoads |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "missing", start = { column = 0, row = 0 }, legs = [] })


{-| The button for a level on the list, and whether it is disabled.
-}
expectLevelButton : String -> Bool -> Program -> Expect.Expectation
expectLevelButton name disabled =
    ProgramTest.expectView
        (Query.find [ Selector.tag "button", Selector.containing [ Selector.text name ] ]
            >> Query.has [ Selector.disabled disabled ]
        )


{-| The same game, played to the given end by the real rules. Victory: a
footman at the end of a lane takes the keep's last hit point. Defeat: nothing
on the field and no money left.
-}
endedIn : Outcome -> Game -> Game
endedIn outcome game =
    let
        level : Level.Level
        level =
            Game.level game

        fresh : Game.Setup
        fresh =
            { level = level
            , seed = Game.seed game
            , budget = Game.budget game
            , keepHp = 1
            , units = []
            , waiting = []
            , shots = []
            }
    in
    case outcome of
        Victory ->
            Game.assaultUnderWay
                { fresh
                    | units =
                        List.take 1 (Level.lanes level)
                            |> List.map (\lane -> { kind = Footman, lane = lane, progress = Lane.length lane, hp = 1 })
                }
                |> Game.steps 1

        Defeat ->
            Game.assaultUnderWay { fresh | budget = 0, keepHp = 40 }
                |> Game.steps 1


clickTimes : Int -> String -> Program -> Program
clickTimes n label program =
    List.foldl (\_ p -> ProgramTest.clickButton label p) program (List.range 1 n)


{-| Fire a mouse event on the board with the given canvas-relative position.
-}
mouseOnBoard : String -> Float -> Float -> Program -> Program
mouseOnBoard eventName x y =
    ProgramTest.simulateDomEvent (Query.find [ Selector.class "board" ])
        ( eventName, Encode.object [ ( "offsetX", Encode.float x ), ( "offsetY", Encode.float y ) ] )


{-| Click where a tile's center appears on the canvas, in a window of
this size.
-}
clickTile : Render.Layout.Window -> Tile -> Program -> Program
clickTile window tile =
    mouseOnBoard "click" (onScreen window tile).x (onScreen window tile).y


{-| Where a tile's center appears on today's level's canvas, in a window
of this size.
-}
onScreen : Render.Layout.Window -> Tile -> { x : Float, y : Float }
onScreen window tile =
    let
        center : { x : Float, y : Float }
        center =
            Point2d.toMeters (Board.tileCenter tile)

        viewport : Render.Picking.Viewport
        viewport =
            Render.Layout.boardViewport window
    in
    Point3d.meters center.x center.y 0
        |> Point3d.Projection.toScreenSpace (Render.Camera.forLevel Levels.twoRoads viewport)
            (Rectangle2d.from
                (Point2d.xy Quantity.zero viewport.height)
                (Point2d.xy viewport.width Quantity.zero)
            )
        |> Point2d.toPixels


{-| Every fixture level here is accepted by `Level.fromDefinition`. Each
test builds its level with `Support.Fixtures.build`, which fails the test on
a rejected definition; this names the fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ gatedLevelDefinition, ramLimitedDefinition ]
