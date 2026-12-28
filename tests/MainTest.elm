module MainTest exposing (suite)

import BoardView
import Browser.Events exposing (Visibility(..))
import Dict
import Expect
import FrameReadout
import Game exposing (Game)
import Game.Armory exposing (Choice(..), Training(..))
import Game.Battle as Battle
import Game.Board exposing (Tile)
import Game.Campaign as Campaign exposing (Standing(..))
import Game.Clock as Clock
import Game.Command exposing (Command(..))
import Game.Lane as Lane
import Game.Level as Level
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (Rank(..), TowerKind(..))
import Game.Unit exposing (UnitKind(..))
import Html.Attributes
import Json.Decode as Decode
import Json.Encode as Encode
import Length
import LevelInPlay
import LevelSelect exposing (Msg(..))
import Main exposing (Effect(..), Msg(..), Screen(..))
import Pixels
import Point2d
import Point3d
import Point3d.Projection
import Quantity
import Random
import Rectangle2d
import Render.Camera
import Render.Layout
import SavedProgress
import Session exposing (Msg(..))
import Support.Armory exposing (trainedIn)
import Support.Fixtures as Fixtures exposing (first, second, third, threeLevels)
import Support.Progress exposing (saved, withReached)
import Test exposing (Test)
import Test.Html.Event as Event
import Test.Html.Query as Query
import Test.Html.Selector as Selector
import UnitChoice


suite : Test
suite =
    Test.describe "Main.update wiring of the game loop"
        [ fixturesAccepted
        , choosingLevels
        , theWindow
        , rangeRings
        , savingProgress
        , levelList
        , rallyInTheHud
        , pointingAtTheBoard
        , aGateRebuilt
        , theQueue
        , Test.test "on a level that offers only rams, the ram starts selected and is the only unit button" <|
            \_ ->
                Fixtures.build ramsOnlyDefinition <|
                    \ramsOnly ->
                        let
                            model : Main.Model
                            model =
                                playing ramsOnly
                        in
                        Expect.all
                            [ \_ -> sessionOf model |> Maybe.map (.unitChoice >> UnitChoice.selected) |> Expect.equal (Just Ram)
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
                expectSameGame afterFrame afterCappedTicks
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
                    Main.update (OnLevel (TabVisibilityChanged Hidden)) assaultUnderWay
                        |> Tuple.first
                        |> Main.wantsAnimationFrames
                        |> Expect.equal False
            , Test.test "again after Resume" <|
                \_ ->
                    assaultUnderWay
                        |> Main.update (OnLevel (TabVisibilityChanged Hidden))
                        |> Tuple.first
                        |> Main.update (OnLevel ResumeGame)
                        |> Tuple.first
                        |> Main.wantsAnimationFrames
                        |> Expect.equal True
            , Test.test "while planning, if the frame-time readout is shown" <|
                \_ ->
                    Main.update ToggleFrameTimeReadout initial
                        |> Tuple.first
                        |> Main.wantsAnimationFrames
                        |> Expect.equal True
            , Test.test "not while the assault is stalled: every unit is gone but money is left" <|
                \_ ->
                    withGame (\game -> Game.assaultUnderWay { level = Levels.twoRoads, seed = Game.seed game, budget = 50, keepHp = 60, units = [], waiting = [], shots = [] } |> Game.steps 1) assaultUnderWay
                        |> (\model -> ( gameOf model |> Maybe.map Game.status, Main.wantsAnimationFrames model ))
                        |> Expect.equal ( Just (Game.Assault Game.Stalled), False )
            , Test.test "while stalled, if the frame-time readout is shown" <|
                \_ ->
                    withGame (\game -> Game.assaultUnderWay { level = Levels.twoRoads, seed = Game.seed game, budget = 50, keepHp = 60, units = [], waiting = [], shots = [] } |> Game.steps 1) assaultUnderWay
                        |> updates [ ToggleFrameTimeReadout ]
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
                                { level = Levels.twoRoads
                                , seed = Random.initialSeed 1
                                , budget = 0
                                , keepHp = Level.keepHp Levels.twoRoads
                                , units = []
                                , waiting = []
                                , shots = []
                                }
                                |> Game.steps 1
                    in
                    ( Game.status ended, Main.wantsAnimationFrames (withGame (always ended) assaultUnderWay) )
                        |> Expect.equal ( Game.Over Game.Defeat, False )
            ]
        , Test.test "hiding the tab while planning does not pause (nothing is moving)" <|
            \_ ->
                Main.update (OnLevel (TabVisibilityChanged Hidden)) initial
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
                            [ OnLevel (TabVisibilityChanged Hidden), OnLevel RestartGame, OnLevel (DeployToLane north), OnLevel StartAssault ]

                    ( afterFrame, _ ) =
                        Main.update (FrameElapsed 100) restartedAndStarted
                in
                ( sessionOf restartedAndStarted |> Maybe.map (.clock >> Clock.isPaused), gameOf afterFrame == gameOf restartedAndStarted )
                    |> Expect.equal ( Just False, False )
        , pauseAndSpeed
        , defenders
        , waves
        , Test.test "while the tab is hidden, frames don't advance the game" <|
            \_ ->
                let
                    ( hidden, _ ) =
                        Main.update (OnLevel (TabVisibilityChanged Hidden)) assaultUnderWay

                    ( afterFrame, _ ) =
                        Main.update (FrameElapsed 100) hidden
                in
                expectSameGame afterFrame assaultUnderWay
        ]


pauseAndSpeed : Test
pauseAndSpeed =
    Test.describe "the player's pause and 2x speed"
        [ Test.test "PauseGame during the assault pauses it: no frames are asked for, and a frame advances nothing" <|
            \_ ->
                let
                    ( paused, _ ) =
                        Main.update (OnLevel PauseGame) assaultUnderWay

                    ( afterFrame, _ ) =
                        Main.update (FrameElapsed 100) paused
                in
                Expect.all
                    [ \_ -> Main.wantsAnimationFrames paused |> Expect.equal False
                    , \_ -> sessionOf paused |> Maybe.andThen (.clock >> Clock.pausedBecause) |> Expect.equal (Just Clock.PlayerPaused)
                    , \_ -> expectSameGame afterFrame assaultUnderWay
                    ]
                    ()
        , Test.test "ResumeGame after PauseGame runs the assault again" <|
            \_ ->
                assaultUnderWay
                    |> updates [ OnLevel PauseGame, OnLevel ResumeGame ]
                    |> Main.wantsAnimationFrames
                    |> Expect.equal True
        , Test.test "PauseGame while planning does nothing: nothing is moving" <|
            \_ ->
                updates [ OnLevel PauseGame ] initial
                    |> Expect.equal initial
        , Test.test "PauseGame after the game is over does nothing" <|
            \_ ->
                let
                    over : Main.Model
                    over =
                        withGame (\_ -> defeated) assaultUnderWay
                in
                updates [ OnLevel PauseGame ] over
                    |> Expect.equal over
        , Test.test "at 2x speed, a 10-second frame runs twice the normal cap of ticks" <|
            \_ ->
                let
                    fast : Main.Model
                    fast =
                        updates [ OnLevel (ChangeSpeed Clock.Double) ] assaultUnderWay

                    ( afterFrame, _ ) =
                        Main.update (FrameElapsed 10000) fast

                    ( afterDoubleCap, _ ) =
                        stepsDirectly (2 * Clock.maxTicksPerFrame) fast
                in
                expectSameGame afterFrame afterDoubleCap
        , Test.test "ChangeSpeed Normal after Double goes back to normal speed" <|
            \_ ->
                assaultUnderWay
                    |> updates [ OnLevel (ChangeSpeed Clock.Double), OnLevel (ChangeSpeed Clock.Normal) ]
                    |> sessionOf
                    |> Maybe.map (.clock >> Clock.speed)
                    |> Expect.equal (Just Clock.Normal)
        , Test.test "ChangeSpeed while planning does nothing: the speed control belongs to the assault" <|
            \_ ->
                updates [ OnLevel (ChangeSpeed Clock.Double) ] initial
                    |> Expect.equal initial
        , Test.test "selecting a unit the level doesn't offer keeps the selection (only offered units have buttons)" <|
            \_ ->
                initial
                    |> updates [ OnLevel (SelectUnitType Ram), OnLevel (SelectUnitType Scout) ]
                    |> sessionOf
                    |> Maybe.map (.unitChoice >> UnitChoice.selected)
                    |> Expect.equal (Just Ram)
        , Test.test "Restart selects the level's first unit again, as a fresh level does (the owner's choice after the Phase 8 player review)" <|
            \_ ->
                initial
                    |> updates [ OnLevel (SelectUnitType Ram), OnLevel RestartGame ]
                    |> sessionOf
                    |> Maybe.map (.unitChoice >> UnitChoice.selected)
                    |> Expect.equal (Just Footman)
        , Test.test "Restart keeps the chosen speed for the next assault" <|
            \_ ->
                assaultUnderWay
                    |> updates [ OnLevel (ChangeSpeed Clock.Double), OnLevel RestartGame ]
                    |> sessionOf
                    |> Maybe.map (.clock >> Clock.speed)
                    |> Expect.equal (Just Clock.Double)
        , Test.test "a level chosen from the list starts at normal speed" <|
            \_ ->
                assaultUnderWay
                    |> updates [ OnLevel (ChangeSpeed Clock.Double), ReturnToLevelSelect, ChooseLevel Levels.twoRoads ]
                    |> sessionOf
                    |> Maybe.map (.clock >> Clock.speed)
                    |> Expect.equal (Just Clock.Normal)
        , Test.test "hiding the tab while paused by the player keeps the player's pause" <|
            \_ ->
                assaultUnderWay
                    |> updates [ OnLevel PauseGame, OnLevel (TabVisibilityChanged Hidden) ]
                    |> sessionOf
                    |> Maybe.andThen (.clock >> Clock.pausedBecause)
                    |> Expect.equal (Just Clock.PlayerPaused)
        ]


defenders : Test
defenders =
    Test.describe "describing the defenders"
        [ Test.test "the HUD lists the kinds of tower on the level, a line each: The Lookout has archer towers and a lookout, nothing else" <|
            \_ ->
                playing Levels.lookout
                    |> viewHas
                        [ Selector.text "Defenders:"
                        , Selector.text "Archer tower: Quick, light shots at the nearest unit."
                        , Selector.text "Lookout tower: Never shoots. Other towers within 2 m fire 25% faster while it stands."
                        ]
                        [ Selector.text "Ballista:", Selector.text "Oil cauldron:", Selector.text "Tar:", Selector.text "Gate:" ]
        , Test.test "a level with tar lists tar" <|
            \_ ->
                playing Levels.tarRoad
                    |> viewHas [ Selector.text ("Tar: " ++ Level.tarPitDescription) ] []
        , Test.test "a level with a gate lists the gate" <|
            \_ ->
                playing Levels.gatehouse
                    |> viewHas [ Selector.text ("Gate: " ++ Level.gateDescription Levels.gatehouse) ] []
        , Test.test "a level with too much to describe names its towers on a line for each wave instead; what isn't a tower keeps its line" <|
            \_ ->
                playing Levels.lastKeep
                    |> viewHas
                        [ Selector.text "Archer tower, Lookout tower, Cannon, Mortar, Storm spire. Point at (or tap) a tower to see what it does."
                        , Selector.text "From wave 2: Oil cauldron, Sniper."
                        , Selector.text ("Tar: " ++ Level.tarPitDescription)
                        ]
                        [ Selector.text "Quick, light shots" ]
        , Test.test "eight lines is already too many: The Watch names its towers" <|
            \_ ->
                playing Levels.watch
                    |> viewHas [ Selector.text "Point at (or tap) a tower to see what it does." ] [ Selector.text "Quick, light shots" ]
        , Test.test "a destroyed tower above rank I still gives its rank" <|
            \_ ->
                playing (ranked Levels.lookout)
                    |> updates [ OnLevel (DeployToLane (firstLane Levels.lookout)), OnLevel StartAssault ]
                    |> withGame (Game.setTowerHp { column = 4, row = 6 } 0)
                    |> updates [ OnLevel (PointAtTile (Just { column = 4, row = 6 })) ]
                    |> viewHas [ Selector.text "Archer tower II: destroyed." ] []
        , Test.test "The Marksman has as many kinds as The Reserve but little else, so it describes them all" <|
            \_ ->
                playing Levels.marksman
                    |> viewHas [ Selector.text ("Sniper: " ++ (Tower.stats Sniper).description) ] [ Selector.text "Point at (or tap)" ]
        , Test.test "hovering the lookout says how many towers it is speeding up, and they are outlined" <|
            \_ ->
                playing Levels.lookout
                    |> updates [ OnLevel (PointAtTile (Just { column = 5, row = 5 })) ]
                    |> viewHas [ Selector.text "Lookout tower (100/100 HP): speeding up 3 towers, outlined in white." ] []
        , Test.test "hovering an archer tower gives its HP and what it does" <|
            \_ ->
                playing Levels.lookout
                    |> updates [ OnLevel (PointAtTile (Just { column = 4, row = 6 })) ]
                    |> viewHas [ Selector.text "Archer tower (100/100 HP): Quick, light shots at the nearest unit." ] []
        , Test.test "a tower above rank I is named with its rank, with its own full HP, and the panel says what the gold studs mean; a level of rank I says nothing of ranks" <|
            \_ ->
                ( playing (ranked Levels.lookout)
                    |> updates [ OnLevel (PointAtTile (Just { column = 4, row = 6 })) ]
                , playing Levels.approach
                )
                    |> Expect.all
                        [ Tuple.first >> viewHas [ Selector.text "Archer tower II (140/140 HP): Quick, light shots at the nearest unit.", Selector.text "Gold studs: rank II, 40% more HP, 20% faster fire." ] []
                        , Tuple.second >> viewHas [] [ Selector.text "Gold studs" ]
                        ]
        , Test.test "hovering a tower says how hard it hits" <|
            \_ ->
                [ ( Levels.approach, Archer, "nearest unit. 8 to 12 damage a hit." )
                , ( Levels.heavyBolts, Ballista, "takes half its max HP." )
                , ( Levels.boilingOil, Cauldron, "at once. 15 damage a hit." )
                ]
                    |> List.map
                        (\( level, kind, text ) _ ->
                            playing level
                                |> updates [ OnLevel (PointAtTile (Level.towers level |> List.filter (\site -> site.kind == kind) |> List.head |> Maybe.map .tile)) ]
                                |> Main.view
                                |> Query.fromHtml
                                |> Query.find [ Selector.class "hover-info" ]
                                |> Query.has [ Selector.text text ]
                        )
                    |> (\checks -> Expect.all checks ())
        , Test.test "hovering a damaged tower gives its HP left" <|
            \_ ->
                playing Levels.lookout
                    |> updates [ OnLevel (DeployToLane (firstLane Levels.lookout)), OnLevel StartAssault ]
                    |> withGame (Game.setTowerHp { column = 4, row = 6 } 37)
                    |> updates [ OnLevel (PointAtTile (Just { column = 4, row = 6 })) ]
                    |> viewHas [ Selector.text "Archer tower (37/100 HP):" ] []
        , Test.test "hovering a destroyed tower says so" <|
            \_ ->
                playing Levels.lookout
                    |> updates [ OnLevel (DeployToLane (firstLane Levels.lookout)), OnLevel StartAssault ]
                    |> withGame (Game.setTowerHp { column = 4, row = 6 } 0)
                    |> updates [ OnLevel (PointAtTile (Just { column = 4, row = 6 })) ]
                    |> viewHas [ Selector.text "Archer tower: destroyed." ] []
        , Test.test "hovering a destroyed lookout says so, and speeds up nothing" <|
            \_ ->
                playing Levels.lookout
                    |> updates [ OnLevel (DeployToLane (firstLane Levels.lookout)), OnLevel StartAssault ]
                    |> withGame (Game.setTowerHp { column = 5, row = 5 } 0)
                    |> updates [ OnLevel (PointAtTile (Just { column = 5, row = 5 })) ]
                    |> viewHas [ Selector.text "Lookout tower: destroyed." ] [ Selector.text "speeding up" ]
        , Test.test "hovering tar says what it does" <|
            \_ ->
                playing Levels.tarRoad
                    |> updates [ OnLevel (PointAtTile (Just { column = 5, row = 4 })) ]
                    |> viewHas [ Selector.class "hover-info", Selector.text ("Tar: " ++ Level.tarPitDescription) ] []
        , Test.test "hovering a gate gives its HP and what it does" <|
            \_ ->
                playing Levels.gatehouse
                    |> updates [ OnLevel (PointAtTile (Level.gates Levels.gatehouse |> List.head |> Maybe.map .tile)) ]
                    |> viewHas [ Selector.text ("Gate (500/500 HP): " ++ Level.gateDescription Levels.gatehouse) ] []
        , Test.test "the hover line keeps its place when nothing is hovered, so the board below doesn't jump as the mouse moves onto a tower" <|
            \_ ->
                ( playing Levels.lookout |> updates [ OnLevel (PointAtTile Nothing) ]
                , playing Levels.lookout |> updates [ OnLevel (PointAtTile (Just { column = 5, row = 5 })) ]
                )
                    |> Expect.all
                        [ Tuple.first >> viewHas [ Selector.class "hover-line" ] []
                        , Tuple.second >> viewHas [ Selector.class "hover-line" ] []
                        ]
        , Test.test "hovering a gate that has fallen says it's broken" <|
            \_ ->
                Fixtures.build weakGateLevelDefinition <|
                    \weakGateLevel ->
                        -- A 2 HP gate on Two Roads' North lane: a ram's first hit
                        -- breaks it (a footman dies to the archer at (3, 6) first).
                        playing weakGateLevel
                            |> updates [ OnLevel (SelectUnitType Ram), OnLevel (DeployToLane (firstLane weakGateLevel)), OnLevel StartAssault ]
                            |> updates (List.repeat 200 (FrameElapsed 50))
                            |> updates [ OnLevel (PointAtTile (Just { column = 4, row = 7 })) ]
                            |> Expect.all
                                [ \model -> gameOf model |> Maybe.map (Game.gates >> List.length) |> Expect.equal (Just 0)
                                , viewHas [ Selector.class "hover-info", Selector.text "Gate: broken." ] []
                                ]
        , Test.test "hovering an empty tile, or nothing, shows no hover line" <|
            \_ ->
                ( playing Levels.lookout |> updates [ OnLevel (PointAtTile (Just { column = 0, row = 0 })) ]
                , playing Levels.lookout |> updates [ OnLevel (PointAtTile Nothing) ]
                )
                    |> Expect.all
                        [ Tuple.first >> viewHas [] [ Selector.class "hover-info" ]
                        , Tuple.second >> viewHas [] [ Selector.class "hover-info" ]
                        ]
        ]


waves : Test
waves =
    Test.describe "waves in the HUD"
        [ Test.test "while planning, the status line says units can still be sent once the assault is under way" <|
            \_ ->
                initial
                    |> viewHas [ Selector.text "You can keep sending units once it's under way." ] []
        , Test.test "a wave level says which wave it is; a single-assault level doesn't" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        ( playing waveLevel, initial )
                            |> Expect.all
                                [ Tuple.first >> viewHas [ Selector.text "Wave 1 of 2" ] []
                                , Tuple.second >> viewHas [] [ Selector.text "Wave 1 of" ]
                                ]
        , Test.test "while a wave runs, the HUD says what ends it, at both speeds; in the last wave, and on a single assault, it doesn't" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        let
                            firstWave : Main.Model
                            firstWave =
                                playing waveLevel |> updates [ OnLevel (DeployToLane (northOf waveLevel)), OnLevel StartAssault ]

                            lastWave : Main.Model
                            lastWave =
                                playing waveLevel |> updates [ OnLevel StartAssault, FrameElapsed 50, OnLevel (DeployToLane (northOf waveLevel)), OnLevel StartAssault ]

                            rule : Selector.Selector
                            rule =
                                Selector.text "This wave ends when none of your units are left; unspent budget carries over."
                        in
                        Expect.all
                            [ \_ -> firstWave |> viewHas [ rule ] []
                            , \_ -> firstWave |> updates [ OnLevel (ChangeSpeed Clock.Double) ] |> viewHas [ rule ] []
                            , \_ -> lastWave |> viewHas [ Selector.text "Wave 2 of 2", Selector.text "Assault in progress." ] [ rule ]
                            , \_ -> initial |> updates [ OnLevel (DeployToLane (northOf Levels.twoRoads)), OnLevel StartAssault ] |> viewHas [ Selector.text "Assault in progress." ] [ rule ]
                            ]
                            ()
        , Test.test "the selected unit's HP, speed and keep damage are shown" <|
            \_ ->
                initial |> viewHas [ Selector.text "30 HP, speed 1.6, hits the keep for 10." ] []
        , Test.test "at a victory, the HUD says what is left of the budget and how many units survived" <|
            \_ ->
                initial
                    |> withGame (nearlyWonWith 25 Levels.twoRoads)
                    |> updates [ FrameElapsed 50 ]
                    |> viewHas [ Selector.text "Victory! The keep has fallen. 25 budget left, 1 unit survived." ] []
        , Test.test "starting wave 1 with nothing ordered still asks for frames, so the break can begin" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        playing waveLevel
                            |> updates [ OnLevel StartAssault ]
                            |> Main.wantsAnimationFrames
                            |> Expect.equal True
        , Test.test "the first wave's start button reads Start assault" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        playing waveLevel
                            |> viewHas [ Selector.tag "button", Selector.containing [ Selector.text "Start assault" ] ] []
        , Test.test "once wave 1's field clears: wave 2 of 2, a line saying new towers stand, and no Start assault, Pause or speed buttons" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        playing waveLevel
                            |> updates [ OnLevel StartAssault, FrameElapsed 50 ]
                            |> viewHas
                                [ Selector.text "Wave 2 of 2"
                                , Selector.text "Wave 1 is over and new towers stand. Send units for wave 2, then start it."
                                ]
                                [ Selector.text "Start assault", Selector.text "Pause", Selector.text "Speed up (2×)" ]
        , Test.test "a break before a wave that adds no towers doesn't claim new towers stand" <|
            \_ ->
                Fixtures.build budgetOnlyWaveLevelDefinition <|
                    \budgetOnlyWaveLevel ->
                        playing budgetOnlyWaveLevel
                            |> updates [ OnLevel StartAssault, FrameElapsed 50 ]
                            |> viewHas
                                [ Selector.text "Wave 2 of 2"
                                , Selector.text "Wave 1 is over. Send units for wave 2, then start it."
                                ]
                                [ Selector.text "new towers" ]
        , Test.test "the break's start button reads Start wave 2" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        playing waveLevel
                            |> updates [ OnLevel StartAssault, FrameElapsed 50 ]
                            |> viewHas [ Selector.tag "button", Selector.containing [ Selector.text "Start wave 2" ] ] []
        , Test.test "a level with a reserve says where it heads as orders are given (every road until ten units are ordered), and explains it in the defenders list; other levels don't mention it" <|
            \_ ->
                Fixtures.build reserveLevelDefinition <|
                    \reserveLevel ->
                        Expect.all
                            [ \() -> playing reserveLevel |> viewHas [ Selector.text "Reserve heads for: every road", Selector.text ("Reserve: " ++ Level.reserveDescription) ] []
                            , \() -> playing reserveLevel |> updates (List.repeat 10 (OnLevel (DeployToLane (laneAfterFirst reserveLevel)))) |> viewHas [ Selector.text "Reserve heads for: South" ] []
                            , \() -> playing Levels.reinforcements |> viewHas [] [ Selector.text "Reserve" ]
                            ]
                            ()
        , Test.test "at the break, the status line says where the reserve went up, and the forecast is gone" <|
            \_ ->
                Fixtures.build reserveLevelDefinition <|
                    \reserveLevel ->
                        playing reserveLevel
                            |> updates [ OnLevel StartAssault, FrameElapsed 50 ]
                            |> viewHas
                                [ Selector.text "Wave 1 is over. The reserve went up beside every road. Send units for wave 2, then start it." ]
                                [ Selector.text "Reserve heads for" ]
        , Test.test "the defenders list marks a kind that only arrives in a later wave" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        playing waveLevel
                            |> viewHas [ Selector.text "Ballista (from wave 2): Long reach" ] [ Selector.text "Archer tower (from" ]
        ]


{-| A level's first lane (North on Two Roads).
-}
northOf : Level.Level -> Lane.Lane
northOf level =
    Level.lanes level |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


{-| Two Roads with a second wave adding a ballista at (1, 4) and 60
budget.
-}
waveLevelDefinition : Level.Definition
waveLevelDefinition =
    Level.definition Levels.twoRoads
        |> (\definition ->
                { definition
                    | name = "Two Waves"
                    , waves = [ { budget = 60, reserve = [], towers = [ { tile = { column = 1, row = 4 }, kind = Ballista, rank = RankOne } ] } ]
                }
           )


{-| Two Roads with a ballista held in reserve for wave 2.
-}
reserveLevelDefinition : Level.Definition
reserveLevelDefinition =
    Level.definition Levels.twoRoads
        |> (\definition ->
                { definition
                    | name = "Reserve Roads"
                    , waves = [ { budget = 60, towers = [], reserve = [ { kind = Ballista, rank = RankOne, tiles = [ ( "North", { column = 1, row = 4 } ), ( "South", { column = 2, row = 4 } ) ] } ] } ]
                }
           )


{-| Two Roads with a second wave that adds 60 budget and no towers.
-}
budgetOnlyWaveLevelDefinition : Level.Definition
budgetOnlyWaveLevelDefinition =
    Level.definition Levels.twoRoads
        |> (\definition ->
                { definition
                    | name = "Budget Only"
                    , waves = [ { budget = 60, reserve = [], towers = [] } ]
                }
           )


{-| The view has all of the first selectors, and none of the second.
-}
viewHas : List Selector.Selector -> List Selector.Selector -> Main.Model -> Expect.Expectation
viewHas present absent model =
    let
        page : Query.Single Main.Msg
        page =
            Main.view model |> Query.fromHtml
    in
    Expect.all
        ((if List.isEmpty present then
            []

          else
            [ \_ -> Query.has present page ]
         )
            ++ List.map (\selector -> \_ -> Query.hasNot [ selector ] page) absent
        )
        ()


firstLane : Level.Level -> Lane.Lane
firstLane level =
    Level.lanes level |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "", start = { column = 0, row = 0 }, legs = [] })


{-| Two Roads with a 2 HP gate at (4, 7) on the North lane.
-}
weakGateLevelDefinition : Level.Definition
weakGateLevelDefinition =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | name = "Weak Gate", gates = [ { tile = { column = 4, row = 7 }, hp = 2 } ] })


{-| No money left and nothing on the field: one tick in, a defeat.
-}
defeated : Game.Game
defeated =
    Game.assaultUnderWay
        { level = Levels.twoRoads
        , seed = Random.initialSeed 1
        , budget = 0
        , keepHp = Level.keepHp Levels.twoRoads
        , units = []
        , waiting = []
        , shots = []
        }
        |> Game.steps 1


{-| The default level offering only rams. If the definition
were ever rejected, this falls back to the default level and the test
above fails.
-}
ramsOnlyDefinition : Level.Definition
ramsOnlyDefinition =
    let
        base : Level.Definition
        base =
            Level.definition Levels.twoRoads
    in
    { base | units = [ Ram ] }


laneAfterFirst : Level.Level -> Lane.Lane
laneAfterFirst given =
    Level.lanes given |> List.drop 1 |> List.head |> Maybe.withDefault (Level.firstLane given)


north : Lane.Lane
north =
    Level.lanes Levels.twoRoads |> List.head |> Maybe.withDefault (Lane.fromDefinition { name = "missing", start = { column = 0, row = 0 }, legs = [] })


initial : Main.Model
initial =
    playing Levels.twoRoads


{-| The level with every tower at rank II.
-}
ranked : Level.Level -> Level.Level
ranked level =
    Level.definition level
        |> (\given -> Level.fromDefinition { given | towers = List.map (\site -> { site | rank = RankTwo }) given.towers })
        |> Result.withDefault level


{-| The flags `main.js` passes, in the smallest window at 1x.
-}
withTestLevel : Maybe String -> Encode.Value
withTestLevel testLevel =
    encodeFlags { testLevel = testLevel, window = { width = 1280, height = 720 }, pixelRatio = 1 }


{-| The flags as `main.js` passes them: a JSON object.
-}
encodeFlags : { testLevel : Maybe String, window : { width : Int, height : Int }, pixelRatio : Float } -> Encode.Value
encodeFlags flags =
    Encode.object
        [ ( "testLevel", flags.testLevel |> Maybe.map Encode.string |> Maybe.withDefault Encode.null )
        , ( "window", Encode.object [ ( "width", Encode.int flags.window.width ), ( "height", Encode.int flags.window.height ) ] )
        , ( "pixelRatio", Encode.float flags.pixelRatio )
        ]


{-| The app on a one-level campaign, with that level chosen.
-}
playing : Level.Level -> Main.Model
playing level =
    Main.startCampaign [ level ] (Random.initialSeed 2026)
        |> Main.update (ChooseLevel level)
        |> Tuple.first


sessionOf : Main.Model -> Maybe Session.Session
sessionOf model =
    case model.screen of
        Playing session ->
            Just session

        ChoosingLevel _ ->
            Nothing

        InArmory _ ->
            Nothing


gameOf : Main.Model -> Maybe Game
gameOf =
    sessionOf >> Maybe.map (.play >> LevelInPlay.game)


onList : Main.Model -> Bool
onList model =
    sessionOf model == Nothing


{-| Both models are playing a level, with equal games. Fails if either is on
the list of levels, so a comparison can't pass by finding no game at all.
-}
expectSameGame : Main.Model -> Main.Model -> Expect.Expectation
expectSameGame actual expected =
    case ( gameOf actual, gameOf expected ) of
        ( Just actualGame, Just expectedGame ) ->
            actualGame |> Expect.equal expectedGame

        _ ->
            Expect.fail "expected both models to be playing a level"


withGame : (Game -> Game) -> Main.Model -> Main.Model
withGame change model =
    case model.screen of
        Playing session ->
            { model | screen = Playing { session | play = LevelInPlay.mapGame change session.play } }

        ChoosingLevel _ ->
            model

        InArmory _ ->
            model


updates : List Main.Msg -> Main.Model -> Main.Model
updates msgs model =
    List.foldl (\msg current -> Main.update msg current |> Tuple.first) model msgs


{-| A footman one centimeter from the keep, which has 1 HP left: the next
frame wins the level.
-}
nearlyWon : Level.Level -> Game -> Game
nearlyWon =
    nearlyWonWith 0


nearlyWonWith : Int -> Level.Level -> Game -> Game
nearlyWonWith budget level game =
    Game.assaultUnderWay
        { level = level
        , seed = Game.seed game
        , budget = budget
        , keepHp = 1
        , units =
            List.take 1 (Level.lanes level)
                |> List.map (\lane -> { kind = Footman, lane = lane, progress = Lane.length lane |> Quantity.minus (Length.meters 0.01), hp = 1 })
        , waiting = []
        , shots = []
        }


rangeRings : Test
rangeRings =
    let
        ringed : Maybe Tile -> Main.Model -> Maybe (List Tile)
        ringed hovered model =
            gameOf model |> Maybe.map (\game -> BoardView.rangeRings game hovered |> List.map .tile)

        allSix : List Tile
        allSix =
            [ { column = 3, row = 6 }, { column = 3, row = 2 }, { column = 7, row = 4 }, { column = 10, row = 4 }, { column = 11, row = 2 }, { column = 12, row = 2 } ]
    in
    Test.describe "range rings (the owner's choice: every tower's while planning, the hovered tower's in battle)"
        [ Test.test "while planning, every tower has its ring, hovered or not" <|
            \_ ->
                ( ringed Nothing initial, ringed (Just { column = 0, row = 0 }) initial )
                    |> Expect.equal ( Just allSix, Just allSix )
        , Test.test "during the assault, nothing hovered: no rings" <|
            \_ ->
                ringed Nothing assaultUnderWay
                    |> Expect.equal (Just [])
        , Test.test "during the assault, only the hovered tower has its ring" <|
            \_ ->
                ringed (Just { column = 7, row = 4 }) assaultUnderWay
                    |> Expect.equal (Just [ { column = 7, row = 4 } ])
        , Test.test "during the assault, hovering a tile with no tower shows no ring" <|
            \_ ->
                ringed (Just { column = 7, row = 5 }) assaultUnderWay
                    |> Expect.equal (Just [])
        , Test.test "a destroyed tower has no ring, even hovered" <|
            \_ ->
                assaultUnderWay
                    |> withGame (Game.setTowerHp { column = 7, row = 4 } 0)
                    |> ringed (Just { column = 7, row = 4 })
                    |> Expect.equal (Just [])
        , Test.test "between waves the player plans again: every standing tower has its ring, the new wave's included" <|
            \_ ->
                Fixtures.build waveLevelDefinition <|
                    \waveLevel ->
                        playing waveLevel
                            |> updates [ OnLevel StartAssault, FrameElapsed 50 ]
                            |> ringed Nothing
                            |> Maybe.map (List.member { column = 1, row = 4 })
                            |> Expect.equal (Just True)
        , Test.test "after the end, only the hovered tower has its ring" <|
            \_ ->
                let
                    won : Main.Model
                    won =
                        initial |> withGame (nearlyWon Levels.twoRoads) |> updates [ FrameElapsed 50 ]
                in
                ( won |> gameOf |> Maybe.map Game.status, ringed Nothing won, ringed (Just { column = 3, row = 6 }) won )
                    |> Expect.equal ( Just (Game.Over Game.Victory), Just [], Just [ { column = 3, row = 6 } ] )
        , Test.test "each ring's radius is its tower kind's range" <|
            \_ ->
                Fixtures.build lookoutLevelDefinition <|
                    \lookoutLevel ->
                        BoardView.rangeRings (Game.init lookoutLevel (Random.initialSeed 1)) Nothing
                            |> List.map (\ring -> ( ring.kind, Length.inMeters ring.radius ))
                            |> Expect.equal [ ( Archer, 2.5 ), ( Lookout, 2 ), ( Ballista, 3.5 ), ( Cauldron, 1.5 ) ]
        ]


{-| Two Roads with a lookout, a ballista and a cauldron added, after its
six archers.
-}
lookoutLevelDefinition : Level.Definition
lookoutLevelDefinition =
    Level.definition Levels.twoRoads
        |> (\definition ->
                { definition
                    | towers =
                        List.take 1 definition.towers
                            ++ [ { tile = { column = 6, row = 6 }, kind = Lookout, rank = RankOne }, { tile = { column = 8, row = 2 }, kind = Ballista, rank = RankOne }, { tile = { column = 1, row = 4 }, kind = Cauldron, rank = RankOne } ]
                }
           )


theWindow : Test
theWindow =
    let
        flags : { testLevel : Maybe String, window : { width : Int, height : Int }, pixelRatio : Float }
        flags =
            { testLevel = Nothing, window = { width = 1600, height = 900 }, pixelRatio = 2 }

        canvasWrapperWidths : Main.Model -> Expect.Expectation
        canvasWrapperWidths model =
            -- elm-3d-scene wraps the canvas in a div sized in CSS pixels
            -- (Test.Html can't see the canvas itself).
            Main.view model
                |> Query.fromHtml
                |> Query.find [ Selector.class "board" ]
                |> Query.findAll [ Selector.style "width" "1240px", Selector.style "height" "900px" ]
                |> Query.count (Expect.equal 1)
    in
    Test.describe "the window"
        [ Test.test "the page starts with the window size and pixel ratio main.js passes" <|
            \_ ->
                Main.init (encodeFlags flags)
                    |> Tuple.first
                    |> (\model -> ( model.window, model.pixelRatio ))
                    |> Expect.equal ( { width = 1600, height = 900 }, 2 )
        , Test.test "flags that aren't an object start the campaign on the list of levels, in the smallest window, at 1x" <|
            \_ ->
                Main.init Encode.null
                    |> Tuple.first
                    |> (\model -> ( onList model, model.window, model.pixelRatio ))
                    |> Expect.equal ( True, { width = 1280, height = 720 }, 1 )
        , Test.test "a missing or malformed window falls back to the smallest window, keeping the other flags" <|
            \_ ->
                [ Encode.object [ ( "pixelRatio", Encode.float 2 ) ]
                , Encode.object [ ( "window", Encode.string "big" ), ( "pixelRatio", Encode.float 2 ) ]
                , Encode.object [ ( "window", Encode.object [ ( "width", Encode.string "1600" ), ( "height", Encode.int 900 ) ] ), ( "pixelRatio", Encode.float 2 ) ]
                ]
                    |> List.map (Main.init >> Tuple.first >> (\model -> ( model.window, model.pixelRatio )))
                    |> Expect.equal (List.repeat 3 ( { width = 1280, height = 720 }, 2 ))
        , Test.test "a missing or malformed pixel ratio falls back to 1, keeping the other flags" <|
            \_ ->
                [ Encode.object [ ( "window", Encode.object [ ( "width", Encode.int 1600 ), ( "height", Encode.int 900 ) ] ) ]
                , Encode.object [ ( "window", Encode.object [ ( "width", Encode.int 1600 ), ( "height", Encode.int 900 ) ] ), ( "pixelRatio", Encode.string "2" ) ]
                ]
                    |> List.map (Main.init >> Tuple.first >> (\model -> ( model.window, model.pixelRatio )))
                    |> Expect.equal (List.repeat 2 ( { width = 1600, height = 900 }, 1 ))
        , Test.test "developer controls are off unless main.js says the dev server is running" <|
            \_ ->
                [ Encode.object []
                , Encode.object [ ( "devControls", Encode.string "yes" ) ]
                , Encode.object [ ( "devControls", Encode.bool False ) ]
                , Encode.object [ ( "devControls", Encode.bool True ) ]
                ]
                    |> List.map (Main.init >> Tuple.first >> .devControls)
                    |> Expect.equal [ False, False, False, True ]
        , Test.test "without developer controls the F key still shows the frame-time readout" <|
            \_ ->
                playing Levels.twoRoads
                    |> updates [ ToggleFrameTimeReadout ]
                    |> viewHas [ Selector.text "Frame time: waiting for frames…" ] [ Selector.text "Hide frame time (F)" ]
        , Test.test "a missing or malformed test level is ignored: the app starts on the list of levels" <|
            \_ ->
                [ Encode.object []
                , Encode.object [ ( "testLevel", Encode.int 5 ) ]
                ]
                    |> List.map (Main.init >> Tuple.first >> onList)
                    |> Expect.equal [ True, True ]
        , Test.test "tests' campaigns start in the smallest window the game supports, at 1x" <|
            \_ ->
                Main.startCampaign threeLevels (Random.initialSeed 2026)
                    |> (\model -> ( model.window, model.pixelRatio ))
                    |> Expect.equal ( { width = 1280, height = 720 }, 1 )
        , Test.test "a resize is remembered on the list of levels" <|
            \_ ->
                Main.startCampaign threeLevels (Random.initialSeed 2026)
                    |> Main.update (WindowResized 1600 900)
                    |> Tuple.first
                    |> .window
                    |> Expect.equal { width = 1600, height = 900 }
        , Test.test "a resize while playing changes the window and nothing in the game" <|
            \_ ->
                let
                    ( resized, _ ) =
                        Main.update (WindowResized 1600 900) assaultUnderWay
                in
                ( resized.window, resized.screen == assaultUnderWay.screen )
                    |> Expect.equal ( { width = 1600, height = 900 }, True )
        , Test.test "a resize forgets the hovered tile: the board moved under the mouse, and the next mouse move picks again" <|
            \_ ->
                playing Levels.twoRoads
                    |> updates [ OnLevel (PointAtTile (Just { column = 7, row = 4 })), WindowResized 1600 900 ]
                    |> sessionOf
                    |> Maybe.map .hoveredTile
                    |> Expect.equal (Just Nothing)
        , Test.test "the canvas takes the window less the side panel: 1600 x 900 gives 1240 x 900" <|
            \_ ->
                playing Levels.twoRoads
                    |> Main.update (WindowResized 1600 900)
                    |> Tuple.first
                    |> canvasWrapperWidths
        , Test.test "the canvas follows the window main.js passes at the start" <|
            \_ ->
                Main.init (encodeFlags { flags | testLevel = Just (Level.name Levels.twoRoads) })
                    |> Tuple.first
                    |> canvasWrapperWidths
        , Test.test "a test level (?level=) is played with the training in the save" <|
            \_ ->
                Encode.object
                    [ ( "testLevel", Encode.string (Level.name Levels.twoRoads) )
                    , ( "savedProgress", SavedProgress.encode (saved [ "The Approach", "Two Roads", "The Long Way" ] Dict.empty |> (\progress -> { progress | upgrades = trainedIn Footman (OneStep Former) })) )
                    ]
                    |> Main.init
                    |> Tuple.first
                    |> gameOf
                    |> Maybe.map (Game.unitStats Footman >> .maxHp)
                    |> Expect.equal (Just 40)
        , Test.test "the side panel is as wide as Render.Layout says, so the canvas's size and the panel agree" <|
            \_ ->
                Main.view (playing Levels.twoRoads)
                    |> Query.fromHtml
                    |> Query.find [ Selector.class "hud" ]
                    |> Query.has [ Selector.style "width" "360px" ]
        , Test.test "a phone held sideways (844 x 390) gets the narrow 260 px panel, and a canvas of 584 x 390" <|
            \_ ->
                playing Levels.twoRoads
                    |> Main.update (WindowResized 844 390)
                    |> Tuple.first
                    |> Main.view
                    |> Query.fromHtml
                    |> Expect.all
                        [ Query.find [ Selector.class "hud" ] >> Query.has [ Selector.style "width" "260px" ]
                        , Query.find [ Selector.class "board" ] >> Query.findAll [ Selector.style "width" "584px", Selector.style "height" "390px" ] >> Query.count (Expect.equal 1)
                        , Query.has [ Selector.class "playing" ]
                        , Query.hasNot [ Selector.class "board-above" ]
                        ]
        , Test.test "a phone held upright (390 x 844) puts the board across the top (390 x 234) and the HUD below at full width" <|
            \_ ->
                playing Levels.twoRoads
                    |> Main.update (WindowResized 390 844)
                    |> Tuple.first
                    |> Main.view
                    |> Query.fromHtml
                    |> Expect.all
                        [ Query.has [ Selector.class "playing", Selector.class "board-above" ]
                        , Query.find [ Selector.class "hud" ] >> Query.hasNot [ Selector.style "width" "360px" ]
                        , Query.find [ Selector.class "hud" ] >> Query.hasNot [ Selector.style "width" "260px" ]
                        , Query.find [ Selector.class "board" ] >> Query.findAll [ Selector.style "width" "390px", Selector.style "height" "234px" ] >> Query.count (Expect.equal 1)
                        ]
        ]


choosingLevels : Test
choosingLevels =
    let
        campaign : Main.Model
        campaign =
            Main.startCampaign threeLevels (Random.initialSeed 2026)
    in
    Test.describe "choosing levels"
        [ Test.test "the app starts on the list of levels, with no level being played" <|
            \_ ->
                ( Main.init (withTestLevel Nothing) |> Tuple.first |> onList, onList campaign )
                    |> Expect.equal ( True, True )
        , Test.test "given a level name (the dev server's ?level=, for test runs), the app starts playing that level, locked or not" <|
            \_ ->
                Main.init (withTestLevel (Just "Tar Road"))
                    |> Tuple.first
                    |> gameOf
                    |> Maybe.map (\game -> ( Game.level game, Game.status game ))
                    |> Expect.equal (Just ( Levels.tarRoad, Game.Planning ))
        , Test.test "every built-in level can be started by name" <|
            \_ ->
                Levels.all
                    |> List.filter (\level -> (Main.init (withTestLevel (Just (Level.name level))) |> Tuple.first |> gameOf |> Maybe.map Game.level) /= Just level)
                    |> List.map Level.name
                    |> Expect.equal []
        , Test.test "an unknown level name is ignored: the app starts on the list of levels" <|
            \_ ->
                Main.init (withTestLevel (Just "No Such Level"))
                    |> Tuple.first
                    |> onList
                    |> Expect.equal True
        , Test.test "the built-in campaign is every built-in level, in order" <|
            \_ ->
                Main.init (withTestLevel Nothing)
                    |> Tuple.first
                    |> .campaign
                    |> Campaign.levels
                    |> List.map Tuple.first
                    |> Expect.equal Levels.all
        , Test.test "choosing the open level starts a game on it" <|
            \_ ->
                updates [ ChooseLevel first ] campaign
                    |> gameOf
                    |> Maybe.map (\game -> ( Game.level game, Game.status game ))
                    |> Expect.equal (Just ( first, Game.Planning ))
        , Test.test "choosing a locked level does nothing" <|
            \_ ->
                updates [ ChooseLevel second ] campaign
                    |> Expect.equal campaign
        , Test.test "choosing a level that isn't in the campaign does nothing" <|
            \_ ->
                Fixtures.build ramsOnlyDefinition <|
                    \ramsOnly ->
                        updates [ ChooseLevel ramsOnly ] campaign
                            |> Expect.equal campaign
        , Test.test "winning a level records it in the campaign, which opens the next level" <|
            \_ ->
                updates [ ChooseLevel first ] campaign
                    |> withGame (nearlyWon first)
                    |> updates [ FrameElapsed 50 ]
                    |> standings
                    |> Expect.equal [ Won, Open, Locked ]
        , Test.test "losing a level records nothing" <|
            \_ ->
                updates [ ChooseLevel first ] campaign
                    |> withGame (\game -> Game.assaultUnderWay { level = first, seed = Game.seed game, budget = 0, keepHp = 40, units = [], waiting = [], shots = [] })
                    |> updates [ FrameElapsed 50 ]
                    |> Expect.all
                        [ gameOf >> Maybe.map Game.status >> Expect.equal (Just (Game.Over Game.Defeat))
                        , standings >> Expect.equal [ Open, Locked, Locked ]
                        ]
        , Test.test "Back to levels mid-assault leaves the level, and a pause doesn't follow the player out" <|
            \_ ->
                updates [ ChooseLevel first, OnLevel (DeployToLane north), OnLevel StartAssault, OnLevel (TabVisibilityChanged Hidden), ReturnToLevelSelect ] campaign
                    |> (\model -> ( onList model, Main.wantsAnimationFrames model ))
                    |> Expect.equal ( True, False )
        , Test.test "the next level chosen continues from the last game's random state, so a replay rolls differently" <|
            \_ ->
                let
                    beforeLeaving : Main.Model
                    beforeLeaving =
                        updates ([ ChooseLevel first, OnLevel (DeployToLane north), OnLevel StartAssault ] ++ List.repeat 60 (FrameElapsed 16)) campaign

                    seedWhenLeaving : Maybe Random.Seed
                    seedWhenLeaving =
                        gameOf beforeLeaving |> Maybe.map Game.seed

                    chosenAgain : Main.Model
                    chosenAgain =
                        updates [ ReturnToLevelSelect, ChooseLevel first ] beforeLeaving
                in
                ( seedWhenLeaving /= Just (Random.initialSeed 2026), gameOf chosenAgain |> Maybe.map Game.seed )
                    |> Expect.equal ( True, seedWhenLeaving )
        , Test.test "on the list of levels, frames don't start anything and aren't asked for" <|
            \_ ->
                updates [ FrameElapsed 16 ] campaign
                    |> (\model -> ( onList model, Main.wantsAnimationFrames model ))
                    |> Expect.equal ( True, False )
        , Test.test "on the list of levels, F does nothing: there is no readout to show there" <|
            \_ ->
                updates [ ToggleFrameTimeReadout ] campaign
                    |> (\model -> ( model == campaign, Main.wantsAnimationFrames model ))
                    |> Expect.equal ( True, False )
        , Test.test "leaving a level with the readout shown doesn't keep frames running on the list" <|
            \_ ->
                updates [ ChooseLevel first, ToggleFrameTimeReadout, ReturnToLevelSelect ] campaign
                    |> Main.wantsAnimationFrames
                    |> Expect.equal False
        , Test.test "the readout stays switched on for the next level chosen" <|
            \_ ->
                updates [ ChooseLevel first, ToggleFrameTimeReadout, ReturnToLevelSelect, ChooseLevel first ] campaign
                    |> Main.wantsAnimationFrames
                    |> Expect.equal True
        , Test.test "playing messages on the list of levels change nothing" <|
            \_ ->
                updates [ OnLevel (DeployToLane north), OnLevel StartAssault, OnLevel RestartGame, OnLevel ResumeGame, OnLevel (TabVisibilityChanged Hidden) ] campaign
                    |> Expect.equal campaign
        ]


assaultUnderWay : Main.Model
assaultUnderWay =
    List.foldl (\msg model -> Main.update msg model |> Tuple.first)
        initial
        (List.map (OnLevel << DeployToLane) (Level.lanes Levels.twoRoads) ++ [ OnLevel StartAssault, FrameElapsed 50 ])


stepsDirectly : Int -> Main.Model -> ( Main.Model, Cmd Main.Msg )
stepsDirectly n model =
    ( withGame (Game.steps n) model, Cmd.none )


{-| Rally in the side panel (Phase 10): a button on levels that offer it,
usable during the assault; clicking it aims, and the next board click
rallies there.
-}
rallyInTheHud : Test
rallyInTheHud =
    let
        -- A footman sent, the assault started, and a few frames run, so it
        -- is on the field.
        underWay : Level.Level -> Main.Model
        underWay level =
            playing level |> updates [ OnLevel (DeployToLane north), OnLevel StartAssault, FrameElapsed 50 ]

        rallyButton : String -> Main.Model -> Query.Single Main.Msg
        rallyButton label model =
            Main.view model |> Query.fromHtml |> Query.find [ Selector.tag "button", Selector.containing [ Selector.text label ] ]

        boardClick : Tile -> Main.Model -> Maybe Main.Msg
        boardClick tile model =
            sessionOf model |> Maybe.andThen (\session -> BoardView.boardClick session tile |> Maybe.map OnLevel)
    in
    Test.describe "rally in the HUD"
        [ Test.test "a level that offers no commands shows no Rally button" <|
            \_ ->
                initial |> updates [ OnLevel (DeployToLane north), OnLevel StartAssault ] |> viewHas [] [ Selector.text "Rally" ]
        , Test.test "while planning, the Rally button shows its cost, disabled, and its description says what it does" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        playing rallyLevel
                            |> Expect.all
                                [ rallyButton "Rally (cost 15)" >> Query.has [ Selector.disabled True ]
                                , viewHas [ Selector.text "Units within 2.5 m of where you click walk 50% faster for 4 s. Use it once the assault is under way." ] []
                                ]
        , Test.test "during the assault the Rally button is enabled" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        underWay rallyLevel
                            |> rallyButton "Rally (cost 15)"
                            |> Query.has [ Selector.disabled False ]
        , Test.test "during the assault with no units on the field yet, the Rally button is disabled and its description says why" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        playing rallyLevel
                            |> updates [ OnLevel (DeployToLane north), OnLevel StartAssault ]
                            |> Expect.all
                                [ rallyButton "Rally (cost 15)" >> Query.has [ Selector.disabled True ]
                                , viewHas [ Selector.text "Units within 2.5 m of where you click walk 50% faster for 4 s. Use it once your units are on the field." ] []
                                ]
        , Test.test "clicking Rally asks where: the button reads Cancel rally and the line under it says to click the board" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        underWay rallyLevel
                            |> updates [ OnLevel (AimCommand Rally) ]
                            |> viewHas [ Selector.text "Cancel rally", Selector.text "Click the board where your units should rally." ] [ Selector.text "Rally (cost 15)" ]
        , Test.test "clicking Cancel rally stops asking" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        underWay rallyLevel
                            |> updates [ OnLevel (AimCommand Rally), OnLevel (AimCommand Rally) ]
                            |> viewHas [ Selector.text "Rally (cost 15)" ] [ Selector.text "Cancel rally" ]
        , Test.test "while aiming, a click on any tile rallies there; otherwise a lane tile sends the unit and other tiles do nothing" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        ( underWay rallyLevel |> updates [ OnLevel (AimCommand Rally) ] |> (\model -> ( boardClick { column = 6, row = 4 } model, boardClick { column = 1, row = 7 } model ))
                        , underWay rallyLevel |> (\model -> ( boardClick { column = 6, row = 4 } model, boardClick { column = 1, row = 7 } model ))
                        )
                            |> Expect.equal
                                ( ( Just (OnLevel (UseCommandAt Rally { column = 6, row = 4 })), Just (OnLevel (UseCommandAt Rally { column = 1, row = 7 })) )
                                , ( Nothing, Just (OnLevel (DeployToLane north)) )
                                )
        , Test.test "rallying pays its cost, hurries the units near the tile, and stops aiming" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            before : Main.Model
                            before =
                                underWay rallyLevel

                            after : Main.Model
                            after =
                                before |> updates [ OnLevel (AimCommand Rally), OnLevel (UseCommandAt Rally { column = 0, row = 7 }) ]
                        in
                        ( Maybe.map2 (\was now -> Game.budget was - Game.budget now) (gameOf before) (gameOf after)
                        , gameOf after |> Maybe.map (Game.units >> List.map (\unit -> unit.hurry /= Battle.NotHurried))
                        , boardClick { column = 1, row = 7 } after
                        )
                            |> Expect.equal ( Just 15, Just [ True ], Just (OnLevel (DeployToLane north)) )
        , Test.test "after a rally the button counts down, disabled: ready in 5 s, then 3 s two seconds later (four footmen, so some are still on the field and the assault isn't stalled)" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        playing rallyLevel
                            |> updates (List.repeat 4 (OnLevel (DeployToLane north)) ++ [ OnLevel StartAssault, FrameElapsed 50 ])
                            |> updates [ OnLevel (AimCommand Rally), OnLevel (UseCommandAt Rally { column = 0, row = 7 }) ]
                            |> Expect.all
                                [ rallyButton "Rally (ready in 5 s)" >> Query.has [ Selector.disabled True ]
                                , withGame (Game.steps 120) >> rallyButton "Rally (ready in 3 s)" >> Query.has [ Selector.disabled True ]
                                ]
        , Test.test "while it can't be used, the Rally button does nothing and the board sends units as usual" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        playing rallyLevel
                            |> updates [ OnLevel (AimCommand Rally) ]
                            |> Expect.all
                                [ boardClick { column = 1, row = 7 } >> Expect.equal (Just (OnLevel (DeployToLane north)))
                                , viewHas [ Selector.text "Rally (cost 15)" ] [ Selector.text "Cancel rally" ]
                                ]
        , Test.test "an aim that can no longer be used lapses: out of money, the board sends units again and the button reads Rally" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        underWay rallyLevel
                            |> updates [ OnLevel (AimCommand Rally) ]
                            |> withGame
                                (\game ->
                                    Game.assaultUnderWay
                                        { level = rallyLevel, seed = Game.seed game, budget = 14, keepHp = 100, units = [], waiting = [ { kind = Footman, lane = north } ], shots = [] }
                                )
                            |> Expect.all
                                [ boardClick { column = 1, row = 7 } >> Expect.equal (Just (OnLevel (DeployToLane north)))
                                , viewHas [ Selector.text "Rally (cost 15)" ] [ Selector.text "Cancel rally" ]
                                ]
        , Test.test "while stalled, game time stands still whether or not the frame-time readout is shown: rally's countdown doesn't move (Phase 10 seed review)" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            -- Rally the one footman, then run until it is gone
                            -- (shot, or into the keep) and the assault stalls.
                            stalled : Main.Model
                            stalled =
                                underWay rallyLevel
                                    |> updates [ OnLevel (AimCommand Rally), OnLevel (UseCommandAt Rally { column = 0, row = 7 }) ]
                                    |> untilStalled 400

                            untilStalled : Int -> Main.Model -> Main.Model
                            untilStalled framesLeft model =
                                if framesLeft <= 0 || (Maybe.map Game.status (gameOf model) == Just (Game.Assault Game.Stalled)) then
                                    model

                                else
                                    untilStalled (framesLeft - 1) (updates [ FrameElapsed 50 ] model)

                            cooldown : Main.Model -> Maybe Int
                            cooldown =
                                gameOf >> Maybe.map (Game.commandCooldown Rally >> Ticks.toInt)
                        in
                        ( Maybe.map Game.status (gameOf stalled)
                        , cooldown stalled |> Maybe.map (\ticks -> ticks > 0)
                        , ( cooldown (updates [ FrameElapsed 1000 ] stalled) == cooldown stalled
                          , cooldown (updates [ ToggleFrameTimeReadout, FrameElapsed 1000 ] stalled) == cooldown stalled
                          )
                        )
                            |> Expect.equal ( Just (Game.Assault Game.Stalled), Just True, ( True, True ) )
        , Test.test "a lapsed aim stays down: spent below the cost, then refunded by a take-back, the board sends units (Phase 10 seed review)" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            aimedThenSpent : Main.Model
                            aimedThenSpent =
                                underWay rallyLevel
                                    |> updates [ OnLevel (AimCommand Rally) ]
                                    |> spendBelow 15

                            spendBelow : Int -> Main.Model -> Main.Model
                            spendBelow cost model =
                                if Maybe.map Game.budget (gameOf model) |> Maybe.withDefault 0 |> (\budget -> budget < cost) then
                                    model

                                else
                                    spendBelow cost (updates [ OnLevel (DeployToLane north) ] model)

                            refunded : Main.Model
                            refunded =
                                case gameOf aimedThenSpent |> Maybe.map Game.waiting |> Maybe.withDefault [] |> List.reverse of
                                    last :: _ ->
                                        updates [ OnLevel (TakeBackOrder (List.length (Maybe.map Game.waiting (gameOf aimedThenSpent) |> Maybe.withDefault []) - 1) last) ] aimedThenSpent

                                    [] ->
                                        aimedThenSpent
                        in
                        ( gameOf refunded |> Maybe.map (Game.canCommand Rally)
                        , boardClick { column = 1, row = 7 } refunded
                        )
                            |> Expect.equal ( Just True, Just (OnLevel (DeployToLane north)) )
        , Test.test "an aim lapses at the end of a wave and isn't there in the next (Phase 10 seed review)" <|
            \_ ->
                Fixtures.build rallyWaveLevelDefinition <|
                    \rallyWaveLevel ->
                        playing rallyWaveLevel
                            |> updates [ OnLevel (DeployToLane north), OnLevel StartAssault, FrameElapsed 50, OnLevel (AimCommand Rally) ]
                            |> withGame (\game -> Game.assaultUnderWay { level = rallyWaveLevel, seed = Game.seed game, budget = 100, keepHp = 100, units = [], waiting = [], shots = [] })
                            |> updates [ FrameElapsed 50 ]
                            |> Expect.all
                                [ gameOf >> Maybe.map Game.status >> Expect.equal (Just Game.BetweenWaves)
                                , updates [ OnLevel (DeployToLane north), OnLevel StartAssault, FrameElapsed 50 ] >> boardClick { column = 1, row = 7 } >> Expect.equal (Just (OnLevel (DeployToLane north)))
                                ]
        , Test.test "an aim that lapses during a frame stays down when a later frame makes rally usable again" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        underWay rallyLevel
                            |> updates [ OnLevel (AimCommand Rally) ]
                            |> withGame (\game -> Game.assaultUnderWay { level = rallyLevel, seed = Game.seed game, budget = 100, keepHp = 100, units = [], waiting = [ { kind = Footman, lane = north } ], shots = [] })
                            -- Too short a frame for a tick: the field is still empty.
                            |> updates [ FrameElapsed 1 ]
                            |> updates [ FrameElapsed 50 ]
                            |> Expect.all
                                [ gameOf >> Maybe.map (Game.canCommand Rally) >> Expect.equal (Just True)
                                , boardClick { column = 1, row = 7 } >> Expect.equal (Just (OnLevel (DeployToLane north)))
                                ]
        , Test.test "while aiming, the hovered tile shows rally's reach; not aiming, or hovering nothing, shows none" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            ring : Main.Model -> Maybe { tile : Tile, radius : Length.Length }
                            ring =
                                sessionOf >> Maybe.andThen BoardView.aimRing
                        in
                        ( underWay rallyLevel |> updates [ OnLevel (AimCommand Rally), OnLevel (PointAtTile (Just { column = 6, row = 4 })) ] |> ring
                        , underWay rallyLevel |> updates [ OnLevel (PointAtTile (Just { column = 6, row = 4 })) ] |> ring
                        , underWay rallyLevel |> updates [ OnLevel (AimCommand Rally), OnLevel (PointAtTile Nothing) ] |> ring
                        )
                            |> Expect.equal ( Just { tile = { column = 6, row = 4 }, radius = Length.meters 2.5 }, Nothing, Nothing )
        , Test.test "restarting stops aiming" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        underWay rallyLevel
                            |> updates [ OnLevel (AimCommand Rally), OnLevel RestartGame, OnLevel (DeployToLane north), OnLevel StartAssault ]
                            |> viewHas [ Selector.text "Rally (cost 15)" ] [ Selector.text "Cancel rally" ]
        ]


{-| The queue in the side panel (Phase 10, the owner's request): the
orders not yet on the field, in order, as runs of the same unit on the
same lane, each with a button that takes the run's last order back.
-}
theQueue : Test
theQueue =
    let
        ordered : Main.Model
        ordered =
            initial
                |> updates
                    [ OnLevel (SelectUnitType Ram)
                    , OnLevel (DeployToLane north)
                    , OnLevel (DeployToLane north)
                    , OnLevel (SelectUnitType Footman)
                    , OnLevel (DeployToLane north)
                    , OnLevel (SelectUnitType Ram)
                    , OnLevel (DeployToLane north)
                    ]

        runs : Main.Model -> Query.Multiple Main.Msg
        runs model =
            Main.view model |> Query.fromHtml |> Query.findAll [ Selector.class "queue-run" ]
    in
    Test.describe "the queue in the HUD"
        [ Test.test "nothing ordered, no queue" <|
            \_ ->
                initial |> runs |> Query.count (Expect.equal 0)
        , Test.test "the orders show in order, a run of the same unit on the same lane as one entry" <|
            \_ ->
                ordered
                    |> runs
                    |> Expect.all
                        [ Query.count (Expect.equal 3)
                        , Query.index 0 >> Query.has [ Selector.text "2 × Ram → North" ]
                        , Query.index 1 >> Query.has [ Selector.text "1 × Footman → North" ]
                        , Query.index 2 >> Query.has [ Selector.text "1 × Ram → North" ]
                        ]
        , Test.test "a run's take-back button names what it takes back, and takes back the run's last order" <|
            \_ ->
                ordered
                    |> runs
                    |> Query.index 0
                    |> Query.find [ Selector.tag "button", Selector.attribute (Html.Attributes.attribute "aria-label" "Take back one Ram from North") ]
                    |> Event.simulate Event.click
                    |> Event.expect (OnLevel (TakeBackOrder 1 { kind = Ram, lane = north }))
        , Test.test "taking back an order refunds it and the queue closes up" <|
            \_ ->
                ordered
                    |> updates [ OnLevel (TakeBackOrder 2 { kind = Footman, lane = north }) ]
                    |> Expect.all
                        [ runs >> Query.count (Expect.equal 1)
                        , runs >> Query.index 0 >> Query.has [ Selector.text "3 × Ram → North" ]
                        , gameOf >> Maybe.map Game.budget >> Expect.equal (Just (Level.budget Levels.twoRoads - 90))
                        ]
        , Test.test "on a level with one lane, the queue doesn't name it" <|
            \_ ->
                playing Levels.approach
                    |> updates [ OnLevel (DeployToLane (firstLane Levels.approach)), OnLevel (DeployToLane (firstLane Levels.approach)) ]
                    |> Expect.all
                        [ runs >> Query.index 0 >> Query.has [ Selector.text "2 × Footman" ]
                        , runs >> Query.index 0 >> Query.hasNot [ Selector.text "Road" ]
                        , runs >> Query.index 0 >> Query.has [ Selector.attribute (Html.Attributes.attribute "aria-label" "Take back one Footman") ]
                        ]
        , Test.test "during the assault the queue shows the orders still waiting to enter: one tick in, the first ram is on the field" <|
            \_ ->
                ordered
                    |> updates [ OnLevel StartAssault, FrameElapsed 20 ]
                    |> runs
                    |> Expect.all
                        [ Query.count (Expect.equal 3)
                        , Query.index 0 >> Query.has [ Selector.text "1 × Ram → North" ]
                        , Query.index 1 >> Query.has [ Selector.text "1 × Footman → North" ]
                        ]
        , Test.test "once the game is over the queue goes, since its orders can neither enter nor be taken back (Phase 10 seed review)" <|
            \_ ->
                let
                    -- A footman walking into a keep with 1 HP left, two rams waiting
                    -- (one enters on the winning tick).
                    won : Main.Model
                    won =
                        initial
                            |> withGame
                                (\game ->
                                    Game.assaultUnderWay
                                        { level = Levels.twoRoads, seed = Game.seed game, budget = 50, keepHp = 1, units = [ { kind = Footman, lane = north, progress = Lane.length north, hp = 30 } ], waiting = [ { kind = Ram, lane = north }, { kind = Ram, lane = north } ], shots = [] }
                                )
                            |> updates [ FrameElapsed 20 ]
                in
                won
                    |> Expect.all
                        [ gameOf >> Maybe.map (\game -> ( Game.status game, List.length (Game.waiting game) )) >> Expect.equal (Just ( Game.Over Game.Victory, 1 ))
                        , runs >> Query.count (Expect.equal 0)
                        ]
        ]


{-| Two Roads offering rally.
-}
rallyLevelDefinition : Level.Definition
rallyLevelDefinition =
    Level.definition Levels.twoRoads
        |> (\definition -> { definition | name = "Rally Roads", commands = [ Rally ] })


{-| Crossroads' gate is rebuilt 15 s after it falls; what the HUD says.
-}
aGateRebuilt : Test
aGateRebuilt =
    let
        west : List Lane.Lane
        west =
            List.take 1 (Level.lanes Levels.crossroads)

        -- Ten rams at the gate: 300 HP goes in one tick.
        broken : List Game.UnitSetup -> Main.Model
        broken behind =
            playing Levels.crossroads
                |> withGame
                    (\game ->
                        Game.assaultUnderWay
                            { level = Levels.crossroads
                            , seed = Game.seed game
                            , budget = 100
                            , keepHp = 100
                            , units = List.concatMap (\lane -> List.repeat 10 { kind = Ram, lane = lane, progress = Length.meters 7.5, hp = 1 }) west ++ behind
                            , waiting = []
                            , shots = []
                            }
                            |> Game.steps 1
                    )
    in
    Test.describe "a gate that is rebuilt"
        [ Test.test "the defenders list says so, and how soon" <|
            \_ ->
                playing Levels.crossroads |> viewHas [ Selector.text "Stops units until it falls. Rams break it fastest. Rebuilt 15 s after it falls." ] []
        , Test.test "on other levels it doesn't" <|
            \_ ->
                playing Levels.boilingOil |> viewHas [ Selector.text "Stops units until it falls. Rams break it fastest." ] []
        , Test.test "once it falls the panel counts down, and pointing at it says the same" <|
            \_ ->
                broken []
                    |> updates [ OnLevel (PointAtTile (Just { column = 8, row = 4 })) ]
                    |> Expect.all
                        [ viewHas [ Selector.text "Gates: rebuilt in 15 s", Selector.text "Gate: broken; rebuilt in 15 s." ] []
                        , withGame (Game.steps 121) >> viewHas [ Selector.text "Gates: rebuilt in 13 s" ] []
                        ]
        , Test.test "with the field empty it says what waiting costs, and once the gate stands, the usual line" <|
            \_ ->
                broken []
                    |> withGame (Game.steps 800)
                    |> Expect.all
                        [ gameOf >> Maybe.map (Game.units >> List.length) >> Expect.equal (Just 0)
                        , viewHas [ Selector.text "Your units are spent and the defenders are rebuilding. Send more before the gate closes, or restart." ] []
                        , withGame (Game.steps 200) >> viewHas [ Selector.text "Your units are spent and the keep still stands. Send more, or restart.", Selector.text "Gates: 300 / 300 HP" ] []
                        ]
        ]


{-| Mouse events on the board, as the page's own decoders read them. Two
Roads' archer tower at (3, 6) is 1.55 m tall, and its top covers the
ground of the tile behind it, (3, 7), which is the North road.
-}
pointingAtTheBoard : Test
pointingAtTheBoard =
    let
        towerTile : Tile
        towerTile =
            { column = 3, row = 6 }

        mouse : String -> Main.Model -> Event.Event Main.Msg
        mouse name model =
            let
                viewport : { width : Quantity.Quantity Float Pixels.Pixels, height : Quantity.Quantity Float Pixels.Pixels }
                viewport =
                    Render.Layout.boardViewport model.window

                at : { x : Float, y : Float }
                at =
                    Point3d.meters 3.5 6.5 1.5
                        |> Point3d.Projection.toScreenSpace
                            (Render.Camera.forLevel Levels.twoRoads viewport)
                            (Rectangle2d.from (Point2d.xy Quantity.zero viewport.height) (Point2d.xy viewport.width Quantity.zero))
                        |> Point2d.toPixels
            in
            Main.view model
                |> Query.fromHtml
                |> Query.find [ Selector.class "board" ]
                |> Event.simulate (Event.custom name (Encode.object [ ( "offsetX", Encode.float at.x ), ( "offsetY", Encode.float at.y ) ]))
    in
    Test.describe "pointing at a tower's top, which covers the road behind it"
        [ Test.test "moving the mouse there points at the tower" <|
            \_ ->
                initial |> mouse "mousemove" |> Event.expect (OnLevel (PointAtTile (Just towerTile)))
        , Test.test "a click or tap there describes the tower; it doesn't send a unit up the hidden road" <|
            \_ ->
                initial |> mouse "click" |> Event.expect (OnLevel (PointAtTile (Just towerTile)))
        , Test.test "while rally is aimed, both mean the ground there, so a tower can't take the aim" <|
            \_ ->
                Fixtures.build rallyLevelDefinition <|
                    \rallyLevel ->
                        let
                            aiming : Main.Model
                            aiming =
                                playing rallyLevel |> updates [ OnLevel (DeployToLane north), OnLevel StartAssault, FrameElapsed 50, OnLevel (AimCommand Rally) ]
                        in
                        Expect.all
                            [ mouse "mousemove" >> Event.expect (OnLevel (PointAtTile (Just { column = 3, row = 7 })))
                            , mouse "click" >> Event.expect (OnLevel (UseCommandAt Rally { column = 3, row = 7 }))
                            ]
                            aiming
        ]


{-| Rally Roads with a second wave that brings only money.
-}
rallyWaveLevelDefinition : Level.Definition
rallyWaveLevelDefinition =
    rallyLevelDefinition
        |> (\definition -> { definition | name = "Rally Waves", waves = [ { budget = 60, reserve = [], towers = [] } ] })


{-| Every fixture level here is accepted by `Level.fromDefinition`. Each
test builds its level with `Support.Fixtures.build`, which fails the test on
a rejected definition; this names the fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ waveLevelDefinition, reserveLevelDefinition, budgetOnlyWaveLevelDefinition, weakGateLevelDefinition, ramsOnlyDefinition, lookoutLevelDefinition, rallyLevelDefinition, rallyWaveLevelDefinition ]


savingProgress : Test
savingProgress =
    let
        campaign : Main.Model
        campaign =
            Main.startCampaign threeLevels (Random.initialSeed 2026)

        aboutToWin : Level.Level -> Main.Model -> Main.Model
        aboutToWin level model =
            updates [ ChooseLevel level ] model |> withGame (nearlyWon level)

        effectOf : Main.Msg -> Main.Model -> Effect
        effectOf msg model =
            Main.updateWithEffect msg model |> Tuple.second

        withSaved : Encode.Value -> Encode.Value
        withSaved saved =
            Encode.object
                [ ( "window", Encode.object [ ( "width", Encode.int 1280 ), ( "height", Encode.int 720 ) ] )
                , ( "pixelRatio", Encode.int 1 )
                , ( "savedProgress", saved )
                ]

        builtInStandings : Main.Model -> List Standing
        builtInStandings model =
            Campaign.levels model.campaign |> List.take 3 |> List.map Tuple.second
    in
    Test.describe "saved progress (the owner's choice: localStorage through a port)"
        [ Test.test "winning the open level saves its name and its result" <|
            \_ ->
                campaign
                    |> aboutToWin first
                    |> effectOf (FrameElapsed 50)
                    |> Expect.equal (SaveProgress (saved [ "First" ] (Dict.singleton "First" { budgetLeft = 0, survivors = 1 }) |> withReached (Dict.singleton "First" { budgetLeft = False, survivors = False })))
        , Test.test "winning a level already won, no better than before, saves nothing" <|
            \_ ->
                campaign
                    |> aboutToWin first
                    |> updates [ FrameElapsed 50, ReturnToLevelSelect ]
                    |> aboutToWin first
                    |> effectOf (FrameElapsed 50)
                    |> Expect.equal NoEffect
        , Test.test "winning it better saves the better result, which the list then shows on its card" <|
            \_ ->
                campaign
                    |> aboutToWin first
                    |> updates [ FrameElapsed 50, ReturnToLevelSelect, ChooseLevel first ]
                    |> withGame (nearlyWonWith 25 first)
                    |> Main.updateWithEffect (FrameElapsed 50)
                    |> Expect.all
                        [ Tuple.second >> Expect.equal (SaveProgress (saved [ "First" ] (Dict.singleton "First" { budgetLeft = 25, survivors = 1 }) |> withReached (Dict.singleton "First" { budgetLeft = True, survivors = False })))
                        , Tuple.first >> updates [ ReturnToLevelSelect ] >> viewHas [ Selector.text "Best: 25 budget left, 1 survived" ] []
                        ]
        , Test.test "a victory with an order still waiting counts its cost as budget left, in the save and in the HUD" <|
            \_ ->
                let
                    -- A footman one step from the keep and two rams waiting:
                    -- one enters on the winning tick, the other (30) never does.
                    withRamsWaiting : Game -> Game
                    withRamsWaiting game =
                        let
                            ram : List { kind : UnitKind, lane : Lane.Lane }
                            ram =
                                List.take 1 (Level.lanes first) |> List.map (\lane -> { kind = Ram, lane = lane })
                        in
                        Game.assaultUnderWay
                            { level = first
                            , seed = Game.seed game
                            , budget = 5
                            , keepHp = 1
                            , units = List.take 1 (Level.lanes first) |> List.map (\lane -> { kind = Footman, lane = lane, progress = Lane.length lane, hp = 30 })
                            , waiting = ram ++ ram
                            , shots = []
                            }
                in
                campaign
                    |> updates [ ChooseLevel first ]
                    |> withGame withRamsWaiting
                    |> updates [ FrameElapsed 20 ]
                    |> Expect.all
                        [ gameOf >> Maybe.map (\game -> ( Game.status game, List.length (Game.waiting game) )) >> Expect.equal (Just ( Game.Over Game.Victory, 1 ))
                        , .campaign >> Campaign.best first >> Expect.equal (Just { budgetLeft = 35, survivors = 2 })
                        , viewHas [ Selector.text "Victory! The keep has fallen. 35 budget left, 2 units survived.", Selector.text "Budget: 35" ] []
                        ]
        , Test.test "a level won before results were recorded shows no best" <|
            \_ ->
                Main.init (withSaved (SavedProgress.encode (saved [ "The Approach" ] Dict.empty)))
                    |> Tuple.first
                    |> viewHas [ Selector.text "1 of 23 won" ] [ Selector.text "Best:" ]
        , Test.test "the seed main.js passes seeds the first game; without one, or with a wrong shape, the seed is fixed" <|
            \_ ->
                [ [ ( "seed", Encode.int 7 ) ], [], [ ( "seed", Encode.null ) ] ]
                    |> List.map
                        (Encode.object
                            >> Main.init
                            >> Tuple.first
                            >> updates [ ChooseLevel Levels.approach ]
                            >> gameOf
                            >> Maybe.map Game.seed
                        )
                    |> Expect.equal (List.map (Random.initialSeed >> Just) [ 7, 2026, 2026 ])
        , Test.test "playing without winning saves nothing" <|
            \_ ->
                campaign
                    |> updates [ ChooseLevel first ]
                    |> effectOf (FrameElapsed 50)
                    |> Expect.equal NoEffect
        , Test.test "the game starts with the progress main.js read from the browser" <|
            \_ ->
                Main.init (withSaved (SavedProgress.encode (saved [ "The Approach", "Two Roads" ] Dict.empty)))
                    |> Tuple.first
                    |> builtInStandings
                    |> Expect.equal [ Won, Won, Open ]
        , Test.test "no saved progress, or progress that can't be read, starts with nothing won, keeping the other flags" <|
            \_ ->
                [ Encode.null, Encode.string "garbage", Encode.object [ ( "version", Encode.int 99 ) ] ]
                    |> List.map (withSaved >> Main.init >> Tuple.first >> (\model -> ( builtInStandings model, model.window )))
                    |> Expect.equal (List.repeat 3 ( [ Open, Locked, Locked ], { width = 1280, height = 720 } ))
        , Test.test "reset progress asks first, and keeping progress changes nothing" <|
            \_ ->
                campaign
                    |> aboutToWin first
                    |> updates [ FrameElapsed 50, ReturnToLevelSelect, OnList AskToResetProgress, OnList KeepProgress ]
                    |> (\model -> ( standings model, Main.updateWithEffect (OnList KeepProgress) model |> Tuple.second ))
                    |> Expect.equal ( [ Won, Open, Locked ], NoEffect )
        , Test.test "confirming the reset forgets every win and saves that" <|
            \_ ->
                campaign
                    |> aboutToWin first
                    |> updates [ FrameElapsed 50, ReturnToLevelSelect, OnList AskToResetProgress ]
                    |> Main.updateWithEffect (OnList ResetProgress)
                    |> Tuple.mapFirst standings
                    |> Expect.equal ( [ Open, Locked, Locked ], SaveProgress (saved [] Dict.empty) )
        , Test.test "with nothing won, asking to reset does nothing: there is nothing to forget" <|
            \_ ->
                campaign
                    |> updates [ OnList AskToResetProgress ]
                    |> .screen
                    |> Expect.equal (Main.startCampaign threeLevels (Random.initialSeed 2026)).screen
        , Test.test "winning a level that is still locked (only possible with the dev server's ?level=) offers no Next level, since it couldn't be played" <|
            \_ ->
                Main.init (withTestLevel (Just "The Long Way"))
                    |> Tuple.first
                    |> withGame (nearlyWon Levels.longWay)
                    |> updates [ FrameElapsed 50 ]
                    |> viewHas [ Selector.text "Victory" ] [ Selector.text "Next level", Selector.text "That was the last level" ]
        , Test.test "a reset that wasn't asked for first does nothing" <|
            \_ ->
                campaign
                    |> aboutToWin first
                    |> updates [ FrameElapsed 50, ReturnToLevelSelect ]
                    |> Main.updateWithEffect (OnList ResetProgress)
                    |> Tuple.mapFirst standings
                    |> Expect.equal ( [ Won, Open, Locked ], NoEffect )
        , Test.test "the list links to what the game records, with an address that works wherever the game is hosted" <|
            \_ ->
                Main.view campaign
                    |> Query.fromHtml
                    |> Query.find [ Selector.tag "a", Selector.containing [ Selector.text "What this game records" ] ]
                    |> Query.has [ Selector.attribute (Html.Attributes.href "privacy.html") ]
        , Test.test "the list asks to reset only once something is won, and the question shows only after asking" <|
            \_ ->
                ( campaign
                , campaign |> aboutToWin first |> updates [ FrameElapsed 50, ReturnToLevelSelect ]
                , campaign |> aboutToWin first |> updates [ FrameElapsed 50, ReturnToLevelSelect, OnList AskToResetProgress ]
                )
                    |> Expect.all
                        [ \( none, _, _ ) -> viewHas [] [ Selector.text "Reset progress" ] none
                        , \( _, won, _ ) -> viewHas [ Selector.text "Reset progress" ] [ Selector.text "Yes, forget my progress" ] won
                        , \( _, _, asked ) -> viewHas [ Selector.text "Yes, forget my progress", Selector.text "Keep my progress" ] [] asked
                        ]
        , Test.test "leaving the list and coming back forgets the question" <|
            \_ ->
                campaign
                    |> aboutToWin first
                    |> updates [ FrameElapsed 50, ReturnToLevelSelect, OnList AskToResetProgress, ChooseLevel first, ReturnToLevelSelect ]
                    |> viewHas [ Selector.text "Reset progress" ] [ Selector.text "Yes, forget my progress" ]
        ]


standings : Main.Model -> List Standing
standings model =
    Campaign.levels model.campaign |> List.map Tuple.second


levelList : Test
levelList =
    let
        builtInWith : List String -> Main.Model
        builtInWith won =
            Main.init
                (Encode.object
                    [ ( "window", Encode.object [ ( "width", Encode.int 1280 ), ( "height", Encode.int 720 ) ] )
                    , ( "savedProgress", SavedProgress.encode (saved won Dict.empty) )
                    ]
                )
                |> Tuple.first

        allNames : List String
        allNames =
            List.map Level.name Levels.all
    in
    Test.describe "the list of levels (Phase 9)"
        [ Test.test "it says what the game is" <|
            \_ ->
                builtInWith []
                    |> viewHas [ Selector.text "You command the siege" ] []
        , Test.test "while playing, the status line is a polite live region, so screen readers announce its changes" <|
            \_ ->
                Main.view (playing Levels.twoRoads)
                    |> Query.fromHtml
                    |> Query.find [ Selector.class "status" ]
                    |> Query.has
                        [ Selector.attribute (Html.Attributes.attribute "role" "status")
                        , Selector.attribute (Html.Attributes.attribute "aria-live" "polite")
                        ]
        , Test.test "it has a short how to play, folded away until opened" <|
            \_ ->
                Main.view (builtInWith [])
                    |> Query.fromHtml
                    |> Query.find [ Selector.tag "details", Selector.class "how-to-play" ]
                    |> Expect.all
                        [ Query.has [ Selector.tag "summary", Selector.text "How to play" ]
                        , Query.has [ Selector.text "Start assault" ]
                        , Query.hasNot [ Selector.attribute (Html.Attributes.attribute "open" "") ]
                        ]
        , Test.test "it says how many levels are won, of how many" <|
            \_ ->
                ( builtInWith [], builtInWith [ "The Approach", "Two Roads" ] )
                    |> Expect.all
                        [ Tuple.first >> viewHas [ Selector.text "0 of 23 won" ] []
                        , Tuple.second >> viewHas [ Selector.text "2 of 23 won" ] []
                        ]
        , Test.test "saved wins that don't count yet, or that no level has, aren't in the won count" <|
            \_ ->
                ( builtInWith ("A Level Since Removed" :: allNames), builtInWith [ "Two Roads", "Kill Zone" ] )
                    |> Expect.all
                        [ Tuple.first >> viewHas [ Selector.text "23 of 23 won", Selector.text "Every level won" ] []
                        , Tuple.second >> viewHas [ Selector.text "0 of 23 won" ] []
                        ]
        , Test.test "the next level is named with its briefing; locked levels' briefings are nowhere, not even as tooltips" <|
            \_ ->
                builtInWith [ "The Approach" ]
                    |> Expect.all
                        [ viewHas
                            [ Selector.text "Next: Two Roads", Selector.text (Level.briefing Levels.twoRoads) ]
                            [ Selector.text (Level.briefing Levels.longWay), Selector.text (Level.briefing Levels.reinforcements) ]
                        , Main.view
                            >> Query.fromHtml
                            >> Query.findAll [ Selector.attribute (Html.Attributes.title (Level.briefing Levels.longWay)) ]
                            >> Query.count (Expect.equal 0)
                        ]
        , Test.test "a won level's briefing is its card's tooltip" <|
            \_ ->
                Main.view (builtInWith [ "The Approach" ])
                    |> Query.fromHtml
                    |> Query.findAll [ Selector.class "level", Selector.attribute (Html.Attributes.title (Level.briefing Levels.approach)) ]
                    |> Query.count (Expect.equal 1)
        , Test.test "a locked level still shows its name, on a disabled button" <|
            \_ ->
                Main.view (builtInWith [])
                    |> Query.fromHtml
                    |> Query.find [ Selector.tag "button", Selector.containing [ Selector.text "Reinforcements" ] ]
                    |> Query.has [ Selector.disabled True ]
        , Test.test "the built-in levels are grouped under their chapters' titles, in order" <|
            \_ ->
                Main.view (builtInWith [])
                    |> Query.fromHtml
                    |> Query.findAll [ Selector.class "chapter", Selector.tag "h3" ]
                    |> Expect.all
                        (List.indexedMap (\i chapter -> Query.index i >> Query.has [ Selector.text chapter.title ]) Levels.chapters
                            ++ [ Query.count (Expect.equal (List.length Levels.chapters)) ]
                        )
        , Test.test "once every level is won, the list says the campaign is won" <|
            \_ ->
                ( builtInWith allNames, builtInWith (List.take 22 allNames) )
                    |> Expect.all
                        [ Tuple.first >> viewHas [ Selector.text "Every level won" ] [ Selector.text "Next:" ]
                        , Tuple.second >> viewHas [ Selector.text "Next: The Last Keep" ] [ Selector.text "Every level won" ]
                        ]
        , Test.test "winning the last level says the campaign is won instead of offering a next level" <|
            \_ ->
                Main.startCampaign threeLevels (Random.initialSeed 2026)
                    |> updates [ ChooseLevel first ]
                    |> withGame (nearlyWon first)
                    |> updates [ FrameElapsed 50, ReturnToLevelSelect, ChooseLevel second ]
                    |> withGame (nearlyWon second)
                    |> updates [ FrameElapsed 50, ReturnToLevelSelect, ChooseLevel third ]
                    |> withGame (nearlyWon third)
                    |> updates [ FrameElapsed 50 ]
                    |> viewHas [ Selector.text "That was the last level: you have won every level." ] [ Selector.text "Next level" ]
        ]
